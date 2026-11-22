#pragma compile(Icon, icon.ico)

#include <Date.au3>
#include <GUIConstantsEx.au3>
#include <GDIPlus.au3>
#include <Misc.au3>
#include <ScreenCapture.au3>
#include <WindowsConstants.au3>
#include <WinAPI.au3>
#include <WinAPIGdi.au3>

; Version et mode release (#1090) : en premier, tout le reste peut le lire.
#include "Version.au3"
; Journal (#1092) : sans dependance, appele depuis de nombreux modules.
#include "Log.au3"
#include "SceneTypes.au3"
#include "PerfProfiler.au3"
; Mecanique de la file d'effets multi-eleves (#972). Inclus ICI, avant l'en-tete
; de globals : la file du jeu ($g_aPendingSequencedAttacks) y est declaree avec
; $SEQQ_COLS, qui doit donc etre connu a ce moment-la.
#include "SequencedQueue.au3"
; Mecanique pure du saut des eleves (#977). Inclus ICI, avec les autres modules
; sans dependance au jeu : $ANIM_PI y est declare, et les modules d'animation
; l'utilisent.
#include "SkillHopCurve.au3"
; Unites de l'original pour les partitions de skill (#1133) : saut, decalage en
; cases, tremblement, direction. Meme raison : sans dependance au jeu
; (tests/test_skill_score_units.au3).
#include "SkillScoreUnits.au3"
; Grille de navigation de l'original et deplacement case a case (US #1160) :
; A*, couts, reperes de la classe, port d'Iso.update. Sans dependance au jeu
; (tests/test_nav_grid.au3, tests/test_nav_mover.au3) ; ses constantes
; ($NAV_SPOT_*...) sont lues par toutes les mises en scene de la classe.
#include "NavGrid.au3"
#include "NavMover.au3"
; Cadence des animations de marche (#1162) : James au pas, eleves sur le cycle
; « walk » de l'original. Sans dependance au jeu (tests/test_walk_cadence.au3).
#include "WalkCadence.au3"
; Bruits de pas et poussiere des marcheurs (#1163). Sans dependance au jeu
; (tests/test_walk_fx_rules.au3).
#include "WalkFxRules.au3"
; Courbes des effets d'etat temporises (#1000). Meme raison d'etre incluse ICI :
; le module ne depend de rien, et ses constantes ($STATE_FX_ANGER_TINT_STEPS...)
; sont lues par le rendu comme par le pilote.
#include "StateFxTiming.au3"
; Index de presence des etats par eleve (#1031). Meme raison : sans dependance
; au jeu, lu par StateEngine.au3 qui decide seul de sa fraicheur.
#include "StudentEtatIndex.au3"
; Index eleve -> marcheur (#1295). Meme raison : sans dependance au jeu, tenu a
; jour par StudentWalk.au3 (tests/test_walk_index.au3).
#include "StudentWalkIndex.au3"
; Regles du tour des eleves (#1195) : hostiles, initiative, tirage au poids des
; actions, mains levees ignorees. Sans dependance au jeu
; (tests/test_student_turn_rules.au3).
#include "StudentTurnRules.au3"
#include "HandDrawRules.au3"
; Betise d'un eleve d'un cours a l'autre (issue #1260). Sans dependance au jeu
; (tests/test_life_bar_rules.au3).
#include "LifeBarRules.au3"
; Reponses a une question d'eleve (issue #1215). Meme raison : sans dependance
; au jeu (tests/test_question_answer_rules.au3).
#include "QuestionAnswerRules.au3"
; Eparpillement des rafales de textes "tap" (#1121). Meme raison : sans
; dependance au jeu, lu par TeacherLogic.au3 et les animations de competence.
#include "TapScatter.au3"
; Souris dans le repere de la zone de jeu (#1127). Meme raison : sans
; dependance au jeu, branche sur le moteur par Input_GetGameMousePoint.
#include "GameMouse.au3"
; Variantes de SFX tirees au hasard (#1130). Meme raison : sans dependance au
; jeu, lu par les points de jeu qui jouent une chute ou une main levee.
#include "SfxVariants.au3"
; Choix purs des retours de jeu (#1137) : texte, couleur, son et duree de chaque
; log de l'original. Sans dependance au jeu (tests/test_game_feedback.au3).
#include "GameFeedbackRules.au3"
; Critique, resistance et degats d'un coup (#1197) : un seul jet pour les deux,
; chances de base, arrondis. Sans dependance au jeu (tests/test_hit_rules.au3).
#include "HitRules.au3"
; Tirage pondere de l'action de chouchou d'un caractere (#1197). Sans dependance
; au jeu (tests/test_pet_skill_rules.au3).
#include "PetSkillRules.au3"
; Geometrie et courbes du sablier du HUD (#1185). Sans dependance au jeu
; (tests/test_hourglass.au3).
#include "HourglassRules.au3"
; Envoi d'eleves : objectif bonus, recompense, cadeau (#1187). Sans dependance au
; jeu (tests/test_bonus_student.au3).
#include "BonusStudentRules.au3"
; Textes HTML de l'original en markup couleur (#1187, #1204). Sans dependance au
; jeu (tests/test_bonus_student.au3).
#include "HtmlTextMarkup.au3"
; File et memoire des bulles du tutoriel (#1204). Sans dependance au jeu
; (tests/test_tutorial_rules.au3).
#include "TutorialRules.au3"
; Apparence des eleves de l'original : palettes et filtres de couleur (#1187).
; Sans dependance au jeu (tests/test_student_look.au3).
#include "StudentLook.au3"
; Choix purs des scenes hors skills (#1138) : ordre, delais, repliques, volumes
; de la fin de cours, de la crise de nerfs, des assistants et des objets. Sans
; dependance au jeu (tests/test_scene_score.au3).
#include "SceneScoreRules.au3"
; Multiplicateurs et enchainements des deplacements mis en scene en classe
; (#1161) : arrivee, fin de cours, retardataire, echanges, livreur... Sans
; dependance au jeu (tests/test_scene_move_rules.au3).
#include "SceneMoveRules.au3"
; Replique du livreur et geste d'achat de James (#1211). Sans dependance au jeu
; (tests/test_livreur_rules.au3).
#include "LivreurRules.au3"
#include "ArrivalRules.au3"
; Postes, arrivee, sortie et balade des assistants de cours (#1164). Sans
; dependance au jeu (tests/test_helper_rules.au3).
#include "HelperRules.au3"
; Couts en budget de « Plus de choix », de l'engagement d'un assistant et du
; changement d'assistants (#1198). Sans dependance au jeu
; (tests/test_budget_rules.au3).
#include "BudgetRules.au3"
; Bonus de 20 % des gains pendant Noel (#1390). Sans dependance au jeu
; (tests/test_xmas_boost_rules.au3).
#include "XmasBoostRules.au3"
; Nouveau tirage des assistants proposes (#1198). Sans dependance au jeu
; (tests/test_helper_offer_rules.au3).
#include "HelperOfferRules.au3"
; Cadences et vitesses des acteurs de rue et du dirlo (#1166). Sans dependance
; au jeu (tests/test_street_rules.au3).
#include "StreetRules.au3"
; Clips de James tires du .fla de l'original (#1141) : constantes $JAMES_ANIM_*,
; sequences et ancres generees par tools/build_james_sheet.au3. Sans dependance
; au jeu (tests/test_james_clips.au3).
#include "JamesClips.au3"
; Visite de l'infirmiere en arret maladie (#1151) : poses generees par
; tools/build_medic_sheet.au3 et choix purs (bouche, bulles, pull). Sans
; dependance au jeu (tests/test_home_medic.au3).
#include "MedicClipsData.au3"
#include "HomeMedicRules.au3"
; Animations de decor tirees du .fla de l'original (#1177) : feuilles generees
; par tools/build_decor_anims.au3 et choix purs (etapes, lumiere des fenetres).
; Sans dependance au jeu (tests/test_decor_anims.au3), lus par DecorAnims.au3.
#include "DecorAnimsData.au3"
#include "DecorAnimRules.au3"
; Ambiance hors classe de l.original (#1177) : couleurs du plasma, octaves,
; cadences, vague. Sans dependance au jeu (tests/test_off_class_ambience.au3).
#include "OffClassAmbienceRules.au3"
; Parole de James deformee sous le chapeau templier (#1154). Sans dependance au
; jeu (tests/test_teacher_speech.au3), lu par TeacherCutscene.au3.
#include "TeacherSpeech.au3"
; Etat fatigue de James (#1153) : seuil, vitesse de marche, feuille. Sans
; dependance au jeu (tests/test_teacher_tired.au3), lu par TeacherTired.au3.
#include "TeacherTiredRules.au3"
; Lumiere et cadrage de l'original (#1200) : luminosite de la salle, fusions,
; decor de Noel, Eddy ou Peggy en salle des profs. Sans dependance au jeu
; (tests/test_light_rules.au3).
#include "LightRules.au3"
; Fenetre redimensionnable et zoom entier (issue #1338) : taille logique, zoom
; maximal, centrage et images des bords (tests/test_window_layout_rules.au3).
#include "WindowLayoutRules.au3"
; Duree des bulles de parole et regles des alertes de jeu de l'original (issue
; #1291). Sans dependance au jeu (tests/test_bubble_rules.au3,
; tests/test_game_tip_rules.au3).
#include "BubbleRules.au3"
; Habillage des bulles de dialogue (issue #1309, tests/test_bubble_style_rules.au3).
#include "BubbleStyleRules.au3"
#include "GameTipRules.au3"

Opt("GUIOnEventMode", 1)
Opt("MustDeclareVars", 1)

Global Const $GAME_TITLE = "Teacher Story"
Global Const $GAME_TARGET_FPS = 500
Global Const $GAME_FRAME_MS = 1000 / $GAME_TARGET_FPS
Global Const $GAME_DEFAULT_SCALE = 1 ; Zoom final
Global Const $WORLD_RENDER_SCALE = 2
Global Const $GAME_VIEW_WIDTH = 340 * 2
Global Const $GAME_VIEW_HEIGHT = 195 * 2
Global Const $GAME_BASE_WIDTH = 1350
Global Const $GAME_BASE_HEIGHT = 630
; Texte de l'ecran de chargement (issue #1100) : niveau de Render_GetBigFont,
; qui vaut 6 * 2^(niveau - 1) px, soit 48 px.
Global Const $LOADING_TEXT_FONT_LEVEL = 4
; Cadences d'animation de marche partagees (issue #990). Avant, chaque acteur
; portait sa propre valeur et James / les eleves n'avaient meme aucune constante
; nommee (120 en dur a trois endroits). Source unique ici ; les constantes de
; module referencent desormais ces valeurs.
;   DEFAULT : allure normale (James, eleves, assistant, prof de couloir, passant)
;   FAST    : allure pressee (voleur, livreur, eleve en retard)
; Le vieux garde sa propre cadence ($VIEUX_BODY_FRAME_MS) : sa lenteur est un
; trait du personnage, pas une allure partagee.
Global Const $WALK_FRAME_DEFAULT_MS = 150
Global Const $WALK_FRAME_FAST_MS = 100
; Vitesses de deplacement partagees (issue #992), pendant des cadences ci-dessus.
; UNE SEULE unite se regle ici : le px monde par seconde. Les acteurs qui
; glissent le long de l'axe isometrique (rue, couloir) avancent en interne en
; unites k par milliseconde, mais leur constante est DERIVEE de cette echelle
; par Speed_ToAxisK() -- ne jamais reintroduire un k reglable a la main.
; En classe, les acteurs suivent la grille de l'original a leurs vitesses propres,
; en cases par image (NavClass.au3, US #1160), et non cette echelle.
; Les vitesses de rue sont plus basses que celles de la salle : la rue est loin
; en arriere-plan, un passant y marche a 55 % de l'allure d'un eleve de la
; classe. C'est un effet de perspective, pas une autre echelle.
Global Const $SPEED_WALK_SLOW = 16       ; le vieux
Global Const $SPEED_WALK_STREET = 22     ; prof de couloir, passant + chien, tout nouveau pieton de rue
Global Const $SPEED_WALK = 40            ; James hors classe, avion en papier
Global Const $SPEED_WALK_HURRIED = 45    ; voleur, livreur dans le couloir
Global Const $SPEED_SKATE = 56           ; le skateboarder
Global Const $SPEED_VEHICLE_SLOW = 90    ; le bus
Global Const $SPEED_RUN = 100            ; envol de Tizoc
Global Const $SPEED_VEHICLE_FAST = 112   ; la moto
; Longueur d'une unite k, en px monde. Tous les acteurs d'axe partagent l'axe
; (dx = 2, dy = -1), donc une unite k vaut sqrt(2^2 + 1^2) = sqrt(5) px, partout
; et pour toujours : c'est une propriete de l'axe, pas un reglage.
Global Const $AXIS_PX_PER_K = 2.236068
; Hauteur reservee en haut de l'ecran pour le bandeau de menu (issue #247).
; Tout le contenu du jeu (chrome, game view, ecrans modaux) est decale vers le
; bas de cette valeur via $OUT_UI_PAPER_MARGIN_TOP, et la hauteur logique de la
; fenetre est agrandie d'autant, afin que rien ne s'affiche sous le bandeau.
; Cale pour degager le plus grand element du bandeau (logo 162px de haut).
Global Const $OUT_UI_TOPBAR_RESERVED_H = 124
; Hauteur logique de base (bandeau compris) : taille minimale de la zone
; logique, et de la fenetre au zoom x1 (issue #1338).
Global Const $GAME_BASE_LOGICAL_HEIGHT = $GAME_BASE_HEIGHT + $OUT_UI_TOPBAR_RESERVED_H
Global Const $BG_COLOR = 0xFFA4B5C0
; Palette de theme de l'UI hors-jeu (issue #490). Ces couleurs de marque etaient
; dupliquees inline ET sous plusieurs noms par module ($GV_TEXT_COLOR,
; $MISSION_END_TEXT_COLOR, $OUT_UI_TEXT_BLUE_COLOR... = le meme teal). Source
; unique ici ; les constantes de module referencent desormais ces valeurs.
Global Const $COLOR_BRAND_TEAL = 0xFF258695        ; teal principal (textes, jauges, fills)
Global Const $COLOR_BRAND_TEAL_DARK = 0xFF085663   ; teal fonce (anciens fonds de boutons)
Global Const $COLOR_BRAND_TEAL_MUTED = 0xFF4E787A  ; teal grise (bordures de panneaux)
; Boutons plats « fins » / « gras » (issue #599) : fond commun et variante survolee.
Global Const $COLOR_BRAND_BUTTON = 0xFF055465       ; fond des boutons
Global Const $COLOR_BRAND_BUTTON_HOVER = 0xFF004B5E ; fond des boutons au survol
; Bouton grise (barre « Dossiers du psy » sans budget, zoom impossible) : fond
; et libelle.
Global Const $COLOR_BUTTON_DISABLED = 0xFF8A9499
Global Const $COLOR_BUTTON_DISABLED_TEXT = 0xFFD8DDDE
; Voile des drapeaux des langues inactives du selecteur du hub (issue #1415).
Global Const $COLOR_FLAG_INACTIVE_VEIL = 0x8CFFFFFF
Global Const $COLOR_BRAND_ORANGE = 0xFFEF6F32      ; orange d'accent (titres, en-tetes)
Global Const $COLOR_BRAND_YELLOW = 0xFFFFD35B      ; jaune de marque (cadre de jeu, bouton Aide)
Global Const $COLOR_BRAND_YELLOW_PALE = 0xFFFFFAB7 ; jaune pale (encart « Objets rares » de Chez soi)
Global Const $COLOR_BRAND_TEAL_FADED = 0x33258695  ; teal de marque ~20% (fond de scrollbar)
; Couleurs cross-ecrans dupliquees inline, centralisees ici (issue #517).
Global Const $COLOR_POPUP_BG = 0xFF1F2129          ; fond de popup
Global Const $COLOR_POPUP_BORDER = 0xFF535463      ; bordure de popup
Global Const $COLOR_POPUP_WARNING_BG = 0xFF5B2632  ; fond de popup d'alerte (fin de cours)
; Marge interne partagee par toutes les popups (haut / bas / gauche / droite) :
; largeur, hauteur et choix de l'ancre (au-dessus / en dessous) en decoulent, donc
; changer cette seule valeur resserre ou aere toutes les popups d'un coup.
Global Const $POPUP_CONTENT_PADDING = 4
Global Const $COLOR_LATE_NOTE_SCRIM = 0x50000000     ; voile sombre derriere le billet de retard (issue #711)
Global Const $COLOR_LATE_NOTE_TEXT = 0xFF2B2016       ; texte manuscrit du billet de retard (issue #711)
Global Const $COLOR_ERROR_OVERLAY_BG = 0x40000000    ; fond assombri de l'overlay d'erreur (issue #644)
Global Const $COLOR_ERROR_OVERLAY_PANEL = 0xB0000000 ; panneau de l'overlay d'erreur (issue #644)
Global Const $COLOR_CONFISCATED_BADGE_BG = 0xFF263D89 ; badge « +N pt » de l'objet confisque (US #781)
; message() de l'original (Manager.hx l. 3081, issue #1187) : voile SHADOW_COLOR
; 0.5, panneau noir 0.8, texte 0xAFBAC7 et gras blanc.
Global Const $COLOR_MESSAGE_OVERLAY_BG = 0x80281C3C
Global Const $COLOR_MESSAGE_OVERLAY_PANEL = 0xCC000000
Global Const $COLOR_MESSAGE_OVERLAY_TEXT = 0xFFAFBAC7
; Bulles du tutoriel (Tutorial.message, issue #1204) : voile blanc 0.8 troue,
; contour blanc 0.7, boite noire 0.85 (sans ombre portee), texte 0xADB9CB.
Global Const $COLOR_TUTORIAL_VEIL = 0xCCFFFFFF
Global Const $COLOR_TUTORIAL_OUTLINE = 0xB3FFFFFF
Global Const $COLOR_TUTORIAL_BOX = 0xD9000000
Global Const $COLOR_TUTORIAL_TEXT = 0xFFADB9CB
Global Const $COLOR_TUTORIAL_BOLD = 0xFFFFFFFF
; Bulle d'infos au survol d'un eleve : bande du bas noire a 20 % (showStudentTip).
Global Const $COLOR_STUDENT_TIP_BAND = 0x33000000
; Frise de mission : la zone des cours ajoutes par les objectifs bonus (#1187).
Global Const $COLOR_TIMELINE_BONUS_BAND = 0xFFE2A2B0
; Objectif bonus atteint / rate (panneau gauche et recap, issue #1187).
Global Const $COLOR_BONUS_REACHED = 0xFF3C8A3C
Global Const $COLOR_BONUS_FAILED = 0xFFB04040
Global Const $COLOR_DARK_NAVY = 0xFF1F2540         ; fond sombre (chez soi / monde)
Global Const $COLOR_HIGHLIGHT_YELLOW = 0xFFFDE389  ; bloc de surbrillance jaune
Global Const $COLOR_TARGETING_TITLE = 0xFFFFE864   ; titre qui suit le curseur pendant un ciblage
Global Const $COLOR_DECOR_TIP_TEXT = 0xFF86A4B5    ; texte des bulles de decor (<font color='#86A4B5'> de setClick, Iso.hx)
Global Const $COLOR_WHITE = 0xFFFFFFFF             ; blanc opaque (fonds de blocs d'infos)
; Couleurs d'interface du client de l'original (issue #1292), jusque-la relevees
; a l'oeil. Celles de la carte de survol et du detail d'un eleve (noms d'etat,
; textes de showStudentDetails) sont dans StudentInfoRules.au3 (issue #1315).
Global Const $COLOR_DETAIL_TEXT = 0xFFAFBAC7          ; texte courant de message()
; Carte de survol d'un eleve : showStudentTip (l. 3371 et 3381).
Global Const $COLOR_STUDENT_TIP_PET = 0xFFFFC600
Global Const $COLOR_STUDENT_TIP_HINT = 0xFFE1C6AA
Global Const $COLOR_BLACK = 0xFF000000             ; noir opaque (contours de texte, ombres portees)
Global Const $COLOR_LIGHT_GREY = 0xFFE8E8E8        ; gris clair (fonds des cadres objectif / bonus)
; Colonne 6 d'un step SAY : bulle MUETTE, indication destinee au joueur et non
; replique de James (sa bouche ne s'anime pas).
Global Const $TCS_SAY_SILENT = 1
; Textes flottants de feedback gameplay (Teacher_ShowFloatingText).
Global Const $COLOR_FLOAT_BLUE = 0xFFD7EEFF         ; feedback assistant (bleu clair)
Global Const $COLOR_FLOAT_PEACH = 0xFFFFD59B        ; feedback (peche)
Global Const $COLOR_FLOAT_YELLOW = 0xFFFFF0A6       ; feedback (jaune)
Global Const $COLOR_SMOKE_TINT_RGB = 0xCBD5E3       ; teinte de base des nuages de fumee (pyjama)
; Rouge vers lequel la tete d'un eleve enerve est teintee (US #1000). Teinte
; MULTIPLICATIVE : le vert et le bleu de chaque pixel sont ecrases, le rouge est
; laisse intact -- un blanc devient ce rouge, un noir reste noir (les contours du
; pixel art ne bougent pas). Cf. Render_ApplyStudentHeadTintAttributes.
Global Const $COLOR_STUDENT_HEAD_ANGER_RGB = 0xFF4040
Global Const $TEXT_RENDER_HINT = 1
Global Const $FONT_SMALL = 1
Global Const $FONT_MEDIUM = 2
Global Const $FONT_LARGE = 3
Global Const $SMALL_TEXT_PADDING_X = 2
Global Const $SMALL_TEXT_PADDING_Y = 2
; Alignement horizontal du texte enroule (Render_DrawWrappedText). Memes valeurs
; que _GDIPlus_StringFormatSetAlign.
Global Const $TEXT_ALIGN_LEFT = 0
Global Const $TEXT_ALIGN_CENTER = 1
Global Const $HUD_SOURCE_WIDTH = 340
Global Const $HUD_SOURCE_HEIGHT = 79
Global Const $HUD_LOGICAL_SCALE = Int($GAME_VIEW_WIDTH / $HUD_SOURCE_WIDTH)
Global Const $CLASSROOM_LAYOUT_ROWS = 3
Global Const $CLASSROOM_LAYOUT_COLS = 8
; Ancre de l'eleve assis, relative au coin haut-gauche de sa table.
Global Const $CLASSROOM_SEAT_ANCHOR_OFFSET_X = 11
Global Const $CLASSROOM_SEAT_ANCHOR_OFFSET_Y = -12
; Cadre logique de James : c'est par lui que le jeu le place (pieds au centre
; bas), et tous les decalages en pixels de sprite (tete, veste, pilule, bouche,
; chapeau) y sont exprimes. Les cases de la feuille le debordent de
; $JAMES_CELL_PAD_X / $JAMES_CELL_PAD_Y (JamesClipsData.au3, issue #1141).
Global Const $JAMES_FRAME_WIDTH = 26
Global Const $JAMES_FRAME_HEIGHT = 37
; Marche de James hors classe (graphe de nodes de la salle des profs et de la
; maison). En classe, il suit la grille de l'original a sa vitesse propre
; ($NAV_SPEED_TEACHER, NavClass.au3, US #1160).
Global Const $JAMES_MOVE_SPEED = $SPEED_WALK
; Bande de la veste au vent (US #802) : 4 frames de 6x6 posees par-dessus la
; veste de James. REGLE GENERALE (US #848) : elle souffle des que James affiche
; $JAMES_ANIM_BACK_CHARGE, quelle que soit la mise en scene qui a arme l'animation --
; aucun module d'attaque ne l'allume plus lui-meme. La geometrie vit ici et non
; dans un module d'attaque : le chargement de l'asset (et son pre-miroir) la lit
; bien avant leur include.
Global Const $JAMES_VESTE_VENT_FRAME_WIDTH = 6
Global Const $JAMES_VESTE_VENT_FRAME_HEIGHT = 6
Global Const $JAMES_VESTE_VENT_FRAME_COUNT = 4
Global Const $JAMES_VESTE_VENT_FRAME_MS = 100
; Position de la bande dans le repere du sprite de James -- en pixels FRAME,
; avant miroir, comme l'ancre du chapeau et celle de la bouche. Calee sur la
; silhouette de FACE : $JAMES_ANIM_BACK_CHARGE2 ne joue donc pas la bande.
Global Const $JAMES_VESTE_VENT_OFFSET_X = 9
Global Const $JAMES_VESTE_VENT_OFFSET_Y = 21
; Horloge de la bande (0 = eteinte) et dernier etat d'allumage vu par le rendu :
; l'horloge repart a chaque ENTREE dans le souffle, pour que deux poses
; successives ne reprennent pas la bande en cours de cycle.
Global $g_hJamesVesteVentTimer = 0
Global $g_bJamesVesteVentOn = False
; Bouche animee de James pendant les repliques (SAY, issue #549) : une des 4
; cases parlantes de la pose ($JAMES_TALK_MOUTHS, issue #1099) est tiree toutes
; les deux ou trois images, tant que la bouche remue (Teacher_GetMouthFrameIndex,
; durees dans BubbleRules.au3, issue #1291).
Global Enum _
        $PROF_DRINK_TYPE_GLASS = 0, _
        $PROF_DRINK_TYPE_BOTTLE, _
        $PROF_DRINK_TYPE_JERRICAN
Global Enum _
        $STUDENT_SEX_MALE = 0, _
        $STUDENT_SEX_FEMALE
; Bouches des eleves (assets/images/students/bouche.png, US #729) : feuille de
; 20 colonnes de 7x5, ligne 0 = garcons / ligne 1 = filles (index = STUDENT_SEX).
; Les 9 premieres colonnes sont les expressions jouables, posees sur un eleve
; par Student_GetCurrentMouthId selon son etat de jeu.
Global Const $STUDENT_MOUTH_OOH = 0
Global Const $STUDENT_MOUTH_OUVERTE = 1
Global Const $STUDENT_MOUTH_SOURIRE = 2
Global Const $STUDENT_MOUTH_TRISTE = 3
Global Const $STUDENT_MOUTH_DENTS = 4
Global Const $STUDENT_MOUTH_OH = 5
Global Const $STUDENT_MOUTH_O = 6
Global Const $STUDENT_MOUTH_TIRE_LANGUE = 7
Global Const $STUDENT_MOUTH_EFFRAYE = 8
; Bouche boudeuse (19e colonne, US #1006) : posee par l'attaque « Ennui ». Elle
; est prise dans la plage des bouches au repos ci-dessous, ou elle se lit deja
; comme une moue -- d'ou l'index hors des huit expressions jouables.
Global Const $STUDENT_MOUTH_BORED = 18
; Colonnes suivantes = bouches au repos : $STUDENT_MOUTH_IDLE_FIRST..LAST
; (StudentLook.au3, tirage du look).
; Aucune bouche a dessiner (US #856) : rendu par Student_GetCurrentMouthId pour
; l'eleve KO, la couche bouche est alors simplement sautee.
Global Const $STUDENT_MOUTH_NONE = -1
; Bouche cachee IMPOSEE par une animation (US #1007). Trois sens cohabitent sur
; ce trait, d'ou une troisieme valeur :
;   -1 en valeur PORTEE ($STUDENT_MOUTH_NONE)   pas de bouche du tout (KO) ;
;   -1 dans $g_aStudentExprMouth                « ne force rien », l'etat decide ;
;   -2 ($STUDENT_MOUTH_HIDE)                    la bouche est cachee PAR L'ANIMATION.
; Sans elle, une animation ne peut pas demander « pas de bouche » : son -1 se lit
; comme « ne force rien ». Meme famille que $STATE_VFX_KEEP. Resolue par
; Student_GetCurrentMouthId.
Global Const $STUDENT_MOUTH_HIDE = -2
; Yeux des eleves (assets\images\students\yeux.png) : une seule ligne de 8x5,
; l'index est tire a la creation de l'eleve. Les colonnes nommees ci-dessous
; sont celles posees par le jeu sur un evenement (cf. Student_SetExpression).
Global Const $STUDENT_EYES_ETONNE = 10
; Regard neutre (3e colonne) : pose par « Concentration » le temps de l'effet.
Global Const $STUDENT_EYES_NEUTRE = 2
; Yeux de l'eleve KO (12e colonne) : poses tant qu'il porte l'etat KO, et
; prioritaires sur toute surcharge d'expression (cf. Student_GetCurrentEyesId).
Global Const $STUDENT_EYES_KO = 11
; Yeux fermes de l'eleve endormi (2e colonne, US #818) : memes regles que le KO,
; qui reste prioritaire sur eux.
Global Const $STUDENT_EYES_ASLEEP = 1
; Regard mauvais (10e colonne) : celui de l'eleve enerve ou hostile, et des
; poses SA_Evil* de l'original (Student.hx, image 9 des yeux). L'eleve qui a mal
; au crane, qui le portait depuis l'US #934, a les yeux fermes comme dans
; l'original (issue #1284, cf. $STATE_VFX_TABLE).
Global Const $STUDENT_EYES_MECHANT = 9
; Yeux de l'eleve ramolli (4e colonne, US #934) : memes regles, avec la bouche
; $STUDENT_MOUTH_OH et les bulles semees sur sa tete.
Global Const $STUDENT_EYES_RAMOLLO = 3
; Yeux vitreux de l'eleve sous « Valium » (15e colonne, US #938) : portes tant
; qu'il a l'etat Inoffensif, avec la bouche $STUDENT_MOUTH_OUVERTE. Contrairement
; aux precedents, ce visuel ne s'IMPOSE pas -- il remplace seulement le visage au
; repos de l'eleve (cf. $STATE_VFX_TIER_DEFAULT dans $STATE_VFX_TABLE).
Global Const $STUDENT_EYES_VALIUM = 14
; Regard las (8e colonne, US #1006) : pose par l'attaque « Ennui », avec la
; bouche $STUDENT_MOUTH_BORED. Il fait partie des regards tirables a la creation
; ci-dessous : il se lit comme un regard ordinaire, l'attaque ne fait que le
; choisir expres.
Global Const $STUDENT_EYES_BORED = 7
; Regard fixe et insistant (13e colonne, US #1006) : pose par les attaques
; « Regard obsedant » et « Eclair ». Ecarte du tirage de creation ci-dessous,
; comme les autres regards trop marques.
Global Const $STUDENT_EYES_REGARD_OBSEDENT = 12
; Colonnes tirables a la creation d'un eleve : $STUDENT_EYES_IDLE_POOL
; (StudentLook.au3, tirage du look).
; Etat « KO » de la table `etats` : declare ici (et non dans un module) parce
; qu'il est lu par le rendu comme par la logique d'attaques.
Global Const $STUDENT_ETAT_ID_KO = 6
; Etat « Endormi » de la table `etats` (US #818) : declare ici pour la meme
; raison -- yeux fermes + bulle de sommeil au rendu, effets en logique.
Global Const $STUDENT_ETAT_ID_ASLEEP = 0
; Etat « Chouchou » de la table `etats` : pose par Skills_HandleSelectFavorite,
; au plus un eleve a la fois. Lu par la logique (action speciale accordee, ciblage
; des attaques d'eleves) comme par le rendu (aureole, US #828).
Global Const $STUDENT_ETAT_ID_FAVORITE = 19
; Etat « Exercice » de la table `etats` (US #878) : declare ici pour la meme
; raison -- c'est le RENDU qui en tire la pose d'ecriture de l'eleve, tant que
; l'etat est porte (cf. Exercise_IsStudentWriting et Student_GetCurrentArmsIndex).
Global Const $STUDENT_ETAT_ID_EXERCISE = 38
; Etats « Mal au crane » et « Ramollo » de la table `etats` (US #934) : declares
; ici pour la meme raison que les precedents -- ils portent chacun un visuel sur
; l'eleve qui les subit, decrit dans $STATE_VFX_TABLE (StudentStateVfx.au3).
Global Const $STUDENT_ETAT_ID_HEADACHE = 35
Global Const $STUDENT_ETAT_ID_SOFTENED = 36
; Etat « Inoffensif » de la table `etats` (US #938), pose entre autres par le
; skill « Valium » : declare ici pour la meme raison -- il porte lui aussi un
; visuel decrit dans $STATE_VFX_TABLE. Doublon assume de
; $QAR_ETAT_INOFFENSIF (QuestionAnswerRules.au3), comme 35 et 36 avant lui.
Global Const $STUDENT_ETAT_ID_HARMLESS = 17
; Etats « Mort de rire », « Enerve » et « Criterium » de la table `etats`
; (US #1000) : declares ici pour la meme raison. Les deux premiers portent un
; visuel decrit dans $STATE_VFX_TABLE ; les trois portent en plus un effet
; TEMPORISE (teinte de la tete, bond de la tete, bruit de criterium) pilote par
; StudentStateFx.au3.
Global Const $STUDENT_ETAT_ID_LAUGHING = 1
Global Const $STUDENT_ETAT_ID_ANGRY = 7
Global Const $STUDENT_ETAT_ID_CRITERIUM = 26
; Etat « Chantonne » (issue #1201) : ses notes sont semees par StudentStateFx.au3.
Global Const $STUDENT_ETAT_ID_SINGING = 27
; Etats de la table `etats` qui se lisent sur le visage ou la pose de l'eleve
; (issue #1284, Student.hx updatePose) : Debile, Tetanise, Boude et Largue ont
; leur ligne dans $STATE_VFX_TABLE ; Discute fait parler l'eleve tourne vers son
; interlocuteur, Travail personnel le fait ecrire (StudentStateFx.au3,
; ExerciseWriting.au3).
Global Const $STUDENT_ETAT_ID_DUMB = 3
Global Const $STUDENT_ETAT_ID_TETANIZED = 5
Global Const $STUDENT_ETAT_ID_SULK = 8
Global Const $STUDENT_ETAT_ID_LOST = 18
Global Const $STUDENT_ETAT_ID_CHAT = 21
Global Const $STUDENT_ETAT_ID_PERSONAL_WORK = 25
; Etat « Au coin » de la table `etats` (issue #1135) : declare ici pour la meme
; raison -- c'est lui qui envoie l'eleve au coin et l'y tient (StudentCorner.au3).
Global Const $STUDENT_ETAT_ID_CORNER = 37
; Bras des eleves (assets/images/students/bras.png) : feuille de 18 colonnes de
; 17x19, ligne 0 = garcons / ligne 1 = filles (index = STUDENT_SEX). Les 8
; premieres colonnes sont l'animation « walk » de l'original (la colonne 0 est la
; pose au repos debout, la 4 son doublon), jouee pendant la marche (WalkCadence,
; US #1162) ; les poses ci-dessous suivent.
Global Const $STUDENT_ARMS_IDLE_STAND = 0
Global Const $STUDENT_ARMS_CROSSED = 8
Global Const $STUDENT_ARMS_HOLD_HEAD = 9
Global Const $STUDENT_ARMS_IDLE_SEATED = 10
Global Const $STUDENT_ARMS_RAISE_HAND = 11
Global Const $STUDENT_ARMS_WRITE_FIRST = 12
Global Const $STUDENT_ARMS_WRITE_FRAME_COUNT = 6
; --- Offsets de dessin des couches du sprite eleve --------------------------
; Position de chaque couche en unites monde, relative a l'ancre de l'eleve
; (celle de son composite, cf. Student_DrawCompositeLowerToGraphics et
; Student_DrawUpperHeadGroupToGraphics). Point de reglage unique : recaler les
; yeux ou la bouche de TOUS les eleves se fait ici, et la vignette de carte
; (Render_DrawStudentOverlaySpriteToGraphics) suit les memes valeurs.
Global Const $STUDENT_LAYER_LEGS_OFFSET_X = 2
Global Const $STUDENT_LAYER_LEGS_OFFSET_Y = 15
Global Const $STUDENT_LAYER_TORSO_OFFSET_X = 1
Global Const $STUDENT_LAYER_TORSO_OFFSET_Y = 10
Global Const $STUDENT_LAYER_TOP_OFFSET_X = 0
Global Const $STUDENT_LAYER_TOP_OFFSET_Y = 9
Global Const $STUDENT_LAYER_BOTTOM_OFFSET_X = 1
Global Const $STUDENT_LAYER_BOTTOM_OFFSET_Y = 15
Global Const $STUDENT_LAYER_FOOT_OFFSET_X = 2
Global Const $STUDENT_LAYER_FOOT_OFFSET_Y = 15
; Animation des pieds (assets\images\students\foot.png) : la feuille porte 6
; frames de 11x5 jouees en boucle pendant la marche. Le cycle complet vaut donc
; cadence * nombre de frames ; chaque eleve est dephase de son index * ce pas
; pour que la classe entiere ne marche pas au meme rythme.
Global Const $STUDENT_LAYER_ARMS_OFFSET_X = -3
Global Const $STUDENT_LAYER_ARMS_OFFSET_Y = 0
Global Const $STUDENT_LAYER_HEAD_OFFSET_X = 0
Global Const $STUDENT_LAYER_HEAD_OFFSET_Y = 0
Global Const $STUDENT_LAYER_EYES_OFFSET_X = 1
Global Const $STUDENT_LAYER_EYES_OFFSET_Y = 3
Global Const $STUDENT_LAYER_MOUTH_OFFSET_X = 2
Global Const $STUDENT_LAYER_MOUTH_OFFSET_Y = 7
Global Const $STUDENT_LAYER_HAIR_OFFSET_X = -4
Global Const $STUDENT_LAYER_HAIR_OFFSET_Y = -6
; Tete de l'eleve KO (US #856) : tout le groupe tete (tete, yeux, cheveux -- la
; bouche n'est plus dessinee) glisse d'1 px vers la gauche et vers le bas, le
; corps ne bouge pas. Applique dans Student_DrawUpperHeadGroupToGraphics.
Global Const $STUDENT_KO_HEAD_OFFSET_X = -1
Global Const $STUDENT_KO_HEAD_OFFSET_Y = 1
; Largeur monde de la tete : axe du miroir du tour de tete (US #741) et de
; l'ancre miroir de la bulle de sommeil (US #818).
Global Const $STUDENT_HEAD_WIDTH = 12
; Seuils d'ennui qui changent la pose de l'eleve a sa table (US #733) : a partir
; de 1 il croise les bras, a partir de 4 il se tient la tete -- et sa bouche
; passe alors a $STUDENT_MOUTH_TRISTE (meme seuil).
Global Const $STUDENT_BOREDOM_CROSSED_ARMS_MIN = 1
Global Const $STUDENT_BOREDOM_HOLD_HEAD_MIN = 4
; Noyau de glow generique (Render_GetGlowKernel) : glow de survol des objets et
; PNJ du monde, glow actif des eleves, contour magenta de « Concentration ».
; 3 anneaux, dont un lisere blanc en anneau 1.
Global Const $GLOW_RING_COUNT = 3
; Glow du corps de James (twinoide actif, halo de ramassage d'un objet de
; collection) : 2 anneaux de la couleur du glow, SANS lisere blanc (issue #836).
Global Const $JAMES_GLOW_RING_COUNT = 2
Global Const $JAMES_GLOW_PADDING = 5
Global Const $JAMES_GLOW_COLOR_RGB = 0xFFEF7C
Global Const $STUDENT_SELECTABLE_GLOW_RING_COUNT = 5
Global Const $STUDENT_GLOW_COLOR_RGB = 0xA0FFFF
; Contour de la place vide retenue par le changement de place (US #996). Jaune
; de selection ($JAMES_GLOW_COLOR_RGB, deja partage par le glow du slot HUD
; selectionne et par Render_CreateSelectedWorldGlowBitmapForAsset).
Global Const $SWAP_EMPTY_SEAT_GLOW_RADIUS = 3
; Glow clignotant du lanceur d'une attaque d'eleve (US #1006). UN anneau : les
; mises en scene demandent un contour d'un pixel de large. Sa COULEUR change d'une
; partition a l'autre (fx.blink, issue #1136) -- d'ou le recuit a la demande
; de Student_EnsureAttackGlowBitmap. Les partitions de James (fx.blink, issue
; #1134) cuisent le leur dans le meme cache.
Global Const $STUDENT_ATTACK_GLOW_RING_COUNT = 1
; Point d'ancrage de la tete de James DANS sa frame (26x37), consomme par
; Teacher_GetHeadAnchorScreenPoint / _WorldPoint : popups, +/-HP flottants et
; effets de particules qui parlent de « tete ».
Global Const $JAMES_HEAD_ANCHOR_OFFSET_X = 13
Global Const $JAMES_HEAD_ANCHOR_OFFSET_Y = 12
Global Const $JAMES_PILL_SHOCKWAVE_DURATION_MS = 520
Global Const $JAMES_PILL_SHOCKWAVE_MAX_RADIUS = 60
; Transition en pyjama a la maison (issue #539) : apres une action, James joue
; JAMES_ANIM_RAMASSE puis apparait en pyjama pendant qu'un nuage de fumee (teinte
; $COLOR_SMOKE_TINT_RGB) se dissipe.
Global Const $JAMES_PYJAMA_RAMASSE_FRAME_MS = 150     ; cadence de l'anim RAMASSE (jouee une fois)
Global Const $JAMES_PYJAMA_SMOKE_COUNT = 5            ; nombre de nuages de fumee
Global Const $JAMES_PYJAMA_SMOKE_SPAWN_RADIUS = 10    ; dispersion initiale autour du centre (+/- px design)
Global Const $JAMES_PYJAMA_SMOKE_SPEED_MIN = 6        ; vitesse d'ecartement min (px/s design)
Global Const $JAMES_PYJAMA_SMOKE_SPEED_MAX = 15       ; vitesse d'ecartement max (px/s design)
Global Const $JAMES_PYJAMA_SMOKE_LIFE_MIN_MS = 1500   ; duree de vie min d'un nuage
Global Const $JAMES_PYJAMA_SMOKE_LIFE_MAX_MS = 2000   ; duree de vie max d'un nuage
Global Const $JAMES_PYJAMA_SMOKE_FADE_OUT_MS = 500    ; fondu de sortie sur les dernieres ms de vie
Global Const $JAMES_PYJAMA_SMOKE_SIZE = 7             ; rayon de base d'un nuage (px design)
Global Const $JAMES_PYJAMA_SMOKE_COLOR_VARIATION = 14 ; amplitude de variation par canal RGB
Global Const $JAMES_PYJAMA_SMOKE_TEXTURE_COUNT = 4    ; nb de textures de fumee pre-cuites (variantes)
Global Const $JAMES_PYJAMA_SMOKE_TEXTURE_SIZE = 64    ; taille source (px) d'une texture de fumee
Global Const $TEACHER_REST_HEAL_AMOUNT = 4
; Valeurs de base modifiées par les skills passifs (issue #241).
; Les chances de base de critique et de resistance vivent dans HitRules.au3.
Global Const $TEACHER_BASE_SELF_CONTROL_MAX = 30
Global Const $STUDENT_LOSS_ICON_MOVE_MS = 520
Global Const $STUDENT_LOSS_ICON_FADE_MS = 1000
; Animation "pop" a l'apparition d'un nouvel element des barres eleve (#648) :
; un point de betise/ennui ou un badge d'etat (positif/negatif/critique) qui vient
; d'apparaitre est affiche a l'echelle $STUDENT_POP_ICON_SCALE puis revient
; lineairement a sa taille normale (facteur 1) en $STUDENT_POP_ICON_MS ms.
Global Const $STUDENT_POP_ICON_MS = 500
Global Const $STUDENT_POP_ICON_SCALE = 2
Global Enum _
        $STUDENT_LOSS_ICON_TYPE_HP = 0, _
        $STUDENT_LOSS_ICON_TYPE_BOREDOM
Global Const $TEACHER_HP_CHANGE_DASH_MS = 180
Global Const $TEACHER_HP_CHANGE_FADE_MS = 900
; Aura du Twinoide (issue #832) : tant que le buff est actif, une salve de
; particules Fx_Buff est emise autour de la tete de James a cette cadence, en
; plus du glow permanent.
Global Const $TWINOID_AURA_FX_INTERVAL_MS = 250
; Texte "tap" flottant ($TCS_TAP_TEXT) : duree de vie, hauteur de montee,
; taille de police (small text) et etalement temporel entre repetitions
; (effet "frappe"). Declares ici (avant les #include) pour etre visibles du
; rendu (RenderTeacher.au3) comme du moteur de cinematique.
Global Const $TCS_TAP_TEXT_LIFE_MS = 700
; Montee de 10 px depuis l'issue #1121 (20 avant), pour tous les taps qui ne la
; surchargent pas.
Global Const $TCS_TAP_TEXT_RISE_PX = 10
Global Const $TCS_TAP_TEXT_FONT_SIZE = 1
Global Const $TCS_TAP_TEXT_STAGGER_MS = 250
; Pas de l'eparpillement horizontal d'une rafale de « tap » (TapScatter_OffsetX) :
; x += 0, 5, 10 px de design (issue #1121).
Global Const $TCS_TAP_TEXT_SCATTER_PX = 5
; Fraction de la duree de vie a partir de laquelle le texte commence a
; disparaitre : avant, il monte (decelere jusqu'a l'arret) en restant opaque ;
; apres, il s'efface en fondu.
Global Const $TCS_TAP_TEXT_FADE_START = 0.6
; Variante "tap" posee sur la tete d'un ELEVE : nom d'etat applique (US #759) et
; "Oops!" du lanceur d'objet. Animation plus longue que le tap de base (la montee
; est la meme depuis l'issue #1121), les deux feedbacks partageant ces valeurs
; pour rester identiques.
Global Const $STUDENT_TAP_TEXT_RISE_PX = 10
Global Const $STUDENT_TAP_TEXT_LIFE_MS = 1250
; Cinematique "correction des copies" : prenoms "Prenom +0.5" flottants au-
; dessus de James, apparition sequentielle (reutilise le systeme de tap texts).
; Police plus grosse que le tap text. Le texte prend la couleur de parole de
; l'eleve (pop(teacher, ..., s.speechColor), Manager.hx l. 5113, issue #1343 :
; $BUBBLE_SPEECH_BOY_RGB / $BUBBLE_SPEECH_GIRL_RGB), le contour suit le genre.
Global Const $TEACHER_CORRECT_NAME_FONT_SIZE = 2
; L_ExtraReward : un eleve toutes les 900 ms (levelUp, 400 ms, write, 500 ms).
Global Const $TEACHER_CORRECT_NAME_STAGGER_MS = 900
; Le bruit d'ecriture de chaque eleve part 400 ms apres son prenom.
Global Const $TEACHER_CORRECT_WRITE_DELAY_MS = 400
; SBANK.levelUp().play(0.5) a chaque prenom.
Global Const $TEACHER_CORRECT_GRADE_VOLUME = 0.5
Global Const $TEACHER_CORRECT_NAME_BOY_OUTLINE = 0x697985
Global Const $TEACHER_CORRECT_NAME_GIRL_OUTLINE = 0x7A6A7F
; Canape (TAction.Rest l. 6388, TAction.Coffee l. 6419) : James reste assis
; 1000 ms avant le soin.
Global Const $TEACHER_REST_DURATION_MS = 1000
; Partager son experience (l. 6492) : 1800 ms devant l'ecran apres la frappe.
Global Const $TEACHER_SHARE_EXPERIENCE_HOLD_MS = 1800
Global Const $TEACHER_SHARE_EXPERIENCE_GAIN = 4
Global Const $TEACHER_GO_TO_CLASS_HUD_EXIT_MS = 350
Global Const $TEACHER_GO_TO_CLASS_HUD_EXIT_Y = 40
Global Const $TEACHER_GO_TO_CLASS_FADE_OUT_MS = 420
Global Const $TEACHER_HP_CHANGE_TYPE_GAIN = 1
Global Enum _
        $PARTICLE_TYPE_BURST = 0, _
        $PARTICLE_TYPE_DRINK, _
        $PARTICLE_TYPE_SMOKE, _
        $PARTICLE_TYPE_DWAYNE_SEAT, _
        $PARTICLE_TYPE_CLASS_OBJECT
; Particules decoratives de la place surveillee par Dwayne (issue #642) :
; emises en continu dans un disque de rayon $DWAYNE_SEAT_PARTICLE_RADIUS px monde
; centre sur chaque table du bloc cible, montee lente de RISE px monde, taille
; d'un pixel monde ($WORLD_RENDER_SCALE), disparition en fade out.
Global Const $DWAYNE_SEAT_PARTICLE_COLOR_RGB = 0x99E2D1
Global Const $DWAYNE_SEAT_PARTICLE_RADIUS = 8           ; px monde
Global Const $DWAYNE_SEAT_PARTICLE_RISE_MIN = 3         ; px monde
Global Const $DWAYNE_SEAT_PARTICLE_RISE_MAX = 5         ; px monde (5 max vers le haut)
Global Const $DWAYNE_SEAT_PARTICLE_LIFE_MIN_MS = 1000
Global Const $DWAYNE_SEAT_PARTICLE_LIFE_MAX_MS = 2000
Global Const $DWAYNE_SEAT_PARTICLE_FADE_IN_S = 0.2
Global Const $DWAYNE_SEAT_PARTICLE_FADE_OUT_S = 0.6
Global Const $DWAYNE_SEAT_PARTICLE_SPAWN_INTERVAL_MS = 90
; --- Objet lance par un eleve (US #745) -------------------------------------
; Feuille assets/images/anim_objects/objet.png : 9 sprites de 8x7 px. L'objet
; vole en parabole depuis les bras du lanceur, puis reste au sol fige sur la
; derniere frame en emettant des particules montantes.
Global Const $CLASS_OBJECT_FRAME_WIDTH = 8
Global Const $CLASS_OBJECT_FRAME_HEIGHT = 7
Global Const $CLASS_OBJECT_FRAME_COUNT = 9
Global Const $CLASS_OBJECT_FLIGHT_MS = 1250
Global Const $CLASS_OBJECT_FLIGHT_ARC = 26          ; hauteur de la parabole, px monde
Global Const $CLASS_OBJECT_FLIGHT_FRAME_MS = 120    ; cadence d'animation en vol
; Point de depart : bras du lanceur, relatif a l'ancre de l'eleve (le composite
; de l'eleve occupe ancre + $STUDENT_COMPOSITE_LEFT/_TOP, 23x27 px : les bras
; tombent vers le milieu haut de cette boite).
Global Const $CLASS_OBJECT_THROW_OFFSET_X = 7       ; px monde
Global Const $CLASS_OBJECT_THROW_OFFSET_Y = 3       ; px monde
; Teinte du sprite : la feuille est peinte en $CLASS_OBJECT_TINT_SOURCE_RGB
; (bordure noire + fond transparent), remplace au tirage de l'objet par une
; couleur de cette palette (une feuille teintee par couleur, mise en cache).
Global Const $CLASS_OBJECT_TINT_SOURCE_RGB = 0x00FF00
Global $g_aClassObjectTintColors[6] = [0xFFB374, 0xFFFF73, 0x95AEFF, 0xFF7D89, 0xD58DE4, 0x86FFB5]
; L'objet au sol n'a qu'un glow de survol ; le retour visuel du ramassage est le
; clignotement de James, dans sa partition (SceneScoreBook_TeacherGrab).
Global Const $CLASS_OBJECT_HOVER_GLOW_COLOR_RGB = 0x5AA8FF ; glow bleu de survol de l'objet
Global Const $CLASS_OBJECT_GLOW_RADIUS = 1          ; epaisseur du glow, px monde
; Particules emises par l'objet au sol.
Global Const $CLASS_OBJECT_PARTICLE_COLOR_RGB = 0xFFFFFF
; Le coeur de la particule part opaque et s'eteint sur toute sa duree de vie.
Global Const $CLASS_OBJECT_PARTICLE_ALPHA_START = 0xFF
; Glow : couleur propre, etale sur $CLASS_OBJECT_PARTICLE_GLOW_RADIUS px monde
; autour de la particule, en disques pleins concentriques dessines AVANT elle.
; Chacun vaut une fraction de l'alpha COURANT de la particule (indice 0 = disque
; de rayon 1, etc.) ; leurs recouvrements s'additionnent, le halo est donc plus
; dense pres du coeur.
Global Const $CLASS_OBJECT_PARTICLE_GLOW_COLOR_RGB = 0xFFFFB2
Global Const $CLASS_OBJECT_PARTICLE_GLOW_RADIUS = 2
Global $g_aClassObjectParticleGlowAlphaRatios[2] = [0.4, 0.2]
; Pas de quantification des alphas au rendu : borne le nombre de couleurs
; distinctes demandees au cache de brosses partagees (invisible a l'oeil).
Global Const $CLASS_OBJECT_PARTICLE_ALPHA_STEP = 8
Global Const $CLASS_OBJECT_PARTICLE_SPAWN_INTERVAL_MS = 50
; Montee deux fois plus lente : meme distance parcourue, duree de vie doublee.
Global Const $CLASS_OBJECT_PARTICLE_LIFE_MIN_MS = 1000
Global Const $CLASS_OBJECT_PARTICLE_LIFE_MAX_MS = 1500
Global Const $CLASS_OBJECT_PARTICLE_RISE_MIN = 10   ; px monde
Global Const $CLASS_OBJECT_PARTICLE_RISE_MAX = 15   ; px monde
Global Const $CLASS_OBJECT_PARTICLE_SPAWN_MARGIN_X = 0 ; debord horizontal du spawn
Global Const $STAFF_ROOM_WORLD_WIDTH = 420
Global Const $STAFF_ROOM_WORLD_HEIGHT = 260
Global Const $STAFF_ROOM_RENDER_X = 78
Global Const $STAFF_ROOM_RENDER_Y = 50
Global Const $STAFF_ROOM_CENTER_X = 210
Global Const $STAFF_ROOM_CENTER_Y = 124
Global Const $STAFF_ROOM_CHRONO_DURATION_HOURS = 5
; Point de depart de James : la case sous la porte, (4, 2) (NavRoom.au3).
Global Const $STAFF_ROOM_PROF_X = $STAFF_ROOM_RENDER_X + 181
Global Const $STAFF_ROOM_PROF_Y = $STAFF_ROOM_RENDER_Y + 72
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X = $STAFF_ROOM_RENDER_X + 159
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y = $STAFF_ROOM_RENDER_Y + 28
; Clip « ordi » de James, qui porte sa chaise : decale depuis le point de la case
; de la chaise (repere COMPUTER de NavRoom.au3, issue #1348) pour tomber sur la
; chaise de bureau poussee.
Global Const $SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_X = 0
Global Const $SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_Y = -2
; Gobelet du cafe (salle des profs, issue #1177) : il vise l.ouverture de la
; corbeille, dessinee a RENDER + 151,23 (StaffRoom_CbLaunchCoffeeCup).
Global Const $STAFF_ROOM_CUP_TARGET_X = $STAFF_ROOM_RENDER_X + 155
Global Const $STAFF_ROOM_CUP_TARGET_Y = $STAFF_ROOM_RENDER_Y + 24
; Glisse en ligne droite de James (pull sur un meuble, US #1165) : quelques
; points au plus.
Global Const $SCENE_PATH_MAX_POINTS = 20
Global Const $SCENE_ZONE_DEBUG_CURSOR_COLOR = $COLOR_WHITE
Global Const $SCENE_ZONE_DEBUG_DIAMOND_COLOR = 0xFFFF7F27
Global Const $SCENE_ZONE_DEBUG_POINT_COLOR = 0xFFFFFF00
Global Const $SCENE_ZONE_DEBUG_CURSOR_SIZE = 10
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_X = -9
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_Y = 4
Global Const $SHARE_EXPERIENCE_CHAIR_PUSH2_X = 5
Global Const $SHARE_EXPERIENCE_CHAIR_PUSH2_Y = -2
Global Enum _
        $SHARE_CHAIR_ANIM_NONE = 0, _
        $SHARE_CHAIR_ANIM_PUSHING, _
        $SHARE_CHAIR_ANIM_PUSHED, _
        $SHARE_CHAIR_ANIM_RETURNING_TO_COMPUTER, _
        $SHARE_CHAIR_ANIM_REPUSHING, _
        $SHARE_CHAIR_ANIM_RETURNING_TO_BASE
Global Enum _
        $SHARE_CHAIR_DRAW_ORDER_NORMAL = 0, _
        $SHARE_CHAIR_DRAW_ORDER_TEACHER_BEHIND
Global Const $SHARE_CHAIR_ANIM_DURATION_MS = 500
; Retour de la chaise sous James (chair.pull(0, 0.4, 100); 100;, issue #1348).
Global Const $SHARE_CHAIR_RETURN_DURATION_MS = 100
; Sortie de la chaise (l. 6516, issue #1355) : chair.pull(0, 0.5), soit la
; part 0.5 / 0.65 de la poussee de l'entree ; « 500 >> chair.pull(0,0, 300) ».
Global Const $SHARE_CHAIR_EXIT_PULL_RATIO = 0.5 / 0.65
Global Const $SHARE_CHAIR_EXIT_HOLD_MS = 500
Global Const $SHARE_CHAIR_EXIT_RETURN_MS = 300
; Sortie de la chaise : James passe devant elle quand ses pieds descendent sous
; ce seuil, compte depuis le coin haut de la chaise (issues #1179, #1348).
Global Const $SHARE_CHAIR_FRONT_THRESHOLD_DY = 17
; Duree du mouvement de chaise en cours.
Global $g_iShareChairAnimDurationMs = $SHARE_CHAIR_ANIM_DURATION_MS
Global $g_iShareChairSceneType = -1
Global $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_NONE
Global $g_hShareChairAnimTimer = 0
Global $g_iShareChairDrawOrderSceneType = -1
Global $g_iShareChairDrawOrderState = $SHARE_CHAIR_DRAW_ORDER_NORMAL
Global $g_bShareChairVisualStateDirty = False

Global Const $HOME_WORLD_WIDTH = 400
Global Const $HOME_WORLD_HEIGHT = 250
Global Const $HOME_RENDER_X = 121 ;130
Global Const $HOME_RENDER_Y = 77  ;80
Global Const $HOME_CENTER_X = 200
Global Const $HOME_CENTER_Y = 124
; Point de depart de James : (EXIT.x + 2, EXIT.y) = (3, 4) (NavRoom.au3).
Global Const $HOME_PROF_X = $HOME_RENDER_X + 72
Global Const $HOME_PROF_Y = $HOME_RENDER_Y + 55
; Repere de la salle de bain pour l'ordre de dessin de son mur devant James.
Global Const $HOME_SDB_WALL_REF_X = $HOME_RENDER_X + 68
Global Const $HOME_SDB_WALL_REF_Y = $HOME_RENDER_Y + 74
Global Const $HOME_TABLE_BASSE_RENDER_X = $HOME_RENDER_X + 128
Global Const $HOME_TABLE_BASSE_RENDER_Y = $HOME_RENDER_Y + 39
Global Const $HOME_SDB_MUR_RENDER_X = $HOME_RENDER_X - 26
Global Const $HOME_SDB_MUR_RENDER_Y = $HOME_RENDER_Y + 18
Global Const $HOME_SDB_MUR_EXT_RENDER_X = $HOME_RENDER_X - 26
Global Const $HOME_SDB_MUR_EXT_RENDER_Y = $HOME_RENDER_Y + 60
Global Const $HOME_SHARE_EXPERIENCE_CHAIR_BASE_X = $HOME_RENDER_X + 117
Global Const $HOME_SHARE_EXPERIENCE_CHAIR_BASE_Y = $HOME_RENDER_Y + 18
Global Const $HOME_SHARE_EXPERIENCE_CHAIR_PUSH_X = -8
Global Const $HOME_SHARE_EXPERIENCE_CHAIR_PUSH_Y = 3

; Mise en scene d'un skill en classe (issue #684, cf. SkillCast.au3) : nature
; de l'usage differe derriere la cinematique d'attaque, qui determine quelle
; fonction d'application est rejouee a l'arrivee sur le repere ACT_SPOT.
Global Enum _
        $SKILL_CAST_KIND_SINGLE = 0, _
        $SKILL_CAST_KIND_PAIR, _
        $SKILL_CAST_KIND_PAIR_TABLE, _
        $SKILL_CAST_KIND_SEAT

; Ids des skills de James mis en scene par une partition de l'original
; (SkillScoreBook.au3, issues #1133 et #1134). Declares ici et non dans leur
; module : SkillCast.au3 et SkillAnimKit.au3, qui les lisent, sont inclus avant.
; La resolution des cibles est deduite du target_type de chaque skill.
;
; « Enseigner », « Pointe de sagesse » et « Apprentissage avancé » : une seule
; partition, a sa teinte pres (cyan pour les deux premiers, rouge pour le dernier).
Global Const $TEACH_SKILL_ID = 0
Global Const $WISDOM_SKILL_ID = 4
Global Const $ADVANCED_LEARNING_SKILL_ID = 37
Global $g_aTeachAttackSkillIds[3] = [$TEACH_SKILL_ID, $WISDOM_SKILL_ID, $ADVANCED_LEARNING_SKILL_ID]
; « Concentration ! » (trois niveaux) et « Hyper concentration ».
Global $g_aConcentrationSkillIds[4] = [3, 16, 17, 47]
; « Hurler le cours » (trois niveaux) et « Inculquer », la version forte de la
; meme partition (BigHardTeach : powerUp03, explosionLong, colonne orange).
Global Const $SHOUT_INCULCATE_SKILL_ID = 38
Global $g_aShoutAttackSkillIds[4] = [5, 18, 19, $SHOUT_INCULCATE_SKILL_ID]
; « Rappel à l'ordre », trois niveaux.
Global $g_aOrderRecallSkillIds[3] = [8, 20, 21]
; « Interroger », trois niveaux.
Global $g_aQuestionAttackSkillIds[3] = [9, 14, 15]
Global $g_aSwapSkillIds[1] = [7]                ; « Changement de place »
Global $g_aChoosePetSkillIds[1] = [12]          ; « Choisir un chouchou »
Global $g_aToTheBoardSkillIds[1] = [22]         ; « Au tableau ! »
Global $g_aExerciseSkillIds[1] = [23]           ; « Exercice »
Global $g_aThinkSkillIds[1] = [24]              ; « Réfléchis un peu ! »
Global $g_aGeneralPunishmentSkillIds[1] = [25]  ; « Punition générale »
Global $g_aSeriousSkillIds[1] = [26]            ; « Un peu de sérieux ! »
Global $g_aSacrificeSkillIds[1] = [28]          ; « Sacrifice »
Global $g_aOldStorySkillIds[1] = [31]           ; « Anecdote captivante »
Global $g_aMathWhizSkillIds[1] = [32]           ; « La bosse des maths »
Global $g_aBigCleanupSkillIds[1] = [33]         ; « Grand nettoyage »
Global $g_aDocumentarySkillIds[1] = [34]        ; « Documentaire »
Global $g_aHelpingHandSkillIds[1] = [36]        ; « Coup de pouce »
Global $g_aExtensiveTeachSkillIds[1] = [39]     ; « Rafale de savoir »
Global $g_aHypnosisSkillIds[1] = [40]           ; « Hypnotisme »
; « Contre attaque » joue le geste Smite de l'original, qu'aucun de nos skills ne
; portait (issue #1135).
Global $g_aCounterAttackSkillIds[1] = [27]
Global $g_aSoothingSkillIds[1] = [41]           ; « Explication apaisante »
Global $g_aSpringCleaningSkillIds[1] = [42]     ; « Grand ménage »
Global $g_aFlickSkillIds[1] = [43]              ; « Pichenette éducative »
Global $g_aVitalTransferSkillIds[1] = [45]      ; « Transfert vital »
Global $g_aTrickQuestionSkillIds[1] = [46]      ; « Question vicieuse »
; Actions de CHOUCHOU : jouables une fois recuperees par « Choisir un chouchou ».
Global $g_aElbowNudgeSkillIds[1] = [49]         ; « Coup de coude »
Global $g_aExplanationsSkillIds[1] = [51]       ; « Explications »
Global $g_aHypoGunSkillIds[1] = [53]            ; « Fusil hypodermique »
Global $g_aSonnerieSkillIds[1] = [56]           ; « Sonnerie »
Global $g_aExclusionSkillIds[1] = [65]          ; « Exclusion »
Global $g_aToTheCornerSkillIds[1] = [69]        ; « Au coin ! »
; L'invocation de l'assistant etranger (issue #1138, Manager.hx l. 7485).
Global $g_aForeignAssistantSkillIds[1] = [30]   ; « Assistant étranger »
; Les skills absents de ces tableaux (ceux que l'original ne met pas en scene)
; jouent son repli : SkillScore_BuildMissingAnim, Manager.hx:7551.

;--- Registre des modules d'animation de skill (US #978) ---------------------
;
; Les 34 modules *Anim.au3 etaient jusqu'ici cites nommement dans SIX listes
; dispersees (construction de la cinematique, reset, occupation, changement de
; cours, update par frame, decalage de table au rendu). Ajouter une animation
; voulait dire six editions, et une seule oubliee passait inapercue.
;
; Le registre les tient toutes. Chaque module s'y declare une fois, avec les
; hooks qu'il implemente, dans SkillAnim_RegisterAll() ; les six listes sont
; devenues des boucles.
;
; LES HOOKS SONT DES NOMS DE FONCTION, appeles par Call(). Deux consequences :
;   - Call() ne signale PAS un nom inexistant (retour "", @error = 0xDEAD) et
;     Au3Check ne voit rien -- d'ou tests\test_skill_anim_registry.au3, qui
;     verifie que chaque nom enregistre existe bien dans src\ ;
;   - Call() ne passe PAS de ByRef, d'ou les globals de sortie
;     $g_iSkillAnimMoveDx/Dy pour le hook de decalage de table.
;
; Une colonne vide signifie « ce module n'implemente pas ce hook ».
Global Enum _
        $SKILLMOD_PREFIX = 0, _
        $SKILLMOD_RESET_TEACHER, _
        $SKILLMOD_RESET, _
        $SKILLMOD_BUSY, _
        $SKILLMOD_NEWCOURSE, _
        $SKILLMOD_UPDATE, _
        $SKILLMOD_UPDATE_ALWAYS, _
        $SKILLMOD_HOP_TEST, _
        $SKILLMOD_HOP_OFFSET_Y, _
        $SKILLMOD_MOVE_XY, _
        $SKILLMOD_MOVE_ACTIVE, _
        $SKILLMOD_COLS
Global $g_aSkillAnimModules[0][$SKILLMOD_COLS]

; Sous-ensemble des modules qui deplacent une table, dans l'ordre du registre.
; Il existe pour la PERF et pour elle seule : le dispatch de decalage est le seul
; des six a etre parcouru pour CHAQUE table a CHAQUE frame, et parcourir les 34
; lignes du registre pour en retenir 13 s'y paye. Rempli par
; SkillAnim_RegisterModule, jamais edite a la main.
Global Enum _
        $SKILLMOVE_HOP_TEST = 0, _
        $SKILLMOVE_HOP_OFFSET_Y, _
        $SKILLMOVE_XY, _
        $SKILLMOVE_ACTIVE, _
        $SKILLMOVE_COLS
Global $g_aSkillAnimMovers[0][$SKILLMOVE_COLS]

; Prefiltre par frame des movers (issue #1032). Le dispatch de decalage de table
; est appele pour CHAQUE table a CHAQUE frame : parcourir les 14 movers a chaque
; fois coutait ~800 appels de fonction par frame en classe (~0,6 ms), alors
; qu'aucune mise en scene ne tourne la plupart du temps.
;
; Une fois par frame, le hook $SKILLMOVE_ACTIVE de chaque mover -- un test de
; phase ou de drapeau, sans parametre -- dit s'il peut revendiquer une table
; cette frame ; seuls les movers retenus sont parcourus table par table. Au
; repos la liste est vide et le dispatch sort sans un seul Call().
;
; Les movers actifs sont recalcules au changement de $g_iEngineFrameId, donc une
; fois par frame : les phases ne bougent que dans Game_Update, qui precede tout
; le rendu.
Global $g_aSkillAnimMoveActive[0]
Global $g_iSkillAnimMoveActiveCount = 0
Global $g_iSkillAnimMoveActiveFrame = -1

; Table plate « id de skill -> prefixe du module », remplie depuis les tableaux
; $g_aXSkillIds ci-dessus. PAS une Map : une cle entiere et une cle chaine sont
; distinctes en AutoIt, et un id circule tantot en Int() tantot en chaine dans ce
; codebase. Moins de 70 entrees, parcourues une fois par lancement de skill.
Global Enum _
        $SKILLANIMID_ID = 0, _
        $SKILLANIMID_PREFIX, _
        $SKILLANIMID_COLS
Global $g_aSkillAnimIds[0][$SKILLANIMID_COLS]

; Liste d'ids vide, pour le seul module qui reconnait son skill autrement que par
; un id (PetSelect, sur la cle logique 'select_favorite') : SkillAnim_RegisterModule
; prend sa liste ByRef, il lui faut donc une variable a passer.
Global $g_aSkillAnimNoIds[0]

; Partitions de skill de James (SkillScore.au3, issue #1133) : « id de skill ->
; nom de la fonction qui construit sa partition ». Alimentee par
; SkillAnim_RegisterScore depuis SkillAnim_RegisterAll, comme la table ci-dessus,
; et pour la meme raison une table plate et non une Map. Les ids qui y figurent
; appartiennent tous au module « SkillScore » dans $g_aSkillAnimIds.
Global Enum _
        $SKILLSCORE_ID = 0, _
        $SKILLSCORE_BUILDER, _
        $SKILLSCORE_APPROACH, _
        $SKILLSCORE_COLS
Global $g_aSkillScoreBuilders[0][$SKILLSCORE_COLS]
; Approches de James avant la partition (SkillAnim_RegisterScore, issue #1134) :
; le repere ACT_SPOT, le pied de la colonne visee (« Hurler le cours » :
; t.goto({x:num, y:RHEI-2})), ou tout pres de l'eleve (t.goto(s.getClosePoint())).
; Declarees ici : SkillAnimKit.au3, qui les lit, est inclus avant SkillScore.au3.
Global Enum $SKS_APPROACH_ATTACK = 0, $SKS_APPROACH_COLUMN, $SKS_APPROACH_CLOSE

; Sorties du hook de decalage de table : Call() ne sachant pas passer de ByRef,
; les modules qui bougent une table sur DEUX axes ecrivent ici. Lues juste apres
; un retour vrai de SkillAnim_GetTableMoveOffset, jamais conservees.
Global $g_iSkillAnimMoveDx = 0
Global $g_iSkillAnimMoveDy = 0

; REGLE GENERALE des mises en scene d'attaque (epic ouvert par l'US #785) : la
; perte de points de betise/ennui ne tombe jamais en meme temps que les effets
; qui la provoquent, elle suit ce delai. Toute nouvelle attaque mise en scene
; doit poser ce meme temps entre ses Fx et son application de degats.
Global Const $ATTACK_FX_TO_LOSS_MS = 500
; REGLE GENERALE DES EFFETS MULTI-ELEVES (#792, #844, #850, #880, #962, #964,
; unifiee par l'US #972) : quand une action touche PLUSIEURS eleves, les points
; d'ennui/betise retires ou donnes, les etats poses et les souffles d'explosion
; tombent UN ELEVE A LA FOIS, a cette cadence, dans l'ordre geometrique --
; jamais toute la table ou toute la classe dans la meme frame. La file qui la
; tient est SequencedQueue.au3.
;
; La cadence est FIXE : on n'attend pas la fin des animations du precedent. Les
; icones de perte vivent bien plus longtemps (520 ms de montee + 1000 ms de
; fondu), les eleves se chevauchent donc a l'ecran -- c'est voulu.
;
; Une seule exception, tenue par le predicat de pause de la file : l'animation
; de gain d'XP d'un eleve battu passe devant, le suivant part des qu'elle est
; finie.
Global Const $SEQUENCED_STEP_MS = 250

Global Const $TEACHER_XP_CHANGE_COLOR = 0xFFEE0E
Global Const $TEACHER_XP_CHANGE_OUTLINE_COLOR = 0xBC6800
Global Const $TEACHER_XP_GAIN_SFX = "assets/sounds/sfx/37__SFX_xp.wav"
; XP vraiment recue au dernier Teacher_AddExperience (bornee au niveau maximum
; du grade, issue #1365) : le bilan y lit l'XP de mission marquee au classement.
Global $g_iTeacherLastXpGain = 0
; Correction des copies : SFX joue a chaque note qui monte (synchro avec le
; prenom) + SFX d'ecriture joue en boucle tant que James corrige.
Global Const $TEACHER_CORRECT_GRADE_SFX = "assets/sounds/sfx/92__SFX_levelUp.wav"
Global Const $TEACHER_CORRECT_WRITE_SFX = "assets/sounds/sfx/40__SFX_write.wav"
; SFX de porte (TeacherCutscene_PlayDoorSfx) et jingle « Enseignez ! » de
; l'arrivee en cours (School_ArrivalPlayFightJingle). Nommes ici pour etre
; pre-ouverts au demarrage avec le reste des SFX de la cinematique d'arrivee
; (_Sound_PreloadCourseArrivalSfx, issue #986).
Global Const $SCHOOL_DOOR_OPEN_SFX = "assets/sounds/sfx/65__SFX_doorOpen.wav"
Global Const $SCHOOL_DOOR_CLOSE_SFX = "assets/sounds/sfx/39__SFX_doorClose.wav"
Global Const $COURSE_ARRIVAL_JINGLE_SFX = "assets/sounds/sfx/27__SFX_jingle.wav"
Global Const $GRADE_BONUS_PER_CORRECTED_COPY = 0.5
; Bonus de note applique a l'eleve battu selon son rang (index $STUDENT_ROW).
; Row 0 = 1er rang : +2, Row 1 = 2eme : +1, Row 2 = 3eme : +0.
Global Const $g_aGradeBonusByRow[3] = [2, 1, 0]

; Animation de gain d'XP a la defaite d'un eleve (issue #682) : une explosion du
; moteur de particules libgfx eclate sur l'eleve (US #794), puis 40 etincelles
; rejoignent la tete de James ou elles forment un anneau qui declenche le texte
; "+1 XP" (Teacher_AnimateXpGain). Toutes les tailles sont en px MONDE (mises a
; l'echelle via $WORLD_RENDER_SCALE au rendu).
; Delai entre l'explosion et le depart des etincelles : c'est l'ancienne cadence
; (convergence 1000 ms + tenue de la masse 100 ms) de l'effet remplace, gardee
; telle quelle pour ne rien changer au rythme de la chaine.
Global Const $XP_GAIN_VFX_SPARK_START_MS = 1100
; px monde sous l'ancre tete de l'eleve, laquelle porte deja la correction
; commune $GFX_STUDENT_ANCHOR_OFFSET_Y (US #796) : ce qui reste ici est le seul
; reglage propre a l'explosion d'XP, a hauteur totale inchangee.
Global Const $XP_GAIN_VFX_EXPLOSION_OFFSET_Y = 1
Global Const $XP_GAIN_VFX_SPARK_COUNT = 40
Global Const $XP_GAIN_VFX_SPARK_JITTER_RADIUS = 5    ; px monde, autour tete eleve/James
Global Const $XP_GAIN_VFX_SPARK_SPAWN_SPREAD_MS = 1000 ; apparition etalee sur cette fenetre
Global Const $XP_GAIN_VFX_SPARK_TRAVEL_MS = 1000
Global Const $XP_GAIN_VFX_SPARK_SFX = "assets/sounds/sfx/52__SFX_flux01.wav"
Global Const $XP_GAIN_VFX_SPARK_SIZE = 1             ; px monde
Global Const $XP_GAIN_VFX_SPARK_GLOW = 2             ; px monde
Global Const $XP_GAIN_VFX_RING_MS = 100
Global Const $XP_GAIN_VFX_RING_MIN_DIAMETER = 1      ; px monde
Global Const $XP_GAIN_VFX_RING_MAX_DIAMETER = 10     ; px monde
Global $tempMoveX = 0
Global $tempMoveY = 0

Global Enum _
    $ENGINE_GUI = 0, _
    $ENGINE_PRESENT_DC, _
    $ENGINE_PRESENT_MEM_DC, _
    $ENGINE_LOGICAL_BITMAP, _
    $ENGINE_LOGICAL_GFX, _
    $ENGINE_LOGICAL_HBITMAP, _
    $ENGINE_STATIC_BITMAP, _
    $ENGINE_STATIC_GFX, _
    $ENGINE_GAME_VIEW_BITMAP, _
    $ENGINE_GAME_VIEW_GFX, _
    $ENGINE_GAME_VIEW_X, _
    $ENGINE_GAME_VIEW_Y, _
    $ENGINE_GAME_VIEW_WIDTH, _
    $ENGINE_GAME_VIEW_HEIGHT, _
    $ENGINE_LOGICAL_WIDTH, _
    $ENGINE_LOGICAL_HEIGHT, _
    $ENGINE_DISPLAY_SCALE, _
    $ENGINE_WINDOW_WIDTH, _
    $ENGINE_WINDOW_HEIGHT, _
    $ENGINE_RUNNING, _
    $ENGINE_FRAME_TIMER, _
    $ENGINE_DELTA_MS, _
    $ENGINE_FRAME_COUNTER, _
    $ENGINE_FPS_TIMER, _
    $ENGINE_LAST_FPS, _
    $ENGINE_MOUSE_X, _
    $ENGINE_MOUSE_Y, _
    $ENGINE_MOUSE_LEFT_DOWN, _
    $ENGINE_HOVER_STUDENT, _
    $ENGINE_DETAIL_STUDENT, _
    $ENGINE_HUD_TOP, _
    $ENGINE_WORLD_VIEW_HEIGHT, _
    $ENGINE_HUD_PRESENT_X, _
    $ENGINE_HUD_PRESENT_Y, _
    $ENGINE_STATIC_CAMERA_X, _
    $ENGINE_STATIC_CAMERA_Y, _
    $ENGINE_STATIC_SCENE_TYPE, _
    $ENGINE_STATIC_ACTIVE_CLASSROOM, _
    $ENGINE_MAX

Global Enum _
    $CAMERA_X = 0, _
    $CAMERA_Y, _
    $CAMERA_TARGET_X, _
    $CAMERA_TARGET_Y, _
    $CAMERA_WORLD_WIDTH, _
    $CAMERA_WORLD_HEIGHT, _
    $CAMERA_INTRO_TIMER, _
    $CAMERA_MANUAL_OFFSET_X, _
    $CAMERA_MANUAL_OFFSET_Y, _
    $CAMERA_MAX

Global Enum _
    $ASSET_BG_CLASSROOM_1 = 0, _
    $ASSET_BG_CLASSROOM_2, _
    $ASSET_BG_CLASSROOM_3, _
    $ASSET_BG_CLASSROOM_4, _
    $ASSET_WALL_BOTTOM_1, _
    $ASSET_WALL_STREET_1, _
    $ASSET_ABRI, _
    $ASSET_FEU_ROUGE, _
    $ASSET_BG_STREET_1, _
    $ASSET_BG_STREET_3, _
    $ASSET_BG_STREET_4, _
    $ASSET_SOLEIL_1, _
    $ASSET_SOLEIL_3, _
    $ASSET_WALL_BOTTOM_2, _
    $ASSET_WALL_BOTTOM_3, _
    $ASSET_AGENT, _
    $ASSET_SECRETARIAT, _
    $ASSET_WALL_STREET_2, _
    $ASSET_WALL_STREET_3, _
    $ASSET_RECRE, _
    $ASSET_WALL_CLASSROOM_0, _
    $ASSET_WALL_CLASSROOM_2, _
    $ASSET_WALLPART_0, _
    $ASSET_WALLPART_1, _
    $ASSET_WALLPART_2, _
    $ASSET_WALLPART_3, _
    $ASSET_WALLPART_4, _
    $ASSET_WALLPART_5, _
    $ASSET_WALLPART_6, _
    $ASSET_WALLPART_7, _
    $ASSET_DOOR_CLOSE_1, _
    $ASSET_DOOR_CLOSE_1_FLIP, _
    $ASSET_DOOR_CLOSE_2, _
    $ASSET_DOOR_CLOSE_2_FLIP, _
    $ASSET_DOOR_OPEN_2, _
    $ASSET_DOOR_OPEN_2_FLIP, _
    $ASSET_GOOD_MORNING, _
    $ASSET_WALL_FRONT, _
    $ASSET_DESK, _
    $ASSET_DESK_FLIP, _
    $ASSET_DESK_ORDI, _
    $ASSET_DESK_ORDI_FLIP, _
    $ASSET_DESK_STUFF, _
    $ASSET_DESK_STUFF_FLIP, _
    $ASSET_CORBEILLE, _
    $ASSET_DESK_SUITCASE, _
    $ASSET_ESTRADE_1, _
    $ASSET_ESTRADE_2, _
    $ASSET_ESTRADE_3, _
    $ASSET_PLANISPHERE, _
    $ASSET_COUCOU, _
    $ASSET_ARMOIRE_DOUBLE, _
    $ASSET_ARMOIRE_DOUBLE_FLIP, _
    $ASSET_ARMOIRE_SIMPLE, _
    $ASSET_ARMOIRE_SIMPLE_FLIP, _
    $ASSET_ETAGERES_SCIENCE, _
    $ASSET_ETAGERES_SCIENCE_FLIP, _
    $ASSET_LAVABO_3, _
    $ASSET_EXTINCTEUR, _
    $ASSET_BECANE, _
    $ASSET_BECANE_MUR, _
    $ASSET_TABLEAU_LIEGE, _
    $ASSET_TABLEAU_LIEGE_FLIP, _
    $ASSET_ORDI, _
    $ASSET_AQUARIUM, _
    $ASSET_AQUARIUM_FLASK, _
    $ASSET_HAMSTER, _
    $ASSET_TABLE_PROF_MUR, _
    $ASSET_ARMOIRE_DOUBLE_OPEN, _
    $ASSET_ARMOIRE_DOUBLE_OPEN_FLIP, _
    $ASSET_MATH_CARDE_1, _
    $ASSET_MATH_CARDE_2, _
    $ASSET_MATH_CARDE_1_FLIP, _
    $ASSET_MATH_CARDE_2_FLIP, _
    $ASSET_PAPER_1, _
    $ASSET_PAPER_1_FLIP, _
    $ASSET_PAPER_2, _
    $ASSET_PAPER_2_FLIP, _
    $ASSET_XMAS_TREE_1, _
    $ASSET_XMAS_TREE_2, _
    $ASSET_DECO_VIDEOPROJECTEUR, _
    $ASSET_DECO_VIDEOPROJECTEUR_ON, _
    $ASSET_COFFRE_FORT, _
    $ASSET_BONAPARTE_BODY, _
    $ASSET_SKULLY_SHADOW, _
    $ASSET_SKULLY_BODY, _
    $ASSET_SKULLY_BODY_FLIP, _
    $ASSET_SKULLY_HEAD_1, _
    $ASSET_SKULLY_HEAD_1_FLIP, _
    $ASSET_SKULLY_HEAD_2, _
    $ASSET_SKULLY_HEAD_2_FLIP, _
    $ASSET_BONAPARTE_HAT, _
    $ASSET_TABLE_1, _
    $ASSET_TABLE_2, _
    $ASSET_TABLE_2_FLIP, _
    $ASSET_TABLE_3, _
    $ASSET_CHAIR, _
    $ASSET_CHAIR_FLIP, _
    $ASSET_GLOBE_TABLE, _
    $ASSET_DECO_GLOBE, _
    $ASSET_DECO_PAPER_SHEET, _
    $ASSET_DECO_DRAWINGS, _
    $ASSET_DECO_DISTRIBUTEUR, _
    $ASSET_LOCKER_YELLOW, _
    $ASSET_LOCKER_YELLOW_FLIP, _
    $ASSET_LOCKER_YELLOW_GROUND_REFLECTION, _
    $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, _
    $ASSET_EINSTEIN, _
    $ASSET_EINSTEIN_MOUTH_1, _
    $ASSET_EINSTEIN_MOUTH_2, _
    $ASSET_EINSTEIN_MOUTH_3, _
    $ASSET_EINSTEIN_BUBBLE, _
    $ASSET_EINSTEIN_BUBBLE_FLIP, _
    $ASSET_EINSTEIN_BLINK, _
    $ASSET_PEGGY, _
    $ASSET_PEGGY_FLIP, _
    $ASSET_PEGGY_MOUTH, _
    $ASSET_PEGGY_BLINK, _
    $ASSET_EDDY, _
    $ASSET_EDDY_MOUTH, _
    $ASSET_EDDY_BLINK, _
    $ASSET_BUBBLE, _
    $ASSET_BUBBLE_FLIP, _
    $ASSET_AUREOLE, _
    $ASSET_HUD, _
    $ASSET_HUD_LIFE, _
    $ASSET_HUD_LIFE_REMOVE, _
    $ASSET_HUD_LIFE_ADD, _
    $ASSET_HUD_TIME_TOP, _
    $ASSET_HUD_TIME_BOTTOM, _
    $ASSET_HUD_CHRONO, _
    $ASSET_HUD_ORANGE_BUTTON, _
    $ASSET_HUD_OVER, _
    $ASSET_PROF_BODY, _
    $ASSET_JAMES_MALADE, _
    $ASSET_JAMES_VESTE_VENT, _
    $ASSET_JAMES_VESTE_VENT_FLIP, _
    $ASSET_STUDENT_SHEET, _
    $ASSET_STUDENT_LEGS, _
    $ASSET_STUDENT_TORSO, _
    $ASSET_STUDENT_HEAD, _
    $ASSET_STUDENT_FOOT, _
    $ASSET_STUDENT_BAS, _
    $ASSET_STUDENT_HAIR, _
    $ASSET_STUDENT_TOPS, _
    $ASSET_STUDENT_ARMS, _
    $ASSET_STUDENT_MOUTH, _
    $ASSET_STUDENT_EYES, _
    $ASSET_BAG_BLUE, _
    $ASSET_BAG_BLUE_FLIP, _
    $ASSET_BAG_MAUVE, _
    $ASSET_BAG_RED, _
    $ASSET_BAG_GREEN, _
    $ASSET_HUD_ITEM_BG, _
    $ASSET_HUD_BULLET, _
    $ASSET_LIFE_ENNUI, _
    $ASSET_LIFE_ENNUI_SMALL1, _
    $ASSET_LIFE_ENNUI_BIG, _
    $ASSET_MOUSE, _
    $ASSET_COEUR, _
    $ASSET_ARROW, _
    $ASSET_ETATS, _
    $ASSET_SELECTION, _
    $ASSET_SELECTION_ACTIVE, _
    $ASSET_STUDENT_GHOST, _
    $ASSET_HUD_ITEM_HEAL, _
    $ASSET_HUD_ITEM_HEAL_1, _
    $ASSET_HUD_ITEM_HEAL_2, _
    $ASSET_HUD_ITEM_EPONGE, _
    $ASSET_HUD_ITEM_TWINOIDE, _
    $ASSET_HUD_ITEM_ACHAT, _
    $ASSET_ANIM_SPONGE, _
    $ASSET_ANIM_CLASS_OBJECT, _
    $ASSET_ANIM_PAPER_PLANE, _
    $ASSET_HUD_ACTION_SWAP, _
    $ASSET_HUD_ACTION_CHOOSE_PET, _
    $ASSET_HUD_ACTION_GIFT, _
    $ASSET_ICON_ITEM_0, _
    $ASSET_ICON_ITEM_1, _
    $ASSET_ICON_ITEM_2, _
    $ASSET_ICON_ITEM_3, _
    $ASSET_SKILL_0, _
    $ASSET_SKILL_1, _
    $ASSET_SKILL_2, _
    $ASSET_SKILL_3, _
    $ASSET_SKILL_4, _
    $ASSET_SKILL_5, _
    $ASSET_SKILL_6, _
    $ASSET_SKILL_7, _
    $ASSET_SKILL_8, _
    $ASSET_SKILL_9, _
    $ASSET_SKILL_10, _
    $ASSET_SKILL_11, _
    $ASSET_SKILL_12, _
    $ASSET_SKILL_13, _
    $ASSET_SKILL_14, _
    $ASSET_SKILL_15, _
    $ASSET_SKILL_16, _
    $ASSET_SKILL_17, _
    $ASSET_SKILL_18, _
    $ASSET_SKILL_19, _
    $ASSET_SKILL_20, _
    $ASSET_SKILL_21, _
    $ASSET_SKILL_22, _
    $ASSET_SKILL_23, _
    $ASSET_SKILL_24, _
    $ASSET_SKILL_25, _
    $ASSET_SKILL_26, _
    $ASSET_SKILL_27, _
    $ASSET_SKILL_28, _
    $ASSET_SKILL_29, _
    $ASSET_SKILL_30, _
    $ASSET_SKILL_31, _
    $ASSET_SKILL_ADD, _
    $ASSET_SKILL_LOCK, _
    $ASSET_SKILL_DEBUG, _
    $ASSET_SKILL_CHOUCHOU_0, _
    $ASSET_SKILL_CHOUCHOU_1, _
    $ASSET_SKILL_CHOUCHOU_2, _
    $ASSET_SKILL_CHOUCHOU_3, _
    $ASSET_SKILL_CHOUCHOU_4, _
    $ASSET_SKILL_CHOUCHOU_5, _
    $ASSET_SKILL_CHOUCHOU_6, _
    $ASSET_SKILL_CHOUCHOU_7, _
    $ASSET_SKILL_CHOUCHOU_8, _
    $ASSET_SKILL_CHOUCHOU_9, _
    $ASSET_SKILL_CHOUCHOU_10, _
    $ASSET_SKILL_CHOUCHOU_11, _
    $ASSET_SKILL_CHOUCHOU_12, _
    $ASSET_SKILL_CHOUCHOU_13, _
    $ASSET_SKILL_CHOUCHOU_14, _
    $ASSET_SKILL_CHOUCHOU_15, _
    $ASSET_SKILL_CHOUCHOU_16, _
    $ASSET_SKILL_CHOUCHOU_17, _
    $ASSET_SKILL_CHOUCHOU_18, _
    $ASSET_SKILL_CHOUCHOU_19, _
    $ASSET_SKILL_CHOUCHOU_20, _
    $ASSET_SKILL_CHOUCHOU_21, _
    $ASSET_SKILL_OFFCLASS_REPOS, _
    $ASSET_SKILL_OFFCLASS_CORRECT, _
    $ASSET_SKILL_OFFCLASS_REDIGER_COURS_2, _
    $ASSET_SKILL_OFFCLASS_MALADIE, _
    $ASSET_SKILL_PASSIVE_0, _
    $ASSET_SKILL_PASSIVE_1, _
    $ASSET_SKILL_PASSIVE_2, _
    $ASSET_SKILL_PASSIVE_3, _
    $ASSET_SKILL_PASSIVE_4, _
    $ASSET_SKILL_PASSIVE_5, _
    $ASSET_SKILL_PASSIVE_6, _
    $ASSET_SKILL_PASSIVE_7, _
    $ASSET_SKILL_PASSIVE_8, _
    $ASSET_SKILL_PASSIVE_9, _
    $ASSET_SKILL_PASSIVE_10, _
    $ASSET_SKILL_PASSIVE_11, _
    $ASSET_SKILL_PASSIVE_12, _
    $ASSET_SKILL_PASSIVE_13, _
    $ASSET_SKILL_PASSIVE_14, _
    $ASSET_SKILL_PASSIVE_15, _
    $ASSET_SKILL_PASSIVE_16, _
    $ASSET_SKILL_PASSIVE_17, _
    $ASSET_SKILL_PASSIVE_18, _
    $ASSET_SKILL_PASSIVE_19, _
    $ASSET_SKILL_PASSIVE_20, _
    $ASSET_SKILL_PASSIVE_21, _
    $ASSET_SKILL_PASSIVE_22, _
    $ASSET_SKILL_PASSIVE_23, _
    $ASSET_SKILL_PASSIVE_24, _
    $ASSET_SKILL_PASSIVE_25, _
    $ASSET_SKILL_PASSIVE_26, _
    $ASSET_SKILL_PASSIVE_27, _
    $ASSET_SKILL_PASSIVE_28, _
    $ASSET_SKILL_PASSIVE_29, _
    $ASSET_SKILL_PASSIVE_30, _
    $ASSET_SKILL_PASSIVE_31, _
    $ASSET_SKILL_PASSIVE_32, _
    $ASSET_SKILL_PASSIVE_33, _
    $ASSET_SKILL_PASSIVE_34, _
    $ASSET_SKILL_PASSIVE_35, _
    $ASSET_SKILL_PASSIVE_36, _
    $ASSET_SKILL_PASSIVE_37, _
    $ASSET_SKILL_PASSIVE_38, _
    $ASSET_SKILL_PASSIVE_39, _
    $ASSET_SCREEN_1, _
    $ASSET_SCREEN_2, _
    $ASSET_SALLE_PROF, _
    $ASSET_MUR_SALLE_PROF, _
    $ASSET_EARTH, _
    $ASSET_HORLOGE, _
    $ASSET_DOSSIER_METAL, _
    $ASSET_DOSSIER_METAL_FLIP, _
    $ASSET_CHAISE_PROF, _
    $ASSET_MACHINE_CAFE, _
    $ASSET_TABLE_REU, _
    $ASSET_BN, _
    $ASSET_CHAISE_METAL, _
    $ASSET_CHAISE_METAL_FLIP, _
    $ASSET_CANAPE2, _
    $ASSET_CANAPE3, _
    $ASSET_CANAPE3_FLIP, _
    $ASSET_HOME_ORDI, _
    $ASSET_HOME_VALEUR_EMPTY, _
    $ASSET_HOME_VALEUR_EMPTY_FLIP, _
    $ASSET_HOME_VALEUR, _
    $ASSET_HOME_VALEUR_FLIP, _
    $ASSET_HOME_APPART_BAIGNOIRE_0, _
    $ASSET_HOME_APPART_BAIGNOIRE_1, _
    $ASSET_HOME_APPART_BAIGNOIRE_2, _
    $ASSET_HOME_APPART_GROUND_0, _
    $ASSET_HOME_APPART_GROUND_1, _
    $ASSET_HOME_APPART_GROUND_2, _
    $ASSET_HOME_APPART_GROUND_3, _
    $ASSET_HOME_APPART_LAVABO_0, _
    $ASSET_HOME_APPART_LAVABO_1, _
    $ASSET_HOME_SDB_MUR_0, _
    $ASSET_HOME_SDB_MUR_1, _
    $ASSET_HOME_MUR_FOND_0, _
    $ASSET_HOME_MUR_FOND_1, _
    $ASSET_HOME_APPART_WALLPAPER_0, _
    $ASSET_HOME_APPART_WALLPAPER_1, _
    $ASSET_HOME_APPART_WALLPAPER_2, _
    $ASSET_HOME_APPART_WALLPAPER_3, _
    $ASSET_HOME_APPART_WALLPAPER_4, _
    $ASSET_HOME_APPART_WALLPAPER_5, _
    $ASSET_HOME_APPART_WALLPAPER_6, _
    $ASSET_HOME_APPART_WALLPAPER_7, _
    $ASSET_HOME_APPART_WALLPAPER_PEINT, _
    $ASSET_HOME_APPART_WALLPAPER_ALT_1, _
    $ASSET_HOME_APPART_WALLPAPER_ALT_2, _
    $ASSET_HOME_SDB_MUR_EXT_0, _
    $ASSET_HOME_SDB_MUR_EXT_1, _
    $ASSET_HOME_SDB_GROUND_0, _
    $ASSET_HOME_SDB_GROUND_1, _
    $ASSET_HOME_SDB_GROUND_2, _
    $ASSET_HOME_WC_0, _
    $ASSET_HOME_WC_1, _
    $ASSET_HOME_WC_2, _
    $ASSET_HOME_PORTE, _
    $ASSET_HOME_ENCADREMENT_PORTE, _
    $ASSET_HOME_CANAPE_0, _
    $ASSET_HOME_CANAPE_1, _
    $ASSET_HOME_CANAPE_2, _
    $ASSET_HOME_CANAP_SUPER, _
    $ASSET_HOME_LIT_0, _
    $ASSET_HOME_LIT_1, _
    $ASSET_HOME_LIT_2, _
    $ASSET_HOME_LIT_3, _
    $ASSET_HOME_LIT_4, _
    $ASSET_HOME_LIT_5, _
    $ASSET_HOME_TABLE_BASSE_0, _
    $ASSET_HOME_TABLE_BASSE_1, _
    $ASSET_HOME_TABLE_BASSE_2, _
    $ASSET_HOME_TABLE_BASSE_3, _
    $ASSET_HOME_TABLE_CHEVET, _
    $ASSET_HOME_TROPHY, _
    $ASSET_ASSIST_DWAYNE, _
    $ASSET_ASSIST_EDDY, _
    $ASSET_ASSIST_MUZOT, _
    $ASSET_ASSIST_NUKE, _
    $ASSET_ASSIST_PEGGY, _
    $ASSET_ASSIST_SHERLOCK, _
    $ASSET_ASSIST_TIPPEX, _
    $ASSET_ASSIST_TIZOC, _
    $ASSET_FOREIGN_ASSIST_EASTWOOD, _
    $ASSET_FOREIGN_ASSIST_GENERAL, _
    $ASSET_FOREIGN_ASSIST_SAMURAI, _
    $ASSET_WWW_BG, _
    $ASSET_WWW_BG_TOP_LEFT, _
    $ASSET_WWW_BG_TOP_RIGHT, _
    $ASSET_WWW_PAPER, _
    $ASSET_WWW_EMPTY, _
    $ASSET_WWW_FRAME_2, _
    $ASSET_WWW_TIMELINE_NAV, _
    $ASSET_WWW_TIMELINE_END_BONUS, _
    $ASSET_WWW_TIMELINE_CELL_COURS, _
    $ASSET_WWW_TIMELINE_CELL_MIDISOIR, _
    $ASSET_WWW_TIMELINE_CELL_ARRET_MALADIE, _
    $ASSET_WWW_GRADE_1, _
    $ASSET_WWW_GRADE_2, _
    $ASSET_WWW_GRADE_3, _
    $ASSET_WWW_GRADE_4, _
    $ASSET_WWW_GRADE_5, _
    $ASSET_WWW_GRADE_6, _
    $ASSET_WWW_GRADE_7, _
    $ASSET_WWW_GRADE_8, _
    $ASSET_WWW_GRADE_9, _
    $ASSET_WWW_ICON_JAMES_HEAD, _
    $ASSET_WWW_ICON_PLUS, _
    $ASSET_WWW_ICON_SMALL_XP, _
    $ASSET_WWW_PIG_XS, _
    $ASSET_WWW_COCHON, _
    $ASSET_WWW_ICON_DIFF_1, _
    $ASSET_WWW_ICON_DIFF_2, _
    $ASSET_WWW_ICON_DIFF_3, _
    $ASSET_WWW_ICON_DIFF_4, _
    $ASSET_WWW_GAMEOVER, _
    $ASSET_WWW_BILLET_RETARD, _
    $ASSET_WWW_VICTORY_1, _
    $ASSET_WWW_VICTORY_2, _
    $ASSET_WWW_COIN, _
    $ASSET_WWW_FLAG_FR, _
    $ASSET_WWW_FLAG_US, _
    $ASSET_WWW_FLAG_ES, _
    $ASSET_WWW_POINT, _
    $ASSET_WWW_ICON_WHAT, _
    $ASSET_WWW_ICON_WHAT_FULL, _
    $ASSET_HAT_ICON_1, _
    $ASSET_HAT_ICON_2, _
    $ASSET_HAT_ICON_3, _
    $ASSET_HAT_ICON_4, _
    $ASSET_HAT_ICON_5, _
    $ASSET_HAT_ICON_6, _
    $ASSET_HAT_ICON_7, _
    $ASSET_HAT_ICON_8, _
    $ASSET_HAT_ICON_9, _
    $ASSET_HAT_ICON_10, _
    $ASSET_HAT_ICON_11, _
    $ASSET_WWW_ICON_EVOLV_UP, _
    $ASSET_WWW_LOGO, _
    $ASSET_WWW_MENU, _
    $ASSET_WWW_GREEN_TICK_BIG, _
    $ASSET_WWW_GREEN_TICK, _
    $ASSET_WWW_ICON_NEW, _
    $ASSET_WWW_VOL_0, _
    $ASSET_WWW_VOL_1, _
    $ASSET_WWW_VOL_2, _
    $ASSET_BUS, _
    $ASSET_BUS_ROUES, _
    $ASSET_BUS_OMBRE, _
    $ASSET_PASSANT, _
    $ASSET_PASSANT_OMBRE, _
    $ASSET_CANICHE, _
    $ASSET_CANICHE_LAISSE, _
    $ASSET_CANICHE_OMBRE, _
    $ASSET_SKATER, _
    $ASSET_SKATER_OMBRE, _
    $ASSET_GENERIC_OMBRE, _
    $ASSET_VOLEUR_OMBRE, _
    $ASSET_VOLEUR_SAC, _
    $ASSET_MOTO, _
    $ASSET_MOTO_ROUES, _
    $ASSET_JAMES_SCOOTER, _
    $ASSET_JAMES_SCOOTER_ROUES, _
    $ASSET_JAMES_SCOOTER_SHADOW, _
    $ASSET_VIEUX_TETE, _
    $ASSET_CORRIDOR_PROF, _
    $ASSET_LIVREUR, _
    $ASSET_LIVREUR_TETE, _
    $ASSET_LIVREUR_TETE_BACK, _
    $ASSET_LIVREUR_YEUX, _
    $ASSET_LIVREUR_COLI, _
    $ASSET_MEDIC, _
    $ASSET_HOME_TABLEAU_CADRE, _
    $ASSET_HOME_TABLEAU_1, _
    $ASSET_HOME_TABLEAU_2, _
    $ASSET_HOME_TABLEAU_3, _
    $ASSET_HOME_TABLEAU_4, _
    $ASSET_HOME_TABLEAU_5, _
    $ASSET_HOME_TABLEAU_6, _
    $ASSET_HOME_TABLEAU_7, _
    $ASSET_HOME_TABLEAU_8, _
    $ASSET_HOME_TABLEAU_9, _
    $ASSET_MAX


Global Enum _
        $TEACHER_SPECIAL_ANIM_NONE = 0, _
        $TEACHER_SPECIAL_ANIM_PILL, _
        $TEACHER_SPECIAL_ANIM_SPONGE, _
        $TEACHER_SPECIAL_ANIM_DRINK, _
        $TEACHER_SPECIAL_ANIM_REST, _
        $TEACHER_SPECIAL_ANIM_CORRECT, _
        $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE, _
        $TEACHER_SPECIAL_ANIM_GO_TO_CLASS
Global Enum _
        $TEACHER_ACTION_PHASE_NONE = 0, _
        $TEACHER_ACTION_PHASE_MOVE_TO_TARGET, _
        $TEACHER_ACTION_PHASE_HOLD, _
        $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, _
        $TEACHER_ACTION_PHASE_FADE_OUT, _
        $TEACHER_ACTION_PHASE_POST_EXIT_WAIT
Global Const $OUT_UI_HOVER_ARROW_AMPLITUDE = 6
Global Const $OUT_UI_HOVER_ARROW_PERIOD_MS = 900

Global $g_tEngine = Engine_CreateState()
Global $g_tCamera = Camera_CreateState()
Global $g_aAssets[$ASSET_MAX]
Global $g_aAssetWidths[$ASSET_MAX]
Global $g_aAssetHeights[$ASSET_MAX]
Global $g_aWallFlipAssets[$ASSET_MAX]
Global $g_aWallReflectionAssets[$ASSET_MAX]
Global $g_aWallReflectionWidths[$ASSET_MAX]
Global $g_aWallReflectionHeights[$ASSET_MAX]
Global $g_aWallReflectionFlipAssets[$ASSET_MAX]
Global $g_hFontFamily = 0
Global $g_hBigFontFamily = 0
Global $g_hBigFontCollection = 0
Global $g_hSmallFontFamily = 0
Global $g_hSmallFontCollection = 0
Global $g_hDigitalFontCollection = 0
Global $g_hDigitalFontFamily = 0
Global $g_fOutUiHoverArrowAnimMs = 0
Global $g_hStringFormat = 0
Global $g_hFadeImageAttributes = 0
Global $g_hWhiteIconImageAttributes = 0
; Animation d'apparition/disparition des popups (issue #581, cf. PopupAnim.au3).
; Fade-in 250 ms pour toutes ; les popups non-HUD (a ancre) montent en plus de
; $POPUP_RISE_PX px en ease-out puis disparaissent en fade-out.
Global Const $POPUP_FADE_MS = 250
Global Const $POPUP_RISE_PX = 5
; Bounding box de la derniere popup dessinee, rapportee par Render_DrawPopupChrome
; (ou par l'appelant pour une popup rectangulaire) et lue par PopupAnim_EndLayer
; pour ne compositer que cette zone du calque plein ecran.
Global $g_iPopupBoundsX = 0
Global $g_iPopupBoundsY = 0
Global $g_iPopupBoundsW = 0
Global $g_iPopupBoundsH = 0
Global $g_aFonts[65]
Global $g_aBigFonts[65]
Global $g_aSmallFonts[65]
Global $g_aDigitalFonts[65]
; Caches de polices NON normalisantes (issue #979) : ici la taille est la taille
; GDI+ BRUTE, sans le 6 * 2^(n-1) de Render_NormalizeFontSize applique par
; Render_GetBigFont / Render_GetSmallFont. Les mesureurs et dessineurs de texte
; qui faisaient un _GDIPlus_FontCreate + FontDispose (ou un StringFormatCreate)
; a CHAQUE appel les partagent desormais. Tableaux agrandis a la demande par
; ReDim (indice = taille) ; le style vaut 0 (normal) ou 1 (gras).
; Liberation par le registre de disposers (Render_DisposeRawFontCaches).
Global $g_aBigFontsRaw[1]
Global $g_aStyledFonts[1][4]
Global $g_hSharedBigStringFormat = 0
Global $g_sBigFontInternalName = ""
Global $g_sSmallFontInternalName = ""
Global $g_sDigitalFontInternalName = ""
Global $g_hJamesFlip = 0
Global $g_aSceneMovePath[$SCENE_PATH_MAX_POINTS][2]
Global $g_iSceneMovePathCount = 0
Global $g_iSceneMovePathIndex = 0
Global $g_bSceneZoneDebugEnabled = False
Global $g_iSceneZoneDebugCursorX = 0
Global $g_iSceneZoneDebugCursorY = 0
Global $g_iSceneZoneDebugSelectedAsset = -1
Global $g_sSceneZoneDebugSelectedAssetName = ""
Global $g_iSceneZoneDebugSelectedAssetWorldX = 0
Global $g_iSceneZoneDebugSelectedAssetWorldY = 0
Global $g_iSceneZoneDebugPointCount = 0
Global $g_iSceneZoneDebugPoint1X = 0
Global $g_iSceneZoneDebugPoint1Y = 0
Global $g_iSceneZoneDebugPoint2X = 0
Global $g_iSceneZoneDebugPoint2Y = 0
Global $g_iMeetingBlockSortCache[4] = [0, 0, 0, 0]
Global $g_bMeetingBlockSortCacheReady = False
Global $g_iTeacherSortCacheWorldX = -100000
Global $g_iTeacherSortCacheWorldY = -100000
Global $g_iTeacherSortCacheSegment[4] = [0, 0, 0, 0]
Global $g_iTeacherSortCacheIso[4] = [0, 0, 0, 0]
Global $g_bStaffRoomDoorOpen = False
; Decalage de la corbeille de la salle des profs, en unites monde : le trash.pull
; de l'original quand le gobelet y tombe (StaffRoom_CbTrashPull, issue #1356).
Global $g_iStaffRoomTrashDx = 0
Global $g_iStaffRoomTrashDy = 0
Global $g_bSchoolIntroDoorOpen = False
; Depuis l'US #822 un caractere n'a plus de skill de chouchou fige : le pool des
; skills possibles vit dans $g_aCharacterPetSkillPool et le skill effectif est
; tire au sort par grade (cf. Data_GetCharacterSpecialActionId).
Global Enum _
    $CHARACTER_DEF_ID = 0, _
    $CHARACTER_DEF_NAME, _
    $CHARACTER_DEF_LEVEL, _
    $CHARACTER_DEF_HOSTILITY, _
    $CHARACTER_DEF_RARE, _
    $CHARACTER_DEF_UNIQUE, _
    $CHARACTER_DEF_MOD_KNOW, _
    $CHARACTER_DEF_MOD_IQ, _
    $CHARACTER_DEF_MAX
Global $g_aCharacters[0][$CHARACTER_DEF_MAX]
; Map id -> index pour Data_GetCharacterIndexById (issue #488) : evite le scan
; O(n) du tableau personnages. Tableau creux indexe par id, reconstruit a chaque
; chargement par Data_BuildCharacterIdIndex, sur le modele de $g_aSkillIdToIndex.
Global $g_aCharacterIdToIndex[0]
; Liste des skills de chouchou possibles par caractere (US #822) : un caractere
; n'a plus une action figee mais un pool ou l'on tire au sort a la designation du
; premier chouchou du grade. Table de reference character_pet_skills, chargee par
; Data_LoadCharacterPetSkills. Une ligne = un couple (caractere, skill), dans
; l'ORDRE de la liste du caractere : le tirage est pondere par la position
; (PetSkillRules.au3, #1197).
Global Enum _
    $CHARACTER_PET_POOL_CHARACTER_ID = 0, _
    $CHARACTER_PET_POOL_SKILL_ID, _
    $CHARACTER_PET_POOL_MAX
Global $g_aCharacterPetSkillPool[0][$CHARACTER_PET_POOL_MAX]
Global $g_aStudentFirstNames[0]
Global $g_aStudentFirstNameSexes[0] ; sexe associe a chaque prenom (meme ordre que $g_aStudentFirstNames)
Global $g_aStudentLastNames[0]
Global $g_bReferenceDataLoaded = False
Global $g_aStudentTintLayers[0][3]
; Calques repeints d'un eleve (colonne de $g_aStudentTintLayers) et taille de leur
; case dans la feuille (bas.png, hauts.png, cheveux.png).
Global Enum $STUDENT_TINT_BOTTOM = 0, $STUDENT_TINT_TOP, $STUDENT_TINT_HAIR
Global Const $STUDENT_TINT_LAYER_W[3] = [11, 13, 23]
Global Const $STUDENT_TINT_LAYER_H[3] = [6, 11, 19]
Global $g_aStudentTintWidths[0][3]
Global $g_aStudentTintHeights[0][3]
Global $g_aStudentCompositeLower[0]
Global $g_aStudentCompositeUpper[0]
Global $g_aStudentCompositeLowerWidth[0]
Global $g_aStudentCompositeLowerHeight[0]
Global $g_aStudentCompositeUpperWidth[0]
Global $g_aStudentCompositeUpperHeight[0]
; Bouche et pose de bras cuites dans le composite haut de chaque eleve (US #729,
; #733) : elles dependent de l'etat de jeu (ennui a zero = sourire ; assis ou
; debout = pose de bras), donc le bitmap doit etre refait quand elles changent.
; Cf. Student_EnsureCompositeUpper.
Global $g_aStudentCompositeMouth[0]
Global $g_aStudentCompositeArms[0]
; Yeux cuits dans le composite haut : fixes a la creation de l'eleve, sauf
; surcharge d'expression ci-dessous.
Global $g_aStudentCompositeEyes[0]
; Expression imposee a un eleve par un evenement (US #745 : lancer / reception
; d'un objet) : bouche, yeux et pose de bras, chacun a -1 quand l'eleve garde
; celui deduit de son etat de jeu. Cf. Student_SetExpression.
Global $g_aStudentExprMouth[0]
Global $g_aStudentExprEyes[0]
Global $g_aStudentExprArms[0]
; Tremblement du visage (US #952) : decalage horizontal en px MONDE applique aux
; seules couches yeux et bouche, pose par une animation le temps d'un effet (0 au
; repos). Cuit dans le composite haut comme la bouche et les yeux ci-dessus, il a
; donc sa propre colonne de cle. Cf. Student_SetFaceShakeX.
Global $g_aStudentFaceShakeX[0]
Global $g_aStudentCompositeFaceShakeX[0]
; Teinte rouge de la tete de l'eleve enerve (US #1000) : palier de teinte, de 0
; (pas de teinte) a $STATE_FX_ANGER_TINT_STEPS (teinte pleine). La tete n'a pas de
; bitmap a elle -- elle est cuite avec les bras dans le composite haut -- donc la
; teinte y est cuite aussi, et a sa propre colonne de cle comme le tremblement
; ci-dessus. Elle est QUANTIFIEE justement pour que la seconde d'animation ne
; recuise le bitmap qu'une quinzaine de fois au lieu d'une fois par frame.
Global $g_aStudentHeadTintStep[0]
Global $g_aStudentCompositeHeadTintStep[0]
; Couleur de cette teinte (US #1007) : le mecanisme ne depend pas de la couleur,
; seule celle-ci change d'un effet a l'autre (rouge de l'enerve, vert d'une
; attaque...). Elle a sa propre colonne de cle comme le palier : une couleur qui
; change a palier constant doit recuire le composite, sinon la tete garde
; l'ancienne teinte.
Global $g_aStudentHeadTintRgb[0]
Global $g_aStudentCompositeHeadTintRgb[0]
; Bond de tete de l'eleve mort de rire (US #1000) : decalage vertical en px MONDE
; applique a tout le groupe tete (0 = a sa place). Meme cuisson, meme raison
; d'avoir sa propre colonne de cle.
Global $g_aStudentHeadBobY[0]
Global $g_aStudentCompositeHeadBobY[0]
; Decalage libre de la tete (US #1007) : dx et dy en px MONDE appliques a tout le
; groupe tete, poses par une animation (0 au repos) et CUMULES avec le decalage
; de l'eleve KO. Meme cuisson que le bond ci-dessus, memes colonnes de cle a
; part. Cf. Student_SetHeadOffset.
Global $g_aStudentHeadOffsetX[0]
Global $g_aStudentHeadOffsetY[0]
Global $g_aStudentCompositeHeadOffsetX[0]
Global $g_aStudentCompositeHeadOffsetY[0]
; Tour de tete cuit dans le composite haut (US #741) : meme principe que la
; bouche et les bras ci-dessus, le miroir du groupe tete est baked dans le
; bitmap plutot que rejoue par frame. Cf. Student_EnsureCompositeUpper.
Global $g_aStudentCompositeHeadTurned[0]
; Etat KO cuit dans le composite BAS (US #858) : les bras de l'eleve KO passent
; du haut vers le bas du sprite pour se retrouver DERRIERE le plateau de sa table
; (dessine entre les deux). Le bas depend donc lui aussi de l'etat de jeu :
; cf. Student_EnsureCompositeLower.
Global $g_aStudentCompositeLowerKo[0]
; Composite de l'eleve DEBOUT (issue #1295) : tout le sprite -- bas sans les
; pieds, bras, groupe tete -- cuit en un bitmap, a part des composites de la
; pose assise ci-dessus qu'il ne touche pas. Cle = tout ce que lit ce dessin.
; Cf. Student_EnsureStandingComposite.
; Sa boite, en unites monde depuis l'ancre de l'eleve : celle des composites
; assis ($STUDENT_COMPOSITE_*), elargie a gauche. Tete tournee a droite, les
; cheveux en miroir depassent la boite assise -- jusqu'a 4 px pour certaines
; coiffures -- et le dessin couche par couche, lui, n'etait borne par rien.
; Mesuree sur tous les looks (deux sexes, toutes les coiffures, tetes, bras,
; KO, les deux regards) : le dessin tient dans x -8..18, y -6..19. Un pixel de
; marge de chaque cote.
Global Const $STUDENT_STANDING_BOX_LEFT = -9
Global Const $STUDENT_STANDING_BOX_TOP = -7
Global Const $STUDENT_STANDING_BOX_WIDTH = 29
Global Const $STUDENT_STANDING_BOX_HEIGHT = 28
Global $g_aStudentStandingBitmap[0]
Global $g_aStudentStandingKey[0]
Global $g_aStudentGlowBitmap[0]
Global $g_aStudentActiveGlowBitmap[0]
Global $g_aStudentSelectableGlowBitmap[0]
Global $g_aStudentGlowActive[0]
; Place VIDE retenue comme 1ere selection du changement de place (US #994) :
; pendant du glow eleve ci-dessus, mais pour un siege sans occupant. Les deux
; etats sont exclusifs et remis a zero par Student_ClearActiveGlowSelection.
Global $g_iSwapSelectedEmptyTable = -1
Global $g_iStudentGlowBitmapW = 0
Global $g_iStudentGlowBitmapH = 0
Global $g_iStudentActiveGlowBitmapW = 0
Global $g_iStudentActiveGlowBitmapH = 0
Global $g_iStudentSelectableGlowBitmapW = 0
Global $g_iStudentSelectableGlowBitmapH = 0
; Glow du lanceur d'une attaque d'eleve (US #1006) et des contours clignotants
; des partitions de James (fx.blink, issue #1134) : 4e contour, cuit A LA DEMANDE
; pour les seuls eleves concernes (les trois autres le sont pour toute la classe
; au rebuild du cache). SEUL a changer de COULEUR d'une mise en scene a l'autre :
; la couleur actuellement cuite est retenue ici, et tout le tableau est jete des
; qu'une mise en scene en reclame une autre. C'est suffisant -- une seule est
; jouee a la fois.
Global $g_aStudentAttackGlowBitmap[0]
Global $g_iStudentAttackGlowBitmapW = 0
Global $g_iStudentAttackGlowBitmapH = 0
Global $g_iStudentAttackGlowBakedRgb = -1
; Suspend le recuit des contours de glow perimes (cf. Student_GetFreshGlowBitmap).
; Arme le temps d'une animation de bras jouee frame par frame -- « Concentration »
; fait ecrire les eleves (6 frames en boucle) : recuire une convolution par frame
; et par eleve couterait bien plus que le decalage de quelques pixels entre le
; contour cuit et la pose affichee.
Global $g_bStudentGlowRebuildSuspended = False
; Contours de glow perimes (issue #1305) : un masque par eleve, un bit par
; contour. Dans l'original, le glow est un GlowFilter Flash pose sur le sprite :
; il suit a chaque image la silhouette affichee (tour de tete, bond, decalage de
; tete, pose de bras). Ici les contours sont cuits : tout changement de
; silhouette leve les quatre bits (Student_EnsureCompositeUpper), et chaque
; contour n'est recuit qu'au moment ou il est dessine
; (Student_GetFreshGlowBitmap). Un regard au repos qui change sur un eleve sans
; contour affiche ne coute donc rien.
Global Const $STUDENT_GLOW_STALE_HOVER = 1
Global Const $STUDENT_GLOW_STALE_ACTIVE = 2
Global Const $STUDENT_GLOW_STALE_SELECTABLE = 4
Global Const $STUDENT_GLOW_STALE_ATTACK = 8
Global Const $STUDENT_GLOW_STALE_ALL = 15
Global $g_aStudentGlowStale[0]
Global $g_aStudentBarsBitmap[0]
Global $g_aStudentBarsWidth[0]
Global $g_aStudentBarsHeight[0]
Global $g_aStudentBarsOffsetX[0]
Global $g_aStudentBarsAnchorOffsetX[0]
Global $g_aStudentBarsStateAreaWidth[0]
Global $g_aStudentBarsValuesStartOffsetX[0]
Global $g_aStudentBarsHp[0]
Global $g_aStudentBarsBoredom[0]
Global $g_aStudentBarsStatePacked[0]
; Contour orange de la jauge d'un eleve hostile (#1195) : silhouette de la bitmap
; de barres, cuite avec elle et posee dessous. 0 pour un eleve qui ne l'est pas.
Global $g_aStudentBarsHostileBitmap[0]
; Dernier masque d'etat / shift d'ennui reellement dessine dans la bitmap de
; barres (#648). Sert a detecter l'apparition d'un badge pour l'animation "pop" :
; contrairement a $g_aStudentBarsStatePacked (remis a -1 par
; Student_InvalidateStatusVisuals), ces valeurs ne sont jamais invalidees.
Global $g_aStudentBarsPopStateMask[0]
Global $g_aStudentBarsPopShift[0]
; Entree en cours (US #900) : le bandeau vie/ennui reste masque tant que le
; splash « Enseignez ! » n'est pas declenche -- le cours n'a pas commence, ces
; jauges appartiennent au jeu et non a la mise en scene d'arrivee.
Global $g_bStudentBarsHiddenUntilFight = False
Global $g_aStudentLossIcons[0][17]
Global $g_aStudentBoredomShiftIcons[0][14]
; Icones "pop" d'apparition (#648). Colonnes :
; 0=eleve 1=asset 2=srcX 3=srcW 4=srcH 5=drawW 6=drawH
; 7=anchorOffsetX (px ecran depuis l'ancre des barres) 8=anchorOffsetY 9=vie restante (s)
Global $g_aStudentPopIcons[0][10]
; Surbrillance jaune de la ligne d'un eleve dans la liste de gauche au moment ou
; il gagne de la note (cours ou correction des copies) : ms restantes par eleve,
; indexe comme $g_aStudents. 1 s plein puis fondu de 500 ms vers transparent.
Global $g_aStudentGradeFlashMs[0]
; Tete tournee par une mise en scene (US #741, issue #1067) : etat purement
; visuel et transitoire (jamais sauvegarde), indexe comme $g_aStudents. Par
; eleve : tete tournee ou non, ms restantes de la tete tournee.
; Cf. Student_UpdateHeadTurns. Les regards de l'eleve au repos, eux, passent par
; $g_aStudentRestLook (issue #1285).
Global $g_aStudentHeadTurned[0]
; Regard AU REPOS de l'eleve (issue #1284) : -1 a gauche (le visage glisse d'un
; pixel), +1 a droite (tete en miroir), 0 droit devant. Il vient de l'etat de jeu
; (l'eleve qui discute regarde son interlocuteur) ou de son attente (regard tire
; toutes les 1 a 3,3 s, issue #1285), et ne se voit que si aucune animation ne
; tient le regard ou le visage de l'eleve : il est remis a 0 par son pilote dans
; ce cas (StateFx_Update). Lu par Student_GetRestLook.
Global $g_aStudentRestLook[0]
Global $g_aStudentHeadTurnEndMs[0]
Global $g_aStudentPendingDefeatBoredomClears[0][4]
; LA file d'effets multi-eleves du jeu (#609, unifiee par l'US #972). TOUS les
; eleves d'une action y passent, le premier compris : il n'y a plus de cible
; « appliquee tout de suite » a part, seulement une premiere entree a cadence 0.
; Mecanique, colonnes ($SEQQ_*) et depilage : SequencedQueue.au3.
; Facades d'enfilage et natures ($SEQUENCED_KIND_*) : SkillsLogic.au3.
Global $g_aPendingSequencedAttacks[0][$SEQQ_COLS]
; Temps ecoule depuis la derniere entree resolue, en ms.
Global $g_fSequencedAttackDelayMs = 0
; Changement de tour mis en attente (issue #810) : nombre de tours a faire
; avancer une fois toutes les animations de degats de l'action de James
; retombees. Pose par Scene_AdjustTurnElapsed, solde par
; Scene_UpdatePendingTurnAdvance. Sans ce report, la verification de fin de cours
; voyait encore des eleves debout alors que la file d'attaques sequencees allait
; battre le dernier une fraction de seconde plus tard : le tour suivant etait
; joue avant le bilan.
Global $g_iScenePendingTurnDelta = 0
Global $g_iMissionPendingEndCause = 0
; Textes flottants (pertes/gains HP, « Résiste », « Dégâts X2 !! », ...). Les
; colonnes 0-12 sont historiques et lues par indice litteral ; les deux dernieres
; (issue #1047) portent la tenue entre dash et fondu, et l'entree en fondu du dash.
Global Const $TEACHER_FLOAT_HOLD_MS = 13
Global Const $TEACHER_FLOAT_EASE_IN = 14
Global Const $TEACHER_FLOAT_COLS = 15
Global $g_aTeacherHpChanges[0][$TEACHER_FLOAT_COLS]
; Textes "tap" flottants ($TCS_TAP_TEXT) : [startX, startY, texte, rgb,
; vie restante (s), vie max (s), delai d'apparition restant (s),
; rgb contour (-1 = aucun), taille de police,
; hauteur de montee en px (-1 = $TCS_TAP_TEXT_RISE_PX)].
Global $g_aTeacherTapTexts[0][10]
Global $g_aParticles[0][13]
Global $g_aShockwaves[0][4]
; Textures de nuage de fumee (transition pyjama, issue #539) pre-cuites une fois
; (bords irreguliers) puis simplement blittees par particule -> faible cout/frame.
Global $g_ahSmokePuffBitmaps[0]
Global $g_aStudentsBeatenLastCourse[0]
; File d'application differee des bonus de note "correction des copies" : chaque
; note monte (et joue le SFX levelUp) quand le prenom correspondant apparait.
; [index eleve, delai restant avant application (s)].
Global $g_aCorrectCopiesGradeQueue[0][2]
; Points de vie de l'assistant etranger a son invocation : 4, 5 ou 6 (#1197).
Global Const $FOREIGN_ASSISTANT_MIN_HP = 4
Global Const $FOREIGN_ASSISTANT_MAX_HP = 6
; Texte flottant "Résiste" affiché quand James évite des dégâts (esquive).
Global Const $TEACHER_RESIST_TEXT_COLOR = 0xFFE9E9E9
Global Const $TEACHER_RESIST_OUTLINE_COLOR = 0xFF656565
Global $g_aTableWorldX[0]
Global $g_aTableWorldY[0]
Global $g_aTableDepthY[0]
Global $g_aTableOrder[0]
; Decalage visuel par table pendant le deplacement d'une table (skill
; « Déménageur », US #775) : integre au cache de layout ci-dessus (position,
; profondeur et ordre de tri). Tableaux vides hors animation.
Global $g_aTableAnimOffsetX[0]
Global $g_aTableAnimOffsetY[0]
Global $g_aTableIndexGrid[$CLASSROOM_LAYOUT_ROWS][$CLASSROOM_LAYOUT_COLS]
Global $g_iTableCacheClassroom = -1
Global $g_iTableCacheCount = -1
Global $g_bTableCacheDirty = True
Global $g_hHudBitmap = 0
Global $g_hHudGraphics = 0
; Registre des disposers de caches GDI+ (issue #489) : liste de noms de fonctions
; Dispose a appeler au shutdown. Voir Render_RegisterDisposer / Render_RunDisposers.
Global $g_aDisposers[0]
Global $g_sHudCacheKey = ""
; Cache mono-entree du titre de ciblage (US #437) : le bitmap du titre borde ne
; depend que du skill selectionne ; on le construit une fois et on le re-blit a
; la position du curseur chaque frame (cf. Render_DrawTargetingSkillTitleToGraphics).
Global $g_iTargetingTitleCacheSkillId = -1
Global $g_hTargetingTitleCacheBitmap = 0
Global $g_iTargetingTitleCacheW = 0
Global $g_iTargetingTitleCacheH = 0
; Vrai pendant la reconstruction du bitmap HUD cache : le glow de SURVOL n'y est
; pas peint (il depend de la souris et est dessine en overlay chaque frame, pour
; ne pas invalider le cache a chaque mouvement de souris sur le HUD).
Global $g_bHudRenderingToCache = False
; Memo de l'usabilite des slots HUD (issue #565) : la chaine Skills_ValidateUse
; (~0,5 ms) etait recalculee plusieurs fois PAR FRAME via les glows home/staff
; (Hud_CanDrawSlotGlow) et l'overlay de survol (grisaille + glow). Cle scalaire
; bon marche + filet periodique, meme patron que RenderOutGameUi_ShouldRedraw.
; -1 = inconnu, 0 = inutilisable, 1 = utilisable. Indexe [type][index].
; La cle n'est plus une chaine (issue #737) : elle etait reconstruite a CHAQUE
; appel (10 Int() + 9 concatenations, ~6x/frame) avant meme de consulter le
; memo. Les champs sont desormais compares un a un a leur copie scalaire.
Global $g_aHudUsableCache[4][12]
; Frame du dernier rafraichissement du memo (et non plus un compteur d'APPELS,
; issue #737) : avec ~6 lecteurs par frame, l'ancien compteur atteignait le
; filet de 12 toutes les 2 frames et relancait Skills_ValidateUse bien plus
; souvent que le « filet 12 frames » annonce.
Global $g_iHudUsableCacheFrame = -999
; Snapshot scalaire de la cle du memo ci-dessus. Valeurs impossibles au demarrage
; pour forcer une premiere invalidation.
Global $g_iHudUsableKeySceneType = -999
Global $g_iHudUsableKeyTurnElapsed = -999
Global $g_iHudUsableKeyHandMarker = -999
Global $g_iHudUsableKeyTempBonus = -999
Global $g_iHudUsableKeyHp = -999
Global $g_iHudUsableKeyBudget = -999
Global $g_iHudUsableKeyPillCount = -999
Global $g_iHudUsableKeySelectedType = -999
Global $g_iHudUsableKeySelectedIndex = -999
Global $g_iHudUsableKeyLocked = -999
; Identifiant de frame MONOTONE (issue #737), incremente une fois par
; Game_Update. Sert aux memos a filet periodique qui doivent compter des FRAMES
; et non des APPELS. $g_tEngine[$ENGINE_FRAME_COUNTER] ne convient pas : il est
; remis a zero chaque seconde pour le calcul des FPS.
Global $g_iEngineFrameId = 0
; Fenetre du jeu au premier plan, releve une fois par frame en tete de boucle
; (issue #1037) : lu par Input_Handle et par Teacher_Update, qui payaient chacun
; le DllCall GetForegroundWindow. Faux au demarrage : aucune touche n'est prise
; en compte avant le premier releve.
Global $g_bEngineWindowActive = False
; Taille du bitmap de la couche statique, telle qu'allouee (issue #1037), lue par
; Render_StaticSceneBlitCoversGameView. 0 tant que l'allocation n'a pas eu lieu.
Global $g_iStaticSceneBitmapWidth = 0
Global $g_iStaticSceneBitmapHeight = 0
; Etat clavier batche (issue #565) : 1 DllCall GetKeyboardState par frame au
; lieu de ~27 GetAsyncKeyState (~11 µs piece) dans Input_HandleDevKeyboard.
; Struct byte[256] creee au premier frame (Input_RefreshKeyboardState).
Global $g_tInputKeyboardState = 0
; Crans de molette recus par Game_WMMouseWheel et pas encore appliques (issue
; #1319). Le gestionnaire de message interrompt le script n'importe ou, rendu
; compris : il ne fait que compter, Input_ApplyPendingWheel applique une fois par
; frame, avant le rendu, pour que toute l'image voie le meme defilement.
Global $g_iInputWheelUpCount = 0
Global $g_iInputWheelDownCount = 0
; Cache des glows pre-fondus (issue #565) : l'alpha du pulse variait chaque
; frame et forcait un DrawImage a matrice couleur (chemin lent). On quantifie
; l'alpha sur $GLOW_FADE_LEVELS niveaux et on pre-rend chaque niveau une fois ;
; le dessin par frame redevient un DrawImage rapide. Petites entrees (une par
; bitmap de glow source), lookup lineaire. Voir Render_GetFadedGlowBitmap.
Global Const $GLOW_FADE_LEVELS = 16
Global $g_aFadedGlowSources[0]
Global $g_aFadedGlowBitmaps[0][$GLOW_FADE_LEVELS + 1]
; Index handle de glow -> ligne du cache (issue #1039). Le cache etait retrouve
; par balayage lineaire de $g_aFadedGlowSources ; il ne portait qu'une poignee de
; glows pulses, mais depuis que les blits a pleine opacite y passent aussi il peut
; compter plus de cent lignes (jusqu'a cinq contours par eleve) -- un balayage par
; blit et par frame. Cle en CHAINE : un handle depasse 2^31 et AutoIt refuse un
; indice de Map entier hors bornes (cf. [[project_autoit_map_keys]]).
; La cle est l'ADRESSE du bitmap source, que GDI+ redonne volontiers au bitmap
; suivant une fois le premier libere : tout glow passe par ce cache se dispose
; via Render_DisposeGlowBitmap, qui retire sa ligne (issue #1077).
Global $g_mFadedGlowIndex[]
; Scalaires rapides pour court-circuiter la construction du cache key HUD (évite JoinIntList × 3+)
Global $g_iHudScalarHP = -999
Global $g_iHudScalarTurnElapsed = -999
Global $g_iHudScalarHandSize = -999
Global $g_iHudScalarSkillTempBonus = -999
Global $g_iHudScalarSelectedType = -999
Global $g_iHudScalarSelectedIndex = -999
Global $g_iHudScalarTeacherAnim = -999
Global $g_iHudScalarItemPack = -999
Global $g_iHudScalarInteractionsLocked = -999
; Garde animée séparée (valeurs interpolées — rebuild cache sans reconstruire la clé)
Global $g_iHudAnimHp100 = -999
; Trainee de perte (issue #948) : pendant sa descente, les PV réels ET la valeur
; animée de hudLife sont figés — sans cette entrée dans la garde animée, le
; bitmap HUD ne serait jamais reconstruit et le fantôme resterait collé.
Global $g_iHudAnimRemoveHp100 = -999
Global $g_iHudAnimTurn100 = -999
; Calque de premier plan de l'ecole. Il porte aussi, dessine APRES son propre
; contenu, le decor de rue (wall_street / bg_street), qui doit rester devant
; toutes les salles quelle que soit la classe active (issue #670). Ce decor
; avait son calque a lui, blitte juste apres celui-ci : rien ne se dessinant
; entre les deux, il est cuit ici et la frame fait un blit plein ecran de moins
; (issue #1193). Voir Render_RebuildStaticScene.
Global $g_hSchoolForegroundBitmap = 0
; Couche statique ET calque de la salle active reunis (issue #1193) : un bitmap
; opaque, compose a chaque reconstruction, blitte seul en copie directe quand
; personne n'est dans le couloir -- le cas de presque toutes les frames. Avec
; un acteur dans le couloir, la frame retombe sur les deux blits separes entre
; lesquels il se glisse. $g_bSchoolStaticMergedReady : le bitmap correspond a
; la derniere reconstruction (faux hors de l'ecole).
Global $g_hSchoolStaticMergedBitmap = 0
Global $g_hSchoolStaticMergedGraphics = 0
Global $g_bSchoolStaticMergedReady = False
; Calque « bloc de la salle active » (US #830) : le plan de la salle active et
; tout ce qui le suit dans le decor sont sortis du bitmap statique pour ouvrir
; un point d'insertion entre le couloir et la salle. James et le livreur y sont
; dessines quand ils marchent dans le couloir, et passent ainsi derriere le mur
; de la salle sans qu'aucun element de decor ne change d'ordre ni ne soit
; redessine. Voir Render_RebuildStaticScene / Render_DrawScene.
Global $g_hSchoolActiveRoomBitmap = 0
Global $g_hSchoolActiveRoomGraphics = 0
; Calques mobilier home / salle des profs (issue #565), geres dans RenderWorld
; (Render_EnsureSceneFurnitureLayers / Render_DisposeSceneFurnitureLayers).
Global $g_hSceneFurnitureLayerABitmap = 0
Global $g_hSceneFurnitureLayerAGraphics = 0
Global $g_hSceneFurnitureLayerBBitmap = 0
Global $g_hSceneFurnitureLayerBGraphics = 0
Global $g_iSceneFurnitureLayerWidth = 0
Global $g_iSceneFurnitureLayerHeight = 0
Global $g_hSchoolForegroundGraphics = 0
Global $g_hRoomChronoTextBitmap = 0
Global $g_sRoomChronoTextCacheKey = ""
Global $g_hOffClassTipBitmap = 0
Global $g_sOffClassTipCacheKey = ""
Global $g_iOffClassTipW = 0
Global $g_iOffClassTipH = 0
Global $g_fHudDisplayedHp = 0.0
; Jauge fantome de la trainee de perte (issue #948), en PV comme sa jumelle
; ci-dessus. Declaree ici et non dans HudLifeLossFx.au3 : RenderHud.au3 la lit,
; et il est inclus avant le module.
Global $g_fHudRemoveHp = 0.0
Global $g_fHudDisplayedTurnElapsed = 0.0
; Sablier (setTime de l'original, issues #1137 et #1185). Geometrie et courbes :
; HourglassRules.au3. Tween des niveaux (tw.create(_top/_bottom, "y", ..., TEase,
; 800)), en tours ecoules : depart, arrivee (= la derniere valeur vue partir),
; temps ecoule (ms, -1 = au repos), relance en TEaseOut.
Global $g_fHudHourglassFromTurn = 0.0
Global $g_fHudHourglassToTurn = 0.0
Global $g_fHudHourglassTweenMs = -1
Global $g_bHudHourglassRelaunched = False
; Filet (_fall) : temps ecoule de son animation (ms, -1 = cache), perte ou gain.
Global $g_fHudFallMs = -1
Global $g_bHudFallLoss = True
; Chemin GDI+ du bulbe bas, en pixels logiques du cache HUD (cree a la demande).
Global $g_hHudBulbPath = 0
; Planches de peau des eleves par teinte (Render_GetSkinSheet, issue #1187).
Global $g_mStudentSkinSheets[]
; Les grains de sable coulent DERRIERE hudOver.png (le verre du sablier) : ils ne
; passent donc pas par la couche d'effets, composee par-dessus tout le HUD, mais sont
; dessines par le HUD lui-meme, entre ses couches. Rectangle du sablier (pixels design
; du HUD) ou le cache est recompose, compteur de tours compris.
Global Const $HUD_SAND_CROP_X = 280
Global Const $HUD_SAND_CROP_Y = 26
Global Const $HUD_SAND_CROP_W = 44
Global Const $HUD_SAND_CROP_H = 53
; Un grain : position, vitesse, gravite, sol courant, sol de repos (pixels design),
; alpha de sa boite, vie et delai (frames Flash), alpha de disparition.
Global Enum $HUD_SAND_X = 0, $HUD_SAND_Y, $HUD_SAND_DX, $HUD_SAND_DY, $HUD_SAND_GY, $HUD_SAND_GROUND, _
        $HUD_SAND_REST, $HUD_SAND_BOX_ALPHA, $HUD_SAND_LIFE, $HUD_SAND_ALPHA, $HUD_SAND_DELAY, $HUD_SAND_COLS
Global $g_aHudSandGrains[0][$HUD_SAND_COLS]
; Le rectangle du sablier en deux couches, cuites avec le cache du HUD : ce qui est
; sous hudOver.png, et hudOver.png avec le compteur de tours.
Global $g_hHudSandUnderBitmap = 0
Global $g_hHudSandUnderGfx = 0
Global $g_hHudSandOverBitmap = 0
Global $g_hHudSandOverGfx = 0
Global $g_hHudSandTimer = 0
Global $g_iHudSandDelayMs = 0
Global Enum _
        $HUD_SLOT_NONE = -1, _
        $HUD_SLOT_SKILL, _
        $HUD_SLOT_ITEM, _
        $HUD_SLOT_ACTION, _
        $HUD_SLOT_SKILL_ADD
Global $g_aWallStreetWindowSun[3][4]
; Fenetre en train de se fermer (lumiere en faisceau etroit, issue #1177) :
; TimerInit() du clic, 0 sinon.
Global $g_aWallStreetWindowCloseTimer[3][4]
Global $g_iHudHoverType = $HUD_SLOT_NONE
Global $g_iHudHoverIndex = -1
; True quand le curseur est au-dessus de la vue de jeu : dans ce cas
; ENGINE_MOUSE_X/Y est local au bitmap "game view" ; sinon c'est une coordonnee
; client (UI plein ecran) qu'il faut decaler de ENGINE_GAME_VIEW_X/Y pour
; dessiner sur ce bitmap (cf. Render_DrawTargetingSkillTitleToGraphics).
; Un hit-test de la zone de jeu lit la souris par Input_GetGameMousePoint
; (issue #1127), jamais ENGINE_MOUSE_X/Y directement.
Global $g_bMouseInGameView = False
; Skill off-class de l'objet rest room survole (canape/copies/ordi), ou -1 :
; pilote le popup d'action ancre sur la souris (issue #427).
Global $g_iRestRoomHoveredActionSkillId = -1
; Id du tableau "valeur" survole en home : pilote la popup ancree sur la souris.
;   -1 = rien survole ; 0 = cadre vide survole ("Marque sur le mur", issue #541) ;
;   1..9 = cadre debloque (nom de la valeur, issue #431).
Global Const $VALEUR_HOVER_NONE = -1
Global Const $VALEUR_HOVER_EMPTY = 0
Global $g_iHomeHoveredValeurId = $VALEUR_HOVER_NONE
; Vrai quand la souris survole une fenetre de classe (wall street) pendant un
; cours : pilote la popup "Fenetre" ancree sur la souris. Fermee des que la
; souris quitte la fenetre.
Global $g_bClassWindowHovered = False
; Survol de l'interrupteur des neons de la classe (issue #1200).
Global $g_bClassLightSwitchHovered = False
; Nom (cle L10n) de l'objet de decor interactif survole en classe / en chambre,
; ou "" : pilote la popup "nom" ancree sur la souris (issue #719).
Global $g_sClassDecorHoverName = ""
Global $g_sHomeDecorHoverName = ""
; Force le recalcul des cibles de survol a la prochaine frame, sans attendre le
; gate (souris immobile + camera stable, cf. Input_HandleMouse). Pose par
; Input_ResetSceneHover pour qu'une popup de survol reapparaisse des la fermeture
; d'une modale, et non jusqu'a 12 frames plus tard (US #752).
Global $g_bHoverForceDirty = False
Global $g_iHudSelectedType = $HUD_SLOT_NONE
Global $g_iHudSelectedIndex = -1
Global $g_aStaffRoomAssistantSlots[2] = [-1, -1]
Global $g_iStaffRoomSelectedAssistant = -1
Global Enum _
        $COURSE_ASSISTANT_DWAYNE = 0, _
        $COURSE_ASSISTANT_EDDY, _
        $COURSE_ASSISTANT_MUZOT, _
        $COURSE_ASSISTANT_NUKE, _
        $COURSE_ASSISTANT_PEGGY, _
        $COURSE_ASSISTANT_SHERLOCK, _
        $COURSE_ASSISTANT_TIPPEX, _
        $COURSE_ASSISTANT_TIZOC
; Bonus des assistants au jet d'un coup (#1197, HitRules.au3) : Eddy ajoute a la
; chance de James de resister au coup d'un eleve, Tippex a sa chance de critique
; sur les eleves du rang ou il se trouve.
Global Const $COURSE_ASSISTANT_EDDY_RESIST_BONUS = 15
Global Const $COURSE_ASSISTANT_TIPPEX_CRIT_BONUS = 20
Global Const $COURSE_ASSISTANT_TIZOC_SAVE_HP = 3
Global $g_iCourseAssistantActive = -1
Global $g_iCourseAssistantRow = -1
Global $g_bCourseAssistantTizocUsed = False
; Eleves battus dans le LOT courant (effets Peggy / Nuke) : une action de James,
; ou le tour des etats (Solver, methode 4790 ; issue #1216). Runtime, remis a
; zero a la cloture du lot, cf. CourseAssistant_SettleDefeatBatch. Dans l'ordre :
; la pluie de points jaunes du bonus de Peggy tombe sur eux (issue #1138).
Global $g_aCourseAssistantBatchDefeated[0]
; Lot en cours de cloture : l'action (ou l'avancee de tour) a eu lieu, on attend
; l'accalmie des animations sequencees pour le solder.
Global $g_bCourseAssistantBatchSettling = False
; Bonus de M. Nuke arme : +1 aux degats de toutes les cibles de la prochaine
; action qui fait des degats (Teacher, methodes 4918 et 4882 ; issue #1216).
Global $g_bCourseAssistantNukeBonusPending = False
; Places surveillees par Dwayne : paires [rang, colonne, rang, colonne...], le
; siege tire en premier (colonne de save course_assistant_watched_students,
; issues #615 et #1212). Une table deplacee par « Déménageur » emporte sa place.
Global $g_aCourseAssistantWatchedStudents[0]
; Sauvegarde d'avant l'issue #1212 : la liste ne porte que le siege tire, le bloc
; de tables est retrouve au premier acces (CourseAssistant_GetWatchedSeats).
Global $g_bCourseAssistantWatchedLegacy = False
; Cadence d'emission des particules de la place surveillee par Dwayne (#642).
Global $g_hDwayneSeatParticleTimer = 0
; Fenetre synchrone d'une action de James (CourseAssistant_BeginTeacherAction
; -> EndTeacherAction) : le bonus d'action (Twinoide + Nuke) s'y lit.
Global $g_bTeacherActionWindowOpen = False
Global $g_bTeacherTwinoidDamageActionActive = False
; Le bonus d'action a servi a un coup de l'action courante : il est consomme a
; sa fin (resetSuperAttack de l'original, Teacher methodes 4915 et 4882).
Global $g_bTeacherTwinoidDamageActionUsed = False
; twinoid_upgrade : nombre d'actions damageantes deja servies par le twinoide
; arme courant (0 = premiere -> +2 ; ensuite -> +1). Runtime, non persiste.
Global $g_iTeacherTwinoidUsedActions = 0
; Bonus d'action (Twinoide + Nuke) capture pour une attaque multi-cibles resolue en differe (#636) :
; arme le temps de rejouer une cible sequencee, hors de la fenetre synchrone de
; l'action ($g_bTeacherTwinoidDamageActionActive est alors deja retombe). 0 = aucun.
Global $g_iTeacherTwinoidSequencedBonus = 0
; Cadence d'emission de l'aura de particules du twinoide actif (#832).
Global $g_hTeacherTwinoidAuraFxTimer = 0
Global $g_aHudGrayAssets[$ASSET_MAX]
; Cache des icones de skills floutees pour l'animation de roulette (issue #325).
Global $g_aSkillRouletteBlur[$ASSET_MAX]
Global $g_aSelectableWorldGlowAssets[$ASSET_MAX]
Global $g_aSelectedWorldGlowAssets[$ASSET_MAX]
; Contour de la place vide retenue par le changement de place (US #996) :
; construit a la demande sur la frame de survol du fantome, puis mis en cache.
Global $g_hSwapEmptySeatGlow = 0
Global $g_hHudGlowSoftBitmap = 0
Global $g_hHudGlowStrongBitmap = 0
Global $g_hHudSkillAddGlowSoftBitmap = 0
Global $g_hHudSkillAddGlowStrongBitmap = 0
Global $g_hHudOrangeButtonGlowBitmap = 0
Global $g_aHudGlowKernelSoft[0][6]
Global $g_aHudGlowKernelStrong[0][6]
; Contours caches de James : une case de la feuille par (clip, colonne), cuits a
; la demande (Render_GetTeacherGlowBitmap).
Global $g_aJamesGlowBitmap[$JAMES_CLIP_COUNT][$JAMES_SHEET_COLUMNS]
Global $g_aJamesGlowFlipBitmap[$JAMES_CLIP_COUNT][$JAMES_SHEET_COLUMNS]
Global $g_aGlowKernel[0][6]
Global $g_iGlowKernelColorRGB = -1
Global $g_aJamesGlowKernel[0][6]
Global $g_iJamesGlowKernelColorRGB = -1
Global $g_iJamesGlowKernelRingCount = -1
Global $g_aStudentHoverGlowKernel[0][6]
Global $g_aStudentSelectableGlowKernel[0][6]

Global $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
; Pendant la phase de boucle de la correction des copies, James est dessine
; par-dessus la table (de reunion en salle des profs / basse en home). Hors de
; cette phase (intro/outro), la table reste devant lui (comportement normal).
Global $g_bCorrectCopiesOverTable = False
Global $g_hTeacherSpecialAnimTimer = 0
Global $g_iTeacherSpecialTargetStudent = -1
Global $g_bTeacherSpecialImpactTriggered = False
; Garde one-shot du SFX joue au moment ou James lance le projectile (eponge /
; pilule), distinct de l'impact : le jet sonne avant que l'effet ne touche.
Global $g_bTeacherSpecialThrowSoundTriggered = False
; Chez soi : passe a True des que James effectue une action (repos / corriger /
; partager). Ses deplacements libres passent alors en pyjama (PIJAMA_WALK_FACE /
; PIJAMA_WALK_BACK). Remis a False a chaque changement de scene (Scene_SetActiveScene),
; donc il faut une nouvelle action a chaque retour a la maison pour le re-armer.
Global $g_bHomePyjama = False
Global $g_hRoomPlanRoom4CacheBitmap = 0
Global $g_hRoomPlanRoom4CacheGraphics = 0
Global $g_iRoomPlanRoom4CacheCameraX = -100000
Global $g_iRoomPlanRoom4CacheCameraY = -100000
Global $g_hRoomPlanRoom3CacheBitmap = 0
Global $g_hRoomPlanRoom3CacheGraphics = 0
Global $g_iRoomPlanRoom3CacheCameraX = -100000
Global $g_iRoomPlanRoom3CacheCameraY = -100000
Global $g_bRoomPlanRoom3CacheDoorOpen = False
Global $g_bRoomPlanRoom3CacheArmoireOpen = False
Global $g_hRoomPlanRoom2CacheBitmap = 0
Global $g_hRoomPlanRoom2CacheGraphics = 0
Global $g_iRoomPlanRoom2CacheCameraX = -100000
Global $g_iRoomPlanRoom2CacheCameraY = -100000
Global $g_bRoomPlanRoom2CacheDoorOpen = False
Global $g_bRoomPlanRoom2CacheArmoireOpen = False
Global $g_bRoomPlanRoom2CacheHamsterHidden = False
Global $g_hRoomPlanOtherCorridor2CacheBitmap = 0
Global $g_hRoomPlanOtherCorridor2CacheGraphics = 0
Global $g_iRoomPlanOtherCorridor2CacheCameraX = -100000
Global $g_iRoomPlanOtherCorridor2CacheCameraY = -100000
Global $g_hRoomPlanRoom1CacheBitmap = 0
Global $g_hRoomPlanRoom1CacheGraphics = 0
Global $g_iRoomPlanRoom1CacheCameraX = -100000
Global $g_iRoomPlanRoom1CacheCameraY = -100000
Global $g_bRoomPlanRoom1CacheDoorOpen = False
Global $g_bRoomPlanRoom1CacheArmoireOpen = False
Global $g_bRoomPlanRoom1CacheGlobeHidden = False
Global $g_hRoomPlanOtherCorridor1CacheBitmap = 0
Global $g_hRoomPlanOtherCorridor1CacheGraphics = 0
Global $g_iRoomPlanOtherCorridor1CacheCameraX = -100000
Global $g_iRoomPlanOtherCorridor1CacheCameraY = -100000
Global $g_hRoomPlanOtherBackCacheBitmap = 0
Global $g_hRoomPlanOtherBackCacheGraphics = 0
Global $g_iRoomPlanOtherBackCacheCameraX = -100000
Global $g_iRoomPlanOtherBackCacheCameraY = -100000
Global $g_hRoomMaskImage = 0
; Dimensions du sprite de trou, resolues une seule fois (issue #737) : les deux
; _GDIPlus_ImageGetWidth/Height etaient deux DllCall par frame en classe.
Global $g_iRoomMaskImageWidth = 0
Global $g_iRoomMaskImageHeight = 0
Global $g_aRoomMaskAlphaProc = 0
Global $g_aMemsetProc = 0
Global $g_aGlowApplyProc = 0
Global $g_aBitmapGrayscaleProc = 0
; Buffers PERSISTANTS des murs troues autour de James (issue #737), un jeu par
; emplacement : le mur principal de la scene (mur avant de la classe active,
; mur de la salle des profs #595, murs de la SdB a la maison #1386) et le mur
; exterieur de la SdB (maison, #1386), troues en meme temps. Le composite
; etait entierement realloue a chaque reconstruction : 2 BitmapCreateFromScan0,
; 2 contextes graphiques, un DrawImage plein mur de l'asset, un BitmapCloneArea
; pour la copie de travail et un second vers PARGB — le tout a chaque frame ou
; James bougeait. On garde desormais : le mur source intact, un buffer de
; travail ARGB (le proc alpha ecrit dedans, il est donc destructif) et le
; composite PARGB blitte par frame. Recrees seulement si le mur change de
; taille / d'asset. Cle du composite : type de scene + classe active (le mur
; principal sert en cours, en salle des profs et a la maison) et offset du trou
; relatif au mur (independant de la camera, cf. Render_EnsureMaskedWall,
; issue #565).
Global Enum $MASKED_WALL_SLOT_ROOM, $MASKED_WALL_SLOT_HOME_EXT, $MASKED_WALL_SLOT_COUNT
Global Enum $MASKED_WALL_SOURCE_BITMAP, $MASKED_WALL_WORK_BITMAP, $MASKED_WALL_WORK_GRAPHICS, _
        $MASKED_WALL_MASK_BITMAP, $MASKED_WALL_MASK_GRAPHICS, $MASKED_WALL_COMPOSITE_BITMAP, _
        $MASKED_WALL_COMPOSITE_GRAPHICS, $MASKED_WALL_ASSET, $MASKED_WALL_WIDTH, $MASKED_WALL_HEIGHT, _
        $MASKED_WALL_CLASSROOM, $MASKED_WALL_SCENE_TYPE, $MASKED_WALL_MASK_X, $MASKED_WALL_MASK_Y, _
        $MASKED_WALL_FIELD_COUNT
Global $g_aMaskedWall[$MASKED_WALL_SLOT_COUNT][$MASKED_WALL_FIELD_COUNT]

; Repere logique de l'eleve, en unites monde depuis son ancre : son centre
; (ancre + 7), l'axe de ses miroirs, son ombre, ses ancres d'effets et le sol
; de sa chaise en derivent. Ce n'est PAS la boite des bitmaps cuits de la pose
; assise : cf. $STUDENT_SEATED_BOX_* ci-dessous.
Global Const $STUDENT_COMPOSITE_LEFT = -4
Global Const $STUDENT_COMPOSITE_TOP = -6
Global Const $STUDENT_COMPOSITE_WIDTH = 23
Global Const $STUDENT_COMPOSITE_HEIGHT = 27
; Boite des composites de la pose assise (haut et bas, issue #1302), en unites
; monde depuis l'ancre : taille des bitmaps cuits, position de leur blit,
; source des contours de glow et bornes du composite de groupe de table.
; Elargie a gauche par rapport au repere logique : tete tournee a droite (tour
; de tete, regard au repos), les cheveux en miroir de certaines coiffures
; depassaient de 1 a 4 px et etaient rognes. Mesuree sur tous les looks (deux
; sexes, toutes les coiffures, tetes, bras, KO, les deux regards) : le dessin
; tient dans x -8..18, y -6..19. Le repere logique, lui, ne bouge pas : centre,
; miroirs et ancres restent ou ils etaient.
Global Const $STUDENT_SEATED_BOX_LEFT = -8
Global Const $STUDENT_SEATED_BOX_TOP = -6
Global Const $STUDENT_SEATED_BOX_WIDTH = 27
Global Const $STUDENT_SEATED_BOX_HEIGHT = 27
; Offsets de l'ombre generique d'un eleve marcheur (issue #690), par rapport au
; centre bas de son composite (centre = ancre + 7, sol = ancre + 21).
Global Const $STUDENT_OMBRE_OFFSET_X = 0
Global Const $STUDENT_OMBRE_OFFSET_Y = 0
Global $g_aWallStreetWindowX[4] = [166, 186, 216, 236]
Global $g_aWallStreetWindowY[4] = [137, 127, 112, 102]
Global Const $BONAPARTE_ROOM_OFFSET_X = 136
Global Const $BONAPARTE_ROOM_OFFSET_Y = 25

; Position relative de la porte dans une salle de classe (offsets a partir
; de l'origine $iRoomNX/Y). Partage par les 3 salles.
Global Const $CLASSROOM_DOOR_OFFSET_X = 37
Global Const $CLASSROOM_DOOR_OFFSET_Y = 63

Global Const $hDllNtdll = DllOpen("ntdll.dll")

#include "GameStateGlobals.au3"
#include "Localization.au3"
; Geometrie du voisinage (#962), inclus AVANT StateEngine.au3 qui l'utilise.
#include "ClassNeighborhood.au3"
#include "StateCleanRules.au3"
#include "StateEngine.au3"
#include "ScenePath.au3"
#include "NavClass.au3"
; Salle des profs et maison sur la grille de l'original (US #1165).
#include "NavRoom.au3"
#include "ItemsModel.au3"
#include "ItemsDb.au3"
#include "CollectionItemsModel.au3"
#include "CollectionListRules.au3"
#include "CollectionItemsDb.au3"
#include "ValeursModel.au3"
#include "ValeursDb.au3"
#include "HomeValeurRules.au3"
#include "HatsModel.au3"
#include "AssistantsDb.au3"
#include "AssistantUnlock.au3"
#include "SkillsModel.au3"
#include "SkillsDb.au3"
#include "GameTip.au3"
; Inclus AVANT SkillsLogic.au3 et TeacherLogic.au3, qui referencent ses noms
; ($OFFCLASS_ACTION_*, $g_bOffClassTurnHandled).
#include "OffClassAction.au3"
; Regle de partage du skill « Transfert » (#960), isolee pour rester testable.
#include "BoredomShare.au3"
; Statistiques de carriere, sous les records du classement (issue #1317) : avant
; tous les modules qui les comptent.
#include "CareerStats.au3"
#include "SkillsLogic.au3"
#include "SkillsUi.au3"
#include "StudentAttacksDb.au3"
#include "StudentAttacksLogic.au3"
; Tour des etats d'eleve (issue #1196) : tirage de chute, coups et durees fixes.
#include "StateTurn.au3"
#include "DataLoad.au3"
; Couche de particules, remontee ici (#790) : elle ne depend que d'elle-meme et de
; l'en-tete de main.au3, et tout module qui joue un effet doit voir ses noms
; ($TCS_GFX_*) declares avant lui -- StudentLogic en fait desormais partie.
#include "Gfx.au3"
; Table des visuels d'etat (US #934) : apres Gfx.au3, dont elle nomme un effet
; ($TCS_GFX_*), et avant StudentGraphicsCache.au3 / StudentSleepBubble.au3, qui
; lisent ses constantes.
#include "StudentStateVfx.au3"
#include "engine/GraphicsAssets.au3"
#include "engine/GraphicsViewport.au3"
#include "engine/GraphicsText.au3"
; Bitmaps precuits a opacite constante (issue #1189) : avant GraphicsCore.au3,
; qui lit son compteur.
#include "engine/AlphaBake.au3"
#include "engine/GraphicsCore.au3"
#include "engine/GraphicsUi.au3"
#include "PopupAnim.au3"
; Texte « big » 16 de l'original (tutoriel, bulles de dialogue, issue #1309).
#include "SuperText.au3"
; Bulles de dialogue des personnages (issue #1309).
#include "SpeechBubble.au3"
#include "HitTest.au3"
#include "ZoomedPage.au3"
#include "XpBarFxRules.au3"
#include "RenderOutGameUi.au3"
#include "RenderOutGameUiTimeline.au3"
#include "RenderOutGameUiPopups.au3"
#include "RenderOutGameUiMissionChoice.au3"
#include "RenderOutGameUiTopBar.au3"
#include "RenderOutGameUiLeftPanel.au3"
#include "RenderHud.au3"
#include "RenderStaffRoom.au3"
#include "HomeDecoration.au3"
#include "HomeUnlocks.au3"
#include "ValeurTableau.au3"
#include "KidsDrawing.au3"
#include "ErrorOverlay.au3"
#include "PetUnlockOverlay.au3"
#include "MessageOverlay.au3"
#include "BuyPopup.au3"
#include "HomeDecoMenu.au3"
#include "RenderHome.au3"
#include "AssistantComposit.au3"
#include "TurnAnnounce.au3"
#include "ReplayText.au3"
#include "RenderTeacher.au3"
#include "StudentWalk.au3"
#include "RenderStudents.au3"
; Carte de survol et detail d'un eleve (issue #1315).
#include "StudentInfo.au3"
#include "StudentGraphicsCache.au3"
#include "StudentLogic.au3"
#include "RenderWorld.au3"
#include "Bus.au3"
#include "StreetActorCommon.au3"
; Avant Moto.au3 et JamesScooter.au3, les deux emetteurs de fumee (issue #980).
#include "StreetSmoke.au3"
#include "PassantDog.au3"
#include "Skater.au3"
#include "Voleur.au3"
#include "Moto.au3"
#include "JamesScooter.au3"
#include "Vieux.au3"
#include "RenderEffects.au3"
#include "DecorFx.au3"
#include "DecorAnims.au3"
#include "ForeignAssistant.au3"
#include "SoundSystem.au3"
; Avant SavePersistence.au3, qui lit ses colonnes (issue #1187).
#include "BonusStudent.au3"
#include "SavePersistence.au3"
#include "ProgressionModel.au3"
#include "SkillChoice.au3"
#include "RenderMissionEnd.au3"
#include "ChezSoi.au3"
#include "GrandesVacances.au3"
; Classement : professeur du mois, records, tableau d'honneur (issue #1264).
#include "RankingScreen.au3"
; Forum de l'ecole alimente par la partie (issue #1265).
#include "ForumScreen.au3"
; Touche Retour arriere : historique des ecrans hors jeu (issue #1319).
#include "ScreenNav.au3"
#include "TeacherCutscene.au3"
#include "CourseArrivalBanner.au3"
#include "GoodMorningSplash.au3"
#include "CrisisCutscene.au3"
#include "RoomCutscenes.au3"
#include "HomeLight.au3"
#include "AfternoonTint.au3"
#include "SkillCast.au3"
#include "StudentHeadTraits.au3"
; Effets d'etat temporises (US #1000) : apres StudentStateVfx.au3 (dont il reprend
; les offsets de gerbe et la garde de visibilite), Gfx.au3, SoundSystem.au3 et
; TeacherLogic.au3, qu'il fait tous jouer.
#include "StudentStateFx.au3"
#include "StudentSleepBubble.au3"
#include "PetAureole.au3"
#include "MoveTableAnim.au3"
#include "SkillRoulette.au3"
#include "EditorCommon.au3"
#include "DebugAttackPicker.au3"
#include "Scene.au3"
#include "TeacherLogic.au3"
#include "CourseAssistantRules.au3"
#include "CourseAssistant.au3"
#include "CourseAssistantVisual.au3"
#include "LateStudent.au3"
; Avant RaiseHand.au3, qui n'est plus que l'un de ses appelants (US #893).
#include "StudentSay.au3"
#include "RaiseHand.au3"
#include "ClassroomObject.au3"
#include "CorridorProf.au3"
#include "Livreur.au3"
; Halo de l'objet tout juste livre (issue #1211).
#include "HudItemHighlight.au3"
#include "WalkFx.au3"
#include "StaffRoomLogic.au3"
#include "SceneZoneDebug.au3"
#include "PerfAutopilot.au3"
; Boite a outils commune des animations de skill (US #978) : juste avant le bloc
; des *Anim.au3, qui sont ses seuls appelants.
#include "SkillAnimKit.au3"
; Partitions fideles a l'original : celles des skills de James (issues #1133,
; #1134) et celles des attaques d'eleves (issue #1136), jouees par le meme moteur
; (SkillScore.au3, sur la timeline de StudentAnimTimeline.au3). Apres Gfx.au3,
; SoundSystem.au3 et TeacherCutscene.au3.
#include "StudentAnimTimeline.au3"
#include "SkillScore.au3"
#include "SkillScoreBook.au3"
; Avion en papier (US #1009) : le projectile SPRITE d'une partition d'attaque.
#include "StudentPaperPlane.au3"
#include "StudentAttackScoreBook.au3"
; Mises en scene des attaques d'ELEVES (US #1006, #1136) : registre, annonce,
; fin commune et verrou de phase autour des partitions ci-dessus.
#include "StudentAttackAnim.au3"
; Retours de jeu fideles a l'original (issue #1137) : coups, soins, defaite, XP,
; etats, main levee, joues sur le moteur des partitions ci-dessus.
#include "GameFeedback.au3"
#include "GameFeedbackBook.au3"
; Scenes hors skills fideles a l'original (issue #1138) : fin de cours, crise de
; nerfs, assistants, objets, allees et venues de la classe, jouees sur le meme
; moteur.
#include "SceneScore.au3"
#include "SceneScoreBook.au3"
#include "TeacherSuitcase.au3"
; Etat fatigue de James (issue #1153) : cheveux en bataille et marche ralentie.
#include "TeacherTired.au3"
; Visite de l'infirmiere en arret maladie (issue #1151), jouee sur le meme moteur.
#include "HomeMedic.au3"
#include "OffClassAmbience.au3"
; James parle tout seul au tableau (issue #1179).
#include "TeacherBoardSay.au3"
; La lumiere au sol d'un eleve vaincu, derriere lui et sa table (fx.done).
#include "GroundGlow.au3"
; Pose d'ecriture de l'etat « Exercice » (rendu d'etat, plus une mise en scene).
#include "ExerciseWriting.au3"
; L'eleve « Au coin » (rendu d'etat, issue #1135) : sa marche au coin et retour.
#include "StudentCorner.au3"
#include "ClassRevive.au3"
#include "HudOrbFx.au3"
#include "HudLifeLossFx.au3"
; Lumiere et cadrage de l'original (issue #1200) : cuisson des calques, lumiere
; de la classe (neons, obscurite, alentours, interrupteur).
#include "LightLayers.au3"
#include "ClassLight.au3"
; Voile du focus sur l'acteur, et blocage des actions qui le retire (issue #1200).
#include "FocusVeil.au3"
#include "ActionLock.au3"
; Bandes cinema tant que les actions sont bloquees (issue #1200).
#include "CineBands.au3"
; Decor de Noel du 1er au 31 decembre, touche N (issue #1200).
#include "XmasDecor.au3"
; Cadeaux de Noel : stock, bouton « Ouvrir un cadeau » et ouverture (issue #1271).
#include "XmasGift.au3"
; Chapeaux de Noel debloques par l'etoile des sapins (issue #1268).
#include "XmasHats.au3"
; Tutoriel de l'original (issue #1204) : apres le blocage des actions, qui
; rythme sa file, et les modules dont il lit les ancrages.
#include "Tutorial.au3"
; Signalement de bug en jeu (issue #1096) : apres tous les modules dont il lit
; l'etat (scene, mission, son, saisie).
#include "BugReportUi.au3"
; Bestiaire du forum (issue #1266) : apres tous les modules dont il dessine les
; personnages (il lit leurs constantes).
#include "BestiaryScreen.au3"
; Fete de toutes les competences (issue #1367) : dessine ses PNJ par le bestiaire.
#include "Celebration.au3"
; Coupure des animations, touche A (US #1075) : en dernier, il pilote les mises
; en scene de tous les modules ci-dessus.
#include "AnimToggle.au3"
; Qualite reduite de l'original, touche Q (issue #1297).
#include "Quality.au3"
; Fenetre redimensionnable et bouton « Zoom » (issue #1338).
#include "WindowZoom.au3"
; Mode photo de developpement, touche F7 (issue #1413) : apres tous les modules
; dont il pose les scenes.
#include "PhotoMode.au3"
; Langue du jeu et changement a chaud (issue #1415) : en dernier, il rafraichit
; les definitions et les caches de tous les modules ci-dessus.
#include "Language.au3"
#include "LanguageSelector.au3"

; Etat de scène initial : créé après tous les includes pour que les globals
; dépendants (DB de sauvegarde, defs de skills passifs lus par le calcul du
; nombre de tours via extra_turn) soient déclarés avant l'appel.
$g_tScene = Scene_CreateState()

Main()

Func Main()
    Game_Init()
    Game_Run()
    Game_Shutdown()
EndFunc

Func Engine_CreateState()
    Local $tState[$ENGINE_MAX]

    $tState[$ENGINE_LOGICAL_WIDTH] = $GAME_BASE_WIDTH
    $tState[$ENGINE_LOGICAL_HEIGHT] = $GAME_BASE_LOGICAL_HEIGHT
    $tState[$ENGINE_DISPLAY_SCALE] = $GAME_DEFAULT_SCALE
    $tState[$ENGINE_WINDOW_WIDTH] = $tState[$ENGINE_LOGICAL_WIDTH] * $tState[$ENGINE_DISPLAY_SCALE]
    $tState[$ENGINE_WINDOW_HEIGHT] = $tState[$ENGINE_LOGICAL_HEIGHT] * $tState[$ENGINE_DISPLAY_SCALE]
    $tState[$ENGINE_RUNNING] = True
    $tState[$ENGINE_FRAME_TIMER] = TimerInit()
    $tState[$ENGINE_FPS_TIMER] = TimerInit()
    $tState[$ENGINE_LAST_FPS] = 0
    $tState[$ENGINE_HOVER_STUDENT] = -1
    $tState[$ENGINE_DETAIL_STUDENT] = -1
    $tState[$ENGINE_GAME_VIEW_X] = 0
    $tState[$ENGINE_GAME_VIEW_Y] = 0
    $tState[$ENGINE_GAME_VIEW_WIDTH] = $GAME_VIEW_WIDTH
    $tState[$ENGINE_GAME_VIEW_HEIGHT] = $GAME_VIEW_HEIGHT
    $tState[$ENGINE_HUD_TOP] = $GAME_VIEW_HEIGHT - ($HUD_SOURCE_HEIGHT * $HUD_LOGICAL_SCALE)
    $tState[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($tState[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)
    $tState[$ENGINE_HUD_PRESENT_X] = 0
    $tState[$ENGINE_HUD_PRESENT_Y] = $tState[$ENGINE_WINDOW_HEIGHT] - ($HUD_SOURCE_HEIGHT * $HUD_LOGICAL_SCALE * $tState[$ENGINE_DISPLAY_SCALE])
    $tState[$ENGINE_STATIC_CAMERA_X] = -100000
    $tState[$ENGINE_STATIC_CAMERA_Y] = -100000
    $tState[$ENGINE_STATIC_SCENE_TYPE] = -1
    $tState[$ENGINE_STATIC_ACTIVE_CLASSROOM] = -1

    Return $tState
EndFunc

Func Camera_CreateState()
    Local $tState[$CAMERA_MAX]

    $tState[$CAMERA_X] = 0
    $tState[$CAMERA_Y] = 0
    $tState[$CAMERA_TARGET_X] = 0
    $tState[$CAMERA_TARGET_Y] = 0
    $tState[$CAMERA_WORLD_WIDTH] = 1024
    $tState[$CAMERA_WORLD_HEIGHT] = 576
    $tState[$CAMERA_INTRO_TIMER] = TimerInit()
    $tState[$CAMERA_MANUAL_OFFSET_X] = 0
    $tState[$CAMERA_MANUAL_OFFSET_Y] = 0

    Return $tState
EndFunc

Func Room_FormatRemainingTime()
    Local $iRemaining = StaffRoom_GetRemainingSeconds()
    Local $iHours = Int($iRemaining / 3600)
    Local $iMinutes = Int(Mod($iRemaining, 3600) / 60)
    Local $iSeconds = Mod($iRemaining, 60)
    Return StringFormat("%02d:%02d:%02d", $iHours, $iMinutes, $iSeconds)
EndFunc

Func Game_Init()
    ; Francais d'abord, pour les messages d'erreur du demarrage ; la langue du
    ; joueur est posee des que la sauvegarde est ouverte (issue #1415).
    L10n_Init($L10N_DEFAULT_LOCALE)
    _GDIPlus_Startup()
    Game_SetTimerPrecision(True)
    State_Init()
    If Not Game_EnsureUserDataDir() Then
        Game_FatalStartupError("Impossible de creer le dossier des donnees du joueur : " & Game_UserDataDir())
    EndIf
    ; Journal (#1092) : ouvert des que le dossier des donnees existe, avant la
    ; sauvegarde, pour en tracer l'ouverture. Un echec n'arrete pas le jeu.
    Log_Open(Game_UserDataPath($GAME_LOGS_DIR_NAME))
    Game_LogSessionHeader()
    Game_OpenSave(Game_UserDataPath($GAME_SAVE_FILE_NAME))
    ; Langue du joueur, et donnees de reference traduites avant que les
    ; definitions ci-dessous ne les lisent (issue #1415).
    Language_InitAtStartup()
    If Not Items_LoadDefinitions() Then
        Game_FatalStartupError("Aucun objet n'a ete charge depuis la base.")
    EndIf
    If Not CollectionItems_LoadDefinitions() Then
        Game_FatalStartupError("Aucun objet de collection n'a ete charge depuis la base.")
    EndIf
    ; Collection du joueur (US #745) : une collection vide est normale en debut
    ; de partie, l'echec de lecture n'est donc pas fatal.
    CollectionItems_LoadUnlocked()
    Valeurs_LoadDefinitions()
    ; Chapeaux de Noel de l'encart « Chapeaux » (issue #1268).
    XmasHats_LoadDefinitions()
    ; Frames, couleurs et paliers de la personnalisation de l'appartement (issue #1378).
    HomeUnlocks_LoadDefinitions()
    ; Collegues du classement « professeur du mois » (issue #1264).
    Ranking_LoadDefinitions()
    ; Modeles de fils et astuces du forum de l'ecole (issue #1265).
    Forum_LoadDefinitions()
    ; Table de progression prechargee comme les autres modeles (issue #737) :
    ; elle etait le dernier a interroger SQLite a la lecture, jusqu'a deux
    ; requetes par frame au survol de la barre d'XP.
    Progression_LoadDefinitions()
    Assistants_LoadDefinitions()
    Skills_LoadCache()
    State_LoadDefinitions($g_hSaveDb)
    State_LoadEffects($g_hSaveDb)
    StateTurn_LoadRules($g_hSaveDb)
    StateLinks_LoadPoseRemoves($g_hSaveDb)
    Data_LoadReferenceData()
    Game_CreateWindow()
    Render_CreateTargets()
    ; Fenetre agrandie a l'affichage : le buffer prend sa taille des l'ecran de
    ; chargement (issue #1338).
    WindowZoom_ApplyPendingLayout()
    Game_ShowLoadingScreen()
    ; Moteur de particules (US #787) : sa planche de sprites et ses polices
    ; privees sont chargees ici, derriere l'ecran de chargement, plutot qu'a la
    ; volee sur le premier effet.
    Gfx_Startup()
    Render_LoadAssets()
    Render_PrewarmHudEffectCaches()
    Render_PrewarmTeacherGlowCache()
    If Save_LoadGame() Then
        Game_FinalizeLoadedState()
    EndIf
    ; Si des offres sont presentes en base sans mission active, on les recharge
    ; toujours : l'ecran de choix de mission rouvre a l'identique (meme pool deja
    ; tire), y compris quand on avait quitte le jeu sur ce choix depuis le hub
    ; maison. On ne GENERE un nouveau pool que hors du hub maison : au hub
    ; post-mission, l'absence d'offres sauvegardees signifie que le joueur n'a
    ; pas encore clique « Nouvelle mission » et doit donc rester dans le hub.
    If Not Mission_HasActive() Then
        If Not Save_LoadMissionOffers() And Not Scene_IsHome() Then
            Mission_GenerateDefaultOffers()
            Save_SaveMissionOffers()
        EndIf
    EndIf
    MissionEnd_RestoreFromState()
    ; Filet du garde-fou de fin de cours (US #881), pour les sauvegardes ou
    ; Game_Shutdown n'a pas pu solder la cause en attente (crash, kill du
    ; processus) ou qui ont ete ecrites avant ce correctif : classe finie mais
    ; aucune cause persistee. Apres MissionEnd_RestoreFromState, qui a la
    ; priorite sur un bilan deja persiste.
    MissionEnd_EnsureCourseEndedOnLoad()
    Hud_SyncDisplayedResources()

    $g_tCamera[$CAMERA_X] = 270
    $g_tCamera[$CAMERA_Y] = 90
    $g_tCamera[$CAMERA_INTRO_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FRAME_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FPS_TIMER] = TimerInit()
    Render_RebuildStaticScene()
    Sound_Init()
EndFunc

Func Game_FatalStartupError($sMessage)
    ; Journalise avant la MsgBox : le joueur peut tuer le processus sans la fermer.
    Log_Error("Arret au demarrage : " & $sMessage)
    MsgBox(16, $GAME_TITLE, $sMessage)
    Save_Shutdown()
    _GDIPlus_Shutdown()
    Game_SetTimerPrecision(False)
    Log_Close()
    ; Message sur la sortie d'erreur et code non nul : le launcher le capte et
    ; propose un rapport de crash (issue #1095).
    ConsoleWriteError($sMessage & @CRLF)
    Exit 1
EndFunc

; En-tete de session du journal (#1092) : de quoi situer un bug report.
Func Game_LogSessionHeader()
    Log_Info($GAME_TITLE & " " & $GAME_VERSION & ($GAME_IS_RELEASE ? "" : " (dev)") & _
            ", AutoIt " & @AutoItVersion & (@AutoItX64 ? " x64" : " x86"))
    Log_Info("Windows " & @OSVersion & " build " & @OSBuild & " " & @OSArch & ", langue " & @OSLang & _
            ", ecran " & @DesktopWidth & "x" & @DesktopHeight)
EndFunc

; Ouvre la sauvegarde et traite chaque issue de Save_Init (issue #1089). Les
; refus arrivent avant la creation de la fenetre : message en MsgBox, pas en
; ErrorOverlay. Une sauvegarde non versionnee (anterieure a la 1re release) est
; archivee en savegame.v0.bak apres avertissement, puis une partie neuve commence.
; Une sauvegarde modifiee hors du jeu (release seulement, issue #1411) est
; refusee : le joueur choisit une partie neuve (ancienne archivee en
; savegame.modified.bak) ou de quitter.
Func Game_OpenSave($sSavePath)
    Local $iStatus = Save_Init($sSavePath, $GAME_IS_RELEASE)
    If $iStatus = $SAVE_OPEN_UNVERSIONED Then
        Log_Warn("Sauvegarde non versionnee : archivee en " & Log_FileName(Save_GetBackupPath($sSavePath, 0)) & ", nouvelle partie")
        MsgBox(48, $GAME_TITLE, L10n_Get("SaveUnversionedReset"))
        $iStatus = Save_ArchiveAndRecreate($sSavePath, 0)
    ElseIf $iStatus = $SAVE_OPEN_TAMPERED Then
        ; 4 = Oui / Non, 48 = avertissement ; 6 = Oui.
        If MsgBox(4 + 48, $GAME_TITLE, L10n_Get("SaveTamperedReset")) <> 6 Then
            Log_Warn("Sauvegarde modifiee hors du jeu : le joueur quitte")
            ; Sortie volontaire, sans erreur : code 0, pas de rapport de crash.
            Save_Shutdown()
            _GDIPlus_Shutdown()
            Game_SetTimerPrecision(False)
            Log_Close()
            Exit 0
        EndIf
        Log_Warn("Sauvegarde modifiee hors du jeu : archivee en " & Log_FileName(Save_GetTamperedBackupPath($sSavePath)) & ", nouvelle partie")
        $iStatus = Save_ArchiveToAndRecreate($sSavePath, Save_GetTamperedBackupPath($sSavePath))
    EndIf

    Switch $iStatus
        Case $SAVE_OPEN_OK
            Log_Info("Sauvegarde ouverte, schema v" & $SAVE_SCHEMA_VERSION)
            ; Statistiques de carriere relues, horloge du temps de jeu demarree
            ; (issue #1317).
            CareerStats_Load()
            ; Qualite reduite (issue #1297) : reglage applicatif, relu meme sans
            ; partie en cours.
            Quality_LoadFromDb()
            Return
        Case $SAVE_OPEN_TOO_NEW
            Game_FatalStartupError(L10n_Get("SaveErrorTooNew"))
        Case $SAVE_OPEN_MIGRATION_FAILED
            Game_FatalStartupError(L10n_Get("SaveErrorMigrationFailed"))
        Case Else
            Game_FatalStartupError(L10n_Get("SaveErrorOpenFailed"))
    EndSwitch
EndFunc

Func Game_FinalizeLoadedState()
    Scene_InvalidateTableLayoutCache()
    Scene_RefreshStudentSeatWorldPositions()
    Student_BuildTintLayers()
    If Scene_IsStaffRoom() Then
        Local $bGoToClassUsed = $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED]
        Local $iStaffRoomTurnElapsed = Int($g_tScene[$SCENE_TURN_ELAPSED])
        Scene_ApplyStaffRoomLayout($g_tScene)
        $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = $bGoToClassUsed
        $g_tScene[$SCENE_TURN_ELAPSED] = $iStaffRoomTurnElapsed
    ElseIf Scene_IsHome() Then
        Local $bGoToClassUsed = $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED]
        Local $iHomeTurnElapsed = Int($g_tScene[$SCENE_TURN_ELAPSED])
        Local $fHomeProfX = $g_tScene[$SCENE_PROF_X]
        Local $fHomeProfY = $g_tScene[$SCENE_PROF_Y]
        ; Save chargee directement en home : menu de deco referme (issue #371).
        HomeDecoMenu_Reset()
        Scene_ApplyHomeLayout($g_tScene)
        $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = $bGoToClassUsed
        $g_tScene[$SCENE_TURN_ELAPSED] = $iHomeTurnElapsed
        $g_tScene[$SCENE_PROF_X] = $fHomeProfX
        $g_tScene[$SCENE_PROF_Y] = $fHomeProfY
    Else
        ; Save chargee directement en classe : Scene_SetActiveScene n'est pas
        ; appele, on derive donc ici la salle depuis la matiere (issue #628).
        ; $SCENE_ACTIVE_CLASSROOM n'est pas persiste (defaut 0 = salle 1) : sans
        ; ce realignement, James, les eleves et l'assistant reapparaissent en
        ; salle 1 au lieu de la salle de la matiere. On re-applique le layout de
        ; la bonne salle puis on rafraichit tables et places (le rafraichissement
        ; plus haut portait encore sur la salle 0).
        If Mission_HasActive() Then
            $g_tScene[$SCENE_ACTIVE_CLASSROOM] = Mission_GetCourseClassroomIndex()
            Scene_ApplySchoolLayout($g_tScene, $g_tScene[$SCENE_ACTIVE_CLASSROOM])
            Scene_InvalidateTableLayoutCache()
            Scene_RefreshStudentSeatWorldPositions()
        EndIf
        If Not CourseAssistant_HasActiveAssistant() And $g_iStaffRoomSelectedAssistant >= 0 Then
            CourseAssistant_ActivateSelectedAssistant()
        EndIf
        ; Demarrage direct en classe (save chargee) : Scene_SetActiveScene n'est
        ; pas appele, on arme donc ici le passage de bus du cours (issue #309)
        ; et les cadences des acteurs de rue (issue #1021).
        Bus_ResetForCourse()
        StreetActor_ResetAll()
        JamesScooter_Reset()
        Scene_PrepareCourseRoomDecor()
        ; Cours de l'apres-midi repris d'une sauvegarde : la scene reste teintee
        ; (issue #1199).
        AfternoonTint_Set(Mission_HasActive() And Not Mission_IsMorningCourse())
        ; Partie chargee en classe : James regarde a gauche, de face (issue #1179).
        $g_tScene[$SCENE_PROF_FLIP_X] = True
        $g_tScene[$SCENE_PROF_FACING_BACK] = False
    EndIf
    Skills_EnsureTeacherState()
    ; Partie chargee : James fatigue s'il se retrouve a la maison, comme a toute
    ; arrivee (issue #1153 ; l'etat n'est pas sauvegarde).
    TeacherTired_OnSceneEnter($g_tScene[$SCENE_ACTIVE_TYPE])
    ; Salle active definitive : l'objet au sol est repositionne dessus, ou
    ; abandonne si sa place n'existe pas dans cette salle.
    ClassroomObject_FinalizeLoadedState()
    ; Main levee / echange relus : abandonnes si la sauvegarde n'est pas en classe.
    RaiseHand_FinalizeLoadedState()
    ; Alertes de jeu deja dues avant la sauvegarde : consommees (issue #1291).
    GameTip_OnCourseLoaded()
EndFunc

Func Game_CreateWindow()
    ; Fenetre redimensionnable et agrandissable (issue #1338).
    Local $iStyle = BitOR($GUI_SS_DEFAULT_GUI, $WS_SIZEBOX, $WS_MAXIMIZEBOX)
    $g_tEngine[$ENGINE_GUI] = GUICreate($GAME_TITLE, $g_tEngine[$ENGINE_WINDOW_WIDTH], $g_tEngine[$ENGINE_WINDOW_HEIGHT], Default, ($g_tEngine[$ENGINE_WINDOW_HEIGHT] < @DesktopHeight ? Default : -26), $iStyle)
    GUISetOnEvent($GUI_EVENT_CLOSE, Game_Stop, $g_tEngine[$ENGINE_GUI])
    GUISetBkColor(0x111116, $g_tEngine[$ENGINE_GUI])
    GUIRegisterMsg($WM_ERASEBKGND, Game_WMEraseBkgnd)
    GUIRegisterMsg($WM_MOUSEWHEEL, Game_WMMouseWheel)
    WindowZoom_RegisterMessages()
    ; Zoom, position et taille retenus, avant l'affichage.
    WindowZoom_Init()
    WindowZoom_Show()
EndFunc

Func Game_ShowLoadingScreen()
    If $g_tEngine[$ENGINE_GUI] = 0 Then
        Return
    EndIf

    ; Fond : meme violet que les fondus de scene.
    If $g_tEngine[$ENGINE_LOGICAL_GFX] = 0 Then
        GUISetBkColor($FADE_COLOR, $g_tEngine[$ENGINE_GUI])
        Return
    EndIf

    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    Local $hBrush = Render_CreateSolidBrush(BitOR(0xFF000000, $FADE_COLOR))
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $iWidth, $iHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    ; Texte en police big (issue #1100), deja chargee par Render_CreateTargets.
    ; Centre sur les deux axes par le format, dans un cadre couvrant l'ecran :
    ; aucune mesure necessaire.
    Local $hFormat = _GDIPlus_StringFormatCreate()
    _GDIPlus_StringFormatSetAlign($hFormat, 1)
    _GDIPlus_StringFormatSetLineAlign($hFormat, 1)
    Local $tLayout = _GDIPlus_RectFCreate(0, 0, $iWidth, $iHeight)
    Local $hTextBrush = Render_CreateSolidBrush($COLOR_WHITE)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, L10n_Get("Loading"), Render_GetBigFont($LOADING_TEXT_FONT_LEVEL), _
            $tLayout, $hFormat, $hTextBrush)
    _GDIPlus_BrushDispose($hTextBrush)
    _GDIPlus_StringFormatDispose($hFormat)

    Render_Present()
EndFunc

Func Render_CreateTargets()
    $g_tEngine[$ENGINE_PRESENT_DC] = _WinAPI_GetDC($g_tEngine[$ENGINE_GUI])
    If $g_tEngine[$ENGINE_PRESENT_DC] <> 0 Then
        $g_tEngine[$ENGINE_PRESENT_MEM_DC] = _WinAPI_CreateCompatibleDC($g_tEngine[$ENGINE_PRESENT_DC])
        If $g_tEngine[$ENGINE_PRESENT_MEM_DC] <> 0 Then
            Render_CreateLogicalTarget()
            _WinAPI_SetStretchBltMode($g_tEngine[$ENGINE_PRESENT_DC], $COLORONCOLOR)
        EndIf
    EndIf
    ; Les calques de scene ci-dessous naissent a la taille logique DE BASE, et non
    ; a celle de la fenetre (issue #1338) : ils ne servent qu'a la vue de jeu, de
    ; taille fixe, et ne sont pas refaits quand la fenetre change de taille.
    $g_tEngine[$ENGINE_STATIC_BITMAP] = _GDIPlus_BitmapCreateFromGraphics($GAME_BASE_WIDTH, $GAME_BASE_LOGICAL_HEIGHT, $g_tEngine[$ENGINE_LOGICAL_GFX])
    $g_tEngine[$ENGINE_STATIC_GFX] = _GDIPlus_ImageGetGraphicsContext($g_tEngine[$ENGINE_STATIC_BITMAP])
    ; Dimensions retenues a l'allocation (issue #1037) : le bitmap statique nait
    ; a la taille logique de base (ecran hors-jeu), pas a celle de la vue de jeu
    ; ou il est blitte. Render_StaticSceneBlitCoversGameView les compare a la vue
    ; pour savoir si le blit la recouvre entierement.
    $g_iStaticSceneBitmapWidth = $GAME_BASE_WIDTH
    $g_iStaticSceneBitmapHeight = $GAME_BASE_LOGICAL_HEIGHT
    ; Ces trois calques ne posent que 3 modes (ni hint de texte ni Clear) : seule
    ; l'allocation passe par le helper, les modes restent explicites plus bas.
    $g_hSchoolForegroundBitmap = Render_CreateOffscreenBitmap($GAME_BASE_WIDTH, $GAME_BASE_LOGICAL_HEIGHT, $g_hSchoolForegroundGraphics)
    $g_hSchoolStaticMergedBitmap = Render_CreateOffscreenBitmap($GAME_BASE_WIDTH, $GAME_BASE_LOGICAL_HEIGHT, $g_hSchoolStaticMergedGraphics)
    $g_bSchoolStaticMergedReady = False
    $g_hSchoolActiveRoomBitmap = Render_CreateOffscreenBitmap($GAME_BASE_WIDTH, $GAME_BASE_LOGICAL_HEIGHT, $g_hSchoolActiveRoomGraphics)

    If $g_tEngine[$ENGINE_STATIC_GFX] <> 0 Then
        _GDIPlus_GraphicsSetInterpolationMode($g_tEngine[$ENGINE_STATIC_GFX], 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_tEngine[$ENGINE_STATIC_GFX], 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_tEngine[$ENGINE_STATIC_GFX], 0)
        _GDIPlus_GraphicsSetTextRenderingHint($g_tEngine[$ENGINE_STATIC_GFX], $TEXT_RENDER_HINT)
    EndIf
    If $g_hSchoolForegroundGraphics <> 0 Then
        _GDIPlus_GraphicsSetInterpolationMode($g_hSchoolForegroundGraphics, 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_hSchoolForegroundGraphics, 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_hSchoolForegroundGraphics, 0)
    EndIf
    If $g_hSchoolStaticMergedGraphics <> 0 Then
        _GDIPlus_GraphicsSetInterpolationMode($g_hSchoolStaticMergedGraphics, 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_hSchoolStaticMergedGraphics, 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_hSchoolStaticMergedGraphics, 0)
    EndIf
    If $g_hSchoolActiveRoomGraphics <> 0 Then
        _GDIPlus_GraphicsSetInterpolationMode($g_hSchoolActiveRoomGraphics, 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_hSchoolActiveRoomGraphics, 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_hSchoolActiveRoomGraphics, 0)
    EndIf

    Render_CreateGameViewTarget()
    Render_CreateHudCache()
    Render_DisposeRoomChronoTextCache()
    Render_DisposeOffClassTipCache()

    $g_hFontFamily = _GDIPlus_FontFamilyCreate("Arial")
    $g_hBigFontFamily = Render_CreatePrivateFontFamily("assets/fonts/1894_big.ttf", $g_hBigFontCollection, $g_sBigFontInternalName, "big")
    If $g_hBigFontFamily = 0 Then
        $g_hBigFontFamily = _GDIPlus_FontFamilyCreate("Arial")
    EndIf
    $g_hSmallFontFamily = Render_CreatePrivateFontFamily("assets/fonts/1893_small.ttf", $g_hSmallFontCollection, $g_sSmallFontInternalName, "small")
    If $g_hSmallFontFamily = 0 Then
        $g_hSmallFontFamily = _GDIPlus_FontFamilyCreate("Arial")
    EndIf
    $g_hDigitalFontFamily = Render_CreatePrivateFontFamily("assets/fonts/537_DS-Digital.ttf", $g_hDigitalFontCollection, $g_sDigitalFontInternalName, "DS-Digital")
    If $g_hDigitalFontFamily = 0 Then
        $g_hDigitalFontFamily = _GDIPlus_FontFamilyCreate("Arial")
    EndIf
    $g_hStringFormat = _GDIPlus_StringFormatCreate()
    $g_hFadeImageAttributes = _GDIPlus_ImageAttributesCreate()
    $g_hWhiteIconImageAttributes = _GDIPlus_ImageAttributesCreate()
EndFunc

; Buffer logique : DIB section 32bpp selectionnee dans le DC memoire de
; presentation, a la taille logique courante. DIB plutot que DDB : GDI+ dessine
; directement en memoire sans conversion de format, et StretchBlt reste rapide.
Func Render_CreateLogicalTarget()
    If $g_tEngine[$ENGINE_PRESENT_MEM_DC] = 0 Then Return
    $g_tEngine[$ENGINE_LOGICAL_BITMAP] = _WinAPI_CreateDIB($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
    If $g_tEngine[$ENGINE_LOGICAL_BITMAP] = 0 Then Return
    $g_tEngine[$ENGINE_LOGICAL_HBITMAP] = _WinAPI_SelectObject($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_tEngine[$ENGINE_LOGICAL_BITMAP])
    $g_tEngine[$ENGINE_LOGICAL_GFX] = _GDIPlus_GraphicsCreateFromHDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
    If $g_tEngine[$ENGINE_LOGICAL_GFX] <> 0 Then
        _GDIPlus_GraphicsSetInterpolationMode($g_tEngine[$ENGINE_LOGICAL_GFX], 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_tEngine[$ENGINE_LOGICAL_GFX], 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 0)
        _GDIPlus_GraphicsSetTextRenderingHint($g_tEngine[$ENGINE_LOGICAL_GFX], $TEXT_RENDER_HINT)
    EndIf
EndFunc

Func Render_DisposeLogicalTarget()
    If $g_tEngine[$ENGINE_LOGICAL_GFX] <> 0 Then
        _GDIPlus_GraphicsDispose($g_tEngine[$ENGINE_LOGICAL_GFX])
    EndIf
    If $g_tEngine[$ENGINE_LOGICAL_BITMAP] <> 0 Then
        If $g_tEngine[$ENGINE_PRESENT_MEM_DC] <> 0 And $g_tEngine[$ENGINE_LOGICAL_HBITMAP] <> 0 Then
            _WinAPI_SelectObject($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_tEngine[$ENGINE_LOGICAL_HBITMAP])
        EndIf
        _WinAPI_DeleteObject($g_tEngine[$ENGINE_LOGICAL_BITMAP])
    EndIf
    $g_tEngine[$ENGINE_LOGICAL_GFX] = 0
    $g_tEngine[$ENGINE_LOGICAL_BITMAP] = 0
    $g_tEngine[$ENGINE_LOGICAL_HBITMAP] = 0
EndFunc

; Nouvelle taille logique (fenetre redimensionnee ou zoom change, issue #1338) :
; buffer logique refait a la taille, contenu recentre, et tout ce qui gardait
; le buffer precedent oublie (pixels du moteur de particules, popups en fondu,
; UI hors-jeu en cache). Les calques en cache se refont seuls : leur taille ou
; leur cle suit la taille logique.
Func Render_ResizeLogicalTarget($iWidth, $iHeight)
    PopupAnim_Reset()
    Render_DisposeLogicalTarget()
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iWidth
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iHeight
    Render_CreateLogicalTarget()
    Gfx_InvalidateTargetBits()
    RenderOutGameUi_ApplyLayout($iWidth, WindowZoom_GetZoom(), RenderOutGameUi_GetPageKind())
    RenderOutGameUi_RequestRedraw()
EndFunc

Func Render_CreateGameViewTarget()
    Render_DisposeGameViewTarget()

    Local $hGraphics = 0
    $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = Render_CreateOffscreenBitmap($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hGraphics)
    $g_tEngine[$ENGINE_GAME_VIEW_GFX] = $hGraphics
    If $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0 Then
        Return
    EndIf

    ; Pas de Clear ici : la vue de jeu est repeinte en entier a chaque frame.
    Render_ConfigurePixelArtGraphics($hGraphics, False)
EndFunc

Func Render_DisposeGameViewTarget()
    If $g_tEngine[$ENGINE_GAME_VIEW_GFX] <> 0 Then
        _GDIPlus_GraphicsDispose($g_tEngine[$ENGINE_GAME_VIEW_GFX])
    EndIf
    If $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] <> 0 Then
        _GDIPlus_BitmapDispose($g_tEngine[$ENGINE_GAME_VIEW_BITMAP])
    EndIf
    $g_tEngine[$ENGINE_GAME_VIEW_GFX] = 0
    $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0
EndFunc

Func Render_CreateHudCache()
    Render_DisposeHudCache()

    ; Taille logique de base, pas celle de la fenetre (issue #1338) : le HUD vit
    ; dans la vue de jeu, de taille fixe.
    Local $iHudHeight = $GAME_BASE_LOGICAL_HEIGHT - $g_tEngine[$ENGINE_HUD_TOP]
    If $iHudHeight < 1 Then
        Return
    EndIf

    $g_hHudBitmap = Render_CreateOffscreenBitmap($GAME_BASE_WIDTH, $iHudHeight, $g_hHudGraphics)
    If $g_hHudBitmap = 0 Then
        Return
    EndIf

    ; Pas de Clear : le cache est efface a chaque reconstruction de cle.
    Render_ConfigurePixelArtGraphics($g_hHudGraphics, False)
    $g_sHudCacheKey = ""
EndFunc

Func Render_DisposeHudCache()
    If $g_hHudGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hHudGraphics)
    EndIf
    If $g_hHudBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHudBitmap)
    EndIf
    $g_hHudGraphics = 0
    $g_hHudBitmap = 0
    $g_sHudCacheKey = ""
    ; Les deux couches du sablier sont cuites avec le cache (issue #1137).
    Render_DisposeHudSandCrops()
EndFunc

Func Render_InvalidateAllCaches()
    Scene_InvalidateTableLayoutCache()
    Render_DisposeTableGroupCaches()
    Render_DisposeHudCache()
    StudentInfo_Dispose()
    Render_DisposeRoomPlanOtherCorridor1Cache()
    Render_DisposeRoomPlanOtherBackCache()
    Render_DisposeRoomPlanOtherCorridor2Cache()
    Render_DisposeRoomPlanRoom1Cache()
    Render_DisposeRoomPlanRoom2Cache()
    Render_DisposeRoomPlanRoom3Cache()
    Render_DisposeRoomPlanRoom4Cache()
    Render_DisposeActiveRoomMaskedWallCache()
    Render_RebuildStaticScene()
EndFunc

Func Render_DisposeHudEffectCaches()
    For $i = 0 To UBound($g_aHudGrayAssets) - 1
        If $g_aHudGrayAssets[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aHudGrayAssets[$i])
            $g_aHudGrayAssets[$i] = 0
        EndIf
        ; Glows passes par le cache des copies fondues (issue #1077).
        If $g_aSelectableWorldGlowAssets[$i] <> 0 Then
            Render_DisposeGlowBitmap($g_aSelectableWorldGlowAssets[$i])
            $g_aSelectableWorldGlowAssets[$i] = 0
        EndIf
        If $g_aSelectedWorldGlowAssets[$i] <> 0 Then
            Render_DisposeGlowBitmap($g_aSelectedWorldGlowAssets[$i])
            $g_aSelectedWorldGlowAssets[$i] = 0
        EndIf
        If $g_aSkillRouletteBlur[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aSkillRouletteBlur[$i])
            $g_aSkillRouletteBlur[$i] = 0
        EndIf
    Next
    If $g_hHudGlowSoftBitmap <> 0 Then
        Render_DisposeGlowBitmap($g_hHudGlowSoftBitmap)
        $g_hHudGlowSoftBitmap = 0
    EndIf
    If $g_hHudGlowStrongBitmap <> 0 Then
        Render_DisposeGlowBitmap($g_hHudGlowStrongBitmap)
        $g_hHudGlowStrongBitmap = 0
    EndIf
    If $g_hHudSkillAddGlowSoftBitmap <> 0 Then
        Render_DisposeGlowBitmap($g_hHudSkillAddGlowSoftBitmap)
        $g_hHudSkillAddGlowSoftBitmap = 0
    EndIf
    If $g_hHudSkillAddGlowStrongBitmap <> 0 Then
        Render_DisposeGlowBitmap($g_hHudSkillAddGlowStrongBitmap)
        $g_hHudSkillAddGlowStrongBitmap = 0
    EndIf
    If $g_hHudOrangeButtonGlowBitmap <> 0 Then
        Render_DisposeGlowBitmap($g_hHudOrangeButtonGlowBitmap)
        $g_hHudOrangeButtonGlowBitmap = 0
    EndIf
EndFunc

Func Render_LoadAssets()
    $g_aAssets[$ASSET_BG_CLASSROOM_1] = Render_LoadImage("assets/images/classroom/bg_classroom1.png")
    $g_aAssets[$ASSET_BG_CLASSROOM_2] = Render_LoadImage("assets/images/classroom/bg_classroom2.png")
    $g_aAssets[$ASSET_BG_CLASSROOM_3] = Render_LoadImage("assets/images/classroom/bg_classroom3.png")
    $g_aAssets[$ASSET_BG_CLASSROOM_4] = Render_LoadImage("assets/images/classroom/bg_classroom4.png")
    $g_aAssets[$ASSET_WALL_BOTTOM_1] = Render_LoadImage("assets/images/classroom/wall_bottom1.png")
    $g_aAssets[$ASSET_WALL_STREET_1] = Render_LoadImage("assets/images/exterieur/wall_street1.png")
    $g_aAssets[$ASSET_ABRI] = Render_LoadImage("assets/images/exterieur/abri.png")
    $g_aAssets[$ASSET_BUS] = Render_LoadImage("assets/images/bus/bus.png")
    $g_aAssets[$ASSET_BUS_ROUES] = Render_LoadImage("assets/images/bus/bus_roues.png")
    $g_aAssets[$ASSET_BUS_OMBRE] = Render_LoadImage("assets/images/bus/bus_ombre.png")
    $g_aAssets[$ASSET_PASSANT] = Render_LoadImage("assets/images/anim_events/passant_dog/passant.png")
    $g_aAssets[$ASSET_PASSANT_OMBRE] = Render_LoadImage("assets/images/anim_events/passant_dog/passant_ombre.png")
    ; Ombre generique au sol pour les personnages sans ombre dediee (issue #690).
    $g_aAssets[$ASSET_GENERIC_OMBRE] = Render_LoadImage("assets/images/gfx/shadow.png")
    $g_aAssets[$ASSET_CANICHE] = Render_LoadImage("assets/images/anim_events/passant_dog/caniche.png")
    $g_aAssets[$ASSET_CANICHE_LAISSE] = Render_LoadImage("assets/images/anim_events/passant_dog/caniche_laisse.png")
    $g_aAssets[$ASSET_CANICHE_OMBRE] = Render_LoadImage("assets/images/anim_events/passant_dog/caniche-ombre.png")
    $g_aAssets[$ASSET_SKATER] = Render_LoadImage("assets/images/anim_events/skater/skater.png")
    $g_aAssets[$ASSET_SKATER_OMBRE] = Render_LoadImage("assets/images/anim_events/skater/skater_ombre.png")
    $g_aAssets[$ASSET_VOLEUR_OMBRE] = Render_LoadImage("assets/images/anim_events/voleur/voleur_ombre.png")
    $g_aAssets[$ASSET_VOLEUR_SAC] = Render_LoadImage("assets/images/anim_events/voleur/voleur_sac.png")
    $g_aAssets[$ASSET_MOTO] = Render_LoadImage("assets/images/anim_events/moto/moto.png")
    $g_aAssets[$ASSET_MOTO_ROUES] = Render_LoadImage("assets/images/anim_events/moto/moto_roues.png")
    $g_aAssets[$ASSET_JAMES_SCOOTER] = Render_LoadImage("assets/images/james/james_scooter.png")
    $g_aAssets[$ASSET_JAMES_SCOOTER_ROUES] = Render_LoadImage("assets/images/james/james_scooter_roues.png")
    $g_aAssets[$ASSET_JAMES_SCOOTER_SHADOW] = Render_LoadImage("assets/images/james/james_scooter_shadow.png")
    $g_aAssets[$ASSET_VIEUX_TETE] = Render_LoadImage("assets/images/anim_events/vieux/vieux-tete.png")
    ; Feuille du prof de couloir (grille 26x37, cf. CorridorProf.au3) : chargee
    ; ici comme les autres anim_events (issue #772).
    $g_aAssets[$ASSET_CORRIDOR_PROF] = Render_LoadImage("assets/images/anim_events/prof/prof.png")
    ; Livreur de packs d'objets (US #830) : feuille de corps 26x37, tete/yeux/colis
    ; en fichiers separes poses par-dessus (cf. Livreur.au3).
    $g_aAssets[$ASSET_LIVREUR] = Render_LoadImage("assets/images/anim_events/livreur/livreur.png")
    $g_aAssets[$ASSET_LIVREUR_TETE] = Render_LoadImage("assets/images/anim_events/livreur/livreur-tete.png")
    $g_aAssets[$ASSET_LIVREUR_TETE_BACK] = Render_LoadImage("assets/images/anim_events/livreur/livreur-teteback.png")
    $g_aAssets[$ASSET_LIVREUR_YEUX] = Render_LoadImage("assets/images/anim_events/livreur/livreur-yeux.png")
    $g_aAssets[$ASSET_LIVREUR_COLI] = Render_LoadImage("assets/images/anim_events/livreur/coli.png")
    $g_aAssets[$ASSET_MEDIC] = Render_LoadImage("assets/images/anim_events/infirmiere/infirmiere.png")
    $g_aAssets[$ASSET_FEU_ROUGE] = Render_LoadImage("assets/images/exterieur/feu-rouge.png")
    $g_aAssets[$ASSET_BG_STREET_1] = Render_LoadImage("assets/images/exterieur/BG_street1.png")
    $g_aAssets[$ASSET_BG_STREET_3] = Render_LoadImage("assets/images/exterieur/bg_street3.png")
    $g_aAssets[$ASSET_BG_STREET_4] = Render_LoadImage("assets/images/exterieur/BG_street4.png")
    $g_aAssets[$ASSET_SOLEIL_1] = Render_LoadImage("assets/images/classroom/soleil-1.png")
    $g_aAssets[$ASSET_SOLEIL_3] = Render_LoadImage("assets/images/classroom/soleil-3.png")
    $g_aAssets[$ASSET_WALL_BOTTOM_2] = Render_LoadImage("assets/images/classroom/wall_bottom2.png")
    $g_aAssets[$ASSET_WALL_BOTTOM_3] = Render_LoadImage("assets/images/classroom/wall_bottom3.png")
    $g_aAssets[$ASSET_AGENT] = Render_LoadImage("assets/images/exterieur/agent.png")
    $g_aAssets[$ASSET_SECRETARIAT] = Render_LoadImage("assets/images/other_rooms/secretariat2.png")
    $g_aAssets[$ASSET_WALL_STREET_2] = Render_LoadImage("assets/images/exterieur/wall_street2.png")
    $g_aAssets[$ASSET_WALL_STREET_3] = Render_LoadImage("assets/images/exterieur/wall_street3.png")
    $g_aAssets[$ASSET_RECRE] = Render_LoadImage("assets/images/other_rooms/récré.png")
    $g_aAssets[$ASSET_WALL_CLASSROOM_0] = Render_LoadImage("assets/images/classroom/mur-salle-0.png")
    $g_aAssets[$ASSET_WALL_CLASSROOM_2] = Render_LoadImage("assets/images/classroom/mur-salle-2.png")
    $g_aAssets[$ASSET_WALLPART_0] = Render_LoadImage("assets/images/classroom/wall_door/mursolo.png")
    $g_aAssets[$ASSET_WALLPART_1] = Render_LoadImage("assets/images/classroom/wall_door/mursolo_close.png")
    $g_aAssets[$ASSET_WALLPART_2] = Render_LoadImage("assets/images/classroom/wall_door/mursolo_fenetre.png")
    $g_aAssets[$ASSET_WALLPART_3] = Render_LoadImage("assets/images/classroom/wall_door/mursolo_open.png")
    $g_aAssets[$ASSET_WALLPART_4] = Render_LoadImage("assets/images/classroom/wall_door/mursolo_rupteur.png")
    $g_aAssets[$ASSET_WALLPART_5] = Render_LoadImage("assets/images/classroom/wall_door/mursolo_scratch.png")
    $g_aAssets[$ASSET_WALLPART_6] = Render_LoadImage("assets/images/classroom/wall_door/mursolo_corridor.png")
    $g_aAssets[$ASSET_WALLPART_7] = Render_LoadImage("assets/images/classroom/wall_door/mursolo_angle.png")
    $g_aAssets[$ASSET_DOOR_CLOSE_1] = Render_LoadImage("assets/images/classroom/door_close1.png")
    If $g_aAssets[$ASSET_DOOR_CLOSE_1] <> 0 Then
        $g_aAssets[$ASSET_DOOR_CLOSE_1_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DOOR_CLOSE_1], Render_GetAssetWidth($ASSET_DOOR_CLOSE_1), Render_GetAssetHeight($ASSET_DOOR_CLOSE_1))
    EndIf
    $g_aAssets[$ASSET_DOOR_CLOSE_2] = Render_LoadImage("assets/images/classroom/door_close2.png")
    If $g_aAssets[$ASSET_DOOR_CLOSE_2] <> 0 Then
        $g_aAssets[$ASSET_DOOR_CLOSE_2_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DOOR_CLOSE_2], Render_GetAssetWidth($ASSET_DOOR_CLOSE_2), Render_GetAssetHeight($ASSET_DOOR_CLOSE_2))
    EndIf
    $g_aAssets[$ASSET_DOOR_OPEN_2] = Render_LoadImage("assets/images/classroom/door_open2.png")
    If $g_aAssets[$ASSET_DOOR_OPEN_2] <> 0 Then
        $g_aAssets[$ASSET_DOOR_OPEN_2_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DOOR_OPEN_2], Render_GetAssetWidth($ASSET_DOOR_OPEN_2), Render_GetAssetHeight($ASSET_DOOR_OPEN_2))
    EndIf
    ; Sprite "bonjour" affiche a l'arrivee en classe quand James dit T_GoodMorning
    ; (issue #652) : seule image du jeu choisie selon la langue active. Depuis la
    ; vendorisation du moteur de particules (US #787) elle vit dans le dossier de
    ; sprites partage avec lui ($CFG_SPRITE_DIR), qui sert la meme banniere a son
    ; effet « hello ».
    $g_aAssets[$ASSET_GOOD_MORNING] = Render_LoadImage("assets/images/gfx/bonjour-" & StringUpper(L10n_Locale()) & ".png")
    $g_aAssets[$ASSET_SALLE_PROF] = Render_LoadImage("assets/images/teachers_room/salle-prof2.png")
    $g_aAssets[$ASSET_MUR_SALLE_PROF] = Render_LoadImage("assets/images/teachers_room/murs-prof2.png")
    $g_aAssets[$ASSET_EARTH] = Render_LoadImage("assets/images/teachers_room/earth.png")
    $g_aAssets[$ASSET_HORLOGE] = Render_LoadImage("assets/images/teachers_room/horloge.png")
    $g_aAssets[$ASSET_DOSSIER_METAL] = Render_LoadImage("assets/images/teachers_room/dossier-metal.png")
    If $g_aAssets[$ASSET_DOSSIER_METAL] <> 0 Then
        $g_aAssets[$ASSET_DOSSIER_METAL_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DOSSIER_METAL], Render_GetAssetWidth($ASSET_DOSSIER_METAL), Render_GetAssetHeight($ASSET_DOSSIER_METAL))
    EndIf
    $g_aAssets[$ASSET_CHAISE_PROF] = Render_LoadImage("assets/images/teachers_room/chaise_prof.png")
    $g_aAssets[$ASSET_MACHINE_CAFE] = Render_LoadImage("assets/images/teachers_room/machine-a-café.png")
    $g_aAssets[$ASSET_TABLE_REU] = Render_LoadImage("assets/images/teachers_room/table-réu2.png")
    $g_aAssets[$ASSET_BN] = Render_LoadImage("assets/images/teachers_room/BN.png")
    $g_aAssets[$ASSET_CHAISE_METAL] = Render_LoadImage("assets/images/teachers_room/chaiseb1.png")
    If $g_aAssets[$ASSET_CHAISE_METAL] <> 0 Then
        $g_aAssets[$ASSET_CHAISE_METAL_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_CHAISE_METAL], Render_GetAssetWidth($ASSET_CHAISE_METAL), Render_GetAssetHeight($ASSET_CHAISE_METAL))
    EndIf
    $g_aAssets[$ASSET_CANAPE2] = Render_LoadImage("assets/images/home/canape2.png")
    $g_aAssets[$ASSET_CANAPE3] = Render_LoadImage("assets/images/home/canape3.png")
    If $g_aAssets[$ASSET_CANAPE3] <> 0 Then
        $g_aAssets[$ASSET_CANAPE3_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_CANAPE3], Render_GetAssetWidth($ASSET_CANAPE3), Render_GetAssetHeight($ASSET_CANAPE3))
    EndIf
    $g_aAssets[$ASSET_HOME_ORDI] = Render_LoadImage("assets/images/home/appart-ordi.png")
    $g_aAssets[$ASSET_HOME_VALEUR_EMPTY] = Render_LoadImage("assets/images/home/valeur_empty.png")
    If $g_aAssets[$ASSET_HOME_VALEUR_EMPTY] <> 0 Then
        $g_aAssets[$ASSET_HOME_VALEUR_EMPTY_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_HOME_VALEUR_EMPTY], Render_GetAssetWidth($ASSET_HOME_VALEUR_EMPTY), Render_GetAssetHeight($ASSET_HOME_VALEUR_EMPTY))
    EndIf
    $g_aAssets[$ASSET_HOME_VALEUR] = Render_LoadImage("assets/images/home/valeur.png")
    If $g_aAssets[$ASSET_HOME_VALEUR] <> 0 Then
        $g_aAssets[$ASSET_HOME_VALEUR_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_HOME_VALEUR], Render_GetAssetWidth($ASSET_HOME_VALEUR), Render_GetAssetHeight($ASSET_HOME_VALEUR))
    EndIf

    ; Tableaux "valeurs du passe" affiches en plein cadre au clic (issue #429).
    $g_aAssets[$ASSET_HOME_TABLEAU_CADRE] = Render_LoadImage("assets/images/home/tableaux/cadre.png")
    $g_aAssets[$ASSET_HOME_TABLEAU_1] = Render_LoadImage("assets/images/home/tableaux/01_norray_cboy_19012012.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_2] = Render_LoadImage("assets/images/home/tableaux/02_norroy_cptain_17409845.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_3] = Render_LoadImage("assets/images/home/tableaux/03_nauret_temp_148298165.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_4] = Render_LoadImage("assets/images/home/tableaux/04_norius_temp_5269191.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_5] = Render_LoadImage("assets/images/home/tableaux/05_noris_70006981.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_6] = Render_LoadImage("assets/images/home/tableaux/06_naruhatl_12000984.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_7] = Render_LoadImage("assets/images/home/tableaux/07_noruk_65M81651.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_8] = Render_LoadImage("assets/images/home/tableaux/08_norray_1997657844.jpg")
    $g_aAssets[$ASSET_HOME_TABLEAU_9] = Render_LoadImage("assets/images/home/tableaux/09_seleste.png")

    $g_aAssets[$ASSET_HOME_APPART_BAIGNOIRE_0] = Render_LoadImage("assets/images/home/appart-baignoire0.png")
    $g_aAssets[$ASSET_HOME_APPART_BAIGNOIRE_1] = Render_LoadImage("assets/images/home/appart-baignoire1.png")
    $g_aAssets[$ASSET_HOME_APPART_BAIGNOIRE_2] = Render_LoadImage("assets/images/home/appart-baignoire2.png")
    $g_aAssets[$ASSET_HOME_APPART_GROUND_0] = Render_LoadImage("assets/images/home/appart-ground0.png")
    $g_aAssets[$ASSET_HOME_APPART_GROUND_1] = Render_LoadImage("assets/images/home/appart-ground1.png")
    $g_aAssets[$ASSET_HOME_APPART_GROUND_2] = Render_LoadImage("assets/images/home/appart-ground2.png")
    $g_aAssets[$ASSET_HOME_APPART_GROUND_3] = Render_LoadImage("assets/images/home/appart-ground3.png")
    $g_aAssets[$ASSET_HOME_APPART_LAVABO_0] = Render_LoadImage("assets/images/home/appart-lavabo0.png")
    $g_aAssets[$ASSET_HOME_APPART_LAVABO_1] = Render_LoadImage("assets/images/home/appart-lavabo1.png")
    $g_aAssets[$ASSET_HOME_SDB_MUR_0] = Render_LoadImage("assets/images/home/sdb-mur0.png")
    $g_aAssets[$ASSET_HOME_SDB_MUR_1] = Render_LoadImage("assets/images/home/sdb-mur1.png")
    $g_aAssets[$ASSET_HOME_MUR_FOND_0] = Render_LoadImage("assets/images/home/appart-mur-fond0.png")
    $g_aAssets[$ASSET_HOME_MUR_FOND_1] = Render_LoadImage("assets/images/home/appart-mur-fond1.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_0] = Render_LoadImage("assets/images/home/appart-wallpaper0.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_1] = Render_LoadImage("assets/images/home/appart-wallpaper1.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_2] = Render_LoadImage("assets/images/home/appart-wallpaper2.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_3] = Render_LoadImage("assets/images/home/appart-wallpaper3.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_4] = Render_LoadImage("assets/images/home/appart-wallpaper4.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_5] = Render_LoadImage("assets/images/home/appart-wallpaper5.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_6] = Render_LoadImage("assets/images/home/appart-wallpaper6.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_7] = Render_LoadImage("assets/images/home/appart-wallpaper7.png")
    ; Frame 3 du mur de la chambre (platre peint, teintable) de l'original (issue #1378).
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_PEINT] = Render_LoadImage("assets/images/home/appart-wallpaper-peint.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_ALT_1] = Render_LoadImage("assets/images/home/appart_wallapaer1.png")
    $g_aAssets[$ASSET_HOME_APPART_WALLPAPER_ALT_2] = Render_LoadImage("assets/images/home/appart_wallapaer2.png")
    $g_aAssets[$ASSET_HOME_SDB_MUR_EXT_0] = Render_LoadImage("assets/images/home/sdb-mur-ext0.png")
    $g_aAssets[$ASSET_HOME_SDB_MUR_EXT_1] = Render_LoadImage("assets/images/home/sdb-mur-ext1.png")
    $g_aAssets[$ASSET_HOME_SDB_GROUND_0] = Render_LoadImage("assets/images/home/sdb-ground0.png")
    $g_aAssets[$ASSET_HOME_SDB_GROUND_1] = Render_LoadImage("assets/images/home/sdb-ground1.png")
    $g_aAssets[$ASSET_HOME_SDB_GROUND_2] = Render_LoadImage("assets/images/home/sdb-ground2.png")
    $g_aAssets[$ASSET_HOME_WC_0] = Render_LoadImage("assets/images/home/wc0.png")
    $g_aAssets[$ASSET_HOME_WC_1] = Render_LoadImage("assets/images/home/wc1.png")
    $g_aAssets[$ASSET_HOME_WC_2] = Render_LoadImage("assets/images/home/wc2.png")
    $g_aAssets[$ASSET_HOME_PORTE] = Render_LoadImage("assets/images/home/appart-porte.png")
    $g_aAssets[$ASSET_HOME_ENCADREMENT_PORTE] = Render_LoadImage("assets/images/home/appart-encadrement-porte.png")
    $g_aAssets[$ASSET_HOME_CANAPE_0] = Render_LoadImage("assets/images/home/canape0.png")
    $g_aAssets[$ASSET_HOME_CANAPE_1] = Render_LoadImage("assets/images/home/canape1.png")
    $g_aAssets[$ASSET_HOME_CANAPE_2] = Render_LoadImage("assets/images/home/canape2.png")
    $g_aAssets[$ASSET_HOME_CANAP_SUPER] = Render_LoadImage("assets/images/home/canap-super.png")
    $g_aAssets[$ASSET_HOME_LIT_0] = Render_LoadImage("assets/images/home/lit0.png")
    $g_aAssets[$ASSET_HOME_LIT_1] = Render_LoadImage("assets/images/home/lit1.png")
    $g_aAssets[$ASSET_HOME_LIT_2] = Render_LoadImage("assets/images/home/lit2.png")
    $g_aAssets[$ASSET_HOME_LIT_3] = Render_LoadImage("assets/images/home/lit3.png")
    $g_aAssets[$ASSET_HOME_LIT_4] = Render_LoadImage("assets/images/home/lit4.png")
    $g_aAssets[$ASSET_HOME_LIT_5] = Render_LoadImage("assets/images/home/lit5.png")
    $g_aAssets[$ASSET_HOME_TABLE_BASSE_0] = Render_LoadImage("assets/images/home/table-basse0.png")
    $g_aAssets[$ASSET_HOME_TABLE_BASSE_1] = Render_LoadImage("assets/images/home/table-basse1.png")
    $g_aAssets[$ASSET_HOME_TABLE_BASSE_2] = Render_LoadImage("assets/images/home/table-basse2.png")
    $g_aAssets[$ASSET_HOME_TABLE_BASSE_3] = Render_LoadImage("assets/images/home/table-basse3.png")
    $g_aAssets[$ASSET_HOME_TABLE_CHEVET] = Render_LoadImage("assets/images/home/table-chevet.png")
    ; Trophee de la fete (issue #1367), pose sur la table basse.
    $g_aAssets[$ASSET_HOME_TROPHY] = Render_LoadImage("assets/images/home/trophée.png")
    $g_aAssets[$ASSET_ASSIST_DWAYNE] = Render_LoadImage("assets/images/assistants/assist_dwayne.png")
    $g_aAssets[$ASSET_ASSIST_EDDY] = Render_LoadImage("assets/images/assistants/assist_eddy.png")
    $g_aAssets[$ASSET_ASSIST_MUZOT] = Render_LoadImage("assets/images/assistants/assist_muzot.png")
    $g_aAssets[$ASSET_ASSIST_NUKE] = Render_LoadImage("assets/images/assistants/assist_nuke.png")
    $g_aAssets[$ASSET_ASSIST_PEGGY] = Render_LoadImage("assets/images/assistants/assist_peggy.png")
    $g_aAssets[$ASSET_ASSIST_SHERLOCK] = Render_LoadImage("assets/images/assistants/assist_sherlock.png")
    $g_aAssets[$ASSET_ASSIST_TIPPEX] = Render_LoadImage("assets/images/assistants/assist_tippex.png")
    $g_aAssets[$ASSET_ASSIST_TIZOC] = Render_LoadImage("assets/images/assistants/assist_tizoc.png")
    ; Assistants etrangers (skill « Assistant étranger », issue #686) : chaque
    ; image contient 2 frames cote a cote (idle, tete tournee a droite).
    $g_aAssets[$ASSET_FOREIGN_ASSIST_EASTWOOD] = Render_LoadImage("assets/images/assistants_etrangers/eastwood.png")
    $g_aAssets[$ASSET_FOREIGN_ASSIST_GENERAL] = Render_LoadImage("assets/images/assistants_etrangers/general.png")
    $g_aAssets[$ASSET_FOREIGN_ASSIST_SAMURAI] = Render_LoadImage("assets/images/assistants_etrangers/samurai.png")

    Render_LoadWallFlipAsset($ASSET_WALLPART_0)
    Render_LoadWallFlipAsset($ASSET_WALLPART_1)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2)
    Render_LoadWallFlipAsset($ASSET_WALLPART_3)
    Render_LoadWallFlipAsset($ASSET_WALLPART_4)
    Render_LoadWallFlipAsset($ASSET_WALLPART_5)
    Render_LoadWallFlipAsset($ASSET_WALLPART_6)
    Render_LoadWallFlipAsset($ASSET_WALLPART_7)
    Render_LoadWallReflectionAsset($ASSET_WALLPART_0, "assets/images/classroom/wall_door/mursolo_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_1, "assets/images/classroom/wall_door/mursolo_close_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2, "assets/images/classroom/wall_door/mursolo_fenetre_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_3, "assets/images/classroom/wall_door/mursolo_open_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_4, "assets/images/classroom/wall_door/mursolo_rupteur_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_5, "assets/images/classroom/wall_door/mursolo_scratch_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_6, "assets/images/classroom/wall_door/mursolo_corridor_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_7, "assets/images/classroom/wall_door/mursolo_reflect.png")
    $g_aAssets[$ASSET_WALL_FRONT] = Render_LoadImage("assets/images/classroom/wall_front.png")
    $g_aAssets[$ASSET_DESK] = Render_LoadImage("assets/images/classroom/deco_bureau.png")
    If $g_aAssets[$ASSET_DESK] <> 0 Then
        $g_aAssets[$ASSET_DESK_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DESK], Render_GetAssetWidth($ASSET_DESK), Render_GetAssetHeight($ASSET_DESK))
    EndIf
    $g_aAssets[$ASSET_DESK_ORDI] = Render_LoadImage("assets/images/classroom/deco_bureau_ordi.png")
    If $g_aAssets[$ASSET_DESK_ORDI] <> 0 Then
        $g_aAssets[$ASSET_DESK_ORDI_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DESK_ORDI], Render_GetAssetWidth($ASSET_DESK_ORDI), Render_GetAssetHeight($ASSET_DESK_ORDI))
    EndIf
    $g_aAssets[$ASSET_DESK_STUFF] = Render_LoadImage("assets/images/classroom/deco_stuff-desktop.png")
    If $g_aAssets[$ASSET_DESK_STUFF] <> 0 Then
        $g_aAssets[$ASSET_DESK_STUFF_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DESK_STUFF], Render_GetAssetWidth($ASSET_DESK_STUFF), Render_GetAssetHeight($ASSET_DESK_STUFF))
    EndIf
    $g_aAssets[$ASSET_CORBEILLE] = Render_LoadImage("assets/images/classroom/deco_corbeille.png")
    ; Mallette de James posee sur le bureau (lib.Case de l'original, issue #1199).
    $g_aAssets[$ASSET_DESK_SUITCASE] = Render_LoadImage("assets/images/classroom/deco_mallette.png")
    $g_aAssets[$ASSET_ESTRADE_1] = Render_LoadImage("assets/images/classroom/estrade1.png")
    $g_aAssets[$ASSET_ESTRADE_2] = Render_LoadImage("assets/images/classroom/estrade2.png")
    $g_aAssets[$ASSET_PLANISPHERE] = Render_LoadImage("assets/images/classroom/deco_planisphere.png")
    $g_aAssets[$ASSET_COUCOU] = Render_LoadImage("assets/images/classroom/deco_coucou.png")
    $g_aAssets[$ASSET_ARMOIRE_DOUBLE] = Render_LoadImage("assets/images/classroom/deco_armoire.png")
    If $g_aAssets[$ASSET_ARMOIRE_DOUBLE] <> 0 Then
        $g_aAssets[$ASSET_ARMOIRE_DOUBLE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_ARMOIRE_DOUBLE], Render_GetAssetWidth($ASSET_ARMOIRE_DOUBLE), Render_GetAssetHeight($ASSET_ARMOIRE_DOUBLE))
    EndIf
    $g_aAssets[$ASSET_ARMOIRE_SIMPLE] = Render_LoadImage("assets/images/classroom/deco_armoire2.png")
    If $g_aAssets[$ASSET_ARMOIRE_SIMPLE] <> 0 Then
        $g_aAssets[$ASSET_ARMOIRE_SIMPLE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_ARMOIRE_SIMPLE], Render_GetAssetWidth($ASSET_ARMOIRE_SIMPLE), Render_GetAssetHeight($ASSET_ARMOIRE_SIMPLE))
    EndIf
    $g_aAssets[$ASSET_ETAGERES_SCIENCE] = Render_LoadImage("assets/images/classroom/etageres-science.png")
    If $g_aAssets[$ASSET_ETAGERES_SCIENCE] <> 0 Then
        $g_aAssets[$ASSET_ETAGERES_SCIENCE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_ETAGERES_SCIENCE], Render_GetAssetWidth($ASSET_ETAGERES_SCIENCE), Render_GetAssetHeight($ASSET_ETAGERES_SCIENCE))
    EndIf
    $g_aAssets[$ASSET_ESTRADE_3] = Render_LoadImage("assets/images/classroom/estrade3.png")
    $g_aAssets[$ASSET_LAVABO_3] = Render_LoadImage("assets/images/classroom/lavabo-3.png")
    $g_aAssets[$ASSET_EXTINCTEUR] = Render_LoadImage("assets/images/classroom/extincteur.png")
    $g_aAssets[$ASSET_BECANE] = Render_LoadImage("assets/images/moto/becane.png")
    $g_aAssets[$ASSET_BECANE_MUR] = Render_LoadImage("assets/images/moto/becane-mur.png")
    $g_aAssets[$ASSET_TABLEAU_LIEGE] = Render_LoadImage("assets/images/classroom/tableau-liège.png")
    If $g_aAssets[$ASSET_TABLEAU_LIEGE] <> 0 Then
        $g_aAssets[$ASSET_TABLEAU_LIEGE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_TABLEAU_LIEGE], Render_GetAssetWidth($ASSET_TABLEAU_LIEGE), Render_GetAssetHeight($ASSET_TABLEAU_LIEGE))
    EndIf
    $g_aAssets[$ASSET_ORDI] = Render_LoadImage("assets/images/classroom/ordi.png")
    $g_aAssets[$ASSET_AQUARIUM] = Render_LoadImage("assets/images/classroom/aquarium.png")
    $g_aAssets[$ASSET_AQUARIUM_FLASK] = Render_LoadImage("assets/images/classroom/aquarium_flask.png")
    $g_aAssets[$ASSET_HAMSTER] = Render_LoadImage("assets/images/classroom/hamster.png")
    $g_aAssets[$ASSET_TABLE_PROF_MUR] = Render_LoadImage("assets/images/classroom/table-prof-mur.png")
    $g_aAssets[$ASSET_ARMOIRE_DOUBLE_OPEN] = Render_LoadImage("assets/images/classroom/deco_armoire-open.png")
    If $g_aAssets[$ASSET_ARMOIRE_DOUBLE_OPEN] <> 0 Then
        $g_aAssets[$ASSET_ARMOIRE_DOUBLE_OPEN_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_ARMOIRE_DOUBLE_OPEN], Render_GetAssetWidth($ASSET_ARMOIRE_DOUBLE_OPEN), Render_GetAssetHeight($ASSET_ARMOIRE_DOUBLE_OPEN))
    EndIf
    $g_aAssets[$ASSET_MATH_CARDE_1] = Render_LoadImage("assets/images/classroom/math-carde1.png")
    If $g_aAssets[$ASSET_MATH_CARDE_1] <> 0 Then
        $g_aAssets[$ASSET_MATH_CARDE_1_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_MATH_CARDE_1], Render_GetAssetWidth($ASSET_MATH_CARDE_1), Render_GetAssetHeight($ASSET_MATH_CARDE_1))
    EndIf
    $g_aAssets[$ASSET_MATH_CARDE_2] = Render_LoadImage("assets/images/classroom/math-carde2.png")
    If $g_aAssets[$ASSET_MATH_CARDE_2] <> 0 Then
        $g_aAssets[$ASSET_MATH_CARDE_2_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_MATH_CARDE_2], Render_GetAssetWidth($ASSET_MATH_CARDE_2), Render_GetAssetHeight($ASSET_MATH_CARDE_2))
    EndIf
    $g_aAssets[$ASSET_PAPER_1] = Render_LoadImage("assets/images/classroom/paper1.png")
    If $g_aAssets[$ASSET_PAPER_1] <> 0 Then
        $g_aAssets[$ASSET_PAPER_1_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_PAPER_1], Render_GetAssetWidth($ASSET_PAPER_1), Render_GetAssetHeight($ASSET_PAPER_1))
    EndIf
    $g_aAssets[$ASSET_PAPER_2] = Render_LoadImage("assets/images/classroom/paper2.png")
    If $g_aAssets[$ASSET_PAPER_2] <> 0 Then
        $g_aAssets[$ASSET_PAPER_2_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_PAPER_2], Render_GetAssetWidth($ASSET_PAPER_2), Render_GetAssetHeight($ASSET_PAPER_2))
    EndIf
    ; Sapins de Noel (lib.Sapin de gfx.fla, images 1 et 2, issue #1200).
    $g_aAssets[$ASSET_XMAS_TREE_1] = Render_LoadImage("assets/images/xmas/sapin1.png")
    $g_aAssets[$ASSET_XMAS_TREE_2] = Render_LoadImage("assets/images/xmas/sapin2.png")
    $g_aAssets[$ASSET_DECO_VIDEOPROJECTEUR] = Render_LoadImage("assets/images/classroom/deco_videoprojecteur.png")
    $g_aAssets[$ASSET_DECO_VIDEOPROJECTEUR_ON] = Render_LoadImage("assets/images/classroom/deco_videoprojecteurON.png")
    $g_aAssets[$ASSET_COFFRE_FORT] = Render_LoadImage("assets/images/classroom/deco_coffre-fort.png")
    $g_aAssets[$ASSET_BONAPARTE_BODY] = Render_LoadImage("assets/images/bonaparte/bonaparte.png")
    $g_aAssets[$ASSET_SKULLY_SHADOW] = Render_LoadImage("assets/images/bonaparte/skully_shadow.png")
    $g_aAssets[$ASSET_SKULLY_BODY] = Render_LoadImage("assets/images/bonaparte/skully.png")
    If $g_aAssets[$ASSET_SKULLY_BODY] <> 0 Then
        $g_aAssets[$ASSET_SKULLY_BODY_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_SKULLY_BODY], Render_GetAssetWidth($ASSET_SKULLY_BODY), Render_GetAssetHeight($ASSET_SKULLY_BODY))
    EndIf
    $g_aAssets[$ASSET_SKULLY_HEAD_1] = Render_LoadImage("assets/images/bonaparte/skully-tete.png")
    If $g_aAssets[$ASSET_SKULLY_HEAD_1] <> 0 Then
        $g_aAssets[$ASSET_SKULLY_HEAD_1_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_SKULLY_HEAD_1], Render_GetAssetWidth($ASSET_SKULLY_HEAD_1), Render_GetAssetHeight($ASSET_SKULLY_HEAD_1))
    EndIf
    $g_aAssets[$ASSET_SKULLY_HEAD_2] = Render_LoadImage("assets/images/bonaparte/skully-tete2.png")
    ; Machoire ouverte, tete tournee : replique de Skully en fin de cours (issue #1286).
    If $g_aAssets[$ASSET_SKULLY_HEAD_2] <> 0 Then
        $g_aAssets[$ASSET_SKULLY_HEAD_2_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_SKULLY_HEAD_2], Render_GetAssetWidth($ASSET_SKULLY_HEAD_2), Render_GetAssetHeight($ASSET_SKULLY_HEAD_2))
    EndIf
    $g_aAssets[$ASSET_BONAPARTE_HAT] = Render_LoadImage("assets/images/bonaparte/bonaparte-chapeau.png")
    $g_aAssets[$ASSET_TABLE_1] = Render_LoadImage("assets/images/classroom/table1.png")
    $g_aAssets[$ASSET_TABLE_2] = Render_LoadImage("assets/images/classroom/table2.png")
    If $g_aAssets[$ASSET_TABLE_2] <> 0 Then
        $g_aAssets[$ASSET_TABLE_2_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_TABLE_2], Render_GetAssetWidth($ASSET_TABLE_2), Render_GetAssetHeight($ASSET_TABLE_2))
    EndIf
    $g_aAssets[$ASSET_TABLE_3] = Render_LoadImage("assets/images/classroom/table3.png")
    $g_aAssets[$ASSET_CHAIR] = Render_LoadImage("assets/images/classroom/chaise.png")
    If $g_aAssets[$ASSET_CHAIR] <> 0 Then
        $g_aAssets[$ASSET_CHAIR_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_CHAIR], Render_GetAssetWidth($ASSET_CHAIR), Render_GetAssetHeight($ASSET_CHAIR))
    EndIf
    $g_aAssets[$ASSET_GLOBE_TABLE] = Render_LoadImage("assets/images/classroom/deco_table-globe.png")
    $g_aAssets[$ASSET_DECO_GLOBE] = Render_LoadImage("assets/images/classroom/deco_globe.png")
    $g_aAssets[$ASSET_DECO_PAPER_SHEET] = Render_LoadImage("assets/images/classroom/deco_paper-sheet.png")
    $g_aAssets[$ASSET_DECO_DRAWINGS] = Render_LoadImage("assets/images/classroom/deco_drawings.png")
    $g_aAssets[$ASSET_DECO_DISTRIBUTEUR] = Render_LoadImage("assets/images/classroom/deco_distributeur.png")
    $g_aAssets[$ASSET_LOCKER_YELLOW] = Render_LoadImage("assets/images/classroom/casier-jaune.png")
    If $g_aAssets[$ASSET_LOCKER_YELLOW] <> 0 Then
        $g_aAssets[$ASSET_LOCKER_YELLOW_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_LOCKER_YELLOW], Render_GetAssetWidth($ASSET_LOCKER_YELLOW), Render_GetAssetHeight($ASSET_LOCKER_YELLOW))
        $g_aAssets[$ASSET_LOCKER_YELLOW_GROUND_REFLECTION] = Render_CreateFadedSpriteSheet($g_aAssets[$ASSET_LOCKER_YELLOW], Render_GetAssetWidth($ASSET_LOCKER_YELLOW), Render_GetAssetHeight($ASSET_LOCKER_YELLOW))
        If $g_aAssets[$ASSET_LOCKER_YELLOW_FLIP] <> 0 Then
            $g_aAssets[$ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION] = Render_CreateFadedSpriteSheet($g_aAssets[$ASSET_LOCKER_YELLOW_FLIP], Render_GetAssetWidth($ASSET_LOCKER_YELLOW), Render_GetAssetHeight($ASSET_LOCKER_YELLOW))
        EndIf
    EndIf
    ; Einstein en salle des profs (issue #687) : sprite de base + 3 frames de
    ; bouche animee pendant sa replique.
    $g_aAssets[$ASSET_EINSTEIN] = Render_LoadImage("assets/images/teachers_room/einstein/einstein.png")
    $g_aAssets[$ASSET_EINSTEIN_MOUTH_1] = Render_LoadImage("assets/images/teachers_room/einstein/einstein_mouth1.png")
    $g_aAssets[$ASSET_EINSTEIN_MOUTH_2] = Render_LoadImage("assets/images/teachers_room/einstein/einstein_mouth2.png")
    $g_aAssets[$ASSET_EINSTEIN_MOUTH_3] = Render_LoadImage("assets/images/teachers_room/einstein/einstein_mouth3.png")
    ; Bulle de sommeil (3 frames de 12x8, bouche a droite / bulle grossit a gauche).
    ; Einstein regarde a droite : on pre-mire la feuille pour ancrer la bouche a sa
    ; droite et faire grossir la bulle vers l'exterieur (issue #687).
    $g_aAssets[$ASSET_BUBBLE] = Render_LoadImage("assets/images/gfx/bulle.png")
    If $g_aAssets[$ASSET_BUBBLE] <> 0 Then
        $g_aAssets[$ASSET_BUBBLE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_BUBBLE], $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_W, $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_H)
    EndIf
    ; Aureole du chouchou (US #828) : sprite unique de 26x16 flotte au-dessus de
    ; sa tete tant qu'il porte l'etat « Chouchou ».
    $g_aAssets[$ASSET_AUREOLE] = Render_LoadImage("assets/images/gfx/aureole.png")
    $g_aAssets[$ASSET_EINSTEIN_BUBBLE] = Render_LoadImage("assets/images/gfx/bulle_einstein.png")
    If $g_aAssets[$ASSET_EINSTEIN_BUBBLE] <> 0 Then
        $g_aAssets[$ASSET_EINSTEIN_BUBBLE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_EINSTEIN_BUBBLE], $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_W, $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_H)
    EndIf
    ; Clignement d'Einstein (frame unique 6x2), meme mecanique que Peggy (#688).
    $g_aAssets[$ASSET_EINSTEIN_BLINK] = Render_LoadImage("assets/images/teachers_room/einstein/einstein-cligne.png")
    ; Peggy en salle des profs (issue #688) : PNJ assis pres de la chaise metal.
    ; peggy.png est une feuille (260x148) : on n'extrait que le 1er sprite
    ; (26x37, coin haut-gauche). La bouche animee (4 frames de 3x2) et le
    ; clignement (6x2) sont des feuilles chargees telles quelles et dessinees
    ; par-dessus le visage. Le bitmap extrait est stocke dans $g_aAssets et donc
    ; libere avec les autres au Game_Shutdown.
    Local $hPeggySheet = Render_LoadImage("assets/images/assistants/peggy/peggy.png")
    If $hPeggySheet <> 0 Then
        $g_aAssets[$ASSET_PEGGY] = _GDIPlus_BitmapCloneArea($hPeggySheet, 0, 0, $STAFF_ROOM_PEGGY_FRAME_W, $STAFF_ROOM_PEGGY_FRAME_H, $GDIP_PXF32ARGB)
        _GDIPlus_ImageDispose($hPeggySheet)
        ; Version miroir : Peggy est affichee flippee par defaut et n'est remise a
        ; l'endroit que lorsque James vient lui parler (issue #688).
        If $g_aAssets[$ASSET_PEGGY] <> 0 Then
            $g_aAssets[$ASSET_PEGGY_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_PEGGY], $STAFF_ROOM_PEGGY_FRAME_W, $STAFF_ROOM_PEGGY_FRAME_H)
        EndIf
    EndIf
    $g_aAssets[$ASSET_PEGGY_MOUTH] = Render_LoadImage("assets/images/assistants/peggy/peggy_bouche.png")
    $g_aAssets[$ASSET_PEGGY_BLINK] = Render_LoadImage("assets/images/assistants/peggy/peggy-cligne.png")
    ; Eddy en salle des profs (issue #696) : sprite unique (pas une feuille),
    ; miroir au chargement car eddy_prof.png regarde a gauche, + sa feuille de
    ; bouche animee (4 frames de 6x3). Le bitmap extrait est stocke dans
    ; $g_aAssets et libere avec les autres au Game_Shutdown.
    Local $hEddySheet = Render_LoadImage("assets/images/assistants/eddy/eddy_prof.png")
    If $hEddySheet <> 0 Then
        $g_aAssets[$ASSET_EDDY] = Render_CreateMirroredSpriteSheet($hEddySheet, $STAFF_ROOM_EDDY_FRAME_W, $STAFF_ROOM_EDDY_FRAME_H)
        _GDIPlus_ImageDispose($hEddySheet)
    EndIf
    $g_aAssets[$ASSET_EDDY_MOUTH] = Render_LoadImage("assets/images/assistants/eddy/eddy_mouth.png")
    $g_aAssets[$ASSET_EDDY_BLINK] = Render_LoadImage("assets/images/assistants/eddy/eddy_cligne.png")
    $g_aAssets[$ASSET_HUD] = Render_LoadImage("assets/images/hud/hud.png")
    $g_aAssets[$ASSET_HUD_LIFE] = Render_LoadImage("assets/images/hud/hudLife.png")
    $g_aAssets[$ASSET_HUD_LIFE_REMOVE] = Render_LoadImage("assets/images/hud/hudLifeRemove.png")
    $g_aAssets[$ASSET_HUD_LIFE_ADD] = Render_LoadImage("assets/images/hud/hudLifeAdd.png")
    ; sable.png de l'original colorise en AP_TXT_COLOR : retourne en haut, a l'endroit en bas (#1185).
    $g_aAssets[$ASSET_HUD_TIME_TOP] = Render_LoadImage("assets/images/hud/hudSandTop.png")
    $g_aAssets[$ASSET_HUD_TIME_BOTTOM] = Render_LoadImage("assets/images/hud/hudSandBottom.png")
    $g_aAssets[$ASSET_HUD_CHRONO] = Render_LoadImage("assets/images/hud/chrono.png")
    $g_aAssets[$ASSET_HUD_ORANGE_BUTTON] = Render_LoadImage("assets/images/hud/orange_button.png")
    $g_aAssets[$ASSET_HUD_OVER] = Render_LoadImage("assets/images/hud/hudOver.png")
    $g_aAssets[$ASSET_PROF_BODY] = Render_LoadImage("assets/images/james/james.png")
    If $g_aAssets[$ASSET_PROF_BODY] <> 0 Then
        $g_hJamesFlip = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_PROF_BODY], $JAMES_CELL_WIDTH, $JAMES_CELL_HEIGHT)
    EndIf
    ; Chapeaux debloques par grade (issue #444) : cles lues dans la table valeurs.
    ; La feuille coiffee du chapeau porte (fatiguee si James l'est, issue #1153)
    ; remplace james.png au premier dessin de James (Hats_SyncBodySheet, issue
    ; #1099).
    Hats_LoadDefinitions()
    ; Veste au vent (US #802) : bande de 4 frames, pre-miroir pour James retourne
    ; (le sprite n'est PAS symetrique).
    $g_aAssets[$ASSET_JAMES_VESTE_VENT] = Render_LoadImage("assets/images/james/veste_vent.png")
    $g_aAssets[$ASSET_JAMES_VESTE_VENT_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_JAMES_VESTE_VENT], _
            $JAMES_VESTE_VENT_FRAME_WIDTH, $JAMES_VESTE_VENT_FRAME_HEIGHT)
    $g_aAssets[$ASSET_STUDENT_SHEET] = Render_LoadImage("assets/images/students/characters.png")
    $g_aAssets[$ASSET_STUDENT_LEGS] = Render_LoadImage("assets/images/students/legs.png")
    $g_aAssets[$ASSET_STUDENT_TORSO] = Render_LoadImage("assets/images/students/torse.png")
    $g_aAssets[$ASSET_STUDENT_HEAD] = Render_LoadImage("assets/images/students/head.png")
    $g_aAssets[$ASSET_STUDENT_FOOT] = Render_LoadImage("assets/images/students/foot.png")
    $g_aAssets[$ASSET_STUDENT_BAS] = Render_LoadImage("assets/images/students/bas.png")
    $g_aAssets[$ASSET_STUDENT_HAIR] = Render_LoadImage("assets/images/students/cheveux.png")
    $g_aAssets[$ASSET_STUDENT_TOPS] = Render_LoadImage("assets/images/students/hauts.png")
    $g_aAssets[$ASSET_STUDENT_ARMS] = Render_LoadImage("assets/images/students/bras.png")
    $g_aAssets[$ASSET_STUDENT_MOUTH] = Render_LoadImage("assets/images/students/bouche.png")
    $g_aAssets[$ASSET_STUDENT_EYES] = Render_LoadImage("assets/images/students/yeux.png")
    $g_aAssets[$ASSET_BAG_BLUE] = Render_LoadImage("assets/images/students/cartable/cartable-bleu.png")
    If $g_aAssets[$ASSET_BAG_BLUE] <> 0 Then
        $g_aAssets[$ASSET_BAG_BLUE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_BAG_BLUE], Render_GetAssetWidth($ASSET_BAG_BLUE), Render_GetAssetHeight($ASSET_BAG_BLUE))
    EndIf
    $g_aAssets[$ASSET_BAG_MAUVE] = Render_LoadImage("assets/images/students/cartable/cartable-mauve.png")
    $g_aAssets[$ASSET_BAG_RED] = Render_LoadImage("assets/images/students/cartable/cartable-rouge.png")
    $g_aAssets[$ASSET_BAG_GREEN] = Render_LoadImage("assets/images/students/cartable/cartablevert.png")
    $g_aAssets[$ASSET_HUD_ITEM_BG] = Render_LoadImage("assets/images/usables/bg_icons.png")
    $g_aAssets[$ASSET_HUD_BULLET] = Render_LoadImage("assets/images/usables/bullet.png")
    $g_aAssets[$ASSET_LIFE_ENNUI] = Render_LoadImage("assets/images/gfx/lifeEnnui.png")
    $g_aAssets[$ASSET_LIFE_ENNUI_SMALL1] = Render_LoadImage("assets/images/gfx/lifeEnnui_small1.png")
    $g_aAssets[$ASSET_LIFE_ENNUI_BIG] = Render_LoadImage("assets/images/gfx/lifeEnnui_big.png")
    $g_aAssets[$ASSET_MOUSE] = Render_LoadImage("assets/images/gfx/mouse.png")
    $g_aAssets[$ASSET_COEUR] = Render_LoadImage("assets/images/gfx/coeur.png")
    $g_aAssets[$ASSET_ARROW] = Render_LoadImage("assets/images/gfx/arrow.png")
    $g_aAssets[$ASSET_ETATS] = Render_LoadImage("assets/images/gfx/etats.png")
    $g_aAssets[$ASSET_SELECTION] = Render_LoadImage("assets/images/gfx/selection.png")
    $g_aAssets[$ASSET_SELECTION_ACTIVE] = Render_LoadImage("assets/images/gfx/selection2.png")
    $g_aAssets[$ASSET_STUDENT_GHOST] = Render_LoadImage("assets/images/gfx/student_ghost.png")
    $g_aAssets[$ASSET_HUD_ITEM_HEAL] = Render_LoadImage("assets/images/usables/Heal_0.png")
    $g_aAssets[$ASSET_HUD_ITEM_HEAL_1] = Render_LoadImage("assets/images/usables/Heal_1.png")
    $g_aAssets[$ASSET_HUD_ITEM_HEAL_2] = Render_LoadImage("assets/images/usables/Heal_2.png")
    $g_aAssets[$ASSET_HUD_ITEM_EPONGE] = Render_LoadImage("assets/images/usables/eponge.png")
    $g_aAssets[$ASSET_HUD_ITEM_TWINOIDE] = Render_LoadImage("assets/images/usables/Twinoide.png")
    $g_aAssets[$ASSET_HUD_ITEM_ACHAT] = Render_LoadImage("assets/images/usables/achat.png")
    $g_aAssets[$ASSET_ANIM_SPONGE] = Render_LoadImage("assets/images/anim_objects/sponge.png")
    $g_aAssets[$ASSET_ANIM_CLASS_OBJECT] = Render_LoadImage("assets/images/anim_objects/objet.png")
    ; Avion en papier (US #1009) : une seule image, qui contient l'avion ET SON OMBRE.
    $g_aAssets[$ASSET_ANIM_PAPER_PLANE] = Render_LoadImage("assets/images/gfx/avion_papier.png")
    $g_aAssets[$ASSET_HUD_ACTION_SWAP] = Render_LoadImage("assets/images/skills/special_actions/swap.png")
    $g_aAssets[$ASSET_HUD_ACTION_CHOOSE_PET] = Render_LoadImage("assets/images/skills/special_actions/ChoosePet.png")
    ; « Ouvrir un cadeau » (issue #1271) : l'objet de collection Cadeau, faute de
    ; l'image 117 des icones de l'original.
    $g_aAssets[$ASSET_HUD_ACTION_GIFT] = Render_LoadImage("assets/images/skills/off_class/cadeau.png")
    $g_aAssets[$ASSET_ICON_ITEM_0] = Render_LoadImage("assets/images/usables/Heal_0.png")
    $g_aAssets[$ASSET_ICON_ITEM_1] = Render_LoadImage("assets/images/usables/eponge.png")
    $g_aAssets[$ASSET_ICON_ITEM_2] = Render_LoadImage("assets/images/usables/bullet.png")
    $g_aAssets[$ASSET_ICON_ITEM_3] = Render_LoadImage("assets/images/usables/bg_icons.png")
    For $i = 0 To 31
        $g_aAssets[$ASSET_SKILL_0 + $i] = Render_LoadImage("assets/images/skills/active/" & $i & ".png")
    Next
    $g_aAssets[$ASSET_SKILL_ADD] = Render_LoadImage("assets/images/skills/active/add.png")
    $g_aAssets[$ASSET_SKILL_LOCK] = Render_LoadImage("assets/images/skills/active/lock.png")
    ; Slot debug de declenchement d'attaque (US #1016), visible en mode debug F1.
    $g_aAssets[$ASSET_SKILL_DEBUG] = Render_LoadImage("assets/images/skills/active/debug.png")
    For $i = 0 To 21
        $g_aAssets[$ASSET_SKILL_CHOUCHOU_0 + $i] = Render_LoadImage("assets/images/skills/chouchou/" & $i & ".png")
    Next
    For $i = 0 To 39
        $g_aAssets[$ASSET_SKILL_PASSIVE_0 + $i] = Render_LoadImage("assets/images/skills/passive/" & $i & ".png")
    Next
    $g_aAssets[$ASSET_SKILL_OFFCLASS_REPOS] = Render_LoadImage("assets/images/skills/off_class/repos.png")
    $g_aAssets[$ASSET_SKILL_OFFCLASS_CORRECT] = Render_LoadImage("assets/images/skills/off_class/correct.png")
    $g_aAssets[$ASSET_SKILL_OFFCLASS_REDIGER_COURS_2] = Render_LoadImage("assets/images/skills/off_class/redigerCours2.png")
    $g_aAssets[$ASSET_SKILL_OFFCLASS_MALADIE] = Render_LoadImage("assets/images/skills/off_class/maladie.png")
    $g_aAssets[$ASSET_SCREEN_1] = Render_LoadImage("assets/images/gfx/screen-1.png")
    $g_aAssets[$ASSET_SCREEN_2] = Render_LoadImage("assets/images/gfx/screen-2.png")
    $g_aAssets[$ASSET_WWW_BG] = Render_LoadImage("assets/images/www/bg.png")
    $g_aAssets[$ASSET_WWW_BG_TOP_LEFT] = Render_LoadImage("assets/images/www/bg_top_left.png")
    $g_aAssets[$ASSET_WWW_BG_TOP_RIGHT] = Render_LoadImage("assets/images/www/bg_top_right.png")
    $g_aAssets[$ASSET_WWW_PAPER] = Render_LoadImage("assets/images/www/paper.png")
    $g_aAssets[$ASSET_WWW_EMPTY] = Render_LoadImage("assets/images/www/empty.png")
    $g_aAssets[$ASSET_WWW_FRAME_2] = Render_LoadImage("assets/images/www/frame2.png")
    $g_aAssets[$ASSET_WWW_TIMELINE_NAV] = Render_LoadImage("assets/images/www/timeline_nav.png")
    $g_aAssets[$ASSET_WWW_TIMELINE_END_BONUS] = Render_LoadImage("assets/images/www/timeline_end_bonus.png")
    $g_aAssets[$ASSET_WWW_TIMELINE_CELL_COURS] = Render_LoadImage("assets/images/www/cell_cours.png")
    $g_aAssets[$ASSET_WWW_TIMELINE_CELL_MIDISOIR] = Render_LoadImage("assets/images/www/cell_midisoir.png")
    $g_aAssets[$ASSET_WWW_TIMELINE_CELL_ARRET_MALADIE] = Render_LoadImage("assets/images/www/cell_arret_maladie.png")
    For $i = 0 To 8
        $g_aAssets[$ASSET_WWW_GRADE_1 + $i] = Render_LoadImage("assets/images/www/grades/grade" & ($i + 1) & ".png")
    Next
    $g_aAssets[$ASSET_WWW_ICON_JAMES_HEAD] = Render_LoadImage("assets/images/www/icons/james_poc_head.png")
    $g_aAssets[$ASSET_WWW_ICON_PLUS] = Render_LoadImage("assets/images/www/icons/plus.png")
    $g_aAssets[$ASSET_WWW_ICON_SMALL_XP] = Render_LoadImage("assets/images/www/icons/small_xp.png")
    $g_aAssets[$ASSET_WWW_PIG_XS] = Render_LoadImage("assets/images/www/pig_xs.png")
    $g_aAssets[$ASSET_WWW_COCHON] = Render_LoadImage("assets/images/www/cochon.png")
    For $i = 0 To 3
        $g_aAssets[$ASSET_WWW_ICON_DIFF_1 + $i] = Render_LoadImage("assets/images/www/icons/diff" & ($i + 1) & ".png")
    Next
    $g_aAssets[$ASSET_WWW_GAMEOVER] = Render_LoadImage("assets/images/www/gameover.png")
    $g_aAssets[$ASSET_WWW_BILLET_RETARD] = Render_LoadImage("assets/images/www/billet_retard.png")
    $g_aAssets[$ASSET_WWW_VICTORY_1] = Render_LoadImage("assets/images/www/victory1.png")
    $g_aAssets[$ASSET_WWW_VICTORY_2] = Render_LoadImage("assets/images/www/victory2.png")
    $g_aAssets[$ASSET_WWW_COIN] = Render_LoadImage("assets/images/www/coin.png")
    ; Drapeaux du selecteur de langue (issue #1415), ceux du site d'origine.
    $g_aAssets[$ASSET_WWW_FLAG_FR] = Render_LoadImage("assets/images/www/flags/fr.png")
    $g_aAssets[$ASSET_WWW_FLAG_US] = Render_LoadImage("assets/images/www/flags/us.png")
    $g_aAssets[$ASSET_WWW_FLAG_ES] = Render_LoadImage("assets/images/www/flags/es.png")
    $g_aAssets[$ASSET_WWW_POINT] = Render_LoadImage("assets/images/www/point.png")
    $g_aAssets[$ASSET_WWW_ICON_WHAT] = Render_LoadImage("assets/images/www/icons/What.png")
    $g_aAssets[$ASSET_WWW_ICON_WHAT_FULL] = Render_LoadImage("assets/images/www/icons/WhatFull.png")
    ; Icones de l'encart « Chapeaux » de Chez soi (issue #1267) : enum contigu,
    ; la case N affiche hatN.png.
    For $iHatIcon = 1 To $HATS_ICON_COUNT
        $g_aAssets[$ASSET_HAT_ICON_1 + $iHatIcon - 1] = Render_LoadImage("assets/images/hats/hat" & $iHatIcon & ".png")
    Next
    $g_aAssets[$ASSET_WWW_ICON_EVOLV_UP] = Render_LoadImage("assets/images/www/icons/evolv_up.png")
    $g_aAssets[$ASSET_WWW_LOGO] = Render_LoadImage("assets/images/www/logo.png")
    $g_aAssets[$ASSET_WWW_MENU] = Render_LoadImage("assets/images/www/menu.png")
    $g_aAssets[$ASSET_WWW_GREEN_TICK_BIG] = Render_LoadImage("assets/images/www/green_tick_big.png")
    ; Coche d'un objectif bonus atteint dans son cadre (issue #1187).
    $g_aAssets[$ASSET_WWW_GREEN_TICK] = Render_LoadImage("assets/images/www/green_tick.png")
    $g_aAssets[$ASSET_WWW_ICON_NEW] = Render_LoadImage("assets/images/www/new.png")
    ; Icones de volume (0 % / 50 % / 100 %) des boutons Musique / Sons (issue #323).
    For $i = 0 To 2
        $g_aAssets[$ASSET_WWW_VOL_0 + $i] = Render_LoadImage("assets/images/www/vol" & $i & ".png")
    Next
    $g_hRoomMaskImage = Render_LoadImage("assets/images/classroom/mask.png")
EndFunc

Func Render_LoadWallReflectionAsset($iBaseAsset, $sPath)
    If $iBaseAsset < 0 Or $iBaseAsset >= UBound($g_aWallReflectionAssets) Then
        Return
    EndIf

    Local $hImage = Render_LoadImage($sPath)
    If $hImage = 0 Then
        Return
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hImage)
    Local $iHeight = _GDIPlus_ImageGetHeight($hImage)
    If $iWidth < 1 Or $iHeight < 1 Then
        _GDIPlus_ImageDispose($hImage)
        Return
    EndIf

    $g_aWallReflectionAssets[$iBaseAsset] = Render_CreateFadedSpriteSheet($hImage, $iWidth, $iHeight)
    If $g_aWallReflectionAssets[$iBaseAsset] <> 0 Then
        $g_aWallReflectionWidths[$iBaseAsset] = $iWidth
        $g_aWallReflectionHeights[$iBaseAsset] = $iHeight
        $g_aWallReflectionFlipAssets[$iBaseAsset] = Render_CreateMirroredSpriteSheet($g_aWallReflectionAssets[$iBaseAsset], $iWidth, $iHeight)
    EndIf

    _GDIPlus_ImageDispose($hImage)
EndFunc

Func Render_LoadWallFlipAsset($iBaseAsset)
    If $iBaseAsset < 0 Or $iBaseAsset >= UBound($g_aWallFlipAssets) Then
        Return
    EndIf
    If $g_aAssets[$iBaseAsset] = 0 Then
        Return
    EndIf

    $g_aWallFlipAssets[$iBaseAsset] = Render_CreateMirroredSpriteSheet($g_aAssets[$iBaseAsset], Render_GetAssetWidth($iBaseAsset), Render_GetAssetHeight($iBaseAsset))
EndFunc

Func Render_DisposeRoomChronoTextCache()
    If $g_hRoomChronoTextBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomChronoTextBitmap)
    EndIf
    $g_hRoomChronoTextBitmap = 0
    $g_sRoomChronoTextCacheKey = ""
EndFunc

Func Render_EnsureRoomChronoTextCache($sTime, $iWidth, $iHeight, $iMainSize, $iSmallSize)
    If $sTime = $g_sRoomChronoTextCacheKey And $g_hRoomChronoTextBitmap <> 0 Then
        Return
    EndIf

    Render_DisposeRoomChronoTextCache()

    If $iWidth < 1 Or $iHeight < 1 Then
        Return
    EndIf

    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return
    EndIf
    Render_ConfigurePixelArtGraphics($hGraphics)

    Local $sBaseMain = "00:00"
    Local $sBaseSeconds = "00"
    Local $sHourTens = StringMid($sTime, 1, 1)
    Local $sHourUnits = StringMid($sTime, 2, 1)
    Local $sMinuteTens = StringMid($sTime, 4, 1)
    Local $sMinuteUnits = StringMid($sTime, 5, 1)
    Local $sSecondTens = StringMid($sTime, 7, 1)
    Local $sSecondUnits = StringMid($sTime, 8, 1)
    Local $iMainWidth = Render_MeasureDigitalTextWidth($hGraphics, $sBaseMain, $iMainSize)
    Local $iSecondsWidth = Render_MeasureDigitalTextWidth($hGraphics, $sBaseSeconds, $iSmallSize)
    Local $iMainDigitWidth = Render_MeasureDigitalTextWidth($hGraphics, "0", $iMainSize)
    Local $iSmallDigitWidth = Render_MeasureDigitalTextWidth($hGraphics, "0", $iSmallSize)
    Local $iGap = -10
    Local $iTotalWidth = $iMainWidth + $iGap + $iSecondsWidth
    Local $iTextX = Int(($iWidth - $iTotalWidth) / 2)
    Local $iMainTextY = Render_ScaledOffset(12)
    Local $iSmallTextY = $iMainTextY + Render_ScaledOffset(6)
    Local $iSecondsX = $iTextX + $iMainWidth + $iGap
    Local $iHoursTensRight = $iTextX + $iMainDigitWidth
    Local $iHoursUnitsRight = $iTextX + Render_MeasureDigitalTextWidth($hGraphics, "00", $iMainSize) - 1
    Local $iMinutesTensRight = $iTextX + Render_MeasureDigitalTextWidth($hGraphics, "00:0", $iMainSize) - 2
    Local $iMinutesUnitsRight = $iTextX + Render_MeasureDigitalTextWidth($hGraphics, "00:00", $iMainSize) - 3
    Local $iSecondsTensRight = $iSecondsX + $iSmallDigitWidth + 1
    Local $iSecondsUnitsRight = $iSecondsTensRight + Int($iSmallDigitWidth / 2) + 2
    Local $iLayoutHeight = $iHeight - Render_ScaledOffset(12)

    Render_DrawDigitalTextOnGraphics($hGraphics, $sBaseMain, $iTextX, $iMainTextY, $iMainSize, 0xFF1F2D31, $iMainWidth + Render_ScaledOffset(1), $iLayoutHeight)
    Render_DrawDigitalTextOnGraphics($hGraphics, $sBaseSeconds, $iSecondsX, $iSmallTextY, $iSmallSize, 0xFF1F2D31, $iSecondsWidth + Render_ScaledOffset(1), $iLayoutHeight)
    Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sHourTens, $iHoursTensRight, $iMainTextY, $iMainSize, 0xFF0EE5E3, $iMainDigitWidth, $iLayoutHeight)
    Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sHourUnits, $iHoursUnitsRight, $iMainTextY, $iMainSize, 0xFF0EE5E3, $iMainDigitWidth, $iLayoutHeight)
    Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sMinuteTens, $iMinutesTensRight, $iMainTextY, $iMainSize, 0xFF0EE5E3, $iMainDigitWidth, $iLayoutHeight)
    Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sMinuteUnits, $iMinutesUnitsRight, $iMainTextY, $iMainSize, 0xFF0EE5E3, $iMainDigitWidth, $iLayoutHeight)
    Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sSecondTens, $iSecondsTensRight, $iSmallTextY, $iSmallSize, 0xFF0EE5E3, $iSmallDigitWidth, $iLayoutHeight)
    Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sSecondUnits, $iSecondsUnitsRight, $iSmallTextY, $iSmallSize, 0xFF0EE5E3, $iSmallDigitWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDispose($hGraphics)
    $g_hRoomChronoTextBitmap = $hBitmap
    $g_sRoomChronoTextCacheKey = $sTime
EndFunc

Func Render_DisposeOffClassTipCache()
    If $g_hOffClassTipBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hOffClassTipBitmap)
    EndIf
    $g_hOffClassTipBitmap = 0
    $g_sOffClassTipCacheKey = ""
    $g_iOffClassTipW = 0
    $g_iOffClassTipH = 0
EndFunc

; Cartouche des infobulles de decor de la classe (fenetre, interrupteur) : rendu
; une seule fois dans un bitmap cache (fond + texte), reblitte tel quel chaque
; frame a la position de la souris. Meme cartouche que
; Render_DrawHudTipPopupToGraphics.
; $iTextColor : blanc pour les bulles d'aide du HUD, $COLOR_DECOR_TIP_TEXT pour
; celles du decor (fenetre, interrupteur).
Func Render_EnsureOffClassTipCache($sText, $iTextColor = $SKILLS_UI_POPUP_TEXT_COLOR)
    Local $sCacheKey = $sText & "|" & Int($iTextColor)
    If $sCacheKey = $g_sOffClassTipCacheKey And $g_hOffClassTipBitmap <> 0 Then
        Return
    EndIf

    Render_DisposeOffClassTipCache()

    If $sText = "" Then
        Return
    EndIf

    Local $hMeasureGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iMaxPanelWidth = Render_HudScaled(122)
    Local $iContentW = SkillsUi_MeasureSmallTextWidth($hMeasureGfx, $sText, 1) + 2
    Local $iPanelWidth = $iContentW + ($SMALL_TEXT_PADDING_X * 2)
    If $iPanelWidth > $iMaxPanelWidth Then
        $iPanelWidth = $iMaxPanelWidth
    EndIf
    Local $iTextWidth = $iPanelWidth - ($SMALL_TEXT_PADDING_X * 2)
    If $iTextWidth < Render_HudScaled(24) Then
        $iTextWidth = Render_HudScaled(24)
        $iPanelWidth = $iTextWidth + ($SMALL_TEXT_PADDING_X * 2)
    EndIf
    Local $iPanelHeight = SkillsUi_MeasureTokenizedSmallTextHeight($hMeasureGfx, $sText, 1, $iTextWidth)
    If $iPanelWidth < 1 Or $iPanelHeight < 1 Then
        Return
    EndIf

    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iPanelWidth, $iPanelHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return
    EndIf

    ; Sous-ensemble de modes (hint de texte seul) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

    Local $hBrush = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    SkillsUi_DrawTokenizedSmallText($hGraphics, $sText, 0, 0, 1, $iTextColor, $iTextWidth)

    _GDIPlus_GraphicsDispose($hGraphics)
    $g_hOffClassTipBitmap = $hBitmap
    $g_iOffClassTipW = $iPanelWidth
    $g_iOffClassTipH = $iPanelHeight
    $g_sOffClassTipCacheKey = $sCacheKey
EndFunc

; Popup de survol d'une fenetre de classe : cartouche "Fenetre" qui suit la
; souris (MouseTip_PlaceAtCursor). Meme cartouche cache
; que les tips hors-cours (Render_EnsureOffClassTipCache) ; independant du HUD,
; il ferme des que la souris quitte la fenetre ($g_bClassWindowHovered).
; Meme cartouche pour l'interrupteur des neons (« Interrupteur », issue #1200).
Func Render_DrawClassWindowTip()
    If Not $g_bClassWindowHovered And Not $g_bClassLightSwitchHovered Then
        Return
    EndIf
    Render_EnsureOffClassTipCache(L10n_Get($g_bClassWindowHovered ? "Window" : "LightSwitch"), $COLOR_DECOR_TIP_TEXT)
    If $g_hOffClassTipBitmap = 0 Then
        Return
    EndIf
    Local $iTipX = 0, $iTipY = 0
    MouseTip_PlaceAtCursor($g_iOffClassTipW, $g_iOffClassTipH, $iTipX, $iTipY)
    Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hOffClassTipBitmap, $iTipX, $iTipY, $g_iOffClassTipW, $g_iOffClassTipH, 1)
EndFunc

; Couche d'eleve recoloree comme l'original (issue #1187) : les pixels gris sont
; repeints par makeNicePalette($iTintColor) (paintBitmapGrays), les autres gardent
; leur couleur ; $iSkinRgb <> 0 applique ensuite le filtre de peau a tout le calque
; (les cheveux sont enfants de la tete, qui porte ce filtre). Cf. StudentLook.au3.
Func Render_CreatePaletteLayer($iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iTintColor, $iSkinRgb = 0)
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    ; ARGB explicite (issue #979) : buffer de LockBits, pas cible de contexte.
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iSrcW, $iSrcH, $GDIP_PXF32ARGB)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    ; $iTintColor = -1 : pas de repeinte des gris (calques de peau seuls).
    Local $bPaint = ($iTintColor <> -1)
    Local $aPalette[256]
    If $bPaint Then
        For $iGray = 0 To 255
            $aPalette[$iGray] = StudentLook_PaletteColor(BitAND($iTintColor, 0xFFFFFF), $iGray)
        Next
    EndIf
    $iSkinRgb = BitAND($iSkinRgb, 0xFFFFFF)
    Local $tSrcData = _GDIPlus_BitmapLockBits($g_aAssets[$iAsset], $iSrcX, $iSrcY, $iSrcW, $iSrcH, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Local $tDstData = _GDIPlus_BitmapLockBits($hBitmap, 0, 0, $iSrcW, $iSrcH, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($g_aAssets[$iAsset], $tSrcData)
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Local $iSrcStride = Abs($tSrcData.Stride)
    Local $iDstStride = Abs($tDstData.Stride)
    Local $tSrcBytes = DllStructCreate("byte[" & ($iSrcStride * $iSrcH) & "]", $tSrcData.Scan0)
    Local $tDstBytes = DllStructCreate("byte[" & ($iDstStride * $iSrcH) & "]", $tDstData.Scan0)

    For $y = 0 To $iSrcH - 1
        Local $iSrcRowOffset = $y * $iSrcStride
        Local $iDstRowOffset = $y * $iDstStride
        If $tSrcData.Stride < 0 Then
            $iSrcRowOffset = ($iSrcH - 1 - $y) * $iSrcStride
        EndIf
        If $tDstData.Stride < 0 Then
            $iDstRowOffset = ($iSrcH - 1 - $y) * $iDstStride
        EndIf

        For $x = 0 To $iSrcW - 1
            Local $iSrcOffset = $iSrcRowOffset + ($x * 4)
            Local $iAlpha = DllStructGetData($tSrcBytes, 1, $iSrcOffset + 4)
            If $iAlpha = 0 Then
                ContinueLoop
            EndIf

            Local $iBlue = DllStructGetData($tSrcBytes, 1, $iSrcOffset + 1)
            Local $iGreen = DllStructGetData($tSrcBytes, 1, $iSrcOffset + 2)
            Local $iRed = DllStructGetData($tSrcBytes, 1, $iSrcOffset + 3)
            Local $iDstOffset = $iDstRowOffset + ($x * 4)

            Local $iRgb = BitOR(BitShift($iRed, -16), BitShift($iGreen, -8), $iBlue)
            If $bPaint And $iRed = $iGreen And $iGreen = $iBlue Then $iRgb = $aPalette[$iRed]
            If $iSkinRgb <> 0 Then $iRgb = StudentLook_Colorize($iRgb, $iSkinRgb)
            DllStructSetData($tDstBytes, 1, BitAND($iRgb, 0xFF), $iDstOffset + 1)
            DllStructSetData($tDstBytes, 1, BitAND(BitShift($iRgb, 8), 0xFF), $iDstOffset + 2)
            DllStructSetData($tDstBytes, 1, BitAND(BitShift($iRgb, 16), 0xFF), $iDstOffset + 3)
            DllStructSetData($tDstBytes, 1, $iAlpha, $iDstOffset + 4)
        Next
    Next

    _GDIPlus_BitmapUnlockBits($hBitmap, $tDstData)
    _GDIPlus_BitmapUnlockBits($g_aAssets[$iAsset], $tSrcData)

    Return $hBitmap
EndFunc

; Planche de peau ($ASSET_STUDENT_HEAD, TORSO, LEGS, ARMS, EYES, MOUTH) passee au
; filtre de peau $iSkinRgb (getColorizeMatrixFilter(c, 0.6, 0.4) de l'original).
; Cinq teintes de peau seulement : une planche par (planche, teinte), en cache.
; Le filtre est une matrice de couleur : GDI+ l'applique en natif, la planche se
; recolore sans boucle de pixels (une boucle AutoIt figeait l'image a la premiere
; apparition d'une teinte).
Func Render_GetSkinSheet($iAsset, $iSkinRgb)
    Local $sKey = $iAsset & "|" & BitAND($iSkinRgb, 0xFFFFFF)
    If MapExists($g_mStudentSkinSheets, $sKey) Then Return $g_mStudentSkinSheets[$sKey]
    Local $hBitmap = 0
    Local $iW = Render_GetAssetWidth($iAsset)
    Local $iH = Render_GetAssetHeight($iAsset)
    If $g_aAssets[$iAsset] <> 0 And $iW > 0 And $iH > 0 Then
        $hBitmap = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32ARGB)
        Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBitmap)
        _GDIPlus_GraphicsSetInterpolationMode($hGfx, 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($hGfx, 2)
        ; getColorizeMatrixFilter(c, 0.6, 0.4) : chaque canal = 0.4 x lui-meme
        ; + (0.6 x canal de c / 255) x (R + G + B). Matrice GDI+ en ligne (sortie
        ; = [r g b a 1] x M) : colonne j = canal de sortie j.
        Local $aC[3] = [BitAND(BitShift($iSkinRgb, 16), 0xFF), BitAND(BitShift($iSkinRgb, 8), 0xFF), BitAND($iSkinRgb, 0xFF)]
        Local $tMatrix = _GDIPlus_ColorMatrixCreate()
        For $j = 0 To 2
            Local $fC = $LOOK_SKIN_COLORIZE * $aC[$j] / 255
            For $i = 0 To 2
                DllStructSetData($tMatrix, "m", $fC + (($i = $j) ? $LOOK_SKIN_KEEP : 0), $i * 5 + $j + 1)
            Next
        Next
        Local $hAttributes = _GDIPlus_ImageAttributesCreate()
        _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
        _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_aAssets[$iAsset], 0, 0, $iW, $iH, 0, 0, $iW, $iH, $hAttributes)
        _GDIPlus_ImageAttributesDispose($hAttributes)
        _GDIPlus_GraphicsDispose($hGfx)
    EndIf
    $g_mStudentSkinSheets[$sKey] = $hBitmap
    Render_RegisterDisposer("Render_DisposeSkinSheets")
    Return $hBitmap
EndFunc

Func Render_DisposeSkinSheets()
    For $sKey In MapKeys($g_mStudentSkinSheets)
        If $g_mStudentSkinSheets[$sKey] <> 0 Then _GDIPlus_BitmapDispose($g_mStudentSkinSheets[$sKey])
    Next
    Local $mEmpty[]
    $g_mStudentSkinSheets = $mEmpty
EndFunc

Func Render_CreateHudScaledAssetBitmap($iAsset)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Then
        Return 0
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    Local $iScaledSize = Render_GetAssetHeight($iAsset)
    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iScaledSize, $iScaledSize, $hGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    ; Pas de hint de texte ici (aucun texte dessine) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iScaledSize, $iScaledSize)
    _GDIPlus_GraphicsDispose($hGraphics)

    Return $hBitmap
EndFunc

Func Render_CreateHudFittedAssetBitmap($iAsset, $iWidth, $iHeight)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Then
        Return 0
    EndIf
    If $g_aAssets[$iAsset] = 0 Or $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    ; Pas de hint de texte ici (aucun texte dessine) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iWidth, $iHeight)
    _GDIPlus_GraphicsDispose($hGraphics)

    Return $hBitmap
EndFunc

; $bWhiteCoreRing (issue #836) : a False, le degrade « selectionne » est prive de
; son lisere blanc et chaque anneau reprend l'alpha de celui qui le precedait
; (anneau 1 = ancien anneau 2, etc.). Un noyau de rayon N rend alors les N
; anneaux colores d'un noyau blanc de rayon N+1, a l'identique.
Func Render_SetGlowRingColor(ByRef $aKernelOffsets, $iKernelIndex, $iRing, $iRingColorRGB, $bSelected, $bWhiteCoreRing = True)
    Local $iRed = BitAND(BitShift($iRingColorRGB, 16), 0xFF)
    Local $iGreen = BitAND(BitShift($iRingColorRGB, 8), 0xFF)
    Local $iBlue = BitAND($iRingColorRGB, 0xFF)
    Local $iAlpha = 0x10

    If $bSelected And Not $bWhiteCoreRing Then
        Switch $iRing
            Case 1
                $iAlpha = 0xF0
            Case 2
                $iAlpha = 0xA0
            Case 3
                $iAlpha = 0x50
            Case Else
                $iAlpha = 0x10
        EndSwitch
    ElseIf $bSelected Then
        Switch $iRing
            Case 1
                $iRed = 0xFF
                $iGreen = 0xFF
                $iBlue = 0xFF
                $iAlpha = 0xFF
            Case 2
                $iAlpha = 0xF0
            Case 3
                $iAlpha = 0xA0
            Case 4
                $iAlpha = 0x50
            Case Else
                $iAlpha = 0x10
        EndSwitch
    Else
        Switch $iRing
            Case 1
                $iAlpha = 0xA0
            Case 2
                $iAlpha = 0x50
            Case Else
                $iAlpha = 0x10
        EndSwitch
    EndIf

    $aKernelOffsets[$iKernelIndex][2] = $iBlue
    $aKernelOffsets[$iKernelIndex][3] = $iGreen
    $aKernelOffsets[$iKernelIndex][4] = $iRed
    $aKernelOffsets[$iKernelIndex][5] = $iAlpha
EndFunc

Func Render_BuildGlowKernelOffsets($iRadius, $iGlowColorRGB, $bSelected, $bWhiteCoreRing = True)
    Local $aKernelOffsets[0][6]

    For $iOffsetY = -$iRadius To $iRadius
        For $iOffsetX = -$iRadius To $iRadius
            If $iOffsetX = 0 And $iOffsetY = 0 Then
                ContinueLoop
            EndIf

            Local $fDistance = Sqrt(($iOffsetX * $iOffsetX) + ($iOffsetY * $iOffsetY))
            If $fDistance > $iRadius Then
                ContinueLoop
            EndIf

            ReDim $aKernelOffsets[UBound($aKernelOffsets) + 1][6]
            Local $iKernelIndex = UBound($aKernelOffsets) - 1
            Local $iRing = Ceiling($fDistance)
            If $iRing < 1 Then
                $iRing = 1
            ElseIf $iRing > $iRadius Then
                $iRing = $iRadius
            EndIf

            $aKernelOffsets[$iKernelIndex][0] = $iOffsetX
            $aKernelOffsets[$iKernelIndex][1] = $iOffsetY
            Render_SetGlowRingColor($aKernelOffsets, $iKernelIndex, $iRing, $iGlowColorRGB, $bSelected, $bWhiteCoreRing)
        Next
    Next

    Return $aKernelOffsets
EndFunc

Func Render_GetMemsetProc()
    Local $bProc
    If @AutoItX64 Then
        $bProc = Binary("0x574889CF4889D131C0F3AA5FC3")
    Else
        $bProc = Binary("0x578B7C24088B4C240C31C0F3AA5FC20800")
    EndIf

    Local $iLength = BinaryLen($bProc)
    Local $aProc = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLength, "dword", 0x1000, "dword", 0x0040)
    If @error Or Not IsArray($aProc) Or $aProc[0] = 0 Then
        Return 0
    EndIf

    Local $tProc = DllStructCreate("byte[" & $iLength & "]", $aProc[0])
    DllStructSetData($tProc, 1, $bProc)
    Return $aProc
EndFunc

Func Render_EnsureMemsetProc()
    If IsArray($g_aMemsetProc) And UBound($g_aMemsetProc) > 0 And $g_aMemsetProc[0] <> 0 Then
        Return True
    EndIf

    $g_aMemsetProc = Render_GetMemsetProc()
    Return (IsArray($g_aMemsetProc) And UBound($g_aMemsetProc) > 0 And $g_aMemsetProc[0] <> 0)
EndFunc

Func Render_ReleaseMemsetProc()
    If IsArray($g_aMemsetProc) And UBound($g_aMemsetProc) > 0 And $g_aMemsetProc[0] <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_aMemsetProc[0], "ulong_ptr", 0, "dword", 0x4000)
        $g_aMemsetProc = 0
    EndIf
EndFunc

Func Render_GetGlowApplyProc()
    Local $bProc
    If @AutoItX64 Then
        $bProc = Binary("0x4885c90f84490100004c8b014889ca4d85c00f843a01000048837914000f842f01000048837934000f84240100008b411085c00f841c01000041545531ed575631f6538b42088b490c480fafc585c90f84f10000000f1f00bb030000004531d2498d3c00eb1a662e0f1f8400000000004183c20183c3044139ca0f83a800000089d80fb604073b423072e5448b5a2c4585db74dc4531c9660f1f840000000000488b42344e8d04c88b4228450fbf20428d0c104401e13b4a207351450fbf600201f04401e03b42247342448b621c48984863c9490fafc4488d048848034214410fb648073848037323410fb648048808410fb64805884801410fb64806884802410fb64807884803448b5a2c4983c1014539d9728b8b4a0c4183c20183c3044139ca0f8258ffffff83c6013b721073168b42084883c5014c8b02480fafc585c90f8512ffffff5bb8010000005e5f5d415cc331c0c3b801000000c3")
    Else
        $bProc = Binary("0x5557565383ec0c8b7c242085ff0f842b0100008b0785c00f84210100008b5f1085db0f84160100008b4f2c85c90f840b0100008b570c85d20f84f10000008b4f08c7442404000000008b5424040faf570485c90f84d60000008db4260000000031f601c2eb152e8db42600000000669083c60139ce0f83940000000fb644b2033b472872eb8b472489042485c074e18954240831db8d76008b472c8d0cd88b47200fbf298d143001ea3b571873458b6c240401e80fbf690201e83b471c73340faf47148d04900347100fb6510738500373210fb6510488100fb651058850010fb651068850020fb651078850038b47248904248b042483c30139c3729b8b4f0883c6018b54240839ce0f826cffffff83442404018b4424043b470c73128b5424048b070faf570485c90f8531ffffff83c40cb8010000005b5e5f5dc2040083c40c31c05b5e5f5dc20400")
    EndIf

    Local $iLength = BinaryLen($bProc)
    Local $aProc = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLength, "dword", 0x1000, "dword", 0x0040)
    If @error Or Not IsArray($aProc) Or $aProc[0] = 0 Then
        Return 0
    EndIf

    Local $tProc = DllStructCreate("byte[" & $iLength & "]", $aProc[0])
    DllStructSetData($tProc, 1, $bProc)
    Return $aProc
EndFunc

Func Render_EnsureGlowApplyProc()
    If IsArray($g_aGlowApplyProc) And UBound($g_aGlowApplyProc) > 0 And $g_aGlowApplyProc[0] <> 0 Then
        Return True
    EndIf

    $g_aGlowApplyProc = Render_GetGlowApplyProc()
    Return (IsArray($g_aGlowApplyProc) And UBound($g_aGlowApplyProc) > 0 And $g_aGlowApplyProc[0] <> 0)
EndFunc

Func Render_ReleaseGlowApplyProc()
    If IsArray($g_aGlowApplyProc) And UBound($g_aGlowApplyProc) > 0 And $g_aGlowApplyProc[0] <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_aGlowApplyProc[0], "ulong_ptr", 0, "dword", 0x4000)
        $g_aGlowApplyProc = 0
    EndIf
EndFunc

Func Render_GetBitmapGrayscaleProc()
    Local $bProc
    If @AutoItX64 Then
        ; Native grayscale conversion for BGRA32 bitmaps.
        ; Preserves the original alpha channel and only rewrites RGB.
        $bProc = Binary("0x535657415441554885c90f84c0000000488b314885f60f84b4000000488b790c4885ff0f84a70000008b591885db0f849c000000448b611c4585e40f848f0000004531ed4539e5737a8b4108410fafc54c8d04068b4114410fafc54c8d0c0731d239da7359418a44900384c07444410fb64490026bc04d450fb65490014569d2960000004401d0450fb61490456bd21d4401d0c1e8084188049141884491014188449102418a4490034188449103ffc2ebaf41c7049100000000ffc2eba341ffc5eb81b801000000415d415c5f5e5bc331c0415d415c5f5e5bc3")
    Else
        $bProc = Binary("0x5356575583ec048b4c241885c90f84b60000008b3185f60f84ac0000008b790885ff0f84a10000008b591085db0f84960000008b691485ed0f848b000000c70424000000008b042439e8736e8b5424188b328b4a040fafc801ce8b7a088b4a0c0fafc801cf31d239da734a0fb64c960385c974370fb64496026bc04d0fb64c960169c99600000001c80fb60c966bc91d01c8c1e80888049788449701884497028a4496038844970342ebbcc704970000000042ebb2ff0424eb8b83c404b8010000005d5f5e5bc2040083c40431c05d5f5e5bc20400")
    EndIf
    Local $iLength = BinaryLen($bProc)
    Local $aProc = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLength, "dword", 0x1000, "dword", 0x0040)
    If @error Or Not IsArray($aProc) Or $aProc[0] = 0 Then
        Return 0
    EndIf

    Local $tProc = DllStructCreate("byte[" & $iLength & "]", $aProc[0])
    DllStructSetData($tProc, 1, $bProc)
    Return $aProc
EndFunc

Func Render_EnsureBitmapGrayscaleProc()
    If IsArray($g_aBitmapGrayscaleProc) And UBound($g_aBitmapGrayscaleProc) > 0 And $g_aBitmapGrayscaleProc[0] <> 0 Then
        Return True
    EndIf
    $g_aBitmapGrayscaleProc = Render_GetBitmapGrayscaleProc()
    Return (IsArray($g_aBitmapGrayscaleProc) And UBound($g_aBitmapGrayscaleProc) > 0 And $g_aBitmapGrayscaleProc[0] <> 0)
EndFunc

Func Render_ReleaseBitmapGrayscaleProc()
    If IsArray($g_aBitmapGrayscaleProc) And UBound($g_aBitmapGrayscaleProc) > 0 And $g_aBitmapGrayscaleProc[0] <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_aBitmapGrayscaleProc[0], "ulong_ptr", 0, "dword", 0x4000)
        $g_aBitmapGrayscaleProc = 0
    EndIf
EndFunc

Func Render_CreateGlowKernelBuffer(ByRef $aKernelOffsets)
    Local $iKernelCount = UBound($aKernelOffsets, 1)
    If $iKernelCount < 1 Then
        Return 0
    EndIf

    Local $tKernel = DllStructCreate("byte[" & ($iKernelCount * 8) & "]")
    If @error Then
        Return 0
    EndIf

    For $i = 0 To $iKernelCount - 1
        Local $iOffset = ($i * 8) + 1
        DllStructSetData($tKernel, 1, BitAND($aKernelOffsets[$i][0], 0xFF), $iOffset)
        DllStructSetData($tKernel, 1, BitAND(BitShift($aKernelOffsets[$i][0], 8), 0xFF), $iOffset + 1)
        DllStructSetData($tKernel, 1, BitAND($aKernelOffsets[$i][1], 0xFF), $iOffset + 2)
        DllStructSetData($tKernel, 1, BitAND(BitShift($aKernelOffsets[$i][1], 8), 0xFF), $iOffset + 3)
        DllStructSetData($tKernel, 1, $aKernelOffsets[$i][2], $iOffset + 4)
        DllStructSetData($tKernel, 1, $aKernelOffsets[$i][3], $iOffset + 5)
        DllStructSetData($tKernel, 1, $aKernelOffsets[$i][4], $iOffset + 6)
        DllStructSetData($tKernel, 1, $aKernelOffsets[$i][5], $iOffset + 7)
    Next

    Return $tKernel
EndFunc

Func Render_ApplyGlowKernelNative($pSourceScan0, $iSourceStride, $iSourceWidth, $iSourceHeight, $pGlowScan0, $iGlowStride, $iGlowWidth, $iGlowHeight, $iPadding, ByRef $aKernelOffsets, $iAlphaThreshold)
    If Not Render_EnsureGlowApplyProc() Then
        Return False
    EndIf

    Local $tKernel = Render_CreateGlowKernelBuffer($aKernelOffsets)
    If Not IsDllStruct($tKernel) Then
        Return False
    EndIf

    Local $tParams = DllStructCreate("align 1;" & _
            "ptr Source;" & _
            "dword SourceStride;" & _
            "dword SourceWidth;" & _
            "dword SourceHeight;" & _
            "ptr Dest;" & _
            "dword DestStride;" & _
            "dword DestWidth;" & _
            "dword DestHeight;" & _
            "int Padding;" & _
            "dword KernelCount;" & _
            "dword AlphaThreshold;" & _
            "ptr Kernel")
    If @error Then
        Return False
    EndIf

    DllStructSetData($tParams, "Source", $pSourceScan0)
    DllStructSetData($tParams, "SourceStride", $iSourceStride)
    DllStructSetData($tParams, "SourceWidth", $iSourceWidth)
    DllStructSetData($tParams, "SourceHeight", $iSourceHeight)
    DllStructSetData($tParams, "Dest", $pGlowScan0)
    DllStructSetData($tParams, "DestStride", $iGlowStride)
    DllStructSetData($tParams, "DestWidth", $iGlowWidth)
    DllStructSetData($tParams, "DestHeight", $iGlowHeight)
    DllStructSetData($tParams, "Padding", $iPadding)
    DllStructSetData($tParams, "KernelCount", UBound($aKernelOffsets, 1))
    DllStructSetData($tParams, "AlphaThreshold", $iAlphaThreshold)
    DllStructSetData($tParams, "Kernel", DllStructGetPtr($tKernel))

    Local $aResult = DllCallAddress("uint", $g_aGlowApplyProc[0], "ptr", DllStructGetPtr($tParams))
    If @error Or Not IsArray($aResult) Then
        Return False
    EndIf

    Return ($aResult[0] <> 0)
EndFunc

Func Render_ZeroMemory($pMemory, $iByteCount)
    If $pMemory = 0 Or $iByteCount < 1 Then
        Return
    EndIf

    If Render_EnsureMemsetProc() Then
        DllCallAddress("none", $g_aMemsetProc[0], "ptr", $pMemory, "ulong_ptr", $iByteCount)
        Return
    EndIf

    Local $tBuffer = DllStructCreate("byte[" & $iByteCount & "]", $pMemory)
    For $iByte = 1 To $iByteCount
        DllStructSetData($tBuffer, 1, 0, $iByte)
    Next
EndFunc

; $bOutsideOnly (US #996) : le noyau dilate dans toutes les directions, le halo
; deborde donc des DEUX cotes du trait de la source. Sans effet sous un sprite
; plein dessine par-dessus, mais le fantome de siege vide est un simple contour
; creux : le halo interieur se voit au milieu du sprite. A True, une passe
; finale ne garde que les pixels relies au bord de l'image, ce qui efface d'un
; coup le halo sous le trait et celui pris dans la forme.
Func Render_CreateGlowBitmapFromSource($hSourceBitmap, ByRef $aKernelOffsets, $iPadding, $iAlphaThreshold = 24, $bOutsideOnly = False)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iSourceWidth = _GDIPlus_ImageGetWidth($hSourceBitmap)
    Local $iSourceHeight = _GDIPlus_ImageGetHeight($hSourceBitmap)
    If $iSourceWidth < 1 Or $iSourceHeight < 1 Then
        Return 0
    EndIf

    Local $iGlowWidth = $iSourceWidth + ($iPadding * 2)
    Local $iGlowHeight = $iSourceHeight + ($iPadding * 2)
    ; ARGB explicite (issue #979) : buffer de LockBits, pas cible de contexte.
    Local $hGlowBitmap = _GDIPlus_BitmapCreateFromScan0($iGlowWidth, $iGlowHeight, $GDIP_PXF32ARGB)
    If $hGlowBitmap = 0 Then
        Return 0
    EndIf

    ; Flags de lock explicites : les sources etant en PARGB, GDI+ passe par
    ; une conversion de format au lock — sans ILMREAD le buffer n'est jamais
    ; rempli (l'acces memoire direct n'existe qu'a format identique).
    Local $tSourceData = _GDIPlus_BitmapLockBits($hSourceBitmap, 0, 0, $iSourceWidth, $iSourceHeight, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hGlowBitmap)
        Return 0
    EndIf

    Local $tGlowData = _GDIPlus_BitmapLockBits($hGlowBitmap, 0, 0, $iGlowWidth, $iGlowHeight, BitOR($GDIP_ILMREAD, $GDIP_ILMWRITE), $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($hSourceBitmap, $tSourceData)
        _GDIPlus_BitmapDispose($hGlowBitmap)
        Return 0
    EndIf

    Local $iSourceStride = Abs(DllStructGetData($tSourceData, "Stride"))
    Local $iGlowStride = Abs(DllStructGetData($tGlowData, "Stride"))
    Local $pSourceScan0 = DllStructGetData($tSourceData, "Scan0")
    Local $pGlowScan0 = DllStructGetData($tGlowData, "Scan0")
    Render_ZeroMemory($pGlowScan0, $iGlowStride * $iGlowHeight)
    If Not Render_ApplyGlowKernelNative($pSourceScan0, $iSourceStride, $iSourceWidth, $iSourceHeight, $pGlowScan0, $iGlowStride, $iGlowWidth, $iGlowHeight, $iPadding, $aKernelOffsets, $iAlphaThreshold) Then
        Local $tSourceBuffer = DllStructCreate("byte[" & ($iSourceStride * $iSourceHeight) & "]", $pSourceScan0)
        Local $tGlowBuffer = DllStructCreate("byte[" & ($iGlowStride * $iGlowHeight) & "]", $pGlowScan0)

        For $y = 0 To $iSourceHeight - 1
            Local $iSourceRow = ($y * $iSourceStride) + 1
            For $x = 0 To $iSourceWidth - 1
                Local $iSourcePixelIndex = $iSourceRow + ($x * 4)
                Local $iAlpha = DllStructGetData($tSourceBuffer, 1, $iSourcePixelIndex + 3)
                If $iAlpha < $iAlphaThreshold Then
                    ContinueLoop
                EndIf

                For $iKernel = 0 To UBound($aKernelOffsets) - 1
                    Local $iGlowX = $x + $iPadding + $aKernelOffsets[$iKernel][0]
                    Local $iGlowY = $y + $iPadding + $aKernelOffsets[$iKernel][1]
                    If $iGlowX < 0 Or $iGlowX >= $iGlowWidth Or $iGlowY < 0 Or $iGlowY >= $iGlowHeight Then
                        ContinueLoop
                    EndIf

                    Local $iGlowAlpha = $aKernelOffsets[$iKernel][5]
                    If $iGlowAlpha < 1 Then
                        ContinueLoop
                    EndIf

                    Local $iGlowPixelIndex = ($iGlowY * $iGlowStride) + ($iGlowX * 4) + 1
                    Local $iExistingAlpha = DllStructGetData($tGlowBuffer, 1, $iGlowPixelIndex + 3)
                    If $iGlowAlpha <= $iExistingAlpha Then
                        ContinueLoop
                    EndIf

                    DllStructSetData($tGlowBuffer, 1, $aKernelOffsets[$iKernel][2], $iGlowPixelIndex)
                    DllStructSetData($tGlowBuffer, 1, $aKernelOffsets[$iKernel][3], $iGlowPixelIndex + 1)
                    DllStructSetData($tGlowBuffer, 1, $aKernelOffsets[$iKernel][4], $iGlowPixelIndex + 2)
                    DllStructSetData($tGlowBuffer, 1, $iGlowAlpha, $iGlowPixelIndex + 3)
                Next
            Next
        Next
    EndIf

    If $bOutsideOnly Then
        Render_KeepOuterGlowOnly($pSourceScan0, $iSourceStride, $iSourceWidth, $iSourceHeight, _
                $pGlowScan0, $iGlowStride, $iGlowWidth, $iGlowHeight, $iPadding, $iAlphaThreshold)
    EndIf

    _GDIPlus_BitmapUnlockBits($hGlowBitmap, $tGlowData)
    _GDIPlus_BitmapUnlockBits($hSourceBitmap, $tSourceData)
    Return $hGlowBitmap
EndFunc

; Passe de decoupe du halo (US #996), appelee buffers deja verrouilles par
; Render_CreateGlowBitmapFromSource. Ne garde que les pixels de halo relies au
; bord de l'image par un chemin qui ne traverse pas la source : le halo pris
; SOUS le trait et celui enferme DANS la forme tombent tous les deux, ce qui
; laisse le seul contour exterieur. Boucles AutoIt assumees : elles ne tournent
; qu'a la construction du cache, sur des sprites de quelques centaines de pixels.
Func Render_KeepOuterGlowOnly($pSourceScan0, $iSourceStride, $iSourceWidth, $iSourceHeight, $pGlowScan0, $iGlowStride, $iGlowWidth, $iGlowHeight, $iPadding, $iAlphaThreshold)
    Local $iPixelCount = $iGlowWidth * $iGlowHeight
    If $iPixelCount < 1 Then
        Return
    EndIf

    ; Masque des pixels de la source : ils bloquent la propagation.
    Local $tSourceBuffer = DllStructCreate("byte[" & ($iSourceStride * $iSourceHeight) & "]", $pSourceScan0)
    Local $aBlocked[$iPixelCount]
    For $y = 0 To $iSourceHeight - 1
        Local $iSourceRow = ($y * $iSourceStride) + 1
        Local $iMaskRow = (($y + $iPadding) * $iGlowWidth) + $iPadding
        For $x = 0 To $iSourceWidth - 1
            If DllStructGetData($tSourceBuffer, 1, $iSourceRow + ($x * 4) + 3) >= $iAlphaThreshold Then
                $aBlocked[$iMaskRow + $x] = True
            EndIf
        Next
    Next

    ; Propagation 4-connexe depuis tout le bord de l'image. La 4-connexite est
    ; ce qui rend la decoupe sure sur un trait en escalier : elle ne peut pas
    ; se faufiler entre deux pixels seulement voisins en diagonale.
    Local $aExterior[$iPixelCount]
    Local $aStack[$iPixelCount]
    Local $iStackTop = 0
    For $y = 0 To $iGlowHeight - 1
        Local $iRow = $y * $iGlowWidth
        For $x = 0 To $iGlowWidth - 1
            If $x <> 0 And $x <> $iGlowWidth - 1 And $y <> 0 And $y <> $iGlowHeight - 1 Then
                ContinueLoop
            EndIf
            Render_PushOuterGlowPixel($aExterior, $aBlocked, $aStack, $iStackTop, $iRow + $x)
        Next
    Next

    While $iStackTop > 0
        $iStackTop -= 1
        Local $iCurrent = $aStack[$iStackTop]
        Local $iCurrentX = Mod($iCurrent, $iGlowWidth)
        If $iCurrentX > 0 Then
            Render_PushOuterGlowPixel($aExterior, $aBlocked, $aStack, $iStackTop, $iCurrent - 1)
        EndIf
        If $iCurrentX < $iGlowWidth - 1 Then
            Render_PushOuterGlowPixel($aExterior, $aBlocked, $aStack, $iStackTop, $iCurrent + 1)
        EndIf
        If $iCurrent >= $iGlowWidth Then
            Render_PushOuterGlowPixel($aExterior, $aBlocked, $aStack, $iStackTop, $iCurrent - $iGlowWidth)
        EndIf
        If $iCurrent < $iPixelCount - $iGlowWidth Then
            Render_PushOuterGlowPixel($aExterior, $aBlocked, $aStack, $iStackTop, $iCurrent + $iGlowWidth)
        EndIf
    WEnd

    Local $tGlowBuffer = DllStructCreate("byte[" & ($iGlowStride * $iGlowHeight) & "]", $pGlowScan0)
    For $y = 0 To $iGlowHeight - 1
        Local $iGlowRow = ($y * $iGlowStride) + 1
        Local $iMaskRow = $y * $iGlowWidth
        For $x = 0 To $iGlowWidth - 1
            If $aExterior[$iMaskRow + $x] Then
                ContinueLoop
            EndIf

            Local $iGlowPixelIndex = $iGlowRow + ($x * 4)
            DllStructSetData($tGlowBuffer, 1, 0, $iGlowPixelIndex)
            DllStructSetData($tGlowBuffer, 1, 0, $iGlowPixelIndex + 1)
            DllStructSetData($tGlowBuffer, 1, 0, $iGlowPixelIndex + 2)
            DllStructSetData($tGlowBuffer, 1, 0, $iGlowPixelIndex + 3)
        Next
    Next
EndFunc

Func Render_PushOuterGlowPixel(ByRef $aExterior, ByRef $aBlocked, ByRef $aStack, ByRef $iStackTop, $iIndex)
    If $aExterior[$iIndex] Or $aBlocked[$iIndex] Then
        Return
    EndIf

    $aExterior[$iIndex] = True
    $aStack[$iStackTop] = $iIndex
    $iStackTop += 1
EndFunc

Func Render_CreateHudGrayscaleBitmap($iAsset)
    Local $hSourceBitmap = Render_CreateHudScaledAssetBitmap($iAsset)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hSourceBitmap)
    Local $iHeight = _GDIPlus_ImageGetHeight($hSourceBitmap)
    ; ARGB explicite (issue #979) : buffer de LockBits, pas cible de contexte.
    Local $hGrayBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32ARGB)
    If $hGrayBitmap = 0 Then
        _GDIPlus_BitmapDispose($hSourceBitmap)
        Return 0
    EndIf

    ; Flags de lock explicites : la source (asset HUD redimensionne) est en
    ; PARGB, le lock ARGB passe donc par une conversion — sans ILMREAD le
    ; buffer reste vide et le grayscale produit des icones transparentes.
    Local $tSourceData = _GDIPlus_BitmapLockBits($hSourceBitmap, 0, 0, $iWidth, $iHeight, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hGrayBitmap)
        _GDIPlus_BitmapDispose($hSourceBitmap)
        Return 0
    EndIf

    Local $tGrayData = _GDIPlus_BitmapLockBits($hGrayBitmap, 0, 0, $iWidth, $iHeight, BitOR($GDIP_ILMREAD, $GDIP_ILMWRITE), $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($hSourceBitmap, $tSourceData)
        _GDIPlus_BitmapDispose($hGrayBitmap)
        _GDIPlus_BitmapDispose($hSourceBitmap)
        Return 0
    EndIf

    Local $iSourceStride = Abs(DllStructGetData($tSourceData, "Stride"))
    Local $iGrayStride = Abs(DllStructGetData($tGrayData, "Stride"))
    Local $tSourceBuffer = DllStructCreate("byte[" & ($iSourceStride * $iHeight) & "]", DllStructGetData($tSourceData, "Scan0"))
    Local $tGrayBuffer = DllStructCreate("byte[" & ($iGrayStride * $iHeight) & "]", DllStructGetData($tGrayData, "Scan0"))
    Local $bGrayDone = False

    If Render_EnsureBitmapGrayscaleProc() Then
        Local $tParams = DllStructCreate("align 1;" & _
                "ptr Source;" & _
                "dword SourceStride;" & _
                "ptr Dest;" & _
                "dword DestStride;" & _
                "dword Width;" & _
                "dword Height;")
        DllStructSetData($tParams, "Source", DllStructGetData($tSourceData, "Scan0"))
        DllStructSetData($tParams, "SourceStride", $iSourceStride)
        DllStructSetData($tParams, "Dest", DllStructGetData($tGrayData, "Scan0"))
        DllStructSetData($tParams, "DestStride", $iGrayStride)
        DllStructSetData($tParams, "Width", $iWidth)
        DllStructSetData($tParams, "Height", $iHeight)
        Local $aResult = DllCallAddress("uint", $g_aBitmapGrayscaleProc[0], "ptr", DllStructGetPtr($tParams))
        $bGrayDone = (Not @error And IsArray($aResult) And $aResult[0] <> 0)
    EndIf

    If Not $bGrayDone Then
        For $y = 0 To $iHeight - 1
            Local $iSourceRow = ($y * $iSourceStride) + 1
            Local $iGrayRow = ($y * $iGrayStride) + 1
            For $x = 0 To $iWidth - 1
                Local $iSourcePixel = $iSourceRow + ($x * 4)
                Local $iGrayPixel = $iGrayRow + ($x * 4)
                Local $iAlpha = DllStructGetData($tSourceBuffer, 1, $iSourcePixel + 3)
                If $iAlpha = 0 Then
                    DllStructSetData($tGrayBuffer, 1, 0, $iGrayPixel)
                    DllStructSetData($tGrayBuffer, 1, 0, $iGrayPixel + 1)
                    DllStructSetData($tGrayBuffer, 1, 0, $iGrayPixel + 2)
                    DllStructSetData($tGrayBuffer, 1, 0, $iGrayPixel + 3)
                    ContinueLoop
                EndIf

                Local $iRed = DllStructGetData($tSourceBuffer, 1, $iSourcePixel + 2)
                Local $iGreen = DllStructGetData($tSourceBuffer, 1, $iSourcePixel + 1)
                Local $iBlue = DllStructGetData($tSourceBuffer, 1, $iSourcePixel)
                Local $iGray = Int(($iRed * 77 + $iGreen * 150 + $iBlue * 29) / 256)
                DllStructSetData($tGrayBuffer, 1, $iGray, $iGrayPixel)
                DllStructSetData($tGrayBuffer, 1, $iGray, $iGrayPixel + 1)
                DllStructSetData($tGrayBuffer, 1, $iGray, $iGrayPixel + 2)
                DllStructSetData($tGrayBuffer, 1, $iAlpha, $iGrayPixel + 3)
            Next
        Next
    EndIf

    _GDIPlus_BitmapUnlockBits($hGrayBitmap, $tGrayData)
    _GDIPlus_BitmapUnlockBits($hSourceBitmap, $tSourceData)

    _GDIPlus_BitmapDispose($hSourceBitmap)
    ; Icone finie : uniquement blittee ensuite (les sept sites de RenderHud la
    ; dessinent sans attributs), donc PARGB (issue #1039). Elle n'est pas dans la
    ; couche par frame mais le cache du HUD est reconstruit des que la vie ou le
    ; sablier bouge, soit en continu pendant leurs animations.
    Return Render_MakePremultipliedBitmap($hGrayBitmap)
EndFunc

Func Render_CreateHudGlowBitmap($bSelected = False)
    If $g_aAssets[$ASSET_HUD_ITEM_BG] = 0 Then
        Return 0
    EndIf

    Local $hSourceBitmap = Render_CreateHudScaledAssetBitmap($ASSET_HUD_ITEM_BG)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iRadius = Render_GetHudGlowRingCount($bSelected)
    ; Exact outer border: one pixel per defined ring, with no extra padding.
    Local $iPadding = $iRadius
    Local $aKernelOffsets = Render_GetHudGlowKernel($bSelected)
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Render_CreateHudGlowBitmapForAsset($iAsset, $bSelected = False, $iWidth = -1, $iHeight = -1)
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    If $iWidth < 1 Then
        $iWidth = Render_GetAssetWidth($iAsset)
    EndIf
    If $iHeight < 1 Then
        $iHeight = Render_GetAssetHeight($iAsset)
    EndIf

    Local $hSourceBitmap = Render_CreateHudFittedAssetBitmap($iAsset, $iWidth, $iHeight)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iRadius = Render_GetHudGlowRingCount($bSelected)
    Local $iPadding = $iRadius
    Local $aKernelOffsets = Render_GetHudGlowKernel($bSelected)
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Render_CreateHudOrangeButtonGlowBitmap()
    If $g_aAssets[$ASSET_HUD_ORANGE_BUTTON] = 0 Then
        Return 0
    EndIf

    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_ORANGE_BUTTON))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_ORANGE_BUTTON))
    Local $hSourceBitmap = Render_CreateHudFittedAssetBitmap($ASSET_HUD_ORANGE_BUTTON, $iWidth, $iHeight)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_BuildGlowKernelOffsets(1, 0xFFFFFF, True)
    Local $iPadding = Render_GetGlowKernelPadding($aKernelOffsets)
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Render_GetGlowKernelPadding(ByRef $aKernelOffsets)
    Local $iPadding = 0
    For $i = 0 To UBound($aKernelOffsets) - 1
        Local $iOffsetX = Abs($aKernelOffsets[$i][0])
        Local $iOffsetY = Abs($aKernelOffsets[$i][1])
        If $iOffsetX > $iPadding Then
            $iPadding = $iOffsetX
        EndIf
        If $iOffsetY > $iPadding Then
            $iPadding = $iOffsetY
        EndIf
    Next
    Return $iPadding
EndFunc

Func Render_CreateWorldGlowBitmapForAsset($iAsset, ByRef $aKernelOffsets)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    Local $iPadding = Render_GetGlowKernelPadding($aKernelOffsets)
    Return Render_CreateGlowBitmapFromSource($g_aAssets[$iAsset], $aKernelOffsets, $iPadding, 24)
EndFunc

Func Render_CreateSelectableWorldGlowBitmapForAsset($iAsset)
    Local $aKernelOffsets = Render_GetStudentSelectableGlowKernel()
    Return Render_CreateWorldGlowBitmapForAsset($iAsset, $aKernelOffsets)
EndFunc

Func Render_CreateSelectedWorldGlowBitmapForAsset($iAsset)
    Local $aKernelOffsets = Render_GetGlowKernel($JAMES_GLOW_COLOR_RGB)
    Return Render_CreateWorldGlowBitmapForAsset($iAsset, $aKernelOffsets)
EndFunc

Func Render_GetSelectableWorldGlowAsset($iAsset)
    If $iAsset < 0 Or $iAsset >= UBound($g_aSelectableWorldGlowAssets) Then
        Return 0
    EndIf
    If $g_aSelectableWorldGlowAssets[$iAsset] = 0 Then
        $g_aSelectableWorldGlowAssets[$iAsset] = Render_CreateSelectableWorldGlowBitmapForAsset($iAsset)
    EndIf
    Return $g_aSelectableWorldGlowAssets[$iAsset]
EndFunc

Func Render_GetSelectedWorldGlowAsset($iAsset)
    If $iAsset < 0 Or $iAsset >= UBound($g_aSelectedWorldGlowAssets) Then
        Return 0
    EndIf
    If $g_aSelectedWorldGlowAssets[$iAsset] = 0 Then
        $g_aSelectedWorldGlowAssets[$iAsset] = Render_CreateSelectedWorldGlowBitmapForAsset($iAsset)
    EndIf
    Return $g_aSelectedWorldGlowAssets[$iAsset]
EndFunc

; Render_IsMouseOverWorldAsset (test rectangle legacy) supprime (issue #721) :
; plus aucun appelant apres l'unification du hit-test. Utiliser desormais
; HitTest_PointInWorldAssetRect (rect) ou HitTest_PointOnWorldAsset (pixel-perfect).

; --- Adaptateur projet vers le coeur generique HitTest.au3 (issue #721) ---
; Ces fonctions rassemblent les globals du jeu ($g_aAssets, echelle monde,
; transformee monde->ecran) puis delèguent le test proprement dit a
; HitTest.au3. Le coeur reste portable ; toute la connaissance du projet
; vit ici. Les anciens noms Render_* sont conserves : aucun site appelant
; ne change (comportement identique).

Func Render_IsPointOverWorldAssetOpaque($iAsset, $iWorldX, $iWorldY, $iPointX, $iPointY)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf
    Local $iAssetWidth = Render_GetAssetWidth($iAsset)
    Local $iAssetHeight = Render_GetAssetHeight($iAsset)
    If $iAssetWidth < 1 Or $iAssetHeight < 1 Then
        Return False
    EndIf
    Return HitTest_PointOnBitmapOpaque($g_aAssets[$iAsset], _
            Render_WorldToScreenX($iWorldX), Render_WorldToScreenY($iWorldY), _
            Render_ScaledSize($iAssetWidth), Render_ScaledSize($iAssetHeight), _
            0, 0, $iAssetWidth, $iAssetHeight, $WORLD_RENDER_SCALE, $iPointX, $iPointY)
EndFunc

Func Render_IsPointOverTeacherOpaque($iPointX, $iPointY)
    If $g_aAssets[$ASSET_PROF_BODY] = 0 Then
        Return False
    EndIf

    Local $iFrameCount = Teacher_GetAnimationFrameCount($g_tScene[$SCENE_PROF_ANIM])
    If $iFrameCount < 1 Then
        $iFrameCount = 1
    EndIf
    Local $iFrame = $g_tScene[$SCENE_PROF_FRAME]
    If $iFrame < 0 Or $iFrame >= $iFrameCount Then
        $iFrame = 0
    EndIf

    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = 0, $iDstY = 0
    Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, $iDstX, $iDstY)

    ; James se retourne via un bitmap pre-miroir ($g_hJamesFlip) : on teste
    ; l'image reellement dessinee, sans miroir de colonne ($bFlip = False).
    Local $hTeacherImage = $g_aAssets[$ASSET_PROF_BODY]
    If $g_tScene[$SCENE_PROF_FLIP_X] And $g_hJamesFlip <> 0 Then
        $hTeacherImage = $g_hJamesFlip
    EndIf

    ; Case entiere de la feuille (#1141), qui deborde le cadre logique.
    Return HitTest_PointOnBitmapOpaque($hTeacherImage, _
            $iDstX - Render_ScaledOffset($JAMES_CELL_PAD_X), $iDstY - Render_ScaledOffset($JAMES_CELL_PAD_Y), _
            Render_ScaledSize($JAMES_CELL_WIDTH), Render_ScaledSize($JAMES_CELL_HEIGHT), _
            $iFrame * $JAMES_CELL_WIDTH, $g_tScene[$SCENE_PROF_ANIM] * $JAMES_CELL_HEIGHT, _
            $JAMES_CELL_WIDTH, $JAMES_CELL_HEIGHT, $WORLD_RENDER_SCALE, $iPointX, $iPointY)
EndFunc

; API publique projet du module (issue #721). Noms "World" = coordonnees
; monde du jeu ; deleguent au coeur generique. Servent aux builders de
; candidats et aux sites migres.

; Alpha (pixel-perfect) sur un asset de decor dessine au monde.
Func HitTest_PointOnWorldAsset($iAsset, $iWorldX, $iWorldY, $iPointX, $iPointY)
    Return Render_IsPointOverWorldAssetOpaque($iAsset, $iWorldX, $iWorldY, $iPointX, $iPointY)
EndFunc

; Idem, avec miroir horizontal optionnel pour un sprite retourne SANS
; bitmap pre-miroir (la colonne locale est lue en w-1-localX). Si l'asset
; est deja un vrai bitmap miroir, passer $bFlip = False et l'asset miroir.
Func HitTest_PointOnWorldAssetFlip($iAsset, $iWorldX, $iWorldY, $iPointX, $iPointY, $bFlip = False)
    If Not $bFlip Then
        Return Render_IsPointOverWorldAssetOpaque($iAsset, $iWorldX, $iWorldY, $iPointX, $iPointY)
    EndIf
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf
    Local $iAssetWidth = Render_GetAssetWidth($iAsset)
    Local $iAssetHeight = Render_GetAssetHeight($iAsset)
    If $iAssetWidth < 1 Or $iAssetHeight < 1 Then
        Return False
    EndIf
    Return HitTest_PointOnBitmapOpaque($g_aAssets[$iAsset], _
            Render_WorldToScreenX($iWorldX), Render_WorldToScreenY($iWorldY), _
            Render_ScaledSize($iAssetWidth), Render_ScaledSize($iAssetHeight), _
            0, 0, $iAssetWidth, $iAssetHeight, $WORLD_RENDER_SCALE, $iPointX, $iPointY, True)
EndFunc

; Rect (boite du sprite) sur un asset de decor dessine au monde.
Func HitTest_PointInWorldAssetRect($iAsset, $iWorldX, $iWorldY, $iPointX, $iPointY)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Return HitTest_PointInRect($iPointX, $iPointY, $iScreenX, $iScreenY, _
            $iScreenX + Render_ScaledSize(Render_GetAssetWidth($iAsset)), _
            $iScreenY + Render_ScaledSize(Render_GetAssetHeight($iAsset)))
EndFunc

; Rect exprime en coordonnees monde (coin haut-gauche -> bas-droit), pour
; les elements sans asset propre (ex. interrupteur inclus dans le mur).
Func HitTest_PointInWorldRect($iWorldX1, $iWorldY1, $iWorldX2, $iWorldY2, $iPointX, $iPointY)
    Return HitTest_PointInRect($iPointX, $iPointY, _
            Render_WorldToScreenX($iWorldX1), Render_WorldToScreenY($iWorldY1), _
            Render_WorldToScreenX($iWorldX2), Render_WorldToScreenY($iWorldY2))
EndFunc

; Testeur reutilisable pour HitTest_ResolveTopmost : test alpha pixel-perfect
; sur l'asset range dans les colonnes utilisateur du candidat (issue #721).
;   [$HT_COL_USER0] asset, [$HT_COL_USER0+1] worldX, [$HT_COL_USER0+2] worldY.
; Les candidats purement rectangulaires n'ont pas besoin de testeur : leur
; boite englobante (pre-filtre du resolveur) suffit -> colonne testeur vide.
Func HitTest_TesterWorldAssetOpaque($iMouseX, $iMouseY, $aCandidates, $iIndex)
    Return Render_IsPointOverWorldAssetOpaque($aCandidates[$iIndex][$HT_COL_USER0], _
            $aCandidates[$iIndex][$HT_COL_USER0 + 1], $aCandidates[$iIndex][$HT_COL_USER0 + 2], _
            $iMouseX, $iMouseY)
EndFunc

Func Render_DisposeFadedGlowCache()
    For $i = 0 To UBound($g_aFadedGlowSources) - 1
        For $iLevel = 0 To $GLOW_FADE_LEVELS
            If $g_aFadedGlowBitmaps[$i][$iLevel] <> 0 Then
                _GDIPlus_BitmapDispose($g_aFadedGlowBitmaps[$i][$iLevel])
                $g_aFadedGlowBitmaps[$i][$iLevel] = 0
            EndIf
        Next
    Next
    ReDim $g_aFadedGlowSources[0]
    ReDim $g_aFadedGlowBitmaps[0][$GLOW_FADE_LEVELS + 1]
    Local $mEmpty[]
    $g_mFadedGlowIndex = $mEmpty
EndFunc

; Retire du cache la ligne d'un bitmap de glow source et libere ses copies
; fondues (issue #1077). A appeler AVANT de disposer la source : le cache est
; indexe par son adresse, et GDI+ la redonne volontiers au bitmap suivant -- un
; contour recuit heritait alors de la copie d'un autre glow (contour jaune a la
; place du bleu des eleves selectionnables). Sans ligne pour ce bitmap, ne fait
; rien.
; Retrait par echange avec la derniere ligne : le tableau reste compact, seule
; l'entree d'index de la ligne deplacee est a refaire.
Func Render_ForgetFadedGlow($hGlowBitmap)
    If $hGlowBitmap = 0 Then
        Return
    EndIf
    Local $sKey = String($hGlowBitmap)
    If Not MapExists($g_mFadedGlowIndex, $sKey) Then
        Return
    EndIf

    Local $iEntry = $g_mFadedGlowIndex[$sKey]
    For $iLevel = 0 To $GLOW_FADE_LEVELS
        If $g_aFadedGlowBitmaps[$iEntry][$iLevel] <> 0 Then
            _GDIPlus_BitmapDispose($g_aFadedGlowBitmaps[$iEntry][$iLevel])
        EndIf
    Next
    MapRemove($g_mFadedGlowIndex, $sKey)

    Local $iLast = UBound($g_aFadedGlowSources) - 1
    If $iEntry <> $iLast Then
        $g_aFadedGlowSources[$iEntry] = $g_aFadedGlowSources[$iLast]
        For $iLevel = 0 To $GLOW_FADE_LEVELS
            $g_aFadedGlowBitmaps[$iEntry][$iLevel] = $g_aFadedGlowBitmaps[$iLast][$iLevel]
        Next
        $g_mFadedGlowIndex[String($g_aFadedGlowSources[$iEntry])] = $iEntry
    EndIf
    ReDim $g_aFadedGlowSources[$iLast]
    ReDim $g_aFadedGlowBitmaps[$iLast][$GLOW_FADE_LEVELS + 1]
EndFunc

; Point unique de dispose d'un bitmap de glow susceptible d'etre passe par
; Render_GetGlowBlitBitmap ou Render_GetFadedGlowBitmap (issue #1077) : sa ligne
; de cache part avec lui. Les bitmaps temporaires jamais blittes (source de
; convolution, glow avant miroir) gardent un _GDIPlus_BitmapDispose direct.
Func Render_DisposeGlowBitmap($hGlowBitmap)
    If $hGlowBitmap = 0 Then
        Return
    EndIf
    Render_ForgetFadedGlow($hGlowBitmap)
    _GDIPlus_BitmapDispose($hGlowBitmap)
EndFunc

; Bitmap du glow pre-fondu au niveau demande (0..$GLOW_FADE_LEVELS), construit
; a la demande. 0 si echec (l'appelant retombe sur la matrice couleur directe).
; Copie PARGB d'un bitmap de glow, pour les blits A PLEINE OPACITE (issue
; #1039). Les bitmaps de glow naissent en ARGB non premultiplie -- ils sont
; remplis par LockBits, et un calcul d'alpha ne vaut que sur des composantes non
; premultipliees -- format ~3x plus lent au DrawImage, GDI+ premultipliant alors
; chaque pixel a chaque blit.
;
; La copie renvoyee est le niveau de fondu PLEIN du cache ci-dessous : sa cible
; est en PARGB et son facteur d'alpha vaut 1, les pixels sont donc les memes.
; Rien de neuf a allouer ni a inventer, au prix d'une copie par bitmap de glow
; reellement blitte a pleine opacite.
;
; L'ORIGINAL ARGB RESTE LA SOURCE des niveaux fondus, et c'est la raison pour
; laquelle il n'est pas converti sur place : une matrice de couleur s'applique
; sur des composantes non premultipliees.
Func Render_GetGlowBlitBitmap($hGlowBitmap)
    If $hGlowBitmap = 0 Then
        Return 0
    EndIf

    Local $hFull = Render_GetFadedGlowBitmap($hGlowBitmap, $GLOW_FADE_LEVELS)
    If $hFull = 0 Then
        Return $hGlowBitmap
    EndIf
    Return $hFull
EndFunc

Func Render_GetFadedGlowBitmap($hGlowBitmap, $iLevel)
    Local $sKey = String($hGlowBitmap)
    Local $iEntry = -1
    If MapExists($g_mFadedGlowIndex, $sKey) Then
        $iEntry = $g_mFadedGlowIndex[$sKey]
    EndIf
    If $iEntry < 0 Then
        $iEntry = UBound($g_aFadedGlowSources)
        ReDim $g_aFadedGlowSources[$iEntry + 1]
        ReDim $g_aFadedGlowBitmaps[$iEntry + 1][$GLOW_FADE_LEVELS + 1]
        $g_aFadedGlowSources[$iEntry] = $hGlowBitmap
        For $iL = 0 To $GLOW_FADE_LEVELS
            $g_aFadedGlowBitmaps[$iEntry][$iL] = 0
        Next
        $g_mFadedGlowIndex[$sKey] = $iEntry
    EndIf

    If $g_aFadedGlowBitmaps[$iEntry][$iLevel] <> 0 Then
        Return $g_aFadedGlowBitmaps[$iEntry][$iLevel]
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
    Local $iHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf
    Local $hGfx = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hGfx)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    ; Aucun mode pose ici (simple recopie fondue) : allocation seule mutualisee.
    _GDIPlus_GraphicsClear($hGfx, 0x00000000)
    Local $hAttributes = Render_CreateFadeImageAttributes($iLevel / $GLOW_FADE_LEVELS)
    If $hAttributes <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGfx, $hGlowBitmap, 0, 0, $iWidth, $iHeight, 0, 0, $iWidth, $iHeight, $hAttributes)
        _GDIPlus_ImageAttributesDispose($hAttributes)
    EndIf
    _GDIPlus_GraphicsDispose($hGfx)

    $g_aFadedGlowBitmaps[$iEntry][$iLevel] = $hBitmap
    Return $hBitmap
EndFunc

Func Render_DrawWorldGlowBitmapToGraphics($hGraphics, $hGlowBitmap, $iAsset, $iWorldX, $iWorldY, $fAlpha = 1.0)
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf

    If $hGlowBitmap = 0 Then
        Return
    EndIf

    Local $iAssetWidth = Render_GetAssetWidth($iAsset)
    Local $iAssetHeight = Render_GetAssetHeight($iAsset)
    If $iAssetWidth < 1 Or $iAssetHeight < 1 Then
        Return
    EndIf

    Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
    Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
    If $iGlowWidth < 1 Or $iGlowHeight < 1 Then
        Return
    EndIf

    Local $iAssetScreenX = Render_WorldToScreenX($iWorldX)
    Local $iAssetScreenY = Render_WorldToScreenY($iWorldY)
    Local $iAssetDrawWidth = Int($iAssetWidth * $WORLD_RENDER_SCALE)
    Local $iAssetDrawHeight = Int($iAssetHeight * $WORLD_RENDER_SCALE)
    Local $iGlowDrawWidth = Int($iGlowWidth * $WORLD_RENDER_SCALE)
    Local $iGlowDrawHeight = Int($iGlowHeight * $WORLD_RENDER_SCALE)
    Local $iGlowX = $iAssetScreenX - Int(($iGlowDrawWidth - $iAssetDrawWidth) / 2)
    Local $iGlowY = $iAssetScreenY - Int(($iGlowDrawHeight - $iAssetDrawHeight) / 2)

    If $fAlpha >= 0.995 Then
        ; Copie PARGB (issue #1039) : meme image, blit sans premultiplication.
        _GDIPlus_GraphicsDrawImageRect($hGraphics, Render_GetGlowBlitBitmap($hGlowBitmap), $iGlowX, $iGlowY, $iGlowDrawWidth, $iGlowDrawHeight)
        Return
    EndIf

    ; Alpha quantifie -> bitmap pre-fondu en cache : DrawImage rapide au lieu
    ; de la matrice couleur par frame (issue #565). La quantification sur
    ; 16 niveaux est invisible sur un pulse sinusoidal.
    Local $iLevel = Round($fAlpha * $GLOW_FADE_LEVELS)
    If $iLevel < 0 Then
        $iLevel = 0
    ElseIf $iLevel > $GLOW_FADE_LEVELS Then
        $iLevel = $GLOW_FADE_LEVELS
    EndIf
    Local $hFaded = Render_GetFadedGlowBitmap($hGlowBitmap, $iLevel)
    If $hFaded <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hFaded, $iGlowX, $iGlowY, $iGlowDrawWidth, $iGlowDrawHeight)
        Return
    EndIf

    ; Handle partage (issue #737), ne pas disposer.
    Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
    If $hAttributes = 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGlowBitmap, $iGlowX, $iGlowY, $iGlowDrawWidth, $iGlowDrawHeight)
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hGlowBitmap, 0, 0, $iGlowWidth, $iGlowHeight, $iGlowX, $iGlowY, $iGlowDrawWidth, $iGlowDrawHeight, $hAttributes)
EndFunc

Func Render_GetWorldGlowPulseAlpha($iPhaseDivisorMs = 220)
    Static $hPulseTimer = 0
    If $hPulseTimer = 0 Then
        $hPulseTimer = TimerInit()
    EndIf

    If $iPhaseDivisorMs <= 0 Then
        $iPhaseDivisorMs = 220
    EndIf

    Local $fPhase = TimerDiff($hPulseTimer) / $iPhaseDivisorMs
    Return 0.45 + (0.35 * ((Sin($fPhase) + 1) / 2))
EndFunc

; $bHovered : OBLIGATOIRE. Resultat de survol deja resolu pour cette frame par le
; resolveur d'occlusion unifie de la scene ($g_iHomeHoverKind /
; $g_iStaffRoomHoverKind, issue #721), a comparer au type d'action de l'objet.
; Cette fonction ne resout PLUS le survol elle-meme : c'etait une garde
; d'occlusion ad-hoc (interdite par la regle 3 de HitTest.au3) qui coutait par
; frame et par appel un LockBits pixel-perfect plus un balayage complet des
; objets de decor, alors que la scene avait deja resolu l'objet du dessus
; (issue #737).
; Le glow "survole" (jaune vif) ne couvre que les pixels opaques du sprite et
; non sa boite englobante transparente (issue #719) ; il disparait quand un
; objet de decor devant (ex. casier sur le canape) gagne le survol. Ces deux
; regles sont desormais portees par l'ordre de la liste de candidats.
Func Render_DrawSelectableWorldGlowToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY, $iPhaseDivisorMs, $bHovered)
    ; Mode photo (issue #1413) : pas de glow des meubles d'action (canape,
    ; ordinateur, copies) sur les photos.
    If PhotoMode_IsActive() Then Return
    If $bHovered Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($iAsset), $iAsset, $iWorldX, $iWorldY, 1.0)
        Return
    EndIf

    Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectableWorldGlowAsset($iAsset), $iAsset, $iWorldX, $iWorldY, Render_GetWorldGlowPulseAlpha($iPhaseDivisorMs))
EndFunc

Func Game_Run()
    Local $hFrameTimer
    While $g_tEngine[$ENGINE_RUNNING]
        $hFrameTimer = TimerInit()
        Perf_Begin($PERF_SECTION_INPUT)
        ; Fenetre redimensionnee ou deplacee depuis la frame precedente (issue
        ; #1338) : mise en page refaite avant la saisie, qui en lit les positions.
        WindowZoom_ApplyPendingLayout()
        Engine_RefreshWindowActive()
        Input_Handle()
        Input_UpdateMouseCursor()
        Perf_End($PERF_SECTION_INPUT)
        Perf_Begin($PERF_SECTION_UPDATE)
        Game_Update()
        Perf_End($PERF_SECTION_UPDATE)
        Render_Frame()
        Perf_OnFrameEnd($hFrameTimer)
        Game_SyncFrame($hFrameTimer)
    WEnd
EndFunc

Func Debug_IsPointInDetailHitRect($iType, $iMouseX, $iMouseY)
    If $iType < 0 Or $iType >= $DETAIL_DEBUG_HIT_MAX Then
        Return False
    EndIf

    Local $iX = Int($g_aDetailDebugHitRects[$iType][0])
    Local $iY = Int($g_aDetailDebugHitRects[$iType][1])
    Local $iWidth = Int($g_aDetailDebugHitRects[$iType][2])
    Local $iHeight = Int($g_aDetailDebugHitRects[$iType][3])
    If $iWidth <= 0 Or $iHeight <= 0 Then
        Return False
    EndIf

    Return HitTest_PointInRectWH($iMouseX, $iMouseY, $iX, $iY, $iWidth, $iHeight)
EndFunc

Func Debug_GetDetailStateHitAt($iMouseX, $iMouseY)
    For $i = UBound($g_aDetailDebugStateHitRects) - 1 To 0 Step -1
        Local $iX = Int($g_aDetailDebugStateHitRects[$i][1])
        Local $iY = Int($g_aDetailDebugStateHitRects[$i][2])
        Local $iWidth = Int($g_aDetailDebugStateHitRects[$i][3])
        Local $iHeight = Int($g_aDetailDebugStateHitRects[$i][4])
        If $iWidth <= 0 Or $iHeight <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRectWH($iMouseX, $iMouseY, $iX, $iY, $iWidth, $iHeight) Then
            Return Int($g_aDetailDebugStateHitRects[$i][0])
        EndIf
    Next

    Return -1
EndFunc

Func Debug_AddRandomStudentStateByType($iStudent, $iStateType)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    Local $aCandidates[0]
    For $i = 0 To UBound($g_aStateDefinitions) - 1
        If Int($g_aStateDefinitions[$i][$STATE_DEF_TYPE]) <> Int($iStateType) Then
            ContinueLoop
        EndIf

        ReDim $aCandidates[UBound($aCandidates) + 1]
        $aCandidates[UBound($aCandidates) - 1] = Int($g_aStateDefinitions[$i][$STATE_DEF_ID])
    Next

    If UBound($aCandidates) = 0 Then
        Return False
    EndIf

    State_AddActiveState($iStudent, $aCandidates[Random(0, UBound($aCandidates) - 1, 1)])
    Return True
EndFunc

Func Debug_CycleStudentCharacter($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If UBound($g_aCharacters) = 0 Then
        Return False
    EndIf

    Local $iCurrentCharacterId = Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
    Local $iCharacterIndex = Data_GetCharacterIndexById($iCurrentCharacterId)
    If $iCharacterIndex < 0 Then
        $iCharacterIndex = -1
    EndIf

    Local $iNextIndex = Mod($iCharacterIndex + 1, UBound($g_aCharacters))
    $g_aStudents[$iStudent][$STUDENT_CHARACTER_ID] = Int($g_aCharacters[$iNextIndex][$CHARACTER_DEF_ID])
    Student_InvalidateStatusVisuals($iStudent)
    Skills_InvalidateVisibilityCache()
    Return True
EndFunc

Func Debug_HandleDetailOverlayClick($iMouseX, $iMouseY)
    If Not Skills_IsDebugRandomHandEnabled() Then
        Return False
    EndIf
    If $g_tEngine[$ENGINE_DETAIL_STUDENT] < 0 Or $g_tEngine[$ENGINE_DETAIL_STUDENT] >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $g_iDetailDebugHitStudent <> $g_tEngine[$ENGINE_DETAIL_STUDENT] Then
        Return False
    EndIf

    Local $iStudent = $g_tEngine[$ENGINE_DETAIL_STUDENT]
    Local $iStateHit = Debug_GetDetailStateHitAt($iMouseX, $iMouseY)
    If $iStateHit >= 0 Then
        Return State_RemoveActiveState($iStudent, $iStateHit)
    EndIf

    If Debug_IsPointInDetailHitRect($DETAIL_DEBUG_HIT_LIFE, $iMouseX, $iMouseY) Then
        Student_ApplyHpDelta($iStudent, 1)
        Return True
    EndIf
    If Debug_IsPointInDetailHitRect($DETAIL_DEBUG_HIT_BOREDOM, $iMouseX, $iMouseY) Then
        Student_ApplyBoredomDelta($iStudent, 1)
        Return True
    EndIf
    If Debug_IsPointInDetailHitRect($DETAIL_DEBUG_HIT_NAME, $iMouseX, $iMouseY) Then
        Return Debug_AddRandomStudentStateByType($iStudent, 0)
    EndIf
    If Debug_IsPointInDetailHitRect($DETAIL_DEBUG_HIT_GRADE, $iMouseX, $iMouseY) Then
        Return Debug_AddRandomStudentStateByType($iStudent, 1)
    EndIf
    If Debug_IsPointInDetailHitRect($DETAIL_DEBUG_HIT_CHARACTER, $iMouseX, $iMouseY) Then
        Return Debug_CycleStudentCharacter($iStudent)
    EndIf
    If Debug_IsPointInDetailHitRect($DETAIL_DEBUG_HIT_SPECIAL, $iMouseX, $iMouseY) Then
        Return Debug_AddRandomStudentStateByType($iStudent, -1)
    EndIf

    Return False
EndFunc

Func Input_Handle()
    ; Molette (issue #1319) : avant tout, comme quand elle s'appliquait des la
    ; reception du message, y compris fenetre inactive.
    Input_ApplyPendingWheel()
    If (Not(Engine_IsGameWindowActive())) Then
        Return
    EndIf
    Input_RefreshKeyboardState()
    ; Signalement de bug (issue #1096) : F12, en dev comme en release, avant les
    ; editeurs qui captent le clavier. Sa fenetre est modale : la saisie de cette
    ; frame s'arrete a sa fermeture.
    If BugReportUi_HandleKeyboard() Then
        Return
    EndIf
    ; Fete de toutes les competences (issue #1367) : modale, seul le clic qui la
    ; coupe est lu (Input_HandleMouse).
    If Celebration_IsActive() Then
        Input_HandleMouse()
        Return
    EndIf
    ; Release (#1090) : aucun outil de developpement au clavier -- editeurs,
    ; selecteur d'attaque et raccourcis de debug. Ce qui ne s'ouvre que par F1
    ; (main debug, slot du selecteur, clics debug du panneau eleve, mode debug
    ; de Chez soi) devient du meme coup inaccessible.
    If Not $GAME_IS_RELEASE Then
        ; F8 : grille de navigation de la salle active (#if debug de l'original).
        NavClass_HandleDebugKey()
        ; Selecteur d'attaque du mode debug (US #1016) : modal cote clavier. Tant
        ; qu'il est ouvert, les lettres vont a son filtre et AUCUN raccourci de
        ; scene ne repond. La souris reste traitee : son clic est garde plus bas
        ; dans la chaine modale d'Input_HandleMouse.
        If DebugAttackPicker_HandleKeyboard() Then
            Input_HandleMouse()
            Return
        EndIf
        Input_HandleDevKeyboard()
        ; F7 / F11 : mode photo des images de fond (issue #1413).
        PhotoMode_HandleKeyboard()
    EndIf
    ; Touche Q : qualite reduite de l'original (issue #1297), apres le selecteur
    ; d'attaque qui capte les lettres.
    Quality_HandleKeyboard()
    ; Retour arriere (issue #1319) : changements d'ecran de la frame precedente
    ; empiles, puis la touche (fermeture, niveau superieur, ecran precedent).
    ScreenNav_Track()
    ScreenNav_HandleKeyboard()
    Input_HandleMouse()
EndFunc

; Rafraichit l'etat clavier du frame en un seul DllCall (issue #565).
; GetKeyboardState lit l'etat synchronise a la file de messages du thread :
; equivalent a GetAsyncKeyState pour une fenetre active qui pompe ses messages
; a chaque frame, pour ~27x moins d'appels DLL.
Func Input_RefreshKeyboardState()
    If Not IsDllStruct($g_tInputKeyboardState) Then
        $g_tInputKeyboardState = DllStructCreate("byte[256]")
    EndIf
    DllCall("user32.dll", "bool", "GetKeyboardState", "struct*", $g_tInputKeyboardState)
EndFunc

Func Input_IsKeyDown($iVirtualKey)
    Return (BitAND(DllStructGetData($g_tInputKeyboardState, 1, $iVirtualKey + 1), 0x80) <> 0)
EndFunc

; Souris dans le repere de la zone de jeu, pour les hit-tests faits au rendu
; (issue #1127). Hors zone de jeu, ENGINE_MOUSE_X/Y est une coordonnee UI : on
; renvoie False et un point hors d'atteinte, pour que rien de la zone de jeu ne
; soit survole depuis le bandeau ou le panneau de gauche (cf. GameMouse.au3).
Func Input_GetGameMousePoint(ByRef $iX, ByRef $iY)
    Return GameMouse_Resolve($g_bMouseInGameView, $g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y], $iX, $iY)
EndFunc

; Forme du curseur souris (issue #1085) : main au survol d'un bouton cliquable,
; fleche sinon. Appele une fois par frame apres Input_Handle, hors de ses sorties
; anticipees, a partir de l'etat de survol deja resolu. GUISetCursor n'est
; rappele qu'au changement de forme.
Func Input_UpdateMouseCursor()
    Static $iAppliedCursor = $MCID_ARROW
    Local $iCursor = (RenderOutGameUi_IsMissionChoiceClickableHovered() ? $MCID_HAND : $MCID_ARROW)
    If $iCursor = $iAppliedCursor Then
        Return
    EndIf
    GUISetCursor($iCursor, 0, $g_tEngine[$ENGINE_GUI])
    $iAppliedCursor = $iCursor
EndFunc

; Saisie clavier (issue #495) : touches debug/dev, changement de scene, camera
; manuelle et deplacement temporaire. Extraite de Input_Handle sans reordonner.
; Jamais appelee en release (#1090) : n'y mettre aucune touche destinee aux
; joueurs.
Func Input_HandleDevKeyboard()
    Static $bNumpadPlusDown = False
    Static $bNumpadMinusDown = False
    Static $bNumpadZeroDown = False
    Static $bNumpadOneDown = False
    Static $bNumpadTwoDown = False
    Static $bNumpadThreeDown = False
    Static $bF5Down = False
    Static $bF6Down = False
    Static $bF9Down = False
    Static $bF1Down = False
    Static $bF2Down = False
    Static $bF3Down = False
    Static $bF4Down = False
    Static $bBDown = False
    Static $bPDown = False
    Static $bKDown = False
    Static $bVDown = False
    Static $bMDown = False
    Static $bXDown = False
    Static $bTDown = False
    Static $bGDown = False
    Static $bADown = False
    Static $bNDown = False
    Static $bDollarDown = False
    Static $hTempMoveTimer = 0
    Static $hTempMoveHoldTimer = 0

    ; Etat clavier lu dans le snapshot batche du frame (issue #565), au lieu
    ; d'un DllCall GetAsyncKeyState par touche.
    Local $bNumpadPlusNow = Input_IsKeyDown(0x6B)
    Local $bNumpadMinusNow = Input_IsKeyDown(0x6D)
    Local $bNumpadZeroNow = Input_IsKeyDown(0x60)
    Local $bNumpadOneNow = Input_IsKeyDown(0x61)
    Local $bNumpadTwoNow = Input_IsKeyDown(0x62)
    Local $bNumpadThreeNow = Input_IsKeyDown(0x63)
    Local $bF5Now = Input_IsKeyDown(0x74)
    Local $bF6Now = Input_IsKeyDown(0x75)
    Local $bF9Now = Input_IsKeyDown(0x78)
    Local $bF1Now = Input_IsKeyDown(0x70)
    Local $bF2Now = Input_IsKeyDown(0x71)
    Local $bF3Now = Input_IsKeyDown(0x72)
    Local $bF4Now = Input_IsKeyDown(0x73)
    Local $bBNow = Input_IsKeyDown(0x42)
    Local $bKNow = Input_IsKeyDown(0x4B)
    Local $bMNow = Input_IsKeyDown(0x4D)
    Local $bPNow = Input_IsKeyDown(0x50)
    Local $bVNow = Input_IsKeyDown(0x56)
    Local $bXNow = Input_IsKeyDown(0x58)
    Local $bTNow = Input_IsKeyDown(0x54)
    Local $bGNow = Input_IsKeyDown(0x47)
    Local $bANow = Input_IsKeyDown(0x41)
    Local $bNNow = Input_IsKeyDown(0x4E)
    Local $bCtrlNow =(Input_IsKeyDown(0x11) Or Input_IsKeyDown(0xA2) Or Input_IsKeyDown(0xA3))
    Local $bAltNow = (Input_IsKeyDown(0x12) Or Input_IsKeyDown(0xA4) Or Input_IsKeyDown(0xA5))
    Local $bShiftNow = (Input_IsKeyDown(0x10) Or Input_IsKeyDown(0xA0) Or Input_IsKeyDown(0xA1))
    Local $bArrowLeftNow = Input_IsKeyDown(0x25)
    Local $bArrowUpNow = Input_IsKeyDown(0x26)
    Local $bArrowRightNow = Input_IsKeyDown(0x27)
    Local $bArrowDownNow = Input_IsKeyDown(0x28)
    Local $iCameraSpeed = 5

    If $bNumpadPlusNow And Not $bNumpadPlusDown Then
        If $bShiftNow Then
            ; Debug (issue #367) : ajoute 10 points de confiscation.
            AssistantUnlock_DebugAddPoints(10)
        ElseIf $bAltNow Then
            ; Debug : ajoute 10 XP en cours, uniquement quand le mode debug F1
            ; (random hand) est actif. Pratique pour tester le passage de niveau.
            If Skills_IsDebugRandomHandEnabled() Then
                Teacher_AddExperience(10, False)
            EndIf
        ElseIf $bCtrlNow Then
            Scene_AdjustProfHp(1)
        Else
            Scene_AdjustTurnElapsed(1)
        EndIf
    EndIf
    If $bNumpadMinusNow And Not $bNumpadMinusDown Then
        If $bShiftNow Then
            ; Debug (issue #367) : retire 10 points de confiscation.
            AssistantUnlock_DebugAddPoints(-10)
        ElseIf $bCtrlNow Then
            Scene_AdjustProfHp(-5)
        Else
            Scene_AdjustTurnElapsed(-1)
        EndIf
    EndIf
    If $bNumpadZeroNow And Not $bNumpadZeroDown Then
        If $g_tScene[$SCENE_SELECTION_MODE] = 1 Then
            $g_tScene[$SCENE_SELECTION_MODE] = 0
        Else
            $g_tScene[$SCENE_SELECTION_MODE] = 1
        EndIf
    EndIf
    If $bNumpadOneNow And Not $bNumpadOneDown Then
        Scene_SetActiveClassroom(0)
    EndIf
    If $bNumpadTwoNow And Not $bNumpadTwoDown Then
        Scene_SetActiveClassroom(1)
    EndIf
    If $bNumpadThreeNow And Not $bNumpadThreeDown Then
        Scene_SetActiveClassroom(2)
    EndIf
    If $bF5Now And Not $bF5Down Then
        Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
    EndIf
    If $bF6Now And Not $bF6Down Then
        If Scene_IsHome() Then
            Scene_SetActiveScene($SCENE_TYPE_STAFF_ROOM)
        Else
            Scene_SetActiveScene($SCENE_TYPE_HOME)
        EndIf
    EndIf
    ; F8 = grille de navigation (NavClass_HandleDebugKey)
    If $bF9Now And Not $bF9Down Then
        $g_bSceneZoneDebugEnabled = Not $g_bSceneZoneDebugEnabled
        $g_iSceneZoneDebugCursorX = Render_ScreenToWorldX($g_tEngine[$ENGINE_MOUSE_X])
        $g_iSceneZoneDebugCursorY = Render_ScreenToWorldY($g_tEngine[$ENGINE_MOUSE_Y])
        $g_iSceneZoneDebugSelectedAsset = -1
        $g_sSceneZoneDebugSelectedAssetName = ""
        $g_iSceneZoneDebugSelectedAssetWorldX = 0
        $g_iSceneZoneDebugSelectedAssetWorldY = 0
        $g_iSceneZoneDebugPointCount = 0
    EndIf
    If $bF1Now And Not $bF1Down Then
        If ChezSoi_IsActive() Then
            ; Dans l'ecran Chez soi, F1 bascule le mode debug competences (#253).
            ChezSoi_ToggleDebugMode()
        Else
            Skills_DebugToggleRandomHand()
            Render_InvalidateHudCache()
        EndIf
    EndIf
    If $bF2Now And Not $bF2Down Then
        Skills_DebugChangeRandomHandPage(-1)
        Render_InvalidateHudCache()
    EndIf
    If $bF3Now And Not $bF3Down Then
        Skills_DebugChangeRandomHandPage(1)
        Render_InvalidateHudCache()
    EndIf
    ; B = declenche manuellement un passage de bus dans la rue (issue #309).
    If $bBNow And Not $bBDown And Scene_IsSchool() Then
        Bus_TriggerManualPass()
    EndIf
    ; P = declenche manuellement un passage du passant et son chien (issue #662).
    If $bPNow And Not $bPDown And Scene_IsSchool() Then
        PassantDog_TriggerManualPass()
    EndIf
    ; K = declenche manuellement un passage du skateboarder (issue #664).
    If $bKNow And Not $bKDown And Scene_IsSchool() Then
        Skater_TriggerManualPass()
    EndIf
    ; V = declenche manuellement un passage du voleur (issue #666).
    If $bVNow And Not $bVDown And Scene_IsSchool() Then
        Voleur_TriggerManualPass()
    EndIf
    ; M = declenche manuellement un passage du motard (issue #676).
    If $bMNow And Not $bMDown And Scene_IsSchool() Then
        Moto_TriggerManualPass()
    EndIf
    ; X = declenche manuellement un passage du vieux (issue #680).
    If $bXNow And Not $bXDown And Scene_IsSchool() Then
        Vieux_TriggerManualPass()
    EndIf
    ; T = declenche manuellement une traversee du prof de couloir (issue #772).
    If $bTNow And Not $bTDown And Scene_IsSchool() Then
        CorridorProf_TriggerManualPass()
    EndIf
    ; G = debug du moteur de particules (US #787) : joue une explosion sous la
    ; souris. $ENGINE_MOUSE_* est en pixels de la game view quand le curseur est
    ; dans la zone de jeu (Input_HandleMouse le convertit via
    ; RenderOutGameUi_ScreenToGamePoint) ; la couche, elle, est a la resolution du
    ; monde -- d'ou le passage par Render_ScreenToWorld* puis Gfx_WorldToLayer*.
    ; Hors zone de jeu la souris vaut les coordonnees de l'UI, qui n'y
    ; correspondent pas : l'effet n'est joue que curseur dans la scene.
    If $bGNow And Not $bGDown And $g_bMouseInGameView Then
        Gfx_PlayAtWorld($TCS_GFX_EXPLOSION, _
                Render_ScreenToWorldX($g_tEngine[$ENGINE_MOUSE_X]), _
                Render_ScreenToWorldY($g_tEngine[$ENGINE_MOUSE_Y]))
    EndIf
    ; A = coupe / retablit les animations (US #1075, cf. AnimToggle.au3).
    If $bANow And Not $bADown Then
        Anim_Toggle()
    EndIf
    ; N = force le decor de Noel allume / eteint (issue #1200, cf. XmasDecor.au3).
    If $bNNow And Not $bNDown Then
        Xmas_ToggleDebug()
    EndIf
    ; $ (VK_OEM_1 du clavier AZERTY) = lance la fete de toutes les competences
    ; (issue #1367).
    Local $bDollarNow = Input_IsKeyDown(0xBA)
    If $bDollarNow And Not $bDollarDown Then
        Celebration_Start()
    EndIf
    $bDollarDown = $bDollarNow

    If $bCtrlNow Then
        Local $bCameraChanged = false
        If $bArrowLeftNow Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_X] -= $iCameraSpeed
            $bCameraChanged = True
        EndIf
        If $bArrowRightNow Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_X] += $iCameraSpeed
            $bCameraChanged = True
        EndIf
        If $bArrowUpNow Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] -= $iCameraSpeed
            $bCameraChanged = True
        EndIf
        If $bArrowDownNow Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] += $iCameraSpeed
            $bCameraChanged = True
        EndIf
        If($bCameraChanged) Then
            ConsoleWrite($g_tCamera[$CAMERA_MANUAL_OFFSET_X] & ", " & $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] & @CRLF)
        EndIf
    Else
        Local $bArrowPressed = ($bArrowLeftNow Or $bArrowRightNow Or $bArrowUpNow Or $bArrowDownNow)
        Local $iTempMoveInterval = 100

        If Not $bArrowPressed Then
            $hTempMoveTimer = 0
            $hTempMoveHoldTimer = 0
        Else
            If $hTempMoveHoldTimer = 0 Then
                $hTempMoveHoldTimer = TimerInit()
            EndIf

            Local $iHoldMs = TimerDiff($hTempMoveHoldTimer)
            Local $iHoldMsMax = 1000
            If $iHoldMs > $iHoldMsMax Then
                $iHoldMs = $iHoldMsMax
            EndIf

            $iTempMoveInterval = 100 - (($iHoldMs / $iHoldMsMax) * 100)
        EndIf

        If $bArrowPressed And ($hTempMoveTimer = 0 Or TimerDiff($hTempMoveTimer) >= $iTempMoveInterval) Then
            Local $bTempMoveChanged = False

            If $g_bSceneZoneDebugEnabled And $g_iSceneZoneDebugPointCount > 0 Then
                If $bArrowLeftNow Then
                    $g_iSceneZoneDebugPoint1X -= 1
                    If $g_iSceneZoneDebugPointCount >= 2 Then
                        $g_iSceneZoneDebugPoint2X -= 1
                    EndIf
                    $bTempMoveChanged = True
                EndIf
                If $bArrowRightNow Then
                    $g_iSceneZoneDebugPoint1X += 1
                    If $g_iSceneZoneDebugPointCount >= 2 Then
                        $g_iSceneZoneDebugPoint2X += 1
                    EndIf
                    $bTempMoveChanged = True
                EndIf
                If $bArrowUpNow Then
                    $g_iSceneZoneDebugPoint1Y -= 1
                    If $g_iSceneZoneDebugPointCount >= 2 Then
                        $g_iSceneZoneDebugPoint2Y -= 1
                    EndIf
                    $bTempMoveChanged = True
                EndIf
                If $bArrowDownNow Then
                    $g_iSceneZoneDebugPoint1Y += 1
                    If $g_iSceneZoneDebugPointCount >= 2 Then
                        $g_iSceneZoneDebugPoint2Y += 1
                    EndIf
                    $bTempMoveChanged = True
                EndIf
                If $bTempMoveChanged Then
                    SceneZoneDebug_LogCurrentSelection()
                EndIf
            ElseIf Not $g_bSceneZoneDebugEnabled Then
                If $bArrowLeftNow Then
                    $tempMoveX -= 1
                    $bTempMoveChanged = True
                EndIf
                If $bArrowRightNow Then
                    $tempMoveX += 1
                    $bTempMoveChanged = True
                EndIf
                If $bArrowUpNow Then
                    $tempMoveY -= 1
                    $bTempMoveChanged = True
                EndIf
                If $bArrowDownNow Then
                    $tempMoveY += 1
                    $bTempMoveChanged = True
                EndIf
            EndIf

            If $bTempMoveChanged And Not $g_bSceneZoneDebugEnabled Then
                ConsoleWrite($tempMoveX & ", " & $tempMoveY & @CRLF)
                Render_InvalidateAllCaches()
            EndIf

            $hTempMoveTimer = TimerInit()
        EndIf
    EndIf

    $bNumpadPlusDown = $bNumpadPlusNow
    $bNumpadMinusDown = $bNumpadMinusNow
    $bNumpadZeroDown = $bNumpadZeroNow
    $bNumpadOneDown = $bNumpadOneNow
    $bNumpadTwoDown = $bNumpadTwoNow
    $bNumpadThreeDown = $bNumpadThreeNow
    If $bF4Now And Not $bF4Down Then
        Perf_Toggle()
    EndIf

    $bF5Down = $bF5Now
    $bF6Down = $bF6Now
    $bF9Down = $bF9Now
    $bF1Down = $bF1Now
    $bF2Down = $bF2Now
    $bF3Down = $bF3Now
    $bF4Down = $bF4Now
    $bBDown = $bBNow
    $bPDown = $bPNow
    $bKDown = $bKNow
    $bVDown = $bVNow
    $bMDown = $bMNow
    $bXDown = $bXNow
    $bTDown = $bTNow
    $bGDown = $bGNow
    $bADown = $bANow
    $bNDown = $bNNow
EndFunc

; Solde tous les survols de scene en cours (US #752). Les branches modales de
; Input_HandleMouse rendent la main AVANT le gate de survol : sans ce reset, les
; popups de survol (nom de decor, fenetre de classe, action rest room, bulle
; « leve la main »...) resteraient figees a l'ecran pendant toute la duree de la
; modale. Le drapeau force-dirty fait recalculer le survol des la frame qui suit
; la fermeture, sans attendre le filet periodique du gate.
; Le kind de survol salle des profs / chambre vaut -1 quand rien n'est survole
; (les enums $SR_HIT_* / $HOME_HIT_* demarrent a 0).
Func Input_ResetSceneHover()
    $g_iHudHoverType = $HUD_SLOT_NONE
    $g_iHudHoverIndex = -1
    $g_iRestRoomHoveredActionSkillId = -1
    $g_iHomeHoveredValeurId = $VALEUR_HOVER_NONE
    $g_bClassWindowHovered = False
    $g_bClassLightSwitchHovered = False
    $g_sClassDecorHoverName = ""
    $g_sHomeDecorHoverName = ""
    $g_iStaffRoomHoverKind = -1
    $g_iStaffRoomHoverDecorIndex = -1
    $g_iHomeHoverKind = -1
    $g_iHomeHoverDecorIndex = -1
    $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
    AssistVisual_UpdateHover(-1, -1)
    RaiseHand_UpdateHover(-1, -1)
    ClassroomObject_UpdateHover(-1, -1)
    RenderOutGameUi_ResetHover()
    $g_bHoverForceDirty = True
EndFunc

; Saisie souris (issue #495) : hover global + clics par overlay/scene, dans
; l'ordre d'origine (chaque overlay actif consomme le clic et sort). Extraite de
; Input_Handle sans reordonner. $bEnterNow/$bEnterDown et $bMouseRightDown, qui ne
; servent qu'ici, y sont desormais declares.
Func Input_HandleMouse()
    Static $bMouseRightDown = False
    Static $bEnterDown = False
    Local $bEnterNow = Input_IsKeyDown(0x0D)

    Local $aCursor = GUIGetCursorInfo($g_tEngine[$ENGINE_GUI])
    If IsArray($aCursor) Then
        Local $iUiMouseX = Int($aCursor[0] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
        Local $iUiMouseY = Int($aCursor[1] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
        Local $iGameMouseX = $iUiMouseX
        Local $iGameMouseY = $iUiMouseY
        Local $bMouseInGameView = RenderOutGameUi_ScreenToGamePoint($iUiMouseX, $iUiMouseY, $iGameMouseX, $iGameMouseY)
        $g_bMouseInGameView = $bMouseInGameView
        $g_tEngine[$ENGINE_MOUSE_X] = ($bMouseInGameView ? $iGameMouseX : $iUiMouseX)
        $g_tEngine[$ENGINE_MOUSE_Y] = ($bMouseInGameView ? $iGameMouseY : $iUiMouseY)
        If $g_bSceneZoneDebugEnabled Then
            If $bMouseInGameView Then
                $g_iSceneZoneDebugCursorX = Render_ScreenToWorldX($g_tEngine[$ENGINE_MOUSE_X])
                $g_iSceneZoneDebugCursorY = Render_ScreenToWorldY($g_tEngine[$ENGINE_MOUSE_Y])
            EndIf
        EndIf
        Local $bLeftDown = ($aCursor[2] <> 0)
        Local $bLeftPressed = ($bLeftDown And Not $g_tEngine[$ENGINE_MOUSE_LEFT_DOWN])
        Local $bRightDown = ($aCursor[3] <> 0)
        Local $bRightPressed = ($bRightDown And Not $bMouseRightDown)
        $g_tEngine[$ENGINE_MOUSE_LEFT_DOWN] = $bLeftDown
        $bMouseRightDown = $bRightDown

        ; Bulle du tutoriel (issue #1204) : par-dessus tout, interface verrouillee
        ; (interfaceLocked de l'original). Un clic gauche n'importe ou, zone de
        ; jeu ou non, passe a la bulle suivante ; rien d'autre n'est survole.
        If Tutorial_IsVisible() Then
            Input_ResetSceneHover()
            $g_bMouseInGameView = False
            If $bLeftPressed Then Tutorial_HandleClick()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Fete de toutes les competences (issue #1367) : un clic la coupe. Le
        ; bandeau principal reste actif (issue #1384) : un clic sur l'une de ses
        ; icones termine la fete (sans delai de garde, navigation voulue) puis
        ; ouvre la page demandee ; la fete n'est jamais reprise au retour.
        If Celebration_IsActive() Then
            Input_ResetSceneHover()
            $g_bMouseInGameView = False
            RenderOutGameUi_UpdateTopBarHover($iUiMouseX, $iUiMouseY)
            If $bLeftPressed Then
                If RenderOutGameUi_GetTopBarIconAt($iUiMouseX, $iUiMouseY) >= 0 Then
                    Celebration_Stop()
                    RenderOutGameUi_HandleTopBarClick($iUiMouseX, $iUiMouseY)
                Else
                    Celebration_HandleClick()
                EndIf
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Overlay tableau "valeur" (issue #429) : modal. Tant qu'il est ouvert, un
        ; clic (gauche ou droit) n'importe ou le ferme et est consomme ; aucune
        ; autre action ne se declenche.
        If ValeurTableau_IsOpen() Then
            Input_ResetSceneHover()
            If $bLeftPressed Or $bRightPressed Then ValeurTableau_Close()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Dessin d'enfant (issue #1177) : modal de la meme facon, un clic le ferme.
        If KidsDrawing_IsOpen() Then
            Input_ResetSceneHover()
            If $bLeftPressed Or $bRightPressed Then KidsDrawing_Close()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Overlay de message d'erreur (issue #644) : modal. Un clic (gauche ou
        ; droit) n'importe ou le ferme et est consomme ; aucune autre action.
        If ErrorOverlay_IsOpen() Then
            Input_ResetSceneHover()
            If $bLeftPressed Or $bRightPressed Then ErrorOverlay_Close()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Message d'une mise en scene (issue #1187) : meme modalite, le clic le
        ; ferme et la cinematique qui l'attend reprend.
        If MessageOverlay_IsOpen() Then
            Input_ResetSceneHover()
            If $bLeftPressed Or $bRightPressed Then MessageOverlay_Close()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Overlay de deblocage d'action de chouchou (issue #764) : meme modalite
        ; que l'overlay d'erreur, un clic n'importe ou le ferme.
        If PetUnlockOverlay_IsOpen() Then
            Input_ResetSceneHover()
            If $bLeftPressed Or $bRightPressed Then PetUnlockOverlay_Close()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Alerte de jeu (issue #1291) : un clic sur sa bulle la ferme et est
        ; consomme, comme le pointAt de l'original.
        If $bLeftPressed And GameTip_HandleClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Selecteur d'attaque du mode debug (US #1016) : modal. Le survol met en
        ; avant la ligne visee, un clic gauche sur une ligne choisit l'attaque, un
        ; clic droit ou hors panneau annule. Le clic est consomme dans tous les cas.
        If DebugAttackPicker_IsOpen() Then
            Input_ResetSceneHover()
            DebugAttackPicker_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
            If $bLeftPressed Then
                DebugAttackPicker_HandleClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
            ElseIf $bRightPressed Then
                Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
                DebugAttackPicker_Close()
                Hud_ClearSelection()
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Popup d'achat d'objet (issue #693) : modale. Le survol met en avant la
        ; ligne visee ; un clic gauche resout (achat / annulation), un clic droit
        ; ou un clic hors popup l'annule. Le clic est consomme dans tous les cas.
        If BuyPopup_IsOpen() Then
            Input_ResetSceneHover()
            BuyPopup_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
            If $bLeftPressed Then
                BuyPopup_HandleClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
            ElseIf $bRightPressed Then
                BuyPopup_Close()
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Popup de reponse a un eleve qui leve la main (US #735) : modale, et
        ; SANS annulation (le prof doit repondre). Le survol met en avant la
        ; ligne visee, un clic gauche sur une ligne resout ; tout autre clic est
        ; consomme sans effet.
        If RaiseHand_IsChoiceOpen() Then
            Input_ResetSceneHover()
            RaiseHand_UpdateChoiceHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
            If $bLeftPressed Then
                RaiseHand_HandleChoiceClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Survol de l'assistant de cours (US #739) : hors du gate de survol, car
        ; l'assistant se deplace en permanence — sous un curseur immobile le gate
        ; ne rafraichirait le survol qu'une frame sur 12. Calcule AVANT le gate :
        ; la suppression du nom de decor, elle, le lit dans le gate.
        If $bMouseInGameView And Scene_IsSchool() Then
            AssistVisual_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
        Else
            AssistVisual_UpdateHover(-1, -1)
        EndIf

        ; Gate des hit-tests de survol (issue #565) : souris immobile, camera
        ; stable et aucun clic => les cibles de survol n'ont pas change, on
        ; garde l'etat du frame precedent. Un filet periodique (12 frames,
        ; meme tolerance que le cache de l'UI hors-jeu) rattrape les objets
        ; qui bougent sous un curseur immobile.
        Static $iHoverLastMouseX = -99999
        Static $iHoverLastMouseY = -99999
        Static $iHoverLastCameraX = -99999
        Static $iHoverLastCameraY = -99999
        Static $iHoverFramesSinceRefresh = 999
        $iHoverFramesSinceRefresh += 1
        Local $bHoverDirty = ($bLeftPressed Or $bRightPressed Or $g_bHoverForceDirty Or _
                $iUiMouseX <> $iHoverLastMouseX Or $iUiMouseY <> $iHoverLastMouseY Or _
                Render_GetSnappedCameraX() <> $iHoverLastCameraX Or _
                Render_GetSnappedCameraY() <> $iHoverLastCameraY Or _
                $iHoverFramesSinceRefresh >= 12)
        $g_bHoverForceDirty = False
        If $bHoverDirty Then
            $iHoverLastMouseX = $iUiMouseX
            $iHoverLastMouseY = $iUiMouseY
            $iHoverLastCameraX = Render_GetSnappedCameraX()
            $iHoverLastCameraY = Render_GetSnappedCameraY()
            $iHoverFramesSinceRefresh = 0
        EndIf

        ; Bandeau de menu superieur (issue #247) : hover + clic geres globalement,
        ; sur tous les ecrans, avant les autres handlers. La barre est en haut,
        ; hors de la game-view, donc un clic dedans n'est jamais "in game view".
        If $bHoverDirty Then
            RenderOutGameUi_UpdateTopBarHover($iUiMouseX, $iUiMouseY)
        EndIf
        If $bLeftPressed And RenderOutGameUi_HandleTopBarClick($iUiMouseX, $iUiMouseY) Then
            $bEnterDown = $bEnterNow
            Return
        EndIf

        If Input_IsKeyDown(0x1B) Then
            $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
        EndIf

        ; Ecran « Grandes vacances » (issue #391) : seuls ses boutons/icones
        ; reagissent ; le bandeau superieur est deja traite plus haut.
        If GrandesVacances_IsActive() Then
            If $bLeftPressed Then
                GrandesVacances_HandleClick($iUiMouseX, $iUiMouseY)
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Ecran « Chez soi » (issue #249) : read-only, seuls les onglets reagissent.
        ; Le bandeau (Jouer / Chez soi) est deja traite plus haut. Avant le choix de
        ; competence et le bilan, comme au rendu : ouvert depuis l'un d'eux par le
        ; bandeau, c'est lui qui est a l'ecran et qui recoit survols et clics.
        If ChezSoi_IsActive() Then
            ChezSoi_UpdateXpHover($iUiMouseX, $iUiMouseY)
            ChezSoi_UpdateSkillHover($iUiMouseX, $iUiMouseY)
            ChezSoi_UpdateCollectionHover($iUiMouseX, $iUiMouseY)
            ChezSoi_UpdateIconBlockHover($iUiMouseX, $iUiMouseY)
            If $bLeftPressed Then
                ChezSoi_HandleClick($iUiMouseX, $iUiMouseY)
            ElseIf $bRightPressed Then
                ; Mode debug (F1) de l'onglet collection : objet force (issue #1403).
                ChezSoi_HandleRightClick($iUiMouseX, $iUiMouseY)
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Ecran « Classement » (issue #1264) : lecture seule, seuls les onglets
        ; reagissent ; meme priorite que « Chez soi ».
        If RankingScreen_IsActive() Then
            RankingScreen_UpdateHover($iUiMouseX, $iUiMouseY)
            If $bLeftPressed Then
                RankingScreen_HandleClick($iUiMouseX, $iUiMouseY)
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Ecran « Forums » (issue #1265) : onglets, sujets et lien de retour.
        If ForumScreen_IsActive() Then
            ForumScreen_UpdateHover($iUiMouseX, $iUiMouseY)
            If $bLeftPressed Then
                ForumScreen_HandleClick($iUiMouseX, $iUiMouseY)
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        If SkillChoice_IsActive() Then
            SkillChoice_UpdateHover($iUiMouseX, $iUiMouseY)
            If $bLeftPressed Then
                SkillChoice_HandleClick($iUiMouseX, $iUiMouseY)
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        If MissionEnd_IsActive() Then
            MissionEnd_UpdateXpHover($iUiMouseX, $iUiMouseY)
            If $bLeftPressed Then
                MissionEnd_HandleClick($iUiMouseX, $iUiMouseY)
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Bouton « Grandes vacances » du hub (issue #391) : visible uniquement au
        ; plafond de grade, hors choix de mission. Un clic ouvre l'ecran Grandes
        ; vacances (retour vers le jeu).
        If $bLeftPressed And Not Mission_ShouldChooseOffer() And RenderOutGameUi_IsSeasonBreakRectHovered($iUiMouseX, $iUiMouseY) Then
            ; Grise une fois toutes les competences possedees (issue #1367) : le
            ; clic est absorbe sans rien ouvrir.
            If RenderOutGameUi_IsSeasonBreakEnabled() Then GrandesVacances_Enter(False)
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Boutons de volume Musique / Sons (issue #323) : visibles uniquement sur
        ; la vue de jeu normale (pas pendant le choix de mission). Traites avant
        ; le clic scene car ils surplombent le coin bas-droit de la zone de jeu.
        If $bLeftPressed And Not Mission_ShouldChooseOffer() And RenderOutGameUi_HandleVolumeButtonsClick($iUiMouseX, $iUiMouseY) Then
            $bEnterDown = $bEnterNow
            Return
        EndIf
        ; Bouton « Zoom » (issue #1338), meme rangee et meme visibilite.
        If $bLeftPressed And Not Mission_ShouldChooseOffer() And WindowZoom_HandleClick($iUiMouseX, $iUiMouseY) Then
            $bEnterDown = $bEnterNow
            Return
        EndIf
        ; Drapeaux du selecteur de langue (issue #1415), meme rangee (a gauche) et
        ; meme visibilite.
        If $bLeftPressed And Not Mission_ShouldChooseOffer() And LanguageSelector_HandleClick($iUiMouseX, $iUiMouseY) Then
            $bEnterDown = $bEnterNow
            Return
        EndIf
        ; Bouton « Signaler un bug » (issue #1096), sur la meme rangee et avec la
        ; meme visibilite. La fenetre est modale : le clic s'arrete la.
        If $bLeftPressed And Not Mission_ShouldChooseOffer() And RenderOutGameUi_IsReportBugButtonHit($iUiMouseX, $iUiMouseY) Then
            BugReportUi_Open()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Detail d'un eleve ouvert (message() de l'original, issue #1315) : la zone
        ; de jeu est verrouillee (interfaceLocked). Un clic, gauche ou droit, ne
        ; fait que le fermer, et plus rien n'y est survole. Les clics de debug F1
        ; sur ses lignes le gardent ouvert. La liste de la classe, hors zone de
        ; jeu, reste utilisable.
        If StudentInfo_IsDetailOpen() And $bMouseInGameView Then
            Input_ResetSceneHover()
            If $bLeftPressed And Debug_HandleDetailOverlayClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                ; Valeurs modifiees en debug : le detail reste ouvert.
            ElseIf $bLeftPressed Or $bRightPressed Then
                StudentInfo_CloseDetail()
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        If $g_bSceneZoneDebugEnabled And $bEnterNow And Not $bEnterDown Then
            SceneZoneDebug_CommitCurrentPoint()
        EndIf

        If $g_tScene[$SCENE_SELECTION_MODE] <> 1 Then
            $g_tScene[$SCENE_SELECTION_MODE] = 0
        EndIf

        If $bHoverDirty Then
            If $bMouseInGameView Then
                Hud_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                ; Occlusion unifiee (issue #721) : on resout l'objet du dessus AVANT
                ; toute lecture (survol d'action, nom de decor, popups) pour que
                ; tous partagent le meme resultat. Le resolveur gere lui-meme la
                ; priorite "objet devant" -> plus de garde ad-hoc.
                If Scene_IsStaffRoom() Then Scene_UpdateStaffRoomHover()
                If Scene_IsHome() Then Scene_UpdateHomeHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                $g_iRestRoomHoveredActionSkillId = Scene_GetHoveredRestRoomActionSkillId($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                ; Survol d'un tableau "valeur" en home (issue #431). Supprime quand
                ; l'overlay tableau (clic) est ouvert : il prend toute la zone de jeu.
                If ValeurTableau_IsOpen() Then
                    $g_iHomeHoveredValeurId = -1
                Else
                    $g_iHomeHoveredValeurId = Scene_GetHomeValeurIdAt($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                EndIf
                If Scene_IsSchool() Then
                    $g_tEngine[$ENGINE_HOVER_STUDENT] = Scene_GetHoveredStudent($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                    ; L'assistant (deja resolu au-dessus) est dessine DEVANT le
                    ; mur : il masque la popup de fenetre de rue et le decor.
                    $g_bClassWindowHovered = (Not $g_bAssistVisualHovered And Scene_IsPointOnWallStreetWindow($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]))
                    ; Interrupteur des neons (issue #1200), meme regime.
                    $g_bClassLightSwitchHovered = (Not $g_bAssistVisualHovered And Not $g_bClassWindowHovered And _
                            ClassLight_IsPointOnSwitch($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]))
                Else
                    $g_bClassWindowHovered = False
                    $g_bClassLightSwitchHovered = False
                EndIf
                ; Nom de l'objet de decor survole (issue #719) : les popups
                ; assistant et fenetre de classe sont prioritaires, on ne calcule
                ; le decor que sinon.
                If Scene_IsSchool() And Not $g_bClassWindowHovered And Not $g_bClassLightSwitchHovered And Not $g_bAssistVisualHovered Then
                    $g_sClassDecorHoverName = Scene_GetClassDecorHoverName($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                Else
                    $g_sClassDecorHoverName = ""
                EndIf
                ; Nom de decor de la chambre : depuis le resolveur unifie (cache
                ; deja rafraichi en tete du bloc). Le cadre "valeur" garde sa
                ; priorite (nom supprime si un cadre est survole).
                If Scene_IsHome() And $g_iHomeHoveredValeurId = $VALEUR_HOVER_NONE Then
                    $g_sHomeDecorHoverName = Scene_GetHomeDecorHoverNameResolved()
                Else
                    $g_sHomeDecorHoverName = ""
                EndIf
                ; Souris dans la zone de jeu : plus aucune cible de survol hors-jeu.
                ; Reset complet (pas seulement eleve/XP/note) sinon la popup
                ; « Objectif bonus » reste figee quand on file vers la classe (#577).
                RenderOutGameUi_ResetHover()
            Else
                $g_iHudHoverType = $HUD_SLOT_NONE
                $g_iHudHoverIndex = -1
                $g_iRestRoomHoveredActionSkillId = -1
                $g_iHomeHoveredValeurId = -1
                $g_bClassWindowHovered = False
                $g_bClassLightSwitchHovered = False
                $g_sClassDecorHoverName = ""
                $g_sHomeDecorHoverName = ""
                RenderOutGameUi_UpdateHover($iUiMouseX, $iUiMouseY)
                ; studentover de l'original : ignore tant que le detail est ouvert.
                $g_tEngine[$ENGINE_HOVER_STUDENT] = (StudentInfo_IsDetailOpen() ? -1 : $g_iOutUiHoveredStudent)
            EndIf
        EndIf

        ; Survol de la bulle « leve la main » (US #735) : hors du gate de survol,
        ; car elle oscille en permanence — sous un curseur immobile le gate ne
        ; rafraichirait le survol qu'une frame sur 12.
        If $bMouseInGameView And Scene_IsSchool() Then
            RaiseHand_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
            ; Objet au sol (US #745) : meme traitement hors gate, le glow de
            ; survol doit suivre la camera meme curseur immobile.
            ClassroomObject_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
        Else
            RaiseHand_UpdateHover(-1, -1)
            ClassroomObject_UpdateHover(-1, -1)
        EndIf

        If $g_bSceneZoneDebugEnabled Then
            If $bLeftPressed And $bMouseInGameView Then
                SceneZoneDebug_SelectHoveredAsset()
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Geste de « Plus de choix » en cours : il ne bloque pas les actions, un
        ; clic dans la scene le solde d'abord pour que l'action qu'il lance
        ; trouve James libre.
        If $bLeftPressed And $bMouseInGameView Then SceneScore_EndMoreSlotsScene()

        If Not $bMouseInGameView Then
            If $bLeftPressed Then
                ; Mode F1 : clic gauche sur la note d'un eleve (panneau gauche) = +1 (issue #343).
                If RenderOutGameUi_HandleClassListGradeDebugClick($iUiMouseX, $iUiMouseY, 1) Then
                    ; Ajustement de note en debug : on garde le detail eventuel ouvert.
                Else
                    RenderOutGameUi_HandleLeftClick($iUiMouseX, $iUiMouseY)
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                EndIf
            ElseIf $bRightPressed Then
                ; Mode F1 : clic droit sur la note d'un eleve (panneau gauche) = -1 (issue #343).
                If RenderOutGameUi_HandleClassListGradeDebugClick($iUiMouseX, $iUiMouseY, -1) Then
                    ; Ajustement de note en debug : on n'ouvre pas le detail.
                Else
                    ; jsCall("studentinfo") : detail de l'eleve de la liste, le
                    ; meme eleve le referme (issue #1315). Ligne relue sous la
                    ; souris : hors classe, le survol de la liste reste a -1.
                    Local $iListStudent = RenderOutGameUi_GetHoveredClassListStudent($iUiMouseX, $iUiMouseY)
                    If $iListStudent >= 0 And Not Mission_ShouldChooseOffer() Then StudentInfo_ToggleDetailFromList($iListStudent)
                EndIf
            EndIf
        ElseIf Scene_IsSchool() Then
            ; MAJ + clic gauche = clic droit (onClick de l'original, issue #1315).
            If $bLeftPressed And (Input_IsKeyDown(0x10) Or Input_IsKeyDown(0xA0) Or Input_IsKeyDown(0xA1)) Then
                $bLeftPressed = False
                $bRightPressed = True
            EndIf
            If $bLeftPressed Then
                If RaiseHand_HandleClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    ; Bulle « leve la main » (US #735) : elle flotte au-dessus de
                    ; la classe, elle prime donc sur les cibles de la scene.
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf Hud_HandleLeftClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf ClassroomObject_HandleClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    ; Ramassage de l'objet lance (US #745) : consomme l'action du
                    ; tour, comme un skill.
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf Scene_HandleColumnSelectionClick() Then
                    ; Skill a cible colonne (US #750) : traite AVANT le clic eleve,
                    ; pour qu'un clic sur une case vide comme sur un eleve de la
                    ; colonne selectionne la colonne entiere.
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf Scene_HandleRowSelectionClick() Then
                    ; Skill a cible rangee (US #844) : meme regle, la rangee entiere
                    ; est selectionnee, case vide comprise.
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf Scene_HandleStudentItemClick($g_tEngine[$ENGINE_HOVER_STUDENT]) Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf Scene_HandleDecorClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                Else
                    ; Clic dans le vide : l'action en attente de cible est
                    ; abandonnee (onClick de l'original, issue #1344). Un clic
                    ; sur un eleve, ou une cible refusee avec son message, n'est
                    ; pas un clic dans le vide : l'action reste en attente.
                    If $g_tEngine[$ENGINE_HOVER_STUDENT] < 0 And Not ErrorOverlay_IsOpen() Then
                        Hud_CancelPendingAction()
                    EndIf
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                EndIf
            EndIf

            ; onRightClick : detail de l'eleve survole (le detail ouvert, lui, a
            ; deja consomme le clic plus haut) ; hors de tout eleve, l'action en
            ; attente de cible est abandonnee (issue #1344).
            If $bRightPressed Then
                If $g_tEngine[$ENGINE_HOVER_STUDENT] >= 0 Then
                    StudentInfo_OpenDetail($g_tEngine[$ENGINE_HOVER_STUDENT])
                Else
                    Hud_CancelPendingAction()
                EndIf
            EndIf
        Else
            $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
            $g_iOutUiHoveredStudent = -1
            If $bLeftPressed Then
                If Mission_IsCurrentSceneSickLeave() Then
                    ; Arret maladie (game over) : aucune action possible ; restent
                    ; le bouton "Se lever !", la deco et les repliques de delire.
                    Scene_HandleSickLeaveClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                ElseIf Not Hud_HandleLeftClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    Scene_HandleDecorClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
                EndIf
                $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
            ElseIf $bRightPressed Then
                $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
            EndIf
        EndIf
        $bEnterDown = $bEnterNow
    Else
        ; Curseur hors de la fenetre : meme solde de survol que sous une modale.
        $g_tEngine[$ENGINE_MOUSE_LEFT_DOWN] = False
        Input_ResetSceneHover()
        $bEnterDown = $bEnterNow
    EndIf
EndFunc

; Vrai quand un ecran-overlay masque la scene ecole / staff / home et doit donc
; couper la musique d'ambiance (issue #329). Les cinematiques gerent leur propre
; pause/reprise et ne sont pas listees ici ; l'ecran « Chez soi » reste la scene
; HOME, sa musique continue.
Func Game_IsMusicBlocked()
    If Mission_ShouldChooseOffer() Then Return True ; ecran de choix de mission
    If MissionEnd_IsActive() Then Return True       ; ecran de fin de mission
    If SkillChoice_IsActive() Then Return True      ; ecran de choix de competence
    Return False
EndFunc

Func Game_Update()
    $g_tEngine[$ENGINE_DELTA_MS] = TimerDiff($g_tEngine[$ENGINE_FRAME_TIMER])
    $g_tEngine[$ENGINE_FRAME_TIMER] = TimerInit()

    ; Harnais de mesure perf (issue #565) : inactif sans perf_autopilot.flag.
    PerfAutopilot_Update()

    $g_iEngineFrameId += 1
    $g_tEngine[$ENGINE_FRAME_COUNTER] += 1
    If TimerDiff($g_tEngine[$ENGINE_FPS_TIMER]) >= 1000 Then
        $g_tEngine[$ENGINE_LAST_FPS] = $g_tEngine[$ENGINE_FRAME_COUNTER]
        $g_tEngine[$ENGINE_FRAME_COUNTER] = 0
        $g_tEngine[$ENGINE_FPS_TIMER] = TimerInit()
        ; FPS moyen par scene dans le journal (#1092) : une addition par seconde.
        Log_AddFpsSample($g_tEngine[$ENGINE_LAST_FPS])
    EndIf

    ; Audio : la musique d'ambiance suit la scene active et boucle. Place avant
    ; le return « Chez soi » pour tourner aussi sous les ecrans hors jeu.
    ; Sur tout ecran du bandeau autre que « Jouer » (Chez soi, Grandes vacances,
    ; Classement, Forum), c'est la musique du home (issue #1369).
    ; Hors des ecrans ecole / staff / home, on met la musique en pause (issue #329).
    ; En arret maladie a la maison, elle se tait jusqu'a la fin de la visite de
    ; l'infirmiere (issue #1151) : retenue posee AVANT la synchronisation.
    ; Sous-sections du profiler (issue #1191) : gardees en ligne, elles ne
    ; coutent qu'un test profiler eteint. Decoupe dans l'ordre des appels.
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_SOUND)
    HomeMedic_SyncMusic()
    ; Fete de toutes les competences (issue #1367) : musique de la maison, quelle
    ; que soit la scene sous elle.
    Local $bMusicOutGame = (ScreenNav_GetCurrent() <> $SCREEN_NAV_GAME)
    Local $bMusicBlocked = Game_IsMusicBlocked()
    Switch MusicRules_Source(Celebration_IsActive(), $bMusicOutGame)
        Case $MUSIC_SOURCE_HOME_CELEBRATION
            Sound_PlayMusic($SCENE_TYPE_HOME)
        Case Else
            ; Ecran hors jeu : musique du home. Sinon (retour sur « Jouer »
            ; compris), la scene active reprend la main.
            If Not Sound_UpdateOutGameMusic($bMusicOutGame, $bMusicBlocked) Then
                Sound_UpdateSceneMusic($bMusicBlocked)
            EndIf
    EndSwitch
    Sound_Update()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_SOUND)

    ; Fade de scene laisse par une cutscene terminee que plus personne ne
    ; reprend : resorption automatique generique. Avant le return « Chez soi »
    ; pour tourner quel que soit l'ecran affiche.
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_GFX)
    TeacherCutscene_UpdateOrphanSceneFade()

    ; Moteur de particules (US #787) : avance avant le return « Chez soi » pour
    ; que les effets en vol finissent leur vie meme derriere un ecran plein
    ; ecran, au lieu de se figer et de reapparaitre au retour. Au repos, il ne
    ; coute qu'un test de compteur.
    Gfx_Frame()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_GFX)

    ; Ecran « Chez soi » (issue #249) : la home est un decor read-only fige,
    ; aucune simulation ne tourne tant qu'il est ouvert. Idem pour l'ecran
    ; « Grandes vacances » (issue #391), statique tant qu'il est affiche, et pour
    ; les ecrans « Classement » (issue #1264) et « Forums » (issue #1265).
    If ChezSoi_IsActive() Or GrandesVacances_IsActive() Or RankingScreen_IsActive() Or ForumScreen_IsActive() Then
        Return
    EndIf
    ; Fete de toutes les competences (issue #1367) : seuls ses feux d'artifice
    ; et sa fin avancent.
    If Celebration_IsActive() Then
        Celebration_Update()
        Return
    EndIf

    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_TEACHER)
    Teacher_Update()
    ; Pas et poussiere de tous les marcheurs (US #1163).
    WalkFx_Update()
    Camera_Update()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_TEACHER)
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_HUD)
    Hud_UpdateDisplayedResources()
    ; Bouillonnement de la jauge de self-control (US #944) : apres la mise a jour
    ; de la valeur animee des PV, qu'il lit pour son remplissage.
    HudOrbFx_Update()
    ; Trainee de perte (US #948) : meme raison d'etre ici, la machine a etats lit
    ; la valeur animee des PV pour detecter la fin de descente de hudLife.
    HudLifeLossFx_Update()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_HUD)
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_FX)
    Teacher_UpdateHpChanges()
    Teacher_UpdateTwinoidAura()
    Teacher_UpdateTapTexts()
    Teacher_UpdateCorrectCopiesGrades()
    Student_UpdateGradeFlashes()
    Particles_Update()
    Shockwaves_Update()
    ForeignAssistant_Update()
    RenderOutGameUi_UpdateHoverArrowAnimation()
    SkillRoulette_Update()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_FX)
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_AMBIENCE)
    ; Livreur de packs (US #830) : hors du bloc "ecole" pour que le filet de
    ; secours (credit de l'objet paye + remise a zero) joue aussi si la scene
    ; change en pleine livraison. No-op tant qu'aucune livraison n'est en cours.
    Livreur_Update()
    ; Visite de l'infirmiere (issue #1151) : declenchee a l'arrivee a la maison en
    ; arret maladie, rangee (boucle sick.wav comprise) des qu'on en sort.
    HomeMedic_Update()
    ; Ambiance hors classe (issue #1177) : plasma, objets perdus, feuilles et
    ; eclairs de la salle des profs, gemissements de l.arret maladie.
    OffClassAmbience_Update()
    ; James au tableau, en attente du joueur : phrases de cours (issue #1179).
    TeacherBoardSay_Update()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_AMBIENCE)
    ; Mises en scene de skill mises a jour dans TOUTES les scenes (colonne
    ; $SKILLMOD_UPDATE_ALWAYS du registre) : « Exercice », « Fusil hypodermique »
    ; et « Sonnerie ». Hors du bloc « ecole » a dessein -- c'est ce qui rabaisse le
    ; drapeau d'ecriture des eleves en quittant la classe, et ce qui permet a une
    ; vague de se solder toute seule si la scene change en plein vol au lieu de
    ; faire patienter la cinematique jusqu'a son timeout (le son de la sonnerie,
    ; lui, continuerait de retentir).
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_SKILL_ANIM)
    SkillAnim_UpdateAlways()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_SKILL_ANIM)

    If Scene_IsSchool() Then
        If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_STREET)
        ReplayText_Update()
        DecorFx_Update()
        ; Acteurs de rue : coupes avec les animations (US #1075), rearmes a
        ; chaque bascule par Anim_Toggle, et retenus pendant la cinematique
        ; d'arrivee (issue #1175). Le scooter de James, lui, joue dans la
        ; cinematique d'arrivee et en suit le mode instantane.
        Local $bStreetActorsFree = StreetActor_UpdateArrivalHold() And Not Anim_IsDisabled()
        If $bStreetActorsFree Then
            Bus_Update()
            PassantDog_Update()
            Skater_Update()
            Voleur_Update()
            Moto_Update()
        EndIf
        JamesScooter_Update()
        If $bStreetActorsFree Then Vieux_Update()
        ; Vieillissement des nuages de fumee des deux vehicules, en un seul
        ; passage et HORS de leurs automates : un nuage deja cree continue de
        ; s'estomper meme apres le depart du vehicule (issue #980).
        StreetSmoke_UpdateAll()
        If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_STREET)
        If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_STUDENTS)
        StudentWalk_Update()
        MoveTableAnim_Update()
        If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_STUDENTS)
        ; Mises en scene de skill qui n'ont de sens qu'en classe (colonne
        ; $SKILLMOD_UPDATE du registre).
        If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_SKILL_ANIM)
        SkillAnim_UpdateSchool()
        If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_SKILL_ANIM)
        If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_STUDENTS)
        HeadTraits_Update($g_tEngine[$ENGINE_DELTA_MS])
        StateFx_Update()
        If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_STUDENTS)
        If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_ACTORS)
        AssistVisual_Update()
        ; Eleve recu qui attend dehors (issue #1187) : arme son entree avant
        ; LateStudent_Update, qui la demarre.
        BonusStudent_Update()
        LateStudent_Update()
        RaiseHand_Update()
        ClassroomObject_Update()
        ; Mise en scene de l'attaque d'eleve en cours (US #1006) : AVANT
        ; StudentAttacks_DispatchPendingTurn plus bas, qui ne lance le tour
        ; suivant qu'une fois celle-ci soldee.
        StudentAttackAnim_Update()
        ; Avion en papier en vol (US #1009) : APRES la partition qui le lance, pour
        ; qu'il avance des la frame de son depart.
        StudentPaperPlane_Update()
        CourseAssistant_UpdateDwayneSeatParticles()
        ; Le dirlo du couloir est un passant : retenu, lui aussi, jusqu'a la fin
        ; de l'arrivee en classe (issue #1177).
        If $bStreetActorsFree Then CorridorProf_Update()
        If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_ACTORS)
        If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_STUDENTS)
        Student_UpdateHeadTurns()
        Student_UpdateLossIcons()
        Student_UpdatePopIcons()
        Student_UpdatePendingDefeatBoredomClears()
        If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_STUDENTS)
        If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_UP_TURN)
        Skills_UpdatePendingSequencedAttacks()
        ; Changement de tour mis en attente (issue #810) : solde ici, une fois
        ; l'action de James entierement resolue et AVANT la riposte des eleves,
        ; pour que la verification de fin de cours (faite dans
        ; Scene_AdjustTurnElapsed) voie l'etat final de la classe.
        Scene_UpdatePendingTurnAdvance()
        StudentAttacks_DispatchPendingTurn()
        StudentAttacks_UpdatePopup()
        GameTip_Update()
        ; Cloture de tour des assistants (issue #615) : avant le check de fin
        ; de mission pour que l'XP bonus de Peggy compte dans le cours.
        CourseAssistant_UpdateTurnSettlement()
        ; Crise de nerfs mise en attente derriere une autre cinematique (issue
        ; #749) : elle demarre ici, avant que la cause de fin GAMEOVER ne soit
        ; consommee plus bas et avant le tirage de la main du tour suivant.
        CrisisCutscene_UpdatePending()
        Skills_EnsureTurnHand()
        If $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Then
            If MissionEnd_IsActive() Then
                $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE
            ElseIf School_IsCourseEndCutsceneRunning() Then
                ; Cinematique de fin de cours en cours (issue #638) : la cause
                ; reste posee (HUD verrouille via Hud_AreInteractionsLocked) et
                ; le bilan sera declenche par son callback de fin.
            ElseIf TeacherCutscene_IsActive() Or CrisisCutscene_IsPending() Then
                ; Une cinematique tient encore James (lancer de skill, crise de
                ; nerfs, echange avec un eleve...) : la cause reste posee
                ; (issue #749). Sans cette attente, le bilan s'ouvrait par-dessus
                ; et coupait la cinematique — le craquage nerveux et la sonnerie
                ; de fin de cours n'etaient plus joues. La crise se termine par
                ; son propre MissionEnd_Trigger(GAMEOVER), les fins victorieuses
                ; repassent par la cinematique de sortie de classe une fois James
                ; libre.
            ElseIf UBound($g_aStudentLossIcons) = 0 And UBound($g_aStudentPendingDefeatBoredomClears) = 0 And UBound($g_aPendingSequencedAttacks) = 0 And Not GameFeedback_IsBusy() Then
                ; Fin victorieuse : cinematique de sortie de classe d'abord
                ; (issue #638) ; sinon (game over...) bilan direct comme avant.
                If Not School_TryStartCourseEndCutscene($g_iMissionPendingEndCause) Then
                    MissionEnd_Trigger($g_iMissionPendingEndCause)
                    $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE
                EndIf
            EndIf
        EndIf
        If $g_bPerfEnabled Then Perf_End($PERF_SECTION_UP_TURN)
    EndIf

    ; Blocage des actions et voile du focus (issue #1200) : apres tout ce qui
    ; peut lancer ou solder une mise en scene dans la frame.
    ActionLock_Update()
    FocusVeil_Update()
    CineBands_Update()
    Xmas_Update()
    ; Tutoriel (issue #1204) : sa file suit le blocage des actions de la frame.
    Tutorial_Update()

    ; Animations coupees (US #1075) : en dernier, pour que rien de ce qui a ete
    ; lance dans la frame ne soit rendu.
    Anim_Update()
EndFunc

Func RenderOutGameUi_UpdateHoverArrowAnimation()
    If $g_iOutUiHoveredStudent < 0 Then
        $g_fOutUiHoverArrowAnimMs = 0
        Return
    EndIf

    $g_fOutUiHoverArrowAnimMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fOutUiHoverArrowAnimMs >= ($OUT_UI_HOVER_ARROW_PERIOD_MS * 8) Then
        $g_fOutUiHoverArrowAnimMs = Mod($g_fOutUiHoverArrowAnimMs, $OUT_UI_HOVER_ARROW_PERIOD_MS)
    EndIf
EndFunc

; Convertit une vitesse de l'echelle unique (px monde / seconde) vers l'unite
; interne des acteurs d'axe (unites k / milliseconde), issue #992. Appelee a la
; declaration des constantes $X_SPEED_K, donc une fois au demarrage : les
; modules ne reglent que des px/s, jamais un k.
Func Speed_ToAxisK($fPxPerSec)
    Return $fPxPerSec / ($AXIS_PX_PER_K * 1000)
EndFunc

; Delta de la frame en secondes, borne pour les DEPLACEMENTS (issue #992).
; Chaque marcheur portait sa copie de ce clamp ; il vit ici desormais.
; Borne basse : une frame mesuree a 0 ms (timer trop fin) ferait un pas nul et
; figerait l'acteur. Borne haute : apres un gel (chargement, fenetre bougee),
; un delta de plusieurs centaines de ms teleporterait l'acteur au bout de son
; trajet, en traversant les murs et les tables au passage.
; Reserve au deplacement : les files d'effets qui vieillissent une duree de vie
; (particules, icones de perte, lissage du HUD) veulent le delta REEL et gardent
; leur propre lecture -- les borner ferait deriver leurs durees en cas de gel.
Func Engine_GetMoveDeltaSeconds()
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return 0.016
    ElseIf $fDeltaSeconds > 0.05 Then
        Return 0.05
    EndIf
    Return $fDeltaSeconds
EndFunc

; Etat du focus de la frame, releve une fois en tete de boucle (issue #1037) :
; le DllCall etait paye deux fois par frame, par Input_Handle et par
; Teacher_Update, pour une valeur qui ne peut pas changer entre les deux.
Func Engine_RefreshWindowActive()
    If $g_tEngine[$ENGINE_GUI] = 0 Then
        $g_bEngineWindowActive = False
        Return
    EndIf
    $g_bEngineWindowActive = (_WinAPI_GetForegroundWindow() = $g_tEngine[$ENGINE_GUI])
EndFunc

Func Engine_IsGameWindowActive()
    ; Harnais de mesure perf (issue #565) : pendant une session autopilote,
    ; l'input est traite comme si la fenetre etait active (le focus ne peut
    ; pas etre donne au jeu depuis une session automatisee). Teste en direct,
    ; il ne coute rien.
    If $g_bPerfApForceActive Then
        Return True
    EndIf
    If $g_tEngine[$ENGINE_GUI] = 0 Then
        Return False
    EndIf
    Return $g_bEngineWindowActive
EndFunc

Func Camera_Update()
    Local $iBaseTargetX = 0
    Local $iBaseTargetY = 0
    Local $iViewWidth = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH]
    If $iViewWidth <= 0 Then
        $iViewWidth = $GAME_VIEW_WIDTH
    EndIf
    Local $iMaxCameraX = $g_tCamera[$CAMERA_WORLD_WIDTH] - Int($iViewWidth / $WORLD_RENDER_SCALE)
    Local $iMaxCameraY = $g_tCamera[$CAMERA_WORLD_HEIGHT] - $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    If $iMaxCameraX < 0 Then
        $iMaxCameraX = 0
    EndIf
    If $iMaxCameraY < 0 Then
        $iMaxCameraY = 0
    EndIf

    Local $iCutsceneCameraX = 0
    Local $iCutsceneCameraY = 0
    If Room_GetCutsceneCameraTarget($iCutsceneCameraX, $iCutsceneCameraY) Then
        If $iCutsceneCameraX < 0 Then
            $iCutsceneCameraX = 0
        ElseIf $iCutsceneCameraX > $iMaxCameraX Then
            $iCutsceneCameraX = $iMaxCameraX
        EndIf
        If $iCutsceneCameraY < 0 Then
            $iCutsceneCameraY = 0
        ElseIf $iCutsceneCameraY > $iMaxCameraY Then
            $iCutsceneCameraY = $iMaxCameraY
        EndIf
        $g_tCamera[$CAMERA_TARGET_X] = $iCutsceneCameraX
        $g_tCamera[$CAMERA_TARGET_Y] = $iCutsceneCameraY
        $g_tCamera[$CAMERA_X] = $iCutsceneCameraX
        $g_tCamera[$CAMERA_Y] = $iCutsceneCameraY
        Return
    EndIf

    Local $iIntroMs = TimerDiff($g_tCamera[$CAMERA_INTRO_TIMER])
    If $iIntroMs < 0 Then
        $iBaseTargetX = $g_tScene[$SCENE_PROF_X] - 70
        $iBaseTargetY = $g_tScene[$SCENE_PROF_Y] - 65
    Else
        $iBaseTargetX = $g_tScene[$SCENE_ROOM_CENTER_X] - Int(($iViewWidth / $WORLD_RENDER_SCALE) / 2) + 12
        $iBaseTargetY = $g_tScene[$SCENE_ROOM_CENTER_Y] - Int($g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] / 2) - 21
    EndIf

    If $g_tCamera[$CAMERA_MANUAL_OFFSET_X] < -$iBaseTargetX Then
        $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = -$iBaseTargetX
    ElseIf $g_tCamera[$CAMERA_MANUAL_OFFSET_X] > $iMaxCameraX - $iBaseTargetX Then
        $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = $iMaxCameraX - $iBaseTargetX
    EndIf

    If $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] < -$iBaseTargetY Then
        $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = -$iBaseTargetY
    ElseIf $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] > $iMaxCameraY - $iBaseTargetY Then
        $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = $iMaxCameraY - $iBaseTargetY
    EndIf

    ; Menu de personnalisation de la maison (issue #1380) : decalage tweene de
    ; tweenScroll / centerScroll. Pendant le tween, la camera suit la courbe
    ; sans lissage ; les bornes s'elargissent du decalage (la camera de
    ; l'original n'en a pas, le fond peint toute la vue au-dela du monde).
    Local $fMenuDx = 0, $fMenuDy = 0
    Local $bMenuTween = False
    If Scene_IsHome() Then
        $bMenuTween = HomeDecoMenu_UpdateCameraOffset($fMenuDx, $fMenuDy)
    EndIf

    $g_tCamera[$CAMERA_TARGET_X] = $iBaseTargetX + $g_tCamera[$CAMERA_MANUAL_OFFSET_X] + $fMenuDx
    $g_tCamera[$CAMERA_TARGET_Y] = $iBaseTargetY + $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] + $fMenuDy

    If Anim_IsDisabled() Or $bMenuTween Then
        ; Animations coupees (US #1075) : la camera est posee sur sa cible.
        $g_tCamera[$CAMERA_X] = $g_tCamera[$CAMERA_TARGET_X]
        $g_tCamera[$CAMERA_Y] = $g_tCamera[$CAMERA_TARGET_Y]
    Else
        $g_tCamera[$CAMERA_X] += ($g_tCamera[$CAMERA_TARGET_X] - $g_tCamera[$CAMERA_X]) * 0.11
        $g_tCamera[$CAMERA_Y] += ($g_tCamera[$CAMERA_TARGET_Y] - $g_tCamera[$CAMERA_Y]) * 0.11
    EndIf

    Local $fMinCameraX = ($fMenuDx < 0) ? $fMenuDx : 0
    Local $fMinCameraY = ($fMenuDy < 0) ? $fMenuDy : 0
    Local $fMaxCameraX = $iMaxCameraX + (($fMenuDx > 0) ? $fMenuDx : 0)
    Local $fMaxCameraY = $iMaxCameraY + (($fMenuDy > 0) ? $fMenuDy : 0)
    If $g_tCamera[$CAMERA_X] < $fMinCameraX Then
        $g_tCamera[$CAMERA_X] = $fMinCameraX
    EndIf
    If $g_tCamera[$CAMERA_Y] < $fMinCameraY Then
        $g_tCamera[$CAMERA_Y] = $fMinCameraY
    EndIf
    If $g_tCamera[$CAMERA_X] > $fMaxCameraX Then
        $g_tCamera[$CAMERA_X] = $fMaxCameraX
    EndIf
    If $g_tCamera[$CAMERA_Y] > $fMaxCameraY Then
        $g_tCamera[$CAMERA_Y] = $fMaxCameraY
    EndIf
EndFunc

Func Render_Frame()
    ; Page « reste » du profiler (issue #1191) : ce qui tourne entre les sections.
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_RE_LAYOUT)
    RenderOutGameUi_UpdateLayout()
    ; Les ecrans plein ecran (chez soi, choix de skill, bilan) recouvrent toute
    ; l'UI hors-jeu sans toucher sa cle de cache : on l'invalide tant qu'ils sont
    ; affiches pour forcer un redraw complet au retour dans la scene (sinon seule
    ; la zone de jeu est redessinee et l'overlay reste visible) (issue #347).
    If ChezSoi_IsActive() Or SkillChoice_IsActive() Or MissionEnd_IsActive() Or GrandesVacances_IsActive() Or RankingScreen_IsActive() Or ForumScreen_IsActive() Or Celebration_IsActive() Then
        RenderOutGameUi_RequestRedraw()
    EndIf
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_RE_LAYOUT)
    ; Fete de toutes les competences (issue #1367) : par-dessus tout ecran, avec
    ; le bandeau principal en overlay (issue #1384). Ecran non defilant : offset 0.
    If Celebration_IsActive() Then
        Celebration_Render($g_tEngine[$ENGINE_LOGICAL_GFX])
        RenderOutGameUi_DrawTopBar($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If GrandesVacances_IsActive() Then
        ; Ecran statique : deux panneaux papier en cache plein ecran (issue #391).
        ; Le bandeau superieur est dessine a part comme pour Chez soi / le bilan.
        ; Ecran non defilant : offset 0 (US #887).
        GrandesVacances_Render()
        RenderOutGameUi_DrawTopBar($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If ChezSoi_IsActive() Then
        ; Ecran statique : home read-only + liste des deblocages (issue #249).
        ; Le bandeau est dessine dans la page defilante par ChezSoi_Render.
        ChezSoi_Render()
        ; Jauge d'XP pleine animee par-dessus la page en cache (issue #1365).
        RenderOutGameUi_DrawSidebarXpBarFx($g_tEngine[$ENGINE_LOGICAL_GFX], $g_iChezSoiScrollY)
        ; Popup d'experience au survol, dessinee hors cache par-dessus l'ecran
        ; (le cache plein ecran est re-blitte chaque frame) (issue #383).
        ChezSoi_DrawXpPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Popup des cases Chapeaux / Assistants de la colonne de gauche, non
        ; agrandie comme elle (issue #1396).
        ChezSoi_DrawIconBlockPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Popup nom + description au survol d'une competence debloquee (issue #387),
        ; egalement hors cache plein ecran. Agrandies avec la partie de la page
        ; qu'elles commentent (issue #1340).
        ZoomedPage_BeginPopup()
        ChezSoi_DrawSkillPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Popup d'objet de collection au survol, meme principe (US #783).
        ChezSoi_DrawCollectionPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        ZoomedPage_EndPopup()
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If RankingScreen_IsActive() Then
        ; Ecran « Classement » (issue #1264) : meme strategie que Chez soi (page
        ; defilante en cache, bandeau et popups du bloc XP par-dessus).
        RankingScreen_Render()
        RenderOutGameUi_DrawSidebarXpBarFx($g_tEngine[$ENGINE_LOGICAL_GFX], $g_iRankingScrollY)
        RankingScreen_DrawPopups($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If ForumScreen_IsActive() Then
        ; Ecran « Forums » (issue #1265) : meme strategie que le classement.
        ForumScreen_Render()
        RenderOutGameUi_DrawSidebarXpBarFx($g_tEngine[$ENGINE_LOGICAL_GFX], $g_iForumScrollY)
        ForumScreen_DrawPopups($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If SkillChoice_IsActive() Then
        ; Ecran statique : meme strategie de couche en cache que le bilan.
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_SKILL_CHOICE, SkillChoice_BuildCacheKey(), True)
        ; Surbrillance de la ligne survolee hors cache, par-dessus le calque :
        ; le survol ne reconstruit plus la page entiere (issue #563). Avant le
        ; bandeau du haut, qui reste dessine par-dessus.
        SkillChoice_DrawHoverOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Bandeau decale du defilement : la page defile en un bloc (US #887).
        SkillChoice_DrawTopBarOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If MissionEnd_IsActive() Then
        ; Ecran statique : pre-compose dans une couche en cache (blit SourceCopy)
        ; au lieu de re-tiler fond/papier et re-creer fonts/brushes a chaque frame.
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_MISSION_END, MissionEnd_BuildCacheKey(), True)
        ; Jauge d'XP pleine animee par-dessus le calque (issue #1365).
        MissionEnd_DrawXpBarFx($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Bouton Continuer / Valider hors cache, par-dessus le calque : le survol
        ; change sa couleur sans reconstruire la page (issue #599).
        MissionEnd_DrawContinueButtonOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Le bandeau du haut est dessine avant les popups pour qu'elles s'affichent
        ; par dessus lui (issue #419). Ecran non defilant : offset 0 (US #887).
        RenderOutGameUi_DrawTopBar($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Popup d'experience au survol, dessinee hors cache par-dessus le bilan
        ; (le calque est blit a chaque frame, le survol se rafraichit donc seul) (issue #349).
        ; Toutes ses infobulles commentent la partie agrandie par le zoom de la
        ; fenetre : agrandies elles aussi (issue #1340).
        ZoomedPage_BeginPopup()
        MissionEnd_DrawXpPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        ZoomedPage_EndPopup()
        Render_Present()
        Show_Fps()
        Return
    EndIf
    Perf_Begin($PERF_SECTION_OUTUI)
    ; Boutons du bas (issue #1193) : un changement de leur etat demande le
    ; redessin de l'UI hors-jeu, AVANT la decision ci-dessous.
    RenderOutGameUi_SyncVolumeButtons()
    Local $bCanClearOnlyGameView = Not Mission_ShouldChooseOffer()
    Local $bRedrawOutGameUi = (Not $bCanClearOnlyGameView) Or RenderOutGameUi_ShouldRedraw()
    If $bRedrawOutGameUi Then
        _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_LOGICAL_GFX], $BG_COLOR)
        RenderOutGameUi_Draw(True)
    Else
        RenderOutGameUi_ClearGameViewRect()
        ; Jauge d'XP pleine : seule animation de l'UI figee, redessinee chaque
        ; frame par-dessus le buffer garde (issue #1365). Sauf sous l'infobulle
        ; du bouton « Grandes vacances », qui la recouvre : elle reste figee le
        ; temps du survol plutot que d'effacer l'infobulle.
        If Not $g_iOutUiHoveredSeasonBreak Then RenderOutGameUi_DrawHubXpBarFx($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; UI figee : une popup stabilisee (VISIBLE) est deja dans le buffer, on la
        ; maintient « vue cette frame » pour que PopupAnim_DrawExpiring ne la fasse
        ; pas disparaitre. La zone de jeu (redessinee) ne recouvre pas ces popups
        ; du panneau de gauche (issue #698).
        PopupAnim_KeepAliveTarget($g_tEngine[$ENGINE_LOGICAL_GFX])
    EndIf
    Perf_End($PERF_SECTION_OUTUI)
    RenderOutGameUi_DrawGameView()
    ; Couche du moteur de particules (US #787) : composee dans le buffer logique
    ; a la position de la game view, donc par-dessus la scene ET le HUD (plan
    ; DP_INTERF du SWF d'origine). Au repos, elle ne blitte rien.
    Perf_Begin($PERF_SECTION_GFX_COMPOSITE)
    Gfx_Composite()
    Perf_End($PERF_SECTION_GFX_COMPOSITE)
    ; Zoom de la zone de jeu (issue #1338) : la vue, particules comprises, est
    ; grossie depuis son coin. Rien a faire en x1.
    RenderOutGameUi_ZoomGameView()
    ; Boutons de volume Musique / Sons, dessines APRES le blit de la game view
    ; pour rester visibles en bas a droite de la zone de jeu (issue #323).
    ; Seulement quand l'UI hors-jeu vient d'etre redessinee (issue #1193) : ils
    ; sont hors de la vue de jeu, le buffer les conserve entre deux redessins.
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_RE_VOLUME)
    If $bRedrawOutGameUi Then RenderOutGameUi_DrawVolumeButtons($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Infobulle du bouton « Zoom » grise (issue #1338) : chaque frame, elle
    ; deborde sur la vue de jeu qui vient d'etre redessinee.
    If Not Mission_ShouldChooseOffer() Then WindowZoom_DrawTip($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Infobulle du selecteur de langue (issue #1415), meme principe.
    If Not Mission_ShouldChooseOffer() Then LanguageSelector_DrawTip($g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_RE_VOLUME)
    Perf_Begin($PERF_SECTION_PRESENT)
    Render_Present()
    Perf_End($PERF_SECTION_PRESENT)
    If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_RE_TITLE)
    Show_Fps()
    If $g_bPerfEnabled Then Perf_End($PERF_SECTION_RE_TITLE)
EndFunc

; Titre de la fenetre, avec la version (#1090). En release : fixe, sans FPS ni
; resume du profiler, pose une seule fois.
Func Show_Fps()
    Local Static $lastFps = Null
    Local Static $sLastPerfSummary = ""
    Local Static $bReleaseTitleSet = False
    If $GAME_IS_RELEASE Then
        If Not $bReleaseTitleSet Then
            $bReleaseTitleSet = True
            WinSetTitle($g_tEngine[$ENGINE_GUI], "", $GAME_TITLE & " " & $GAME_VERSION)
        EndIf
        Return
    EndIf
    Local $sPerfSummary = Perf_GetSummary()
    If $g_tEngine[$ENGINE_LAST_FPS] <> $lastFps Or $sPerfSummary <> $sLastPerfSummary Then
        $lastFps = $g_tEngine[$ENGINE_LAST_FPS]
        $sLastPerfSummary = $sPerfSummary
        Local $sTitle = $GAME_TITLE & " " & $GAME_VERSION & " " & $g_tEngine[$ENGINE_LAST_FPS] & "fps"
        If $sPerfSummary <> "" Then
            $sTitle &= " | " & $sPerfSummary
        EndIf
        WinSetTitle($g_tEngine[$ENGINE_GUI], "", $sTitle)
    EndIf
EndFunc

; Grille de navigation de la salle active (F8) et repere au sol du clic de
; deplacement hors classe (US #1160, #1165).
Func Render_DrawNavOverlay($hGraphics)
    NavClass_DrawDebug($hGraphics)
    NavRoom_DrawFeedback($hGraphics)
EndFunc

Func Render_DrawSceneZoneDebug($hGraphics)
    If Not $g_bSceneZoneDebugEnabled Or $hGraphics = 0 Then
        Return
    EndIf

    Local $iCursorScreenX = Render_WorldToScreenX($g_iSceneZoneDebugCursorX)
    Local $iCursorScreenY = Render_WorldToScreenY($g_iSceneZoneDebugCursorY)
    Local $iCrossRadius = Render_ScaledSize($SCENE_ZONE_DEBUG_CURSOR_SIZE)
    If $iCrossRadius < 4 Then
        $iCrossRadius = 4
    EndIf
    Local $iCrossHalfWidth = $iCrossRadius * 2
    Local $iCrossHalfHeight = $iCrossRadius

    Local $hCursorPen = _GDIPlus_PenCreate($SCENE_ZONE_DEBUG_CURSOR_COLOR, 1)
    If $hCursorPen <> 0 Then
        _GDIPlus_GraphicsDrawLine($hGraphics, $iCursorScreenX - $iCrossHalfWidth, $iCursorScreenY - $iCrossHalfHeight, $iCursorScreenX + $iCrossHalfWidth, $iCursorScreenY + $iCrossHalfHeight, $hCursorPen)
        _GDIPlus_GraphicsDrawLine($hGraphics, $iCursorScreenX - $iCrossHalfWidth, $iCursorScreenY + $iCrossHalfHeight, $iCursorScreenX + $iCrossHalfWidth, $iCursorScreenY - $iCrossHalfHeight, $hCursorPen)
        _GDIPlus_PenDispose($hCursorPen)
    EndIf

    Local $hPointBrush = Render_CreateSolidBrush($SCENE_ZONE_DEBUG_POINT_COLOR)
    If $hPointBrush <> 0 Then
        If $g_iSceneZoneDebugPointCount >= 1 Then
            Local $iPoint1ScreenX = Render_WorldToScreenX($g_iSceneZoneDebugPoint1X)
            Local $iPoint1ScreenY = Render_WorldToScreenY($g_iSceneZoneDebugPoint1Y)
            _GDIPlus_GraphicsFillEllipse($hGraphics, $iPoint1ScreenX - 3, $iPoint1ScreenY - 3, 6, 6, $hPointBrush)
        EndIf
        If $g_iSceneZoneDebugPointCount >= 2 Then
            Local $iPoint2ScreenX = Render_WorldToScreenX($g_iSceneZoneDebugPoint2X)
            Local $iPoint2ScreenY = Render_WorldToScreenY($g_iSceneZoneDebugPoint2Y)
            _GDIPlus_GraphicsFillEllipse($hGraphics, $iPoint2ScreenX - 3, $iPoint2ScreenY - 3, 6, 6, $hPointBrush)
        EndIf
        _GDIPlus_BrushDispose($hPointBrush)
    EndIf

    If $g_iSceneZoneDebugPointCount >= 2 Then
        Local $iTopWorldX = 0
        Local $iTopWorldY = 0
        Local $iBottomWorldX = 0
        Local $iBottomWorldY = 0
        SceneZoneDebug_GetDiamondVertices($g_iSceneZoneDebugPoint1X, $g_iSceneZoneDebugPoint1Y, $g_iSceneZoneDebugPoint2X, $g_iSceneZoneDebugPoint2Y, $iTopWorldX, $iTopWorldY, $iBottomWorldX, $iBottomWorldY)
        Local $iTopScreenX = Render_WorldToScreenX($iTopWorldX)
        Local $iTopScreenY = Render_WorldToScreenY($iTopWorldY)
        Local $iRightScreenX = Render_WorldToScreenX($g_iSceneZoneDebugPoint2X)
        Local $iRightScreenY = Render_WorldToScreenY($g_iSceneZoneDebugPoint2Y)
        Local $iBottomScreenX = Render_WorldToScreenX($iBottomWorldX)
        Local $iBottomScreenY = Render_WorldToScreenY($iBottomWorldY)
        Local $iLeftScreenX = Render_WorldToScreenX($g_iSceneZoneDebugPoint1X)
        Local $iLeftScreenY = Render_WorldToScreenY($g_iSceneZoneDebugPoint1Y)
        Local $hDiamondPen = _GDIPlus_PenCreate($SCENE_ZONE_DEBUG_DIAMOND_COLOR, 1)
        If $hDiamondPen <> 0 Then
            _GDIPlus_GraphicsDrawLine($hGraphics, $iLeftScreenX, $iLeftScreenY, $iTopScreenX, $iTopScreenY, $hDiamondPen)
            _GDIPlus_GraphicsDrawLine($hGraphics, $iTopScreenX, $iTopScreenY, $iRightScreenX, $iRightScreenY, $hDiamondPen)
            _GDIPlus_GraphicsDrawLine($hGraphics, $iRightScreenX, $iRightScreenY, $iBottomScreenX, $iBottomScreenY, $hDiamondPen)
            _GDIPlus_GraphicsDrawLine($hGraphics, $iBottomScreenX, $iBottomScreenY, $iLeftScreenX, $iLeftScreenY, $hDiamondPen)
            _GDIPlus_PenDispose($hDiamondPen)
        EndIf
    EndIf

    Local $sDebugLabel = "Zone debug"
    If $g_sSceneZoneDebugSelectedAssetName <> "" Then
        $sDebugLabel = $g_sSceneZoneDebugSelectedAssetName
    EndIf
    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sDebugLabel, $iCursorScreenX + Render_ScaledOffset(0), $iCursorScreenY + Render_ScaledOffset(10), 1, $COLOR_WHITE, $COLOR_BLACK)
EndFunc

; Couche d'interface de la maison, dessinee apres la vague de l'arret maladie
; pour ne pas onduler avec la scene (issue #1179) : chrono « Se lever ! », nom de
; l'objet survole et menu de deco. Les bulles (infirmiere, livreur) passent par
; SpeechBubble_DrawAll, elles aussi apres la vague.
Func Render_DrawHomeUiOverlays($hGraphics)
    If $hGraphics = 0 Or Not Scene_IsHome() Then Return
    Render_DrawRoomChrono()
    HomeDecoMenu_Render($hGraphics)
EndFunc

; Tips au curseur (man.tip de l'original, couche DP_TIP) : au-dessus de toute
; l'interface de la zone de jeu, HUD et tutoriel compris, sans le shake de la
; scene (issue #1258).
Func Render_DrawMouseTips($hGraphics)
    If $hGraphics = 0 Then Return
    ; Bouton orange et chrono (maison, salle des profs, issue #1321) : poses
    ; devant le decor, leur infobulle passe seule.
    If RoomChronoTip_Draw($hGraphics) Then Return
    If Scene_IsHome() Then
        OffClassAmbience_DrawHomeDecorNameTip($hGraphics, $g_sHomeDecorHoverName)
    ElseIf Scene_IsSchool() Then
        ; Objet au sol (iso/DroppedObject.hx l. 26, issue #1286) : pose devant le
        ; decor, son infobulle passe avant celles du decor.
        If ClassroomObject_IsHoverTipVisible() Then
            Render_DrawDecorNameTip($hGraphics, "PickUp")
            Return
        EndIf
        Render_DrawClassWindowTip()
        Render_DrawDecorNameTip($hGraphics, $g_sClassDecorHoverName)
        ; Popup nom + description de l'assistant de cours (US #739).
        AssistVisual_DrawHoverTip($hGraphics)
    EndIf
EndFunc

Func Render_DrawScene()
    ; Page « scene » du profiler (issue #1191) : sous-sections gardees en ligne,
    ; un test chacune profiler eteint.
    Local $bPerf = $g_bPerfEnabled
    Perf_Begin($PERF_SECTION_STATIC)
    If $bPerf Then Perf_Begin($PERF_SECTION_SC_STATIC_BLIT)
    ; Couloir vide (issue #1193) : la couche statique et le calque de la salle
    ; active partent en un seul blit, et il n'y a plus rien a glisser entre eux.
    Local $bActiveRoomDrawn = Render_DrawStaticScene(Render_IsSchoolCorridorEmpty())
    If $bPerf Then Perf_End($PERF_SECTION_SC_STATIC_BLIT)
    ; US #830 : le decor de l'ecole est coupe en deux au bord du bloc de la salle
    ; active. Entre les deux blits se glissent James et le livreur quand ils
    ; marchent dans le couloir : ils passent donc derriere le mur de la salle
    ; sans qu'aucun element de decor ne change d'ordre ni ne soit redessine.
    If Scene_IsSchool() And Not $bActiveRoomDrawn Then
        If $bPerf Then Perf_Begin($PERF_SECTION_SC_CORRIDOR)
        Render_DrawSchoolCorridorActors()
        Render_DrawSchoolActiveRoomLayer($g_tEngine[$ENGINE_LOGICAL_GFX])
        If $bPerf Then Perf_End($PERF_SECTION_SC_CORRIDOR)
    EndIf
    ; Mur masque de la classe 0 : il terminait la couche statique, il se
    ; dessine desormais par frame juste apres son blit (issue #565).
    If Scene_IsSchool() And Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) = 0 And $g_tEngine[$ENGINE_STATIC_BITMAP] <> 0 Then
        If $bPerf Then Perf_Begin($PERF_SECTION_SC_MASKED_WALL)
        Render_DrawActiveRoomMaskedWallOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        If $bPerf Then Perf_End($PERF_SECTION_SC_MASKED_WALL)
    EndIf
    ; Decor anime de l'original (issue #1177), sorti des couches statiques et
    ; redessine a sa place : aquarium et lumiere des fenetres de la salle active,
    ; horloge sous la salle des profs.
    If $bPerf Then Perf_Begin($PERF_SECTION_SC_LIVE_DECOR)
    If Scene_IsSchool() Then
        ; Neons de la salle active (issue #1200) : sur le sol, sous la lumiere des
        ; fenetres (DP_BG_FX, sous les Iso de l'original) et sous les acteurs.
        ClassLight_DrawNeons($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawActiveRoomLiveDecor($g_tEngine[$ENGINE_LOGICAL_GFX])
    ElseIf Scene_IsStaffRoom() Then
        DecorAnim_DrawStaffRoomClock($g_tEngine[$ENGINE_LOGICAL_GFX])
    EndIf
    If $bPerf Then Perf_End($PERF_SECTION_SC_LIVE_DECOR)
    Perf_End($PERF_SECTION_STATIC)
    Render_DrawShockwaves()

    If Scene_IsSchool() Then
        ; Prof d'ambiance dans le couloir (issue #626) : figurant d'arriere-plan,
        ; dessine apres le decor du couloir et avant les entites de la classe.
        CorridorProf_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
        Perf_Begin($PERF_SECTION_CLASSROOM)
        ; Lumiere au sol d'un eleve vaincu (issue #1137) : posee sur le sol, AVANT les
        ; tables et les eleves, qui passent donc devant elle.
        If $bPerf Then Perf_Begin($PERF_SECTION_SC_CLASS_FX)
        GroundGlow_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
        If $bPerf Then Perf_End($PERF_SECTION_SC_CLASS_FX)
        ; Tri, groupes de tables et acteurs : mesures dans la fonction.
        Render_DrawDepthSortedClassroom()
        If $bPerf Then Perf_Begin($PERF_SECTION_SC_CLASS_FX)
        ; Aureole du chouchou (US #828) : apres le tri de profondeur, donc devant
        ; l'eleve et devant les tables. Elle redessine elle-meme les points de
        ; vie/ennui par-dessus, qui doivent rester au premier plan.
        PetAureole_Draw()
        ; Bulles de sommeil (US #818) : apres le tri de profondeur, donc devant
        ; toutes les tables -- l'effet gagne sur tout, comme le KO. Reste sous le
        ; foreground : un eleve masque par le mur de sa salle l'est aussi.
        SleepBubble_Draw()
        ; Particules des visuels d'etat (US #934) : les bulles du ramollo, semees
        ; en boucle sur sa tete. Meme rang que les deux passes ci-dessus.
        StateVfx_DrawParticles()
        If $bPerf Then Perf_End($PERF_SECTION_SC_CLASS_FX)
        Perf_End($PERF_SECTION_CLASSROOM)
        Perf_Begin($PERF_SECTION_FOREGROUND)
        ; Mur masque des classes 1 et 2 : il ouvrait la couche foreground,
        ; il se dessine desormais par frame juste avant son blit (issue #565).
        If $g_hSchoolForegroundBitmap <> 0 And Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) >= 1 Then
            If $bPerf Then Perf_Begin($PERF_SECTION_SC_MASKED_WALL)
            Render_DrawActiveRoomMaskedWallOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
            If $bPerf Then Perf_End($PERF_SECTION_SC_MASKED_WALL)
        EndIf
        If $bPerf Then Perf_Begin($PERF_SECTION_SC_FG_BLIT)
        ; Decor de rue (wall_street / bg_street) : toujours devant TOUTES les
        ; salles, quelle que soit la classe active (issue #670). Il est cuit dans
        ; le calque de premier plan, apres son contenu (issue #1193) : un seul
        ; blit. Sans calque, les deux sont dessines en direct, dans cet ordre.
        If $g_hSchoolForegroundBitmap <> 0 Then
            Local $iFgBlitOffsetX = 0
            Local $iFgBlitOffsetY = 0
            Render_GetStaticSceneBlitOffset($iFgBlitOffsetX, $iFgBlitOffsetY)
            _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hSchoolForegroundBitmap, $iFgBlitOffsetX, $iFgBlitOffsetY)
        Else
            Render_DrawRoomsForegroundToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) + 2)
            Render_DrawRoomPlanOutsideFixedToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_1_Y], $g_tScene[$SCENE_ROOM_2_X], $g_tScene[$SCENE_ROOM_2_Y], $g_tScene[$SCENE_ROOM_3_X], $g_tScene[$SCENE_ROOM_3_Y])
        EndIf
        If $bPerf Then Perf_End($PERF_SECTION_SC_FG_BLIT)
        If $bPerf Then Perf_Begin($PERF_SECTION_SC_FG_STREET)
        ; Abri, puis voleur/skateur/passant/vieux/bus/motard d'ambiance (issue
        ; #670) : tous apres le bg_street (issues #309/#662/#664/#666/#676/#680).
        ; Le vieux passe DERRIERE le bus (issue #772) : il marche sur le trottoir
        ; du fond, le bus roule sur la chaussee au premier plan.
        Render_DrawAbriToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tScene[$SCENE_ROOM_3_X], $g_tScene[$SCENE_ROOM_3_Y])
        ; James qui fuit dans la rue (crise de nerfs, issue #1175) : sorti du tri
        ; de la classe, il passe devant le decor de la rue.
        If Teacher_IsInStreet() Then Render_DrawTeacher()
        Voleur_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Skater_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        PassantDog_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Vieux_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Bus_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Moto_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        JamesScooter_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Objets de decor en cours d'animation (skully/bonaparte/hamster exclus du
        ; bake statique, globe hors classe active) : dessines par-dessus la scene (issue #719).
        DecorFx_DrawAnimatedClassDecor($g_tEngine[$ENGINE_LOGICAL_GFX])
        If $bPerf Then Perf_End($PERF_SECTION_SC_FG_STREET)
        Perf_End($PERF_SECTION_FOREGROUND)
        Render_DrawOutUiHoveredStudentArrowToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Objet en vol (US #745) : par-dessus la scene, sans tri de profondeur
        ; (au sol il repasse par le tri, en acteur -6).
        ClassroomObject_DrawFlyingOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Avion en papier en vol (US #1009) : meme regime, par-dessus la scene.
        StudentPaperPlane_DrawFlyingOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawParticles()
        ; Focus sur l'acteur (issue #1200) : voile troue, par-dessus la scene et
        ; ses effets (DP_FOCUS de l'original).
        FocusVeil_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Lumiere de la classe (issue #1200), par-dessus le focus (DP_MASK de
        ; l'original) : voile clair autour de la salle active et obscurite de
        ; la salle, reunis en un calque (issue #1296).
        ClassLight_DrawSurround($g_tEngine[$ENGINE_LOGICAL_GFX])
        HeadTraits_Draw()
        Render_DrawTeacherHpChanges()
        ; Les textes "tap" de la classe sont dessines plus tard, dans
        ; Render_DrawOverlays : ils doivent passer DEVANT la popup d'attaque
        ; (« Oops! » du lanceur pendant « Passe un truc », US #745).
        Render_DrawStudentLossIcons()
        Render_DrawStudentPopIcons()
        ; Overlays de l'assistant de cours (issue #615) : projectile crotte de
        ; nez, dans la couche des textes flottants. Les bulles (assistant,
        ; Skully, livreur) passent par SpeechBubble_DrawAll (issue #1309).
        AssistVisual_DrawOverlays($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawGridSelection()
        Render_DrawNavOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Tips au curseur : poses plus tard, au-dessus du HUD (Render_DrawMouseTips).
        Return
    EndIf

    If Scene_IsHome() Then
        Perf_Begin($PERF_SECTION_CLASSROOM)
        Render_DrawHomeInteractiveGlows($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Le groupe mur SDB n'est plus dans la couche statique : il se dessine
        ; toujours apres les elements de la piece principale (glows compris),
        ; avant ou apres James selon sa position (couche arriere ici, couche
        ; avant dans Render_DrawHomeFrontLayerToGraphics).
        Render_DrawHomeSdbWallLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], False)
        Perf_End($PERF_SECTION_CLASSROOM)
        Perf_Begin($PERF_SECTION_FOREGROUND)
        ; Le livreur (issue #1211), trie contre James.
        Livreur_DrawInRoom($g_tEngine[$ENGINE_LOGICAL_GFX], False)
        ; Sapin de Noel (issue #1200), trie contre James.
        Xmas_DrawHomeTree($g_tEngine[$ENGINE_LOGICAL_GFX], False)
        Render_DrawTeacher()
        Xmas_DrawHomeTree($g_tEngine[$ENGINE_LOGICAL_GFX], True)
        Livreur_DrawInRoom($g_tEngine[$ENGINE_LOGICAL_GFX], True)
        ; L'infirmiere (issue #1151), sur la case de James et devant lui.
        HomeMedic_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawHomeFrontLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Perf_End($PERF_SECTION_FOREGROUND)
        Render_DrawParticles()
        Render_DrawTeacherHpChanges()
        Render_DrawTeacherTapTexts()
        ; Bulles de l'infirmiere, chrono, nom des objets et menu de deco : apres
        ; la vague de l'arret maladie (Render_DrawHomeUiOverlays, issue #1179).
        Render_DrawNavOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        Return
    EndIf

    Perf_Begin($PERF_SECTION_CLASSROOM)
    ; Resolution d'occlusion unique par frame (issue #721) : glows et popups en
    ; aval lisent le cache $g_iStaffRoomHoverKind au lieu de recalculer chacun.
    Scene_UpdateStaffRoomHover()
    ; Peggy triee contre James (issue #688) et, depuis qu'elle a cinq places,
    ; contre le bloc reunion (issue #1286) : quatre tranches possibles dans la
    ; frame, une seule la dessine (Render_GetStaffRoomPeggySlot).
    Render_DrawStaffRoomPeggyInSlot($g_tEngine[$ENGINE_LOGICAL_GFX], $PEGGY_SLOT_BEHIND_ALL)
    Render_DrawStaffRoomMeetingLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], False)
    Render_DrawStaffRoomInteractiveGlows($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawStaffRoomPeggyInSlot($g_tEngine[$ENGINE_LOGICAL_GFX], $PEGGY_SLOT_BEFORE_TEACHER)
    ; Eddy trie contre James (issue #1311) : avant lui quand James est devant.
    Render_DrawStaffRoomEddyInSlot($g_tEngine[$ENGINE_LOGICAL_GFX], $EDDY_SLOT_BEFORE_TEACHER)
    Perf_End($PERF_SECTION_CLASSROOM)
    Perf_Begin($PERF_SECTION_FOREGROUND)
    ; Le livreur (issue #1211), trie contre James.
    Livreur_DrawInRoom($g_tEngine[$ENGINE_LOGICAL_GFX], False)
    Render_DrawTeacher()
    Livreur_DrawInRoom($g_tEngine[$ENGINE_LOGICAL_GFX], True)
    Render_DrawStaffRoomOpenDoorToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawStaffRoomPeggyInSlot($g_tEngine[$ENGINE_LOGICAL_GFX], $PEGGY_SLOT_AFTER_TEACHER)
    Render_DrawStaffRoomMeetingLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], True)
    ; Eddy toujours par-dessus le bloc reunion (issue #696) : devant James, il
    ; se dessine apres la couche avant du bloc (issue #1311).
    Render_DrawStaffRoomEddyInSlot($g_tEngine[$ENGINE_LOGICAL_GFX], $EDDY_SLOT_FRONT)
    Render_DrawStaffRoomPeggyInSlot($g_tEngine[$ENGINE_LOGICAL_GFX], $PEGGY_SLOT_FRONT)
    Render_DrawStaffRoomFrontLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    Perf_End($PERF_SECTION_FOREGROUND)
    Render_DrawMeetingDepthDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawParticles()
    Render_DrawTeacherHpChanges()
    Render_DrawTeacherTapTexts()
    Render_DrawRoomChrono()
    Render_DrawNavOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawGridSelection()
    If $g_tScene[$SCENE_SELECTION_MODE] = 1 Then
        If Hud_IsSwapActionSelected() Or Hud_IsSeatActionSelected() Then
            For $i = 0 To UBound($g_aTables) - 1
                If Scene_IsTableOccupiedForMovement($i) Then
                    ContinueLoop
                EndIf
                Render_DrawEmptySeatGhost($i)
            Next
            Return
        EndIf

        ; Cible rangee (US #844) : jumeau du mode colonne, en balayant l'autre axe.
        If Hud_IsRowActionSelected() Then
            Local $iActiveRow = Scene_GetHoveredSelectionRow(True)
            For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
                If Not Scene_RowHasStudent($iRow) Then
                    ContinueLoop
                EndIf
                For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
                    Render_DrawGridCellAtPosition($iRow, $iCol, 0xFFF9F1D5, True, ($iRow = $iActiveRow))
                Next
            Next
            Return
        EndIf

        Local $iActiveCol = Scene_GetHoveredSelectionColumn(True)
        For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
            If Not Scene_ColumnHasStudent($iCol) Then
                ContinueLoop
            EndIf
            For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
                Render_DrawGridCellAtPosition($iRow, $iCol, 0xFFF9F1D5, True, ($iCol = $iActiveCol))
            Next
        Next
        Return
    EndIf
EndFunc

Func Render_DrawEmptySeatGhost($iTableIndex)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return
    EndIf
    If $g_aAssets[$ASSET_STUDENT_GHOST] = 0 Then
        Return
    EndIf

    Local $iX = Scene_GetTableWorldX($iTableIndex) + 11
    Local $iY = Scene_GetTableWorldY($iTableIndex) - 12
    Local $iScreenX = Render_WorldToScreenX($iX)
    Local $iScreenY = Render_WorldToScreenY($iY)
    Local $iSheetWidth = Render_GetAssetWidth($ASSET_STUDENT_GHOST)
    Local $iSheetHeight = Render_GetAssetHeight($ASSET_STUDENT_GHOST)
    Local $iFrameWidth = Int($iSheetWidth / 2)
    If $iFrameWidth < 1 Or $iSheetHeight < 1 Then
        Return
    EndIf

    ; Frame de survol reutilisee pour la place retenue en 1ere selection (US
    ; #994) : elle reste ainsi en surbrillance quand le curseur part ailleurs.
    Local $bSelected = (Scene_GetSwapSelectedEmptyTable() = $iTableIndex)
    Local $iSrcX = 0
    If Scene_IsEmptySeatHovered($iTableIndex) Or $bSelected Then
        $iSrcX = $iFrameWidth
    EndIf

    Local $iWidth = Render_ScaledSize($iFrameWidth)
    Local $iHeight = Render_ScaledSize($iSheetHeight)
    Local $iDrawX = $iScreenX + Int((Render_ScaledOffset(12) - $iWidth) / 2)
    Local $iDrawY = $iScreenY + Render_ScaledOffset(-2)
    ; Contour de la place retenue (US #996), dessine SOUS le fantome.
    If $bSelected Then
        Local $hGlow = Render_GetSwapEmptySeatGlow()
        If $hGlow <> 0 Then
            Local $iGlowPad = Render_ScaledSize($SWAP_EMPTY_SEAT_GLOW_RADIUS)
            ; Copie PARGB (issue #1039).
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], Render_GetGlowBlitBitmap($hGlow), _
                    $iDrawX - $iGlowPad, $iDrawY - $iGlowPad, _
                    Render_ScaledSize($iFrameWidth + ($SWAP_EMPTY_SEAT_GLOW_RADIUS * 2)), _
                    Render_ScaledSize($iSheetHeight + ($SWAP_EMPTY_SEAT_GLOW_RADIUS * 2)))
        EndIf
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$ASSET_STUDENT_GHOST], _
            $iSrcX, 0, $iFrameWidth, $iSheetHeight, $iDrawX, $iDrawY, $iWidth, $iHeight)
EndFunc

; Contour du fantome de la place retenue (US #996) : bitmap pre-calcule une fois
; par le noyau de glow generique, donc un seul DrawImage par frame. Halo
; EXTERIEUR seul ($bOutsideOnly) : le fantome est un contour creux, un
; debordement vers l'interieur se verrait au milieu du sprite.
Func Render_GetSwapEmptySeatGlow()
    If $g_hSwapEmptySeatGlow <> 0 Then
        Return $g_hSwapEmptySeatGlow
    EndIf
    If $g_aAssets[$ASSET_STUDENT_GHOST] = 0 Then
        Return 0
    EndIf

    Local $iFrameWidth = Int(Render_GetAssetWidth($ASSET_STUDENT_GHOST) / 2)
    Local $iFrameHeight = Render_GetAssetHeight($ASSET_STUDENT_GHOST)
    If $iFrameWidth < 1 Or $iFrameHeight < 1 Then
        Return 0
    EndIf

    ; Glow bati sur la frame de survol : c'est la seule dessinee quand la place
    ; est retenue, le contour epouse donc exactement le sprite affiche.
    Local $hFrame = Render_CreateBitmapFromImageFrame($g_aAssets[$ASSET_STUDENT_GHOST], _
            $iFrameWidth, 0, $iFrameWidth, $iFrameHeight)
    If $hFrame = 0 Then
        Return 0
    EndIf

    Local $aKernel = Render_BuildGlowKernelOffsets($SWAP_EMPTY_SEAT_GLOW_RADIUS, $JAMES_GLOW_COLOR_RGB, True)
    $g_hSwapEmptySeatGlow = Render_CreateGlowBitmapFromSource($hFrame, $aKernel, $SWAP_EMPTY_SEAT_GLOW_RADIUS, 24, True)
    _GDIPlus_BitmapDispose($hFrame)

    Render_RegisterDisposer("Render_DisposeSwapEmptySeatGlowCache")
    Return $g_hSwapEmptySeatGlow
EndFunc

Func Render_DisposeSwapEmptySeatGlowCache()
    If $g_hSwapEmptySeatGlow <> 0 Then
        Render_DisposeGlowBitmap($g_hSwapEmptySeatGlow)
        $g_hSwapEmptySeatGlow = 0
    EndIf
EndFunc

Func Render_DrawGridCellAtPosition($iRow, $iCol, $iColor, $bAllowEmptyGridCell, $bActive = False)
    Local $iWorldX = 0
    Local $iWorldY = 0
    If $bAllowEmptyGridCell Then
        Scene_GetGridCellWorldPosition($iRow, $iCol, $iWorldX, $iWorldY)
    ElseIf Not Scene_GetTableWorldPosition($iRow, $iCol, $iWorldX, $iWorldY) Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Render_DrawSelectionSprite($iScreenX + Render_ScaledSize(2), $iScreenY + Render_ScaledSize(6), $bActive)
EndFunc

Func Render_DrawSelectionSprite($iX, $iY, $bActive = False)
    Local $iAsset = $ASSET_SELECTION
    If $bActive And $g_aAssets[$ASSET_SELECTION_ACTIVE] <> 0 Then
        $iAsset = $ASSET_SELECTION_ACTIVE
    EndIf

    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $iX, $iY, $iWidth, $iHeight)
EndFunc

Func Render_DrawScreenGlowBitmapToGraphics($hGraphics, $hGlowBitmap, $iX, $iY, $iWidth, $iHeight)
    If $hGraphics = 0 Or $hGlowBitmap = 0 Then
        Return
    EndIf

    Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
    Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
    If $iGlowWidth < 1 Or $iGlowHeight < 1 Then
        Return
    EndIf

    Local $iGlowX = $iX - Int(($iGlowWidth - $iWidth) / 2)
    Local $iGlowY = $iY - Int(($iGlowHeight - $iHeight) / 2)
    ; Copie PARGB (issue #1039).
    _GDIPlus_GraphicsDrawImageRect($hGraphics, Render_GetGlowBlitBitmap($hGlowBitmap), $iGlowX, $iGlowY, $iGlowWidth, $iGlowHeight)
EndFunc

; La table de glyphes est STATIC : declaree en Local, AutoIt reconstruisait ses 80
; chaines a CHAQUE appel, et le compteur borde en demande neuf par chiffre. La
; brosse vient du cache partage (issue #737) plutot que d'un create/dispose par
; appel -- elle ne doit donc surtout pas etre disposee ici (issue #946).
Func Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iX, $iY, $iScale, $iColor)
    Local Static $aGlyphs[10][8] = [ _
        ["01110", "10001", "10001", "10001", "10001", "10001", "10001", "01110"], _
        ["00001", "00011", "00101", "00001", "00001", "00001", "00001", "00001"], _
        ["01110", "10001", "00001", "00010", "00100", "01000", "10000", "11111"], _
        ["01110", "10001", "00001", "00110", "00001", "00001", "10001", "01110"], _
        ["00010", "00110", "01010", "10010", "10010", "11111", "00010", "00010"], _
        ["11111", "10000", "10000", "11110", "00001", "00001", "10001", "01110"], _
        ["01110", "10001", "10000", "10110", "11001", "10001", "10001", "01110"], _
        ["11111", "00001", "00001", "00010", "00010", "00100", "00100", "00100"], _
        ["01110", "10001", "10001", "01110", "10001", "10001", "10001", "01110"], _
        ["01110", "10001", "10001", "10011", "01101", "00001", "10001", "01110"] _
    ]

    If $sDigit < "0" Or $sDigit > "9" Then
        Return
    EndIf

    Local $iDigit = Number($sDigit)
    Local $hBrush = Render_GetSolidBrush($iColor)
    If $hBrush = 0 Then
        Return
    EndIf

    For $iRow = 0 To 7
        For $iCol = 1 To 5
            If StringMid($aGlyphs[$iDigit][$iRow], $iCol, 1) = "1" Then
                _GDIPlus_GraphicsFillRect($hGraphics, $iX + (($iCol - 1) * $iScale), $iY + ($iRow * $iScale), $iScale, $iScale, $hBrush)
            EndIf
        Next
    Next
EndFunc

; Detail de l'eleve (clic droit) ou sa carte de survol : par-dessus toutes les
; bulles de dialogue (James, eleves, assistant), y compris celles en fondu de
; sortie (issue #1179). Le detail s'affiche aussi hors classe, ouvert depuis la
; liste de la classe (issue #1315).
Func Render_DrawStudentDetailOverlays()
    StudentInfo_Draw()
EndFunc

Func Render_DrawOverlays()
    If Not Scene_IsSchool() Then
        Return
    EndIf

    ; Bulle souris « leve la main » (issue #826) : dessinee AVANT l'overlay de
    ; detail, elle appartient a la classe et doit passer dessous.
    RaiseHand_DrawPendingBubbleOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Detail / carte de survol de l'eleve : dessines a part, au-dessus des bulles
    ; de dialogue (Render_DrawStudentDetailOverlays, issue #1179). Les bulles,
    ; elles, sont sous le HUD (SpeechBubble_DrawAll, issue #1309).

    ; L'onomatopee du lanceur reste lisible par-dessus sa bulle (US #745).
    Render_DrawTeacherTapTexts()
    GameTip_DrawOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
    LateStudent_DrawNoteOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_Present()
    If $g_tEngine[$ENGINE_PRESENT_DC] = 0 Or $g_tEngine[$ENGINE_PRESENT_MEM_DC] = 0 Then
        Return
    EndIf

    ; Fade-out des popups d'UI (cible = buffer logique) non redessinees cette frame,
    ; en tout dernier (par-dessus tout), puis avance du compteur de frame (issue #581).
    PopupAnim_DrawExpiring($g_tEngine[$ENGINE_LOGICAL_GFX])
    PopupAnim_EndFrame()

    ; Pixel pour pixel (issue #1338) : le zoom ne grossit que la zone de jeu, au
    ; rendu. Le buffer n'est jamais plus petit que la zone cliente.
    _WinAPI_BitBlt($g_tEngine[$ENGINE_PRESENT_DC], 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], _
            $g_tEngine[$ENGINE_PRESENT_MEM_DC], 0, 0, $SRCCOPY)

    ; Brosses partagees evincees du cache pendant la frame : detruites seulement
    ; maintenant, tous les draws ayant ete emis (cf. Render_GetSolidBrush).
    Render_FlushRetiredSolidBrushes()
EndFunc

Func Game_WMEraseBkgnd($hWnd, $iMsg, $wParam, $lParam)
    Return 1
EndFunc

; Gestionnaire de message : il peut tomber au milieu du rendu, il ne fait donc
; que compter le cran (issue #1319, cf. Input_ApplyPendingWheel).
Func Game_WMMouseWheel($hWnd, $iMsg, $wParam, $lParam)
    Local $iWheelDelta = BitShift(BitAND($wParam, 0xFFFF0000), 16)
    If $iWheelDelta > 32767 Then $iWheelDelta -= 65536
    If $iWheelDelta > 0 Then
        $g_iInputWheelUpCount += 1
    ElseIf $iWheelDelta < 0 Then
        $g_iInputWheelDownCount += 1
    EndIf
    Return 0
EndFunc

; Applique les crans de molette recus depuis la frame precedente, un par un, dans
; l'ordre des ecrans (Input_Handle, avant le rendu).
Func Input_ApplyPendingWheel()
    Local $iUp = $g_iInputWheelUpCount
    Local $iDown = $g_iInputWheelDownCount
    If $iUp = 0 And $iDown = 0 Then Return
    ; Retrait de ce qui a ete lu (pas une remise a zero) : un cran arrive entre
    ; les deux lectures reste pour la frame suivante.
    $g_iInputWheelUpCount -= $iUp
    $g_iInputWheelDownCount -= $iDown
    For $i = 1 To $iUp
        Input_DispatchWheel(120)
    Next
    For $i = 1 To $iDown
        Input_DispatchWheel(-120)
    Next
EndFunc

; Un cran de molette ($iWheelDelta > 0 : vers le haut) au premier ecran qui le
; consomme. Renvoie True si consomme.
Func Input_DispatchWheel($iWheelDelta)
    If DebugAttackPicker_HandleScroll($iWheelDelta) Then Return True
    If ChezSoi_HandleScroll($iWheelDelta) Then Return True
    If RankingScreen_HandleScroll($iWheelDelta) Then Return True
    If ForumScreen_HandleScroll($iWheelDelta) Then Return True
    If SkillChoice_HandleScroll($iWheelDelta) Then Return True
    If RenderOutGameUi_HandleMissionChoiceScroll($iWheelDelta) Then Return True
    Return False
EndFunc

Func Game_SyncFrame($hFrameTimer)
    Local $iElapsed = TimerDiff($hFrameTimer)
    ; Attente calculee en MICROSECONDES (issue #737). L'ancien Floor() en ms
    ; jetait tout reliquat < 1 ms : avec $GAME_FRAME_MS = 2, un travail de frame
    ; compris entre 1 et 2 ms ne dormait pas du tout (CPU a fond, cadence
    ; oscillant entre ~500 et ~1000 fps selon la charge). _HighPrecisionSleep
    ; prend deja des microsecondes, la troncature n'avait aucune raison d'etre.
    Local $iSleepUs = Int(($GAME_FRAME_MS - $iElapsed) * 1000)

    If $iSleepUs > 0 Then
        _HighPrecisionSleep($iSleepUs, $hDllNtdll)
    EndIf
EndFunc

; === Registre de disposers GDI+ (issue #489) ================================
; Decouple Game_Shutdown de la liste des liberations de caches. Regle de codage :
; tout NOUVEAU cache GDI+ appelle Render_RegisterDisposer("<sa fonction Dispose>")
; dans sa fonction de creation -> il sera libere au shutdown sans jamais toucher
; Game_Shutdown. Les disposers "moteur" historiques restent listes en bloc dans
; Render_RegisterEngineDisposers (migration sans risque). Tous les disposers sont
; idempotents (gardent leur If <> 0) et independants de l'ordre.
Func Render_RegisterDisposer($sDisposeFunc)
    For $i = 0 To UBound($g_aDisposers) - 1
        If $g_aDisposers[$i] = $sDisposeFunc Then
            Return ; deja enregistre (cache recree) : dedup
        EndIf
    Next
    ReDim $g_aDisposers[UBound($g_aDisposers) + 1]
    $g_aDisposers[UBound($g_aDisposers) - 1] = $sDisposeFunc
EndFunc

Func Render_RunDisposers()
    For $i = 0 To UBound($g_aDisposers) - 1
        Call($g_aDisposers[$i])
    Next
    ReDim $g_aDisposers[0]
EndFunc

Func Render_RegisterEngineDisposers()
    Render_RegisterDisposer("Student_DisposeTintLayers")
    Render_RegisterDisposer("Student_DisposeCompositeCache")
    Render_RegisterDisposer("Student_DisposeBarsCache")
    Render_RegisterDisposer("Render_DisposeTableGroupCaches")
    Render_RegisterDisposer("Render_DisposeHudCache")
    Render_RegisterDisposer("Render_DisposeTargetingTitleCache")
    Render_RegisterDisposer("SkillsUi_DisposePopupCache")
    Render_RegisterDisposer("ValeurTableau_DisposeHoverNameCache")
    Render_RegisterDisposer("ChezSoi_DisposePageCache")
    Render_RegisterDisposer("StudentInfo_Dispose")
    Render_RegisterDisposer("Render_DisposeGameViewTarget")
    Render_RegisterDisposer("RenderOutGameUi_DisposeCache")
    Render_RegisterDisposer("AssistantComposit_Dispose")
    Render_RegisterDisposer("Render_DisposeHudEffectCaches")
    Render_RegisterDisposer("Render_DisposeSceneFurnitureLayers")
    Render_RegisterDisposer("Render_DisposeFadedGlowCache")
    Render_RegisterDisposer("HomeDeco_DisposeTintedAssets")
    Render_RegisterDisposer("Render_DisposeTeacherGlowCache")
    Render_RegisterDisposer("Render_DisposeRoomPlanOtherCorridor1Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanOtherBackCache")
    Render_RegisterDisposer("Render_DisposeRoomPlanOtherCorridor2Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom1Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom2Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom3Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom4Cache")
    Render_RegisterDisposer("Render_DisposeActiveRoomMaskedWallCache")
    Render_RegisterDisposer("Render_DisposeRoomChronoTextCache")
    Render_RegisterDisposer("Render_DisposeOffClassTipCache")
    Render_RegisterDisposer("Render_ReleaseAlphaProc")
    Render_RegisterDisposer("Render_ReleaseGlowApplyProc")
    Render_RegisterDisposer("Render_ReleaseMemsetProc")
    Render_RegisterDisposer("Render_ReleaseBitmapGrayscaleProc")
EndFunc

Func Game_Shutdown()
    ; Quitter alors qu'un eleve attend une reponse (popup de choix de la main
    ; levee, US #770) : l'echange est mis de cote pour etre rejoue au prochain
    ; lancement. AVANT le fast-forward ci-dessous, qui appliquerait sinon une
    ; reponse vide a la place du joueur.
    RaiseHand_FreezeForShutdown()
    ; Quitter pendant une cinematique : on l'avance jusqu'a son etat final
    ; (effets gameplay + callback de fin) AVANT la sauvegarde, pour ne pas
    ; persister un etat intermediaire (issue #571 : crise de nerfs sans game
    ; over acte, "Se lever !" sans soin ni depart en cours). Avant
    ; Sound_Shutdown : les callbacks peuvent toucher au son.
    TeacherCutscene_SkipToEnd()
    ; Fin de tour interrompue par la fermeture (issue #575) : attaques des
    ; eleves en file et tirage de la main du tour suivant sont resolus avant
    ; la sauvegarde, comme les cinematiques ci-dessus. Avant Sound_Shutdown :
    ; la resolution peut jouer des SFX.
    Skills_FlushTurnEndForShutdown()
    ; Fin de cours posee mais pas encore jouee (US #881) : le flush ci-dessus a
    ; pu achever les derniers eleves. La cause en attente est purement runtime,
    ; on la solde ici pour que la sauvegarde porte le bilan et non une classe
    ; entierement battue sans fin de cours. Avant Sound_Shutdown : le bilan
    ; applique les recompenses et peut jouer des SFX.
    MissionEnd_FlushPendingForShutdown()
    Sound_Shutdown()
    Save_SaveGame()
    ; Zoom, position et taille de la fenetre (issue #1338).
    WindowZoom_SaveSettings()
    Save_Shutdown()
    Log_FlushFpsAverage(Scene_GetLogName(Int($g_tScene[$SCENE_ACTIVE_TYPE])))
    Log_Close()
    ; Liberation des caches GDI+ via le registre de disposers (issue #489) :
    ; remplace l'enumeration manuelle, source d'oublis. On (re)enregistre les
    ; disposers moteur juste avant : idempotent et independant de l'ordre d'init.
    Render_RegisterEngineDisposers()
    Render_RunDisposers()

    For $i = 0 To UBound($g_aFonts) - 1
        If $g_aFonts[$i] <> 0 Then
            _GDIPlus_FontDispose($g_aFonts[$i])
        EndIf
    Next
    For $i = 0 To UBound($g_aSmallFonts) - 1
        If $g_aSmallFonts[$i] <> 0 Then
            _GDIPlus_FontDispose($g_aSmallFonts[$i])
        EndIf
    Next
    For $i = 0 To UBound($g_aDigitalFonts) - 1
        If $g_aDigitalFonts[$i] <> 0 Then
            _GDIPlus_FontDispose($g_aDigitalFonts[$i])
        EndIf
    Next
    If $g_hStringFormat <> 0 Then
        _GDIPlus_StringFormatDispose($g_hStringFormat)
    EndIf
    If $g_hFontFamily <> 0 Then
        _GDIPlus_FontFamilyDispose($g_hFontFamily)
    EndIf
    If $g_hBigFontFamily <> 0 Then
        _GDIPlus_FontFamilyDispose($g_hBigFontFamily)
    EndIf
    If $g_hBigFontCollection <> 0 Then
        _GDIPlus_FontPrivateCollectionDispose($g_hBigFontCollection)
    EndIf
    If $g_hSmallFontFamily <> 0 Then
        _GDIPlus_FontFamilyDispose($g_hSmallFontFamily)
    EndIf
    If $g_hSmallFontCollection <> 0 Then
        _GDIPlus_FontPrivateCollectionDispose($g_hSmallFontCollection)
    EndIf
    If $g_hDigitalFontFamily <> 0 Then
        _GDIPlus_FontFamilyDispose($g_hDigitalFontFamily)
    EndIf
    If $g_hDigitalFontCollection <> 0 Then
        _GDIPlus_FontPrivateCollectionDispose($g_hDigitalFontCollection)
    EndIf
    If $g_hJamesFlip <> 0 Then
        _GDIPlus_ImageDispose($g_hJamesFlip)
    EndIf
    If $g_hRoomMaskImage <> 0 Then
        _GDIPlus_ImageDispose($g_hRoomMaskImage)
    EndIf

    For $i = 0 To UBound($g_aWallReflectionAssets) - 1
        If $g_aWallReflectionAssets[$i] <> 0 Then
            $g_aWallReflectionWidths[$i] = 0
            $g_aWallReflectionHeights[$i] = 0
            _GDIPlus_BitmapDispose($g_aWallReflectionAssets[$i])
        EndIf
        If $g_aWallReflectionFlipAssets[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aWallReflectionFlipAssets[$i])
        EndIf
        If $g_aWallFlipAssets[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aWallFlipAssets[$i])
        EndIf
    Next

    For $i = 0 To UBound($g_aAssets) - 1
        If $g_aAssets[$i] <> 0 Then
            $g_aAssetWidths[$i] = 0
            $g_aAssetHeights[$i] = 0
            _GDIPlus_ImageDispose($g_aAssets[$i])
        EndIf
    Next

    If $g_tEngine[$ENGINE_STATIC_GFX] <> 0 Then
        _GDIPlus_GraphicsDispose($g_tEngine[$ENGINE_STATIC_GFX])
    EndIf
    Render_DisposeLogicalTarget()
    If $g_tEngine[$ENGINE_STATIC_BITMAP] <> 0 Then
        _GDIPlus_BitmapDispose($g_tEngine[$ENGINE_STATIC_BITMAP])
    EndIf
    If $g_hSchoolForegroundBitmap <> 0 Then
        If $g_hSchoolForegroundGraphics <> 0 Then
            _GDIPlus_GraphicsDispose($g_hSchoolForegroundGraphics)
            $g_hSchoolForegroundGraphics = 0
        EndIf
        _GDIPlus_BitmapDispose($g_hSchoolForegroundBitmap)
        $g_hSchoolForegroundBitmap = 0
    EndIf
    If $g_hSchoolStaticMergedBitmap <> 0 Then
        If $g_hSchoolStaticMergedGraphics <> 0 Then
            _GDIPlus_GraphicsDispose($g_hSchoolStaticMergedGraphics)
            $g_hSchoolStaticMergedGraphics = 0
        EndIf
        _GDIPlus_BitmapDispose($g_hSchoolStaticMergedBitmap)
        $g_hSchoolStaticMergedBitmap = 0
    EndIf
    $g_bSchoolStaticMergedReady = False
    If $g_hSchoolActiveRoomBitmap <> 0 Then
        If $g_hSchoolActiveRoomGraphics <> 0 Then
            _GDIPlus_GraphicsDispose($g_hSchoolActiveRoomGraphics)
            $g_hSchoolActiveRoomGraphics = 0
        EndIf
        _GDIPlus_BitmapDispose($g_hSchoolActiveRoomBitmap)
        $g_hSchoolActiveRoomBitmap = 0
    EndIf
    If $g_tEngine[$ENGINE_PRESENT_MEM_DC] <> 0 Then
        _WinAPI_DeleteDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
    EndIf
    If $g_tEngine[$ENGINE_PRESENT_DC] <> 0 Then
        _WinAPI_ReleaseDC($g_tEngine[$ENGINE_GUI], $g_tEngine[$ENGINE_PRESENT_DC])
    EndIf

    _GDIPlus_Shutdown()
    Game_SetTimerPrecision(False)

    If $g_tEngine[$ENGINE_GUI] <> 0 Then
        GUIDelete($g_tEngine[$ENGINE_GUI])
    EndIf
EndFunc

Func Game_SetTimerPrecision($bEnable)
    If $bEnable Then
        DllCall("winmm.dll", "uint", "timeBeginPeriod", "uint", 1)
    Else
        DllCall("winmm.dll", "uint", "timeEndPeriod", "uint", 1)
    EndIf
EndFunc

Func Game_Stop()
    $g_tEngine[$ENGINE_RUNNING] = False
EndFunc

Func _HighPrecisionSleep($iMicroSeconds,$hDllNtdll=False)
    ; Struct d'intervalle reutilisee entre les frames : creee une seule fois
    ; (issue #488). _HighPrecisionSleep est appele ~500x/s depuis Game_SyncFrame ;
    ; un DllStructCreate par frame etait du gaspillage dans le chemin le plus chaud.
    Local Static $tSleepInterval = DllStructCreate("int64 time;")
    Local $bLoaded = False
    If Not $hDllNtdll Then
        $hDllNtdll=DllOpen("ntdll.dll")
        $bLoaded=True
    EndIf
    DllStructSetData($tSleepInterval,"time",-1*($iMicroSeconds*10))
    DllCall($hDllNtdll,"dword","ZwDelayExecution","int",0,"ptr",DllStructGetPtr($tSleepInterval))
    If $bLoaded Then DllClose($hDllNtdll)
EndFunc

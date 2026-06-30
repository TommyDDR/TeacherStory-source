#pragma compile(Icon, icon.ico)

#include <Date.au3>
#include <GUIConstantsEx.au3>
#include <GDIPlus.au3>
#include <Misc.au3>
#include <ScreenCapture.au3>
#include <WindowsConstants.au3>
#include <WinAPI.au3>
#include <WinAPIGdi.au3>

#include "SceneTypes.au3"
#include "PerfProfiler.au3"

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
; Hauteur reservee en haut de l'ecran pour le bandeau de menu (issue #247).
; Tout le contenu du jeu (chrome, game view, ecrans modaux) est decale vers le
; bas de cette valeur via $OUT_UI_PAPER_MARGIN_TOP, et la hauteur logique de la
; fenetre est agrandie d'autant, afin que rien ne s'affiche sous le bandeau.
; Cale pour degager le plus grand element du bandeau (logo 162px de haut).
Global Const $OUT_UI_TOPBAR_RESERVED_H = 124
Global Const $BG_COLOR = 0xFFA4B5C0
; Palette de theme de l'UI hors-jeu (issue #490). Ces couleurs de marque etaient
; dupliquees inline ET sous plusieurs noms par module ($GV_TEXT_COLOR,
; $MISSION_END_TEXT_COLOR, $OUT_UI_TEXT_BLUE_COLOR... = le meme teal). Source
; unique ici ; les constantes de module referencent desormais ces valeurs.
Global Const $COLOR_BRAND_TEAL = 0xFF258695        ; teal principal (textes, jauges, fills)
Global Const $COLOR_BRAND_TEAL_DARK = 0xFF085663   ; teal fonce (fonds de boutons)
Global Const $COLOR_BRAND_TEAL_MUTED = 0xFF4E787A  ; teal grise (bordures de panneaux)
Global Const $COLOR_BRAND_ORANGE = 0xFFEF6F32      ; orange d'accent (titres, en-tetes)
Global Const $TEXT_RENDER_HINT = 1
Global Const $FONT_SMALL = 1
Global Const $FONT_MEDIUM = 2
Global Const $FONT_LARGE = 3
Global Const $SMALL_TEXT_PADDING_X = 2
Global Const $SMALL_TEXT_PADDING_Y = 2
Global Const $HUD_SOURCE_WIDTH = 340
Global Const $HUD_SOURCE_HEIGHT = 79
Global Const $HUD_LOGICAL_SCALE = Int($GAME_VIEW_WIDTH / $HUD_SOURCE_WIDTH)
Global Const $CLASSROOM_LAYOUT_ROWS = 3
Global Const $CLASSROOM_LAYOUT_COLS = 8
Global Const $JAMES_FRAME_WIDTH = 26
Global Const $JAMES_FRAME_HEIGHT = 37
Global Const $JAMES_MOVE_SPEED = 40
Global Const $JAMES_ANIM_SPARK = 0
Global Const $JAMES_ANIM_BAD = 1
Global Const $JAMES_ANIM_SIT_BED = 2
Global Const $JAMES_ANIM_DRINK_GLASS = 3
Global Const $JAMES_ANIM_CROSS_ARMS = 4
Global Const $JAMES_ANIM_TIE = 5
Global Const $JAMES_ANIM_WRITE = 6
Global Const $JAMES_ANIM_TAPE_PIED_FACE = 7
Global Const $JAMES_ANIM_FINGER_FACE = 8
Global Const $JAMES_ANIM_FURAX = 9
Global Const $JAMES_ANIM_FURAX_RUN_BACK = 10
Global Const $JAMES_ANIM_FURAX_RUN_FACE = 11
Global Const $JAMES_ANIM_THROW = 12
Global Const $JAMES_ANIM_COMPUTER = 13
Global Const $JAMES_ANIM_POCKET = 14
Global Const $JAMES_ANIM_RAMASSE = 15
Global Const $JAMES_ANIM_BACKBOARD = 16
Global Const $JAMES_ANIM_TALK = 17
Global Const $JAMES_ANIM_TAPE_PIED_BACK = 18
Global Const $JAMES_ANIM_PHONE = 19
Global Const $JAMES_ANIM_HANGUP = 20
Global Const $JAMES_ANIM_TWINOID = 21
Global Const $JAMES_ANIM_WALK_BACK = 22
Global Const $JAMES_ANIM_DRINK_BOTTLE = 23
Global Const $JAMES_ANIM_CHARGE_BACK = 24
Global Const $JAMES_ANIM_FINGER = 25
Global Const $JAMES_ANIM_FUSIL = 26
Global Const $JAMES_ANIM_DRINK_JERRICAN = 27
Global Const $JAMES_ANIM_WAKEUP = 28
Global Const $JAMES_ANIM_STAND_FACE = 29
Global Const $JAMES_ANIM_STAND_BACK = 30
Global Const $JAMES_ANIM_PIJAMA_WALK_FACE = 31
Global Const $JAMES_ANIM_PIJAMA_WALK_BACK = 32
Global Const $JAMES_ANIM_RELAX = 33
Global Const $JAMES_ANIM_SHOOT = 34
Global Const $JAMES_ANIM_WALK_FACE = 35
Global Const $JAMES_ANIM_CHARGE = 36
Global Const $JAMES_ANIM_SUPERJAMES = 37
Global Const $JAMES_ANIM_CORRECT = 38
Global Enum _
        $PROF_DRINK_TYPE_GLASS = 0, _
        $PROF_DRINK_TYPE_BOTTLE, _
        $PROF_DRINK_TYPE_JERRICAN
Global Enum _
        $STUDENT_SEX_MALE = 0, _
        $STUDENT_SEX_FEMALE
Global $g_aJamesFrameCounts = [ 4, 2, 1, 4, 2, 5, 6, 2, 1, 2, _
                                3, 3, 3, 4, 6, 3, 8, 4, 5, 10, _
                                2, 3, 3, 3, 3, 3, 1, 5, 1, 1, _
                                1, 3, 3, 1, 2, 2, 5, 6, 10]
Global Const $JAMES_GLOW_RING_COUNT = 5
Global Const $JAMES_GLOW_PADDING = 5
Global Const $JAMES_GLOW_MAX_FRAMES = 10
Global Const $JAMES_GLOW_COLOR_RGB = 0xFFEF7C
Global Const $STUDENT_GLOW_COLOR_RGB = 0xA0FFFF
Global Const $JAMES_PILL_FRAME_HOLD_MS = 1000
Global Const $JAMES_PILL_ANIM_FRAME_MS = 120
Global Const $JAMES_PILL_START_OFFSET_X = 16
Global Const $JAMES_PILL_START_OFFSET_Y = 20
Global Const $JAMES_PILL_END_OFFSET_X = 11
Global Const $JAMES_PILL_END_OFFSET_Y = 18
Global Const $JAMES_PILL_ARC_HEIGHT = 20
Global Const $JAMES_PILL_SHOCKWAVE_DURATION_MS = 520
Global Const $JAMES_PILL_SHOCKWAVE_MAX_RADIUS = 60
Global Const $TEACHER_REST_HEAL_AMOUNT = 4
; Valeurs de base modifiées par les skills passifs (issue #241).
Global Const $TEACHER_BASE_SELF_CONTROL_MAX = 30
Global Const $TEACHER_BASE_CRIT_CHANCE = 5          ; % de chance de coup critique (dégâts doublés)
Global Const $TEACHER_BASE_DAMAGE_RESIST_CHANCE = 5 ; % de chance de résister aux dégâts des élèves
Global Const $JAMES_SPONGE_THROW_FRAME_MS = 50
Global Const $JAMES_GO_TO_CLASS_THROW_LAST_FRAME_MS = 2000
Global Const $JAMES_SPONGE_TO_TARGET_MS = 180
Global Const $JAMES_SPONGE_RETURN_MS = 420
Global Const $JAMES_SPONGE_RETURN_ARC_HEIGHT = 20
Global Const $JAMES_SPONGE_IMPACT_OFFSET_X = -8
Global Const $JAMES_SPONGE_IMPACT_OFFSET_Y = -6
Global Const $JAMES_SPONGE_END_OFFSET_X = -20
Global Const $JAMES_SPONGE_END_OFFSET_Y = 2
Global Const $FPS_WATCHDOG_THRESHOLD = 180
Global Const $FPS_WATCHDOG_TRIGGER_MS = 2100
Global Const $FPS_WATCHDOG_TEXT = "Low FPS"
Global Const $FPS_WATCHDOG_COLOR = 0xFFFF2020
Global Const $STUDENT_LOSS_ICON_MOVE_MS = 520
Global Const $STUDENT_LOSS_ICON_FADE_MS = 1000
Global Enum _
        $STUDENT_LOSS_ICON_TYPE_HP = 0, _
        $STUDENT_LOSS_ICON_TYPE_BOREDOM
Global Const $TEACHER_HP_CHANGE_DASH_MS = 180
Global Const $TEACHER_HP_CHANGE_FADE_MS = 900
; Texte flottant "Twinoid" affiche a la fin de l'animation de prise de pilule :
; part du sommet de la tete de James, monte de 10px en fondu sur 1 seconde.
Global Const $TWINOID_FLOAT_TEXT = "Twinoïde"
Global Const $TWINOID_FLOAT_COLOR = 0xF3ED61
Global Const $TWINOID_FLOAT_OUTLINE = 0x8A7700
Global Const $TWINOID_FLOAT_RISE_PX = 5
Global Const $TWINOID_FLOAT_DASH_MS = 500
Global Const $TWINOID_FLOAT_FADE_MS = 1000
; Texte "tap" flottant ($TCS_TAP_TEXT) : duree de vie, hauteur de montee,
; taille de police (small text) et etalement temporel entre repetitions
; (effet "frappe"). Declares ici (avant les #include) pour etre visibles du
; rendu (RenderTeacher.au3) comme du moteur de cinematique.
Global Const $TCS_TAP_TEXT_LIFE_MS = 700
Global Const $TCS_TAP_TEXT_RISE_PX = 20
Global Const $TCS_TAP_TEXT_FONT_SIZE = 1
Global Const $TCS_TAP_TEXT_STAGGER_MS = 250
; Fraction de la duree de vie a partir de laquelle le texte commence a
; disparaitre : avant, il monte (decelere jusqu'a l'arret) en restant opaque ;
; apres, il s'efface en fondu.
Global Const $TCS_TAP_TEXT_FADE_START = 0.6
; Cinematique "correction des copies" : prenoms "Prenom +0.5" flottants au-
; dessus de James, apparition sequentielle (reutilise le systeme de tap texts).
; Police plus grosse que le tap text, et couleurs (texte + contour) selon le
; genre de l'eleve.
Global Const $TEACHER_CORRECT_NAME_FONT_SIZE = 2
Global Const $TEACHER_CORRECT_NAME_STAGGER_MS = 1000  ; 1 prenom par seconde
; Cadence de l'animation JAMES_ANIM_CORRECT (intro/boucle/outro) pendant la
; correction des copies. L'intro joue les frames 0..INTRO_LAST, la boucle joue
; les frames LOOP_FIRST..dernier frame.
Global Const $TEACHER_CORRECT_ANIM_FRAME_MS = 120
Global Const $TEACHER_CORRECT_ANIM_INTRO_LAST = 3   ; 4 premieres frames (0..3)
Global Const $TEACHER_CORRECT_ANIM_LOOP_FIRST = 4
Global Const $TEACHER_CORRECT_NAME_BOY_COLOR = 0xDFF4FF
Global Const $TEACHER_CORRECT_NAME_BOY_OUTLINE = 0x697985
Global Const $TEACHER_CORRECT_NAME_GIRL_COLOR = 0xEFDEEF
Global Const $TEACHER_CORRECT_NAME_GIRL_OUTLINE = 0x7A6A7F
Global Const $TEACHER_REST_DURATION_MS = 1000
Global Const $TEACHER_CORRECT_HOLD_MS = 1000
Global Const $TEACHER_SHARE_EXPERIENCE_HOLD_MS = 3000
Global Const $TEACHER_SHARE_EXPERIENCE_GAIN = 4
Global Const $TEACHER_GO_TO_CLASS_HUD_EXIT_MS = 350
Global Const $TEACHER_GO_TO_CLASS_HUD_EXIT_Y = 40
Global Const $TEACHER_GO_TO_CLASS_EXIT_X = 263
Global Const $TEACHER_GO_TO_CLASS_EXIT_Y = 110
Global Const $TEACHER_GO_TO_CLASS_FADE_OUT_MS = 420
Global Const $TEACHER_GO_TO_CLASS_DOOR_CLOSE_WAIT_MS = 500
Global Const $TEACHER_HP_CHANGE_TYPE_GAIN = 1
Global Const $TEACHER_HP_CHANGE_TYPE_LOSS = -1
Global Enum _
        $PARTICLE_TYPE_BURST = 0, _
        $PARTICLE_TYPE_DRINK
Global Const $STAFF_ROOM_WORLD_WIDTH = 420
Global Const $STAFF_ROOM_WORLD_HEIGHT = 260
Global Const $STAFF_ROOM_RENDER_X = 78
Global Const $STAFF_ROOM_RENDER_Y = 50
Global Const $STAFF_ROOM_CENTER_X = 210
Global Const $STAFF_ROOM_CENTER_Y = 124
Global Const $STAFF_ROOM_CHRONO_DURATION_HOURS = 5
Global Const $STAFF_ROOM_PROF_X = $STAFF_ROOM_RENDER_X + 187
Global Const $STAFF_ROOM_PROF_Y = $STAFF_ROOM_RENDER_Y + 53
Global Const $STAFF_ROOM_REST_COUCH_X = $STAFF_ROOM_RENDER_X + 59
Global Const $STAFF_ROOM_REST_COUCH_Y = $STAFF_ROOM_RENDER_Y + 81
Global Const $STAFF_ROOM_REST_EXIT_X = $STAFF_ROOM_RENDER_X + 64
Global Const $STAFF_ROOM_REST_EXIT_Y = $STAFF_ROOM_RENDER_Y + 83
Global Const $STAFF_ROOM_CORRECT_CHAIR_X = $STAFF_ROOM_RENDER_X + 100
Global Const $STAFF_ROOM_CORRECT_CHAIR_Y = $STAFF_ROOM_RENDER_Y + 81
Global Const $STAFF_ROOM_CORRECT_EXIT_X = $STAFF_ROOM_CORRECT_CHAIR_X + 4
Global Const $STAFF_ROOM_CORRECT_EXIT_Y = $STAFF_ROOM_CORRECT_CHAIR_Y - 15
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_X = $STAFF_ROOM_RENDER_X + 162
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_Y = $STAFF_ROOM_RENDER_Y + 47
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X = $STAFF_ROOM_RENDER_X + 159
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y = $STAFF_ROOM_RENDER_Y + 28
Global Const $SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_X = 1
Global Const $SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_Y = 5
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_EXIT_X = $STAFF_ROOM_RENDER_X + 187
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_EXIT_Y = $STAFF_ROOM_RENDER_Y + 51
Global Const $STAFF_ROOM_GO_TO_CLASS_X = $STAFF_ROOM_RENDER_X + 174
Global Const $STAFF_ROOM_GO_TO_CLASS_Y = $STAFF_ROOM_RENDER_Y + 61
Global Const $STAFF_ROOM_GO_TO_CLASS_EXIT_X = $STAFF_ROOM_RENDER_X + 195
Global Const $STAFF_ROOM_GO_TO_CLASS_EXIT_Y = $STAFF_ROOM_RENDER_Y + 53
Global Const $STAFF_ROOM_COFFEE_X = $STAFF_ROOM_RENDER_X + 217
Global Const $STAFF_ROOM_COFFEE_Y = $STAFF_ROOM_RENDER_Y + 71
Global Const $STAFF_ROOM_PATH_11_X = $STAFF_ROOM_RENDER_X + 163
Global Const $STAFF_ROOM_PATH_11_Y = $STAFF_ROOM_RENDER_Y + 70
Global Const $STAFF_ROOM_PATH_12_X = $STAFF_ROOM_RENDER_X + 158
Global Const $STAFF_ROOM_PATH_12_Y = $STAFF_ROOM_RENDER_Y + 103
Global Const $STAFF_ROOM_PATH_13_X = $STAFF_ROOM_RENDER_X + 126
Global Const $STAFF_ROOM_PATH_13_Y = $STAFF_ROOM_RENDER_Y + 120
Global Const $STAFF_ROOM_PATH_14_X = $STAFF_ROOM_RENDER_X + 101
Global Const $STAFF_ROOM_PATH_14_Y = $STAFF_ROOM_RENDER_Y + 135
Global Const $STAFF_ROOM_PATH_15_X = $STAFF_ROOM_RENDER_X + 59
Global Const $STAFF_ROOM_PATH_15_Y = $STAFF_ROOM_RENDER_Y + 115
Global Const $STAFF_ROOM_PATH_16_X = $STAFF_ROOM_RENDER_X + 59
Global Const $STAFF_ROOM_PATH_16_Y = $STAFF_ROOM_RENDER_Y + 97
Global Const $STAFF_ROOM_PATH_17_X = $STAFF_ROOM_RENDER_X + 45
Global Const $STAFF_ROOM_PATH_17_Y = $STAFF_ROOM_RENDER_Y + 90
Global Const $STAFF_ROOM_PATH_18_X = $STAFF_ROOM_RENDER_X + 118
Global Const $STAFF_ROOM_PATH_18_Y = $STAFF_ROOM_RENDER_Y + 53
Global Const $STAFF_ROOM_PATH_19_X = $STAFF_ROOM_RENDER_X + 149
Global Const $STAFF_ROOM_PATH_19_Y = $STAFF_ROOM_RENDER_Y + 59
Global Const $SCENE_PATH_NODE_CHUNK = 100   ; pas de croissance des arrays nodes/links
Global Const $SCENE_PATH_MAX_POINTS = 20
Global Enum _
        $SCENE_PATH_NODE_TYPE_INTEREST = 0, _
        $SCENE_PATH_NODE_TYPE_WAYPOINT, _
        $SCENE_PATH_NODE_TYPE_EXIT
Global Const $SCENE_PATH_DEBUG_IMPORTANT_COLOR = 0xFF00A2E8
Global Const $SCENE_PATH_DEBUG_INTERMEDIATE_COLOR = 0xFF22B14C
Global Const $SCENE_PATH_DEBUG_EXIT_COLOR = 0xFFFF7F27
Global Const $SCENE_PATH_DEBUG_LINK_COLOR = 0xCCFFFFFF
Global Const $SCENE_PATH_DEBUG_NODE_SIZE = 2
Global Const $SCENE_PATH_DEBUG_HOVER_RADIUS = 8
Global Const $SCENE_ZONE_DEBUG_CURSOR_COLOR = 0xFFFFFFFF
Global Const $SCENE_ZONE_DEBUG_DIAMOND_COLOR = 0xFFFF7F27
Global Const $SCENE_ZONE_DEBUG_POINT_COLOR = 0xFFFFFF00
Global Const $SCENE_ZONE_DEBUG_CURSOR_SIZE = 10
; Globals mutables : remplis a l'init via ScenePath_AddNamedNode (voir
; ScenePath_EnsureGraphsInitialized). L'ID est derivee de l'ordre d'insertion
; et n'est plus un magic number : le nom de la variable est la seule source
; de verite pour les references depuis les cutscenes staff_room.
Global $STAFF_ROOM_PATH_NODE_SPAWN = 0
Global $STAFF_ROOM_PATH_NODE_REST_COUCH = 0
Global $STAFF_ROOM_PATH_NODE_REST_EXIT = 0
Global $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR = 0
Global $STAFF_ROOM_PATH_NODE_CORRECT_EXIT = 0
Global $STAFF_ROOM_PATH_NODE_COMPUTER = 0
Global $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT = 0
Global $STAFF_ROOM_PATH_NODE_COMPUTER_WAIT_CHAIR = 0
Global $STAFF_ROOM_PATH_NODE_GO_TO_CLASS = 0
Global $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT = 0
Global $STAFF_ROOM_PATH_NODE_COFFEE = 0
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
Global Const $HOME_PROF_X = $HOME_RENDER_X + 40
Global Const $HOME_PROF_Y = $HOME_RENDER_Y + 80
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
Global $HOME_PATH_NODE_SPAWN = 0
Global $HOME_PATH_NODE_COMPUTER = 0
Global $HOME_PATH_NODE_COMPUTER_EXIT = 0
Global $HOME_PATH_NODE_COMPUTER_WAIT_CHAIR = 0
Global $HOME_PATH_NODE_REST_COUCH = 0
Global $HOME_PATH_NODE_REST_EXIT = 0
Global $HOME_PATH_NODE_CORRECT_CHAIR = 0
Global $HOME_PATH_NODE_CORRECT_CHAIR_EXIT = 0
Global $HOME_PATH_NODE_ENTER_BED = 0
Global $HOME_PATH_NODE_BED = 0
Global $HOME_PATH_NODE_INTERRUPTEUR = 0
Global $HOME_PATH_NODE_SDB = 0
Global $HOME_PATH_NODE_BAIGNOIRE = 0

Global $SCHOOL_PATH_NODE_BACKBOARD = 0
Global $SCHOOL_PATH_NODE_DESKTOP = 0
Global $SCHOOL_PATH_NODE_DOOR = 0
Global $SCHOOL_PATH_NODE_ATTACK = 0
Global $SCHOOL_PATH_NODE_DOOR_EXT = 0
Global $SCHOOL_PATH_NODE_JAMES_COULOIR = 0
Global $SCHOOL_PATH_NODE_BONJOUR = 0

Global Const $TEACHER_XP_CHANGE_COLOR = 0xFFEE0E
Global Const $TEACHER_XP_CHANGE_OUTLINE_COLOR = 0xBC6800
Global Const $TEACHER_XP_GAIN_SFX = "assets/sounds/sfx/37__SFX_xp.wav"
; Correction des copies : SFX joue a chaque note qui monte (synchro avec le
; prenom) + SFX d'ecriture joue en boucle tant que James corrige.
Global Const $TEACHER_CORRECT_GRADE_SFX = "assets/sounds/sfx/92__SFX_levelUp.wav"
Global Const $TEACHER_CORRECT_WRITE_SFX_LOOP = "assets/sounds/sfx/40__SFX_write.wav"
Global Const $GRADE_BONUS_PER_CORRECTED_COPY = 0.5
Global Const $GRADE_CHANGE_COLOR = 0xFFC90E
; Bonus de note applique a l'eleve battu selon son rang (index $STUDENT_ROW).
; Row 0 = 1er rang : +2, Row 1 = 2eme : +1, Row 2 = 3eme : +0.
Global Const $g_aGradeBonusByRow[3] = [2, 1, 0]
Global $tempMoveX = 0
Global $tempMoveY = 0

Global $timerDebug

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
    $ENGINE_FPS_WATCHDOG_LOW_MS, _
    $ENGINE_FPS_WATCHDOG_ACTIVE, _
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
    $ENGINE_STATIC_PROF_X, _
    $ENGINE_STATIC_PROF_Y, _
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
    $ASSET_WALLPART_2_0, _
    $ASSET_WALLPART_2_1, _
    $ASSET_WALLPART_2_2, _
    $ASSET_WALLPART_2_3, _
    $ASSET_WALLPART_2_4, _
    $ASSET_WALLPART_2_5, _
    $ASSET_DOOR_CLOSE_1, _
    $ASSET_DOOR_CLOSE_1_FLIP, _
    $ASSET_DOOR_CLOSE_2, _
    $ASSET_DOOR_CLOSE_2_FLIP, _
    $ASSET_DOOR_OPEN_2, _
    $ASSET_DOOR_OPEN_2_FLIP, _
    $ASSET_WALL_FRONT, _
    $ASSET_DESK, _
    $ASSET_DESK_FLIP, _
    $ASSET_DESK_ORDI, _
    $ASSET_DESK_ORDI_FLIP, _
    $ASSET_DESK_STUFF, _
    $ASSET_DESK_STUFF_FLIP, _
    $ASSET_CORBEILLE, _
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
    $ASSET_MATH_CARDE_1, _
    $ASSET_MATH_CARDE_2, _
    $ASSET_MATH_CARDE_1_FLIP, _
    $ASSET_MATH_CARDE_2_FLIP, _
    $ASSET_PAPER_1, _
    $ASSET_PAPER_1_FLIP, _
    $ASSET_PAPER_2, _
    $ASSET_PAPER_2_FLIP, _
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
    $ASSET_HUD, _
    $ASSET_HUD_LIFE, _
    $ASSET_HUD_TIME_TOP, _
    $ASSET_HUD_TIME_BOTTOM, _
    $ASSET_HUD_CHRONO, _
    $ASSET_HUD_ORANGE_BUTTON, _
    $ASSET_HUD_OVER, _
    $ASSET_PROF_BODY, _
    $ASSET_PROF_HAT, _
    $ASSET_JAMES_DORT_1, _
    $ASSET_JAMES_DORT_2, _
    $ASSET_JAMES_MALADE, _
    $ASSET_JAMES_SUPER_PIJ_1, _
    $ASSET_JAMES_SUPER_PIJ_2, _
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
    $ASSET_ANIM_PILL, _
    $ASSET_ANIM_SPONGE, _
    $ASSET_HUD_ACTION_SWAP, _
    $ASSET_HUD_ACTION_CHOOSE_PET, _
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
    $ASSET_CANAPE1, _
    $ASSET_CANAPE2, _
    $ASSET_CANAPE3, _
    $ASSET_CANAPE3_FLIP, _
    $ASSET_CANAPE4, _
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
    $ASSET_HOME_CANAPE_3, _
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
    $ASSET_ASSIST_DWAYNE, _
    $ASSET_ASSIST_EDDY, _
    $ASSET_ASSIST_MUZOT, _
    $ASSET_ASSIST_NUKE, _
    $ASSET_ASSIST_PEGGY, _
    $ASSET_ASSIST_SHERLOCK, _
    $ASSET_ASSIST_TIPPEX, _
    $ASSET_ASSIST_TIZOC, _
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
    $ASSET_WWW_VICTORY_1, _
    $ASSET_WWW_VICTORY_2, _
    $ASSET_WWW_COIN, _
    $ASSET_WWW_POINT, _
    $ASSET_WWW_ICON_WHAT, _
    $ASSET_WWW_ICON_WHAT_FULL, _
    $ASSET_WWW_ICON_EVOLV_UP, _
    $ASSET_WWW_LOGO, _
    $ASSET_WWW_MENU, _
    $ASSET_WWW_GREEN_TICK_BIG, _
    $ASSET_WWW_ICON_NEW, _
    $ASSET_WWW_VOL_0, _
    $ASSET_WWW_VOL_1, _
    $ASSET_WWW_VOL_2, _
    $ASSET_BUS, _
    $ASSET_BUS_ROUES, _
    $ASSET_BUS_OMBRE, _
    $ASSET_HOME_TABLEAU_CADRE, _
    $ASSET_HOME_TABLEAU_1, _
    $ASSET_HOME_TABLEAU_2, _
    $ASSET_HOME_TABLEAU_3, _
    $ASSET_HOME_TABLEAU_4, _
    $ASSET_HOME_TABLEAU_5, _
    $ASSET_HOME_TABLEAU_6, _
    $ASSET_HOME_TABLEAU_7, _
    $ASSET_HOME_TABLEAU_8, _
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
Global $g_aFonts[65]
Global $g_aBigFonts[65]
Global $g_aSmallFonts[65]
Global $g_aDigitalFonts[65]
Global $g_sBigFontInternalName = ""
Global $g_sSmallFontInternalName = ""
Global $g_sDigitalFontInternalName = ""
Global $g_hJamesFlip = 0
Global $g_bScenePathGraphsInitialized = False
; Arrays redimensionnes par chunks de $SCENE_PATH_NODE_CHUNK via ScenePath_EnsureCapacity.
; Slot 0 inutilise (1-based), slot vide = (x=0, y=0).
Global $g_aScenePathNodeWorldX[$SCENE_TYPE_HOME + 1][1]
Global $g_aScenePathNodeWorldY[$SCENE_TYPE_HOME + 1][1]
Global $g_aScenePathNodeType[$SCENE_TYPE_HOME + 1][1]
Global $g_aScenePathNodeName[$SCENE_TYPE_HOME + 1][1]
Global $g_aScenePathLinks[$SCENE_TYPE_HOME + 1][1][1]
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
Global $g_bSchoolIntroDoorOpen = False
Global Enum _
    $CHARACTER_DEF_ID = 0, _
    $CHARACTER_DEF_NAME, _
    $CHARACTER_DEF_SPECIAL_ACTION, _
    $CHARACTER_DEF_LEVEL, _
    $CHARACTER_DEF_HOSTILITY, _
    $CHARACTER_DEF_RARE, _
    $CHARACTER_DEF_UNIQUE, _
    $CHARACTER_DEF_MAX
Global $g_aCharacters[0][$CHARACTER_DEF_MAX]
; Map id -> index pour Data_GetCharacterIndexById (issue #488) : evite le scan
; O(n) du tableau personnages. Tableau creux indexe par id, reconstruit a chaque
; chargement par Data_BuildCharacterIdIndex, sur le modele de $g_aSkillIdToIndex.
Global $g_aCharacterIdToIndex[0]
Global $g_aStudentFirstNames[0]
Global $g_aStudentFirstNameSexes[0] ; sexe associe a chaque prenom (meme ordre que $g_aStudentFirstNames)
Global $g_aStudentLastNames[0]
Global $g_bReferenceDataLoaded = False
Global $g_aStudentTintLayers[0][3]
Global $g_aStudentTintWidths[0][3]
Global $g_aStudentTintHeights[0][3]
Global $g_aStudentCompositeLower[0]
Global $g_aStudentCompositeUpper[0]
Global $g_aStudentCompositeLowerWidth[0]
Global $g_aStudentCompositeLowerHeight[0]
Global $g_aStudentCompositeUpperWidth[0]
Global $g_aStudentCompositeUpperHeight[0]
Global $g_aStudentGlowBitmap[0]
Global $g_aStudentActiveGlowBitmap[0]
Global $g_aStudentSelectableGlowBitmap[0]
Global $g_aStudentGlowActive[0]
Global $g_iStudentGlowBitmapW = 0
Global $g_iStudentGlowBitmapH = 0
Global $g_iStudentActiveGlowBitmapW = 0
Global $g_iStudentActiveGlowBitmapH = 0
Global $g_iStudentSelectableGlowBitmapW = 0
Global $g_iStudentSelectableGlowBitmapH = 0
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
Global $g_aStudentLossIcons[0][16]
Global $g_aStudentBoredomShiftIcons[0][14]
Global $g_aStudentGradeFloats[0][5]
; Surbrillance jaune de la ligne d'un eleve dans la liste de gauche au moment ou
; il gagne de la note (cours ou correction des copies) : ms restantes par eleve,
; indexe comme $g_aStudents. 1 s plein puis fondu de 500 ms vers transparent.
Global $g_aStudentGradeFlashMs[0]
Global $g_aStudentPendingDefeatBoredomClears[0][4]
Global $g_iMissionPendingEndCause = 0
Global $g_aTeacherHpChanges[0][13]
; Textes "tap" flottants ($TCS_TAP_TEXT) : [startX, startY, texte, rgb,
; vie restante (s), vie max (s), delai d'apparition restant (s),
; rgb contour (-1 = aucun), taille de police].
Global $g_aTeacherTapTexts[0][9]
Global $g_aParticles[0][13]
Global $g_aShockwaves[0][4]
Global $g_aStudentsBeatenLastCourse[0]
; File d'application differee des bonus de note "correction des copies" : chaque
; note monte (et joue le SFX levelUp) quand le prenom correspondant apparait.
; [index eleve, delai restant avant application (s)].
Global $g_aCorrectCopiesGradeQueue[0][2]
Global Const $FOREIGN_ASSISTANT_MIN_HP = 4
Global Const $FOREIGN_ASSISTANT_MAX_HP = 8
Global Const $FOREIGN_ASSISTANT_SUMMON_TEXT_COLOR = 0xFFB7FF8E
Global Const $FOREIGN_ASSISTANT_BREAK_TEXT_COLOR = 0xFFFFA44D
; Texte flottant "Résiste" affiché quand James évite des dégâts (esquive ou
; absorption par l'assistant étranger).
Global Const $TEACHER_RESIST_TEXT_COLOR = 0xFFE9E9E9
Global Const $TEACHER_RESIST_OUTLINE_COLOR = 0xFF656565
; Texte flottant "Dégâts X2 !!" (clé [Critic]) affiché sur un coup critique de
; James : style bordé comme "Résiste", aux couleurs Twinoide (remplissage clair,
; contour = même teinte en plus foncé pour rester lisible).
Global Const $TEACHER_CRIT_TEXT_COLOR = 0xFFFFF0A6
Global Const $TEACHER_CRIT_OUTLINE_COLOR = 0xFF736C4B
; Texte flottant "-X" affiché sur l'assistant étranger : HP qu'il a perdus en
; absorbant des dégâts à la place de James.
Global Const $FOREIGN_ASSISTANT_DAMAGE_TEXT_COLOR = 0xFFFDA169
Global Const $FOREIGN_ASSISTANT_DAMAGE_OUTLINE_COLOR = 0xFF7D3401
Global $g_aTableWorldX[0]
Global $g_aTableWorldY[0]
Global $g_aTableDepthY[0]
Global $g_aTableOrder[0]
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
; Scalaires rapides pour court-circuiter la construction du cache key HUD (évite JoinIntList × 3+)
Global $g_iHudScalarHP = -999
Global $g_iHudScalarTurnElapsed = -999
Global $g_iHudScalarHandSize = -999
Global $g_iHudScalarSkillTempBonus = -999
Global $g_iHudScalarSelectedType = -999
Global $g_iHudScalarSelectedIndex = -999
Global $g_iHudScalarTeacherAnim = -999
Global $g_iHudScalarItemPack = -999
; Garde animée séparée (valeurs interpolées — rebuild cache sans reconstruire la clé)
Global $g_iHudAnimHp100 = -999
Global $g_iHudAnimTurn100 = -999
Global $g_hSchoolForegroundBitmap = 0
Global $g_hSchoolForegroundGraphics = 0
Global $g_hHoverCardBitmap = 0
Global $g_hHoverCardGraphics = 0
Global $g_sHoverCardCacheKey = ""
Global $g_hDetailOverlayBitmap = 0
Global $g_hDetailOverlayGraphics = 0
Global $g_sDetailOverlayCacheKey = ""
Global $g_hRoomChronoTextBitmap = 0
Global $g_sRoomChronoTextCacheKey = ""
Global $g_fHudDisplayedHp = 0.0
Global $g_fHudDisplayedTurnElapsed = 0.0
Global $g_hBitmapFontImage = 0
Global $g_aBitmapFontChars[0]
Global $g_aBitmapFontGlyphs[0][7]
Global $g_aBitmapFontTintColors[0]
Global $g_aBitmapFontTintImages[0]
Global $g_iBitmapFontLineHeight = 0
Global $g_iBitmapFontBaselineBottomPadding = 0
Global $g_iBitmapFontLetterSpacing = 1
Global Enum _
        $HUD_SLOT_NONE = -1, _
        $HUD_SLOT_SKILL, _
        $HUD_SLOT_ITEM, _
        $HUD_SLOT_ACTION, _
        $HUD_SLOT_SKILL_ADD
Global $g_aWallStreetWindowSun[3][4]
Global $g_iHudHoverType = $HUD_SLOT_NONE
Global $g_iHudHoverIndex = -1
; True quand le curseur est au-dessus de la vue de jeu : dans ce cas
; ENGINE_MOUSE_X/Y est local au bitmap "game view" ; sinon c'est une coordonnee
; client (UI plein ecran) qu'il faut decaler de ENGINE_GAME_VIEW_X/Y pour
; dessiner sur ce bitmap (cf. Render_DrawTargetingSkillTitleToGraphics).
Global $g_bMouseInGameView = False
; Skill off-class de l'objet rest room survole (canape/copies/ordi), ou -1 :
; pilote le popup d'action ancre sur la souris (issue #427).
Global $g_iRestRoomHoveredActionSkillId = -1
; Id du tableau "valeur" survole en home (1..8), ou -1 : pilote la popup nom
; ancree sur la souris (issue #431).
Global $g_iHomeHoveredValeurId = -1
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
Global Const $COURSE_ASSISTANT_EDDY_BLOCK_CHANCE = 15
Global Const $COURSE_ASSISTANT_TIPPEX_CRIT_CHANCE = 20
Global Const $COURSE_ASSISTANT_TIZOC_SAVE_HP = 3
Global $g_iCourseAssistantActive = -1
Global $g_iCourseAssistantRow = -1
Global $g_bCourseAssistantTizocUsed = False
Global $g_bCourseAssistantTrackTeacherAction = False
Global $g_iCourseAssistantTeacherActionDefeats = 0
Global $g_bCourseAssistantNukeBonusPending = False
Global $g_aCourseAssistantWatchedStudents[0]
Global $g_bTeacherTwinoidDamageActionActive = False
Global $g_bTeacherTwinoidDamageActionUsed = False
; twinoid_upgrade : nombre d'actions damageantes deja servies par le twinoide
; arme courant (0 = premiere -> +2 ; ensuite -> +1). Runtime, non persiste.
Global $g_iTeacherTwinoidUsedActions = 0
Global $g_bTeacherSickLeaveAction = False
Global $g_aHudGrayAssets[$ASSET_MAX]
; Cache des icones de skills floutees pour l'animation de roulette (issue #325).
Global $g_aSkillRouletteBlur[$ASSET_MAX]
Global $g_aSelectableWorldGlowAssets[$ASSET_MAX]
Global $g_aSelectedWorldGlowAssets[$ASSET_MAX]
Global $g_hHudGlowSoftBitmap = 0
Global $g_hHudGlowStrongBitmap = 0
Global $g_hHudSkillAddGlowSoftBitmap = 0
Global $g_hHudSkillAddGlowStrongBitmap = 0
Global $g_hHudOrangeButtonGlowBitmap = 0
Global $g_aHudGlowKernelSoft[0][6]
Global $g_aHudGlowKernelStrong[0][6]
Global $g_aJamesGlowBitmap[UBound($g_aJamesFrameCounts)][$JAMES_GLOW_MAX_FRAMES]
Global $g_aJamesGlowFlipBitmap[UBound($g_aJamesFrameCounts)][$JAMES_GLOW_MAX_FRAMES]
Global $g_aJamesGlowKernel[0][6]
Global $g_iJamesGlowKernelColorRGB = -1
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
Global $g_hRoomPlanOutsideCacheBitmap = 0
Global $g_hRoomPlanOutsideCacheGraphics = 0
Global $g_iRoomPlanOutsideCacheCameraX = -100000
Global $g_iRoomPlanOutsideCacheCameraY = -100000
Global $g_hRoomPlanRoom4CacheBitmap = 0
Global $g_hRoomPlanRoom4CacheGraphics = 0
Global $g_iRoomPlanRoom4CacheCameraX = -100000
Global $g_iRoomPlanRoom4CacheCameraY = -100000
Global $g_hRoomPlanRoom3CacheBitmap = 0
Global $g_hRoomPlanRoom3CacheGraphics = 0
Global $g_iRoomPlanRoom3CacheCameraX = -100000
Global $g_iRoomPlanRoom3CacheCameraY = -100000
Global $g_bRoomPlanRoom3CacheDoorOpen = False
Global $g_hRoomPlanRoom2CacheBitmap = 0
Global $g_hRoomPlanRoom2CacheGraphics = 0
Global $g_iRoomPlanRoom2CacheCameraX = -100000
Global $g_iRoomPlanRoom2CacheCameraY = -100000
Global $g_bRoomPlanRoom2CacheDoorOpen = False
Global $g_hRoomPlanOtherCorridor2CacheBitmap = 0
Global $g_hRoomPlanOtherCorridor2CacheGraphics = 0
Global $g_iRoomPlanOtherCorridor2CacheCameraX = -100000
Global $g_iRoomPlanOtherCorridor2CacheCameraY = -100000
Global $g_hRoomPlanRoom1CacheBitmap = 0
Global $g_hRoomPlanRoom1CacheGraphics = 0
Global $g_iRoomPlanRoom1CacheCameraX = -100000
Global $g_iRoomPlanRoom1CacheCameraY = -100000
Global $g_bRoomPlanRoom1CacheDoorOpen = False
Global $g_hRoomPlanOtherCorridor1CacheBitmap = 0
Global $g_hRoomPlanOtherCorridor1CacheGraphics = 0
Global $g_iRoomPlanOtherCorridor1CacheCameraX = -100000
Global $g_iRoomPlanOtherCorridor1CacheCameraY = -100000
Global $g_hRoomPlanOtherBackCacheBitmap = 0
Global $g_hRoomPlanOtherBackCacheGraphics = 0
Global $g_iRoomPlanOtherBackCacheCameraX = -100000
Global $g_iRoomPlanOtherBackCacheCameraY = -100000
Global $g_hRoomMaskImage = 0
Global $g_aRoomMaskAlphaProc = 0
Global $g_aMemsetProc = 0
Global $g_aGlowApplyProc = 0
Global $g_aBitmapTintProc = 0
Global $g_aBitmapGrayscaleProc = 0
Global $g_hActiveRoomMaskedWallBitmap = 0
Global $g_iActiveRoomMaskedWallClassroom = -1
Global $g_iActiveRoomMaskedWallTeacherCenterX = -100000
Global $g_iActiveRoomMaskedWallTeacherCenterY = -100000
Global $g_iActiveRoomMaskedWallCameraX = -100000
Global $g_iActiveRoomMaskedWallCameraY = -100000

Global Const $STUDENT_COMPOSITE_LEFT = -4
Global Const $STUDENT_COMPOSITE_TOP = -6
Global Const $STUDENT_COMPOSITE_WIDTH = 23
Global Const $STUDENT_COMPOSITE_HEIGHT = 27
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
#include "StateEngine.au3"
#include "ItemsModel.au3"
#include "ItemsDb.au3"
#include "ValeursModel.au3"
#include "ValeursDb.au3"
#include "HatsModel.au3"
#include "AssistantsDb.au3"
#include "AssistantUnlock.au3"
#include "SkillsModel.au3"
#include "SkillsDb.au3"
#include "SkillsLogic.au3"
#include "SkillsUi.au3"
#include "StudentAttacksDb.au3"
#include "StudentAttacksLogic.au3"
#include "engine/GraphicsAssets.au3"
#include "engine/GraphicsViewport.au3"
#include "engine/GraphicsText.au3"
#include "engine/GraphicsBitmapFont.au3"
#include "engine/GraphicsCore.au3"
#include "engine/GraphicsUi.au3"
#include "RenderOutGameUi.au3"
#include "RenderHud.au3"
#include "RenderStaffRoom.au3"
#include "HomeDecoration.au3"
#include "HomeUnlocks.au3"
#include "ValeurTableau.au3"
#include "HomeDecoMenu.au3"
#include "RenderHome.au3"
#include "AssistantComposit.au3"
#include "ReplayText.au3"
#include "RenderTeacher.au3"
#include "RenderStudents.au3"
#include "StudentGraphicsCache.au3"
#include "StudentLogic.au3"
#include "RenderWorld.au3"
#include "Bus.au3"
#include "RenderEffects.au3"
#include "SoundSystem.au3"
#include "SavePersistence.au3"
#include "ProgressionModel.au3"
#include "SkillChoice.au3"
#include "RenderMissionEnd.au3"
#include "ChezSoi.au3"
#include "GrandesVacances.au3"
#include "TeacherCutscene.au3"
#include "ClassroomNav.au3"
#include "CrisisCutscene.au3"
#include "RoomCutscenes.au3"
#include "SkillRoulette.au3"
#include "EditorCommon.au3"
#include "CutsceneEditor.au3"
#include "NodeEditor.au3"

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
    $tState[$ENGINE_LOGICAL_HEIGHT] = $GAME_BASE_HEIGHT + $OUT_UI_TOPBAR_RESERVED_H
    $tState[$ENGINE_DISPLAY_SCALE] = $GAME_DEFAULT_SCALE
    $tState[$ENGINE_WINDOW_WIDTH] = $tState[$ENGINE_LOGICAL_WIDTH] * $tState[$ENGINE_DISPLAY_SCALE]
    $tState[$ENGINE_WINDOW_HEIGHT] = $tState[$ENGINE_LOGICAL_HEIGHT] * $tState[$ENGINE_DISPLAY_SCALE]
    $tState[$ENGINE_RUNNING] = True
    $tState[$ENGINE_FRAME_TIMER] = TimerInit()
    $tState[$ENGINE_FPS_TIMER] = TimerInit()
    $tState[$ENGINE_LAST_FPS] = 0
    $tState[$ENGINE_FPS_WATCHDOG_LOW_MS] = 0
    $tState[$ENGINE_FPS_WATCHDOG_ACTIVE] = False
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
    $tState[$ENGINE_STATIC_PROF_X] = -100000
    $tState[$ENGINE_STATIC_PROF_Y] = -100000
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

Func Scene_CreateState()
    Local $tState[$SCENE_MAX]

    $tState[$SCENE_ACTIVE_CLASSROOM] = 0
    ; Grid basis aligned to the reference classroom:
    ; X axis = top-left -> bottom-right
    ; Y axis = bottom-left -> top-right
    ; Internal world coordinates are rendered at x2 on screen, so:
    ; screen delta (28, 14) => logical delta (14, 7)
    ; screen delta (56, -28) => logical delta (28, -14)
    $tState[$SCENE_GRID_STEP_X] = 28
    $tState[$SCENE_GRID_STEP_Y] = -14
    $tState[$SCENE_COLUMN_STEP_X] = 14
    $tState[$SCENE_COLUMN_STEP_Y] = 7
    $tState[$SCENE_SELECTION_MODE] = 0
    $tState[$SCENE_PROF_ANIM] = $JAMES_ANIM_BACKBOARD
    $tState[$SCENE_PROF_FRAME] = 0
    $tState[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    $tState[$SCENE_PROF_FACING_BACK] = False
    $tState[$SCENE_PROF_FLIP_X] = False
    $tState[$SCENE_PROF_LEVEL] = 1
    $tState[$SCENE_PROF_GRADE] = 1
    $tState[$SCENE_PROF_XP] = 0
    $tState[$SCENE_PROF_MONEY_SPENT] = 0
    $tState[$SCENE_PROF_BUDGET] = 100
    $tState[$SCENE_PROF_SKILL_COUNT] = 3
    $tState[$SCENE_PROF_HP] = $TEACHER_BASE_SELF_CONTROL_MAX
    $tState[$SCENE_PROF_HP_MAX] = $TEACHER_BASE_SELF_CONTROL_MAX
    $tState[$SCENE_PROF_DRINK_TYPE] = $PROF_DRINK_TYPE_GLASS
    $tState[$SCENE_PROF_DRINK_COUNT] = 4
    $tState[$SCENE_PROF_SPONGE_COUNT] = 6
    $tState[$SCENE_PROF_PILL_COUNT] = 5
    $tState[$SCENE_PROF_AUTO_TARGET_X] = 0
    $tState[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $tState[$SCENE_PROF_RESTING] = False
    $tState[$SCENE_PROF_REST_TIMER] = 0
    $tState[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $tState[$SCENE_PROF_ACTION_TIMER] = 0
    $tState[$SCENE_PROF_SWAP_COOLDOWN] = 0
    $tState[$SCENE_PROF_GLOW_ACTIVE] = False
    $tState[$SCENE_TURN_ELAPSED] = 0
    $tState[$SCENE_CLASS_DIFFICULTY] = 1
    $tState[$SCENE_BONAPARTE_ALT_HEAD] = False
    $tState[$SCENE_SKULLY_FLIP] = False
    $tState[$SCENE_VIDEOPROJECTEUR_ON] = False
    $tState[$SCENE_VIDEOPROJECTEUR_ON_2] = False
    $tState[$SCENE_FOREIGN_ASSISTANT_ASSET] = -1
    $tState[$SCENE_FOREIGN_ASSISTANT_HP] = 0
    $tState[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = 0
    $tState[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False
    Scene_ApplySchoolLayout($tState, $tState[$SCENE_ACTIVE_CLASSROOM])
    Return $tState
EndFunc

Func Scene_ApplySchoolLayout(ByRef $tState, $iClassroomIndex)
    $tState[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_SCHOOL
    $tState[$SCENE_TURN_MAX] = Mission_GetSchoolTurnMax()
    $tState[$SCENE_WORLD_WIDTH] = 1024
    $tState[$SCENE_WORLD_HEIGHT] = 576
    $tState[$SCENE_ROOM_WIDTH] = 354
    $tState[$SCENE_ROOM_HEIGHT] = 199
    $tState[$SCENE_ROOM_1_X] = 428
    $tState[$SCENE_ROOM_1_Y] = 96
    $tState[$SCENE_ROOM_2_X] = 198
    $tState[$SCENE_ROOM_2_Y] = 212
    $tState[$SCENE_ROOM_3_X] = 30
    $tState[$SCENE_ROOM_3_Y] = 296
    Scene_ApplyClassroomCoordinates($tState, $iClassroomIndex)
EndFunc

Func Scene_ApplyStaffRoomLayout(ByRef $tState)
    $tState[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM
    $tState[$SCENE_WORLD_WIDTH] = $STAFF_ROOM_WORLD_WIDTH
    $tState[$SCENE_WORLD_HEIGHT] = $STAFF_ROOM_WORLD_HEIGHT
    $tState[$SCENE_ACTIVE_ROOM_X] = 0
    $tState[$SCENE_ACTIVE_ROOM_Y] = 0
    $tState[$SCENE_ROOM_CENTER_X] = $STAFF_ROOM_CENTER_X
    $tState[$SCENE_ROOM_CENTER_Y] = $STAFF_ROOM_CENTER_Y
    $tState[$SCENE_PROF_X] = $STAFF_ROOM_PROF_X
    $tState[$SCENE_PROF_Y] = $STAFF_ROOM_PROF_Y
    $tState[$SCENE_PROF_AUTO_TARGET_X] = 0
    $tState[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $tState[$SCENE_PROF_RESTING] = False
    $tState[$SCENE_PROF_REST_TIMER] = 0
    $tState[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $tState[$SCENE_PROF_ACTION_TIMER] = 0
    $tState[$SCENE_TURN_ELAPSED] = 0
    $tState[$SCENE_TURN_MAX] = 1
    $tState[$SCENE_SELECTION_MODE] = 0
    $tState[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False
    $g_bStaffRoomDoorOpen = False
EndFunc

Func Scene_ApplyHomeLayout(ByRef $tState)
    $tState[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_HOME
    $tState[$SCENE_WORLD_WIDTH] = $HOME_WORLD_WIDTH
    $tState[$SCENE_WORLD_HEIGHT] = $HOME_WORLD_HEIGHT
    $tState[$SCENE_ACTIVE_ROOM_X] = 0
    $tState[$SCENE_ACTIVE_ROOM_Y] = 0
    $tState[$SCENE_ROOM_CENTER_X] = $HOME_CENTER_X
    $tState[$SCENE_ROOM_CENTER_Y] = $HOME_CENTER_Y
    $tState[$SCENE_PROF_X] = $HOME_PROF_X
    $tState[$SCENE_PROF_Y] = $HOME_PROF_Y
    $tState[$SCENE_PROF_AUTO_TARGET_X] = 0
    $tState[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $tState[$SCENE_PROF_RESTING] = False
    $tState[$SCENE_PROF_REST_TIMER] = 0
    $tState[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $tState[$SCENE_PROF_ACTION_TIMER] = 0
    $tState[$SCENE_TURN_ELAPSED] = 0
    $tState[$SCENE_TURN_MAX] = 1
    $tState[$SCENE_SELECTION_MODE] = 0
    $tState[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False
EndFunc

Func Scene_IsSchool()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_SCHOOL)
EndFunc

Func Scene_IsStaffRoom()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM)
EndFunc

Func Scene_IsHome()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_HOME)
EndFunc

; Vrai si on est dans une scene de pause off-class (salle des profs ou home).
; Staff_room et home partagent la meme mecanique : chrono, offres d'assistants,
; skills off-class, items de stock unique, etc. Seuls le rendu, les nodes de
; pathing et les cinematiques de sortie different.
Func Scene_IsRestRoom()
    Return (Scene_IsStaffRoom() Or Scene_IsHome())
EndFunc

Func Scene_GetClassDifficulty()
    Local $iDifficulty = Int($g_tScene[$SCENE_CLASS_DIFFICULTY])
    If $iDifficulty < 1 Then
        Return 1
    EndIf
    If $iDifficulty > 4 Then
        Return 4
    EndIf
    Return $iDifficulty
EndFunc

Func Scene_ProcessTurnAdvance($iTurnCount)
    If $iTurnCount <= 0 Or Not Scene_IsSchool() Then
        Return
    EndIf

    Local $tContext = State_CreateContext()
    For $i = 1 To $iTurnCount
        State_ProcessAllStudentsTiming("turn_end", $tContext)
        State_ProcessTeacherTiming("turn_end", $tContext)
        State_ProcessAllStudentsTiming("next_turn", $tContext)
        State_ProcessTeacherTiming("next_turn", $tContext)
        State_ProcessAllStudentsTiming("turn_start", $tContext)
        State_ProcessTeacherTiming("turn_start", $tContext)
        Student_ProcessTurnActions()
    Next
EndFunc

Func StaffRoom_StartChrono()
    $g_sStaffRoomDeadline = _DateAdd("h", $STAFF_ROOM_CHRONO_DURATION_HOURS, _NowCalc())
EndFunc

Func StaffRoom_GetRemainingSeconds()
    If $g_sStaffRoomDeadline = "" Then
        Return 0
    EndIf

    Local $iRemaining = _DateDiff("s", _NowCalc(), $g_sStaffRoomDeadline)
    If $iRemaining < 0 Then
        $iRemaining = 0
    EndIf
    Return $iRemaining
EndFunc

Func StaffRoom_HasActiveChrono()
    Return ($g_sStaffRoomDeadline <> "" And StaffRoom_GetRemainingSeconds() > 0)
EndFunc

Func StaffRoom_EnsureChronoStarted()
    If Not StaffRoom_HasActiveChrono() Then
        StaffRoom_StartChrono()
    EndIf
EndFunc

Func Room_FormatRemainingTime()
    Local $iRemaining = StaffRoom_GetRemainingSeconds()
    Local $iHours = Int($iRemaining / 3600)
    Local $iMinutes = Int(Mod($iRemaining, 3600) / 60)
    Local $iSeconds = Mod($iRemaining, 60)
    Return StringFormat("%02d:%02d:%02d", $iHours, $iMinutes, $iSeconds)
EndFunc

Func StaffRoom_GetSkillAsset($iIndex)
    Local $aSkillAssets[4] = [$ASSET_SKILL_OFFCLASS_REPOS, $ASSET_SKILL_OFFCLASS_CORRECT, $ASSET_SKILL_OFFCLASS_REDIGER_COURS_2, $ASSET_SKILL_OFFCLASS_MALADIE]
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return -1
    EndIf
    If $iIndex < 0 Or $iIndex >= UBound($aSkillAssets) Then
        Return -1
    EndIf
    Return $aSkillAssets[$iIndex]
EndFunc

Func StaffRoom_GetAssistantAsset($iSlotIndex)
    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aStaffRoomAssistantSlots) Then
        Return -1
    EndIf

    Local $iAssistantIndex = $g_aStaffRoomAssistantSlots[$iSlotIndex]
    Return Teacher_GetAssistantAssetByRosterIndex($iAssistantIndex)
EndFunc

Func StaffRoom_GetSelectedAssistantIndex()
    Return Int($g_iStaffRoomSelectedAssistant)
EndFunc

Func StaffRoom_GetAssistantNameByRosterIndex($iAssistantIndex)
    Local $aAssistantNames[8] = ["Dwayne", "Eddy", "Muzot", "Nuke", "Peggy", "Sherlock", "Tippex", "Tizoc"]
    If $iAssistantIndex < 0 Or $iAssistantIndex >= UBound($aAssistantNames) Then
        Return ""
    EndIf

    Return $aAssistantNames[$iAssistantIndex]
EndFunc

Func StaffRoom_HasAssistantInSlot($iSlotIndex)
    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aStaffRoomAssistantSlots) Then
        Return False
    EndIf

    Local $iAssistantIndex = Int($g_aStaffRoomAssistantSlots[$iSlotIndex])
    Return ($iAssistantIndex >= 0 And $iAssistantIndex < 8)
EndFunc

; extra_assistant : nombre d'assistants proposes en inter-cours (2 de base,
; +1 par niveau du passif), plafonne a la taille du roster (8).
Func StaffRoom_GetDesiredAssistantCount()
    Local $iCount = 2 + SkillChoice_GetPassiveTotal("extra_assistant")
    If $iCount < 2 Then $iCount = 2
    If $iCount > 8 Then $iCount = 8
    ; Plafonne au nombre d'assistants debloques (issue #367) : on ne propose
    ; jamais plus d'assistants que ceux disponibles (0 si aucun debloque).
    Local $iUnlocked = AssistantUnlock_GetUnlockedCount()
    If $iCount > $iUnlocked Then $iCount = $iUnlocked
    Return $iCount
EndFunc

Func StaffRoom_RollAssistantOffers($bShowFeedback = True)
    Local $iCount = StaffRoom_GetDesiredAssistantCount()
    ReDim $g_aStaffRoomAssistantSlots[$iCount]

    ; Tirage sans remise de $iCount assistants distincts parmi ceux debloques.
    Local $aPool = AssistantUnlock_GetUnlockedRoster()
    Local $iPoolSize = UBound($aPool)
    For $i = 0 To $iCount - 1
        Local $iPick = Random($i, $iPoolSize - 1, 1)
        Local $iTmp = $aPool[$i]
        $aPool[$i] = $aPool[$iPick]
        $aPool[$iPick] = $iTmp
        $g_aStaffRoomAssistantSlots[$i] = $aPool[$i]
    Next

    $g_iStaffRoomSelectedAssistant = -1
    Render_InvalidateAllCaches()
    If $bShowFeedback Then
        Teacher_ShowFloatingText("ASSISTANTS", 0xFFD7EEFF)
    EndIf
    Return True
EndFunc

Func StaffRoom_SelectAssistantSlot($iSlotIndex)
    If Not StaffRoom_HasAssistantInSlot($iSlotIndex) Then
        Return False
    EndIf

    $g_iStaffRoomSelectedAssistant = Int($g_aStaffRoomAssistantSlots[$iSlotIndex])
    AssistantComposit_Show($g_iStaffRoomSelectedAssistant)
    AssistantComposit_ShowInvocation($g_iStaffRoomSelectedAssistant)
    Render_InvalidateAllCaches()
    Return True
EndFunc

Func StaffRoom_IsAssistantSlotChosen($iSlotIndex)
    If Not StaffRoom_HasAssistantInSlot($iSlotIndex) Then
        Return False
    EndIf

    Return (Int($g_aStaffRoomAssistantSlots[$iSlotIndex]) = Int($g_iStaffRoomSelectedAssistant))
EndFunc

Func CourseAssistant_ResetRuntime()
    $g_iCourseAssistantActive = -1
    $g_iCourseAssistantRow = -1
    $g_bCourseAssistantTizocUsed = False
    $g_bCourseAssistantTrackTeacherAction = False
    $g_iCourseAssistantTeacherActionDefeats = 0
    $g_bCourseAssistantNukeBonusPending = False
    $g_bTeacherTwinoidDamageActionActive = False
    $g_bTeacherTwinoidDamageActionUsed = False
    $g_iTeacherTwinoidUsedActions = 0
    ReDim $g_aCourseAssistantWatchedStudents[0]
EndFunc

Func CourseAssistant_HasActiveAssistant()
    Return ($g_iCourseAssistantActive >= 0)
EndFunc

Func CourseAssistant_IsActive($iAssistantIndex)
    Return (Int($g_iCourseAssistantActive) = Int($iAssistantIndex))
EndFunc

Func CourseAssistant_GetMaxRow()
    Local $iMaxRow = -1
    For $i = 0 To UBound($g_aTables) - 1
        Local $iRow = Int($g_aTables[$i][$TABLE_ROW])
        If $iRow > $iMaxRow Then
            $iMaxRow = $iRow
        EndIf
    Next
    Return $iMaxRow
EndFunc

Func CourseAssistant_ActivateSelectedAssistant()
    CourseAssistant_ResetRuntime()
    If $g_iStaffRoomSelectedAssistant < 0 Then
        Return
    EndIf

    $g_iCourseAssistantActive = Int($g_iStaffRoomSelectedAssistant)
    $g_iCourseAssistantRow = 0

    If CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) Then
        CourseAssistant_SelectRandomWatchedTable()
    EndIf
EndFunc

Func CourseAssistant_SelectRandomWatchedTable()
    ReDim $g_aCourseAssistantWatchedStudents[0]

    Local $aEligibleStudents[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf
        ReDim $aEligibleStudents[UBound($aEligibleStudents) + 1]
        $aEligibleStudents[UBound($aEligibleStudents) - 1] = $i
    Next

    If UBound($aEligibleStudents) <= 0 Then
        Return
    EndIf

    Local $iAnchorStudent = $aEligibleStudents[Random(0, UBound($aEligibleStudents) - 1, 1)]
    Skills_GetContiguousTableStudents($iAnchorStudent, $g_aCourseAssistantWatchedStudents)
EndFunc

Func CourseAssistant_IsStudentInWatchedTable($iStudent)
    For $i = 0 To UBound($g_aCourseAssistantWatchedStudents) - 1
        If Int($g_aCourseAssistantWatchedStudents[$i]) = Int($iStudent) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func CourseAssistant_IsStudentInCurrentRow($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $g_iCourseAssistantRow < 0 Then
        Return False
    EndIf
    Return (Int($g_aStudents[$iStudent][$STUDENT_ROW]) = Int($g_iCourseAssistantRow))
EndFunc

Func CourseAssistant_OnTurnAdvance($iTurnDelta)
    If Not Scene_IsSchool() Or Not CourseAssistant_HasActiveAssistant() Then
        Return
    EndIf

    For $iStep = 1 To Int($iTurnDelta)
        Switch Int($g_iCourseAssistantActive)
            Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
                Local $iMaxRow = CourseAssistant_GetMaxRow()
                If $iMaxRow < 0 Then
                    Return
                EndIf

                If $g_iCourseAssistantRow < $iMaxRow Then
                    $g_iCourseAssistantRow += 1
                EndIf

                If CourseAssistant_IsActive($COURSE_ASSISTANT_MUZOT) Then
                    CourseAssistant_HandleMuzotArrival()
                EndIf
        EndSwitch
    Next
EndFunc

Func CourseAssistant_HandleMuzotArrival()
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf
        If Not CourseAssistant_IsStudentInCurrentRow($i) Then
            ContinueLoop
        EndIf
        If Not Skills_StudentHasNegativeState($i) Then
            ContinueLoop
        EndIf
        Skills_RemoveStateTypeFromStudent($i, "negative")
        Teacher_ShowFloatingText("MUZOT", 0xFFD7EEFF)
        ExitLoop
    Next
EndFunc

Func CourseAssistant_BeginTeacherAction()
    $g_bCourseAssistantTrackTeacherAction = True
    $g_iCourseAssistantTeacherActionDefeats = 0
    $g_bTeacherTwinoidDamageActionActive = (Scene_IsSchool() And $g_tScene[$SCENE_PROF_GLOW_ACTIVE])
    $g_bTeacherTwinoidDamageActionUsed = False
EndFunc

Func CourseAssistant_EndTeacherAction($bActionApplied)
    If $g_bTeacherTwinoidDamageActionUsed Then
        ; twinoid_upgrade : le twinoide sert 1 + niveau actions damageantes
        ; (+2 puis +1) avant d'etre consomme.
        $g_iTeacherTwinoidUsedActions += 1
        Local $iTwinoidMaxActions = 1 + SkillChoice_GetPassiveTotal("twinoid_upgrade")
        If $g_iTeacherTwinoidUsedActions >= $iTwinoidMaxActions Then
            $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = False
            $g_iTeacherTwinoidUsedActions = 0
        EndIf
    EndIf
    $g_bTeacherTwinoidDamageActionActive = False
    $g_bTeacherTwinoidDamageActionUsed = False

    If Not $g_bCourseAssistantTrackTeacherAction Then
        Return
    EndIf

    $g_bCourseAssistantTrackTeacherAction = False
    If Not $bActionApplied Then
        $g_iCourseAssistantTeacherActionDefeats = 0
        Return
    EndIf

    If $g_iCourseAssistantTeacherActionDefeats >= 2 Then
        If CourseAssistant_IsActive($COURSE_ASSISTANT_PEGGY) Then
            Teacher_AddExperience($g_iCourseAssistantTeacherActionDefeats * 2)
        EndIf
        If CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) Then
            $g_bCourseAssistantNukeBonusPending = True
            Teacher_ShowFloatingText("NUKE", 0xFFFFD59B)
        EndIf
    EndIf

    $g_iCourseAssistantTeacherActionDefeats = 0
EndFunc

Func CourseAssistant_RegisterStudentDefeat($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    If $g_bCourseAssistantTrackTeacherAction Then
        $g_iCourseAssistantTeacherActionDefeats += 1
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) And CourseAssistant_IsStudentInWatchedTable($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 1)
    EndIf
    If CourseAssistant_IsActive($COURSE_ASSISTANT_SHERLOCK) And CourseAssistant_IsStudentInCurrentRow($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 0.5)
    EndIf
EndFunc

Func CourseAssistant_ModifyDirectDamageToStudent($iStudent, $iDamage)
    $iDamage = Int($iDamage)
    If $iDamage <= 0 Then
        Return 0
    EndIf
    If Not Scene_IsSchool() Then
        Return $iDamage
    EndIf

    If $g_bTeacherTwinoidDamageActionActive Then
        ; twinoid_upgrade : +2 sur la premiere action servie, +1 sur la seconde.
        Local $iTwinoidBonus = ($g_iTeacherTwinoidUsedActions = 0 ? 2 : 1)
        $iDamage += $iTwinoidBonus
        If Not $g_bTeacherTwinoidDamageActionUsed Then
            $g_bTeacherTwinoidDamageActionUsed = True
            Teacher_ShowFloatingText("TWINOIDE +" & $iTwinoidBonus, 0xFFFFF0A6)
        EndIf
    EndIf

    If Not CourseAssistant_HasActiveAssistant() Then
        Return $iDamage
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_TIPPEX) And CourseAssistant_IsStudentInCurrentRow($iStudent) Then
        If Random(1, 100, 1) <= $COURSE_ASSISTANT_TIPPEX_CRIT_CHANCE Then
            $iDamage += 1
            Teacher_ShowFloatingText("TIPPEX", 0xFFFFF0A6)
        EndIf
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) And $g_bCourseAssistantNukeBonusPending Then
        $iDamage += 1
        $g_bCourseAssistantNukeBonusPending = False
        Teacher_ShowFloatingText("NUKE +1", 0xFFFFD59B)
    EndIf

    Return $iDamage
EndFunc

Func Teacher_GetAssistantAssetByRosterIndex($iAssistantIndex)
    Local $aAssistantAssets[8] = [$ASSET_ASSIST_DWAYNE, $ASSET_ASSIST_EDDY, $ASSET_ASSIST_MUZOT, $ASSET_ASSIST_NUKE, $ASSET_ASSIST_PEGGY, $ASSET_ASSIST_SHERLOCK, $ASSET_ASSIST_TIPPEX, $ASSET_ASSIST_TIZOC]
    If $iAssistantIndex < 0 Or $iAssistantIndex >= UBound($aAssistantAssets) Then
        Return -1
    EndIf

    Return $aAssistantAssets[$iAssistantIndex]
EndFunc

Func Scene_HasForeignAssistant()
    Return (Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_ASSET]) >= 0 And Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP]) > 0)
EndFunc

Func Scene_ResetForeignAssistant()
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_ASSET] = -1
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] = 0
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = 0
EndFunc

Func Scene_SummonForeignAssistant()
    If Not Scene_IsSchool() Then
        Return False
    EndIf

    Local $iAssistantIndex = Random(0, 7, 1)
    Local $iAssistantAsset = Teacher_GetAssistantAssetByRosterIndex($iAssistantIndex)
    If $iAssistantAsset < 0 Then
        Return False
    EndIf

    Local $iHpMax = Random($FOREIGN_ASSISTANT_MIN_HP, $FOREIGN_ASSISTANT_MAX_HP, 1)
    If $iHpMax < $FOREIGN_ASSISTANT_MIN_HP Then
        $iHpMax = $FOREIGN_ASSISTANT_MIN_HP
    EndIf

    Local $bReplacing = Scene_HasForeignAssistant()
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_ASSET] = $iAssistantAsset
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = $iHpMax
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] = $iHpMax

    If $bReplacing Then
        Teacher_ShowFloatingText("RELEVE", $FOREIGN_ASSISTANT_SUMMON_TEXT_COLOR)
    Else
        Teacher_ShowFloatingText("ASSISTANT", $FOREIGN_ASSISTANT_SUMMON_TEXT_COLOR)
    EndIf
    Return True
EndFunc

Func Scene_AbsorbDamageWithForeignAssistant($iDamage)
    $iDamage = Int($iDamage)
    If $iDamage <= 0 Or Not Scene_HasForeignAssistant() Then
        Return 0
    EndIf

    Local $iAbsorbed = $iDamage
    If $iAbsorbed > Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP]) Then
        $iAbsorbed = Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP])
    EndIf
    If $iAbsorbed <= 0 Then
        Return 0
    EndIf

    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] -= $iAbsorbed
    Teacher_ShowFloatingText(L10n_Get("Resist"), $TEACHER_RESIST_TEXT_COLOR, $TEACHER_RESIST_OUTLINE_COLOR)
    ; HP retires a l'assistant, ancres sur lui (avant un eventuel reset, qui
    ; effacerait l'asset necessaire au calcul de la position).
    Teacher_ShowForeignAssistantFloatingText("-" & $iAbsorbed, $FOREIGN_ASSISTANT_DAMAGE_TEXT_COLOR, $FOREIGN_ASSISTANT_DAMAGE_OUTLINE_COLOR)

    If Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP]) <= 0 Then
        Scene_ResetForeignAssistant()
        Teacher_ShowFloatingText("ASSIST KO", $FOREIGN_ASSISTANT_BREAK_TEXT_COLOR)
    EndIf

    Return $iAbsorbed
EndFunc

Func Hud_GetSkillSlotCount()
    If Scene_IsRestRoom() Then
        Return 4
    EndIf

    If Scene_IsSchool() Then
        Local $iVisibleCount = Skills_GetSchoolVisibleSkillCount()
        If $iVisibleCount < 1 Then
            $iVisibleCount = 1
        EndIf
        If Skills_IsDebugRandomHandEnabled() Then
            If $iVisibleCount > Skills_DebugGetRandomHandPageSize() Then
                $iVisibleCount = Skills_DebugGetRandomHandPageSize()
            EndIf
            Return $iVisibleCount
        EndIf
        Return $iVisibleCount
    EndIf

    Return 4
EndFunc

Func Scene_SyncCameraWorldBounds()
    $g_tCamera[$CAMERA_WORLD_WIDTH] = $g_tScene[$SCENE_WORLD_WIDTH]
    $g_tCamera[$CAMERA_WORLD_HEIGHT] = $g_tScene[$SCENE_WORLD_HEIGHT]
EndFunc

Func Scene_SetActiveScene($iSceneType)
    Local $iPreviousSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    Room_ResetCutsceneCamera()
    $g_bSchoolIntroDoorOpen = False
    $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = 0
    $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = 0
    $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
    $g_iHudHoverType = $HUD_SLOT_NONE
    $g_iHudHoverIndex = -1
    $g_iRestRoomHoveredActionSkillId = -1
    $g_iHomeHoveredValeurId = -1
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
    $g_hTeacherSpecialAnimTimer = 0
    $g_iTeacherSpecialTargetStudent = -1
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_bReplayTextPending = False ; pas de "Rejouez !" en attente d'une scene a l'autre (#463)
    $g_hReplayTextTimer = 0
    $g_tScene[$SCENE_PROF_AUTO_TARGET_X] = 0
    $g_tScene[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $g_tScene[$SCENE_PROF_RESTING] = False
    $g_tScene[$SCENE_PROF_REST_TIMER] = 0
    $g_bHomePyjama = False
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    ScenePath_ClearCurrentPath()
    Hud_ClearSelection()
    Student_ClearActiveGlowSelection()

    Switch $iSceneType
        Case $SCENE_TYPE_STAFF_ROOM
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL And Mission_HasActive() Then
                $g_tMission[$MISSION_COURSES_ELAPSED] = Int($g_tMission[$MISSION_COURSES_ELAPSED]) + 1
                Save_PersistMissionEndCause()
            EndIf
            Scene_ResetForeignAssistant()
            CourseAssistant_ResetRuntime()
            $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
            Student_CaptureBeatenLastCourse()
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL Then
                StaffRoom_StartChrono() ; sortie de classe : reset complet, meme si deja actif
            Else
                StaffRoom_EnsureChronoStarted()
            EndIf
            ; Toute transition vers le repos = nouveau tirage du pool d'assistants
            ; (qui remet aussi le choix a -1). Le chargement d'une partie deja en
            ; repos passe par Game_FinalizeLoadedState et ne re-tire pas.
            StaffRoom_RollAssistantOffers(False)
            Scene_ApplyStaffRoomLayout($g_tScene)
        Case $SCENE_TYPE_HOME
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL And Mission_HasActive() Then
                $g_tMission[$MISSION_COURSES_ELAPSED] = Int($g_tMission[$MISSION_COURSES_ELAPSED]) + 1
                Save_PersistMissionEndCause()
            EndIf
            Scene_ResetForeignAssistant()
            CourseAssistant_ResetRuntime()
            $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
            Student_CaptureBeatenLastCourse()
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL Then
                StaffRoom_StartChrono() ; sortie de classe : reset complet, meme si deja actif
            Else
                StaffRoom_EnsureChronoStarted()
            EndIf
            ; Idem cote home : nouveau passage au repos = nouveau tirage + choix a -1.
            StaffRoom_RollAssistantOffers(False)
            ; Le menu de deco (et son nuancier) doit etre referme a l'arrivee dans
            ; la home, meme s'il etait ouvert avant le depart en cours (issue #371).
            $g_bHomeDecoMenuOpen = False
            $g_iHomeDecoPickerCategory = -1
            Scene_ApplyHomeLayout($g_tScene)
        Case Else
            Local $bComingFromRest = ($iPreviousSceneType = $SCENE_TYPE_STAFF_ROOM Or $iPreviousSceneType = $SCENE_TYPE_HOME)
            Local $bNewCourse = ($bComingFromRest And Mission_HasActive())
            If $bComingFromRest Then
                Student_ResetForNewCourse()
                Scene_RepositionExistingStudents()
                Skills_ResetAllCooldowns()
            EndIf
            Scene_ApplySchoolLayout($g_tScene, $g_tScene[$SCENE_ACTIVE_CLASSROOM])
            CourseAssistant_ActivateSelectedAssistant()
            If $bComingFromRest Then
                $g_tScene[$SCENE_TURN_ELAPSED] = 0
            ElseIf $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
                $g_tScene[$SCENE_TURN_ELAPSED] = $g_iSchoolTurnElapsedBeforeStaffRoom
            EndIf
            If $bNewCourse Then
                ; Nouveau cours d'une meme mission : on remet a zero les compteurs
                ; « gagne en cours » (XP du prof + evolution de note par eleve), sinon
                ; ils tireraient du cours precedent (XP residuelle au bilan, tampon
                ; vert d'evolution sur des eleves non travailles). Fait avant la
                ; sauvegarde pour que le save reflete les compteurs remis a zero.
                Mission_ResetInClassCounters()
                ; Nouvelle fenetre de suivi des deblocages d'assistants : le bilan
                ; de fin de cours n'annoncera que les paliers franchis pendant ce
                ; cours (issue #369).
                AssistantUnlock_BeginUnlockBatch()
                Save_SaveGame()
            EndIf
    EndSwitch

    Scene_SyncCameraWorldBounds()
    $g_tCamera[$CAMERA_INTRO_TIMER] = TimerInit()
    Render_InvalidateAllCaches()
    If $iSceneType = $SCENE_TYPE_SCHOOL Then
        ; Le tirage de la main est differe jusqu'a la fin de la cinematique
        ; d'arrivee (issue #325) : les slots restent vides pendant l'entree.
        School_BeginCourseArrival()
    EndIf
EndFunc

Func Scene_ApplyClassroomCoordinates(ByRef $tState, $iClassroomIndex)
    Local $iRoomX = 0
    Local $iRoomY = 0

    Switch $iClassroomIndex
        Case 1
            $iRoomX = $tState[$SCENE_ROOM_2_X]
            $iRoomY = $tState[$SCENE_ROOM_2_Y]
        Case 2
            $iRoomX = $tState[$SCENE_ROOM_3_X]
            $iRoomY = $tState[$SCENE_ROOM_3_Y]
        Case Else
            $iClassroomIndex = 0
            $iRoomX = $tState[$SCENE_ROOM_1_X]
            $iRoomY = $tState[$SCENE_ROOM_1_Y]
    EndSwitch

    $tState[$SCENE_ACTIVE_CLASSROOM] = $iClassroomIndex
    $tState[$SCENE_ACTIVE_ROOM_X] = $iRoomX
    $tState[$SCENE_ACTIVE_ROOM_Y] = $iRoomY
    $tState[$SCENE_ROOM_CENTER_X] = $iRoomX + 177
    $tState[$SCENE_ROOM_CENTER_Y] = $iRoomY + 104
    $tState[$SCENE_PROF_X] = $iRoomX + 105
    $tState[$SCENE_PROF_Y] = $iRoomY + 135
EndFunc

Func Scene_SetActiveClassroom($iClassroomIndex)
    $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = 0
    $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = 0
    Student_ClearActiveGlowSelection()
    Scene_ResetForeignAssistant()
    Scene_ApplySchoolLayout($g_tScene, $iClassroomIndex)
    Scene_SyncCameraWorldBounds()
    Scene_InvalidateTableLayoutCache()
    Scene_RefreshStudentSeatWorldPositions()
    Render_RebuildStaticScene()
EndFunc

Func Game_Init()
    L10n_Init("fr")
    _GDIPlus_Startup()
    Game_SetTimerPrecision(True)
    State_Init()
    Save_Init(Game_ProjectPath("savegame.db"))
    If $g_hSaveDb = 0 Then
        Game_FatalStartupError("Impossible d'ouvrir la base de sauvegarde. Le jeu ne peut pas continuer sans sauvegarde.")
    EndIf
    If Not Items_LoadDefinitions() Then
        Game_FatalStartupError("Aucun objet n'a ete charge depuis la base.")
    EndIf
    Valeurs_LoadDefinitions()
    Assistants_LoadDefinitions()
    Skills_LoadCache()
    State_LoadDefinitions($g_hSaveDb)
    State_LoadEffects($g_hSaveDb)
    Data_LoadReferenceData()
    ; Initialise les globals $<SCENE>_PATH_NODE_* avant tout usage par les
    ; cutscenes (les arrays steps capturent ces valeurs a leur construction,
    ; donc elles doivent etre resolues avant le 1er appel).
    ScenePath_EnsureGraphsInitialized()
    Game_CreateWindow()
    Render_LoadBitmapFont()
    Render_CreateTargets()
    Game_ShowLoadingScreen()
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
    Hud_SyncDisplayedResources()

    $g_tCamera[$CAMERA_X] = 270
    $g_tCamera[$CAMERA_Y] = 90
    $g_tCamera[$CAMERA_INTRO_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FRAME_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FPS_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FPS_WATCHDOG_LOW_MS] = 0
    $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE] = False
    Render_RebuildStaticScene()
    Sound_Init()
EndFunc

Func Game_FatalStartupError($sMessage)
    MsgBox(16, $GAME_TITLE, $sMessage)
    Save_Shutdown()
    _GDIPlus_Shutdown()
    Game_SetTimerPrecision(False)
    Exit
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
        $g_bHomeDecoMenuOpen = False
        $g_iHomeDecoPickerCategory = -1
        Scene_ApplyHomeLayout($g_tScene)
        $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = $bGoToClassUsed
        $g_tScene[$SCENE_TURN_ELAPSED] = $iHomeTurnElapsed
        $g_tScene[$SCENE_PROF_X] = $fHomeProfX
        $g_tScene[$SCENE_PROF_Y] = $fHomeProfY
    Else
        If Not CourseAssistant_HasActiveAssistant() And $g_iStaffRoomSelectedAssistant >= 0 Then
            CourseAssistant_ActivateSelectedAssistant()
        EndIf
        ; Demarrage direct en classe (save chargee) : Scene_SetActiveScene n'est
        ; pas appele, on arme donc ici le passage de bus du cours (issue #309).
        Bus_ResetForCourse()
    EndIf
    Skills_EnsureTeacherState()
EndFunc

Func Game_CreateWindow()
    $g_tEngine[$ENGINE_GUI] = GUICreate($GAME_TITLE, $g_tEngine[$ENGINE_WINDOW_WIDTH], $g_tEngine[$ENGINE_WINDOW_HEIGHT], Default, ($g_tEngine[$ENGINE_WINDOW_HEIGHT] < @DesktopHeight ? Default : -26))
    GUISetOnEvent($GUI_EVENT_CLOSE, Game_Stop, $g_tEngine[$ENGINE_GUI])
    GUISetBkColor(0x111116, $g_tEngine[$ENGINE_GUI])
    GUIRegisterMsg($WM_ERASEBKGND, Game_WMEraseBkgnd)
    GUIRegisterMsg($WM_MOUSEWHEEL, Game_WMMouseWheel)
    GUISetState(@SW_SHOW, $g_tEngine[$ENGINE_GUI])
EndFunc

Func Game_ShowLoadingScreen()
    If $g_tEngine[$ENGINE_GUI] = 0 Then
        Return
    EndIf

    If $g_tEngine[$ENGINE_LOGICAL_GFX] = 0 Then
        GUISetBkColor(0x2B1E41, $g_tEngine[$ENGINE_GUI])
        Return
    EndIf

    Local $hBrush = Render_CreateSolidBrush(0xFF2B1E41)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    Local $sLoading = L10n_Get("Loading")
    Local $iScale = 2
    Local $iTextWidth = 0
    Local $iTextX = 0
    Local $iTextY = 0

    If $g_hBitmapFontImage <> 0 Then
        $iTextWidth = Render_MeasureBitmapFontTextWidth($sLoading, $iScale)
        $iTextX = Int(($g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTextWidth) / 2)
        $iTextY = Int(($g_tEngine[$ENGINE_LOGICAL_HEIGHT] - ($g_iBitmapFontLineHeight * $iScale)) / 2)
        Render_DrawBitmapFontTextToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sLoading, $iTextX, $iTextY, $iScale, -1, 0xFFFFFFFF)
    EndIf
    Render_Present()
EndFunc

Func Render_CreateTargets()
    $g_tEngine[$ENGINE_PRESENT_DC] = _WinAPI_GetDC($g_tEngine[$ENGINE_GUI])
    If $g_tEngine[$ENGINE_PRESENT_DC] <> 0 Then
        $g_tEngine[$ENGINE_PRESENT_MEM_DC] = _WinAPI_CreateCompatibleDC($g_tEngine[$ENGINE_PRESENT_DC])
        If $g_tEngine[$ENGINE_PRESENT_MEM_DC] <> 0 Then
            ; DIB section 32bpp au lieu d'un DDB : GDI+ dessine directement
            ; en memoire sans conversion de format, et StretchBlt reste rapide.
            $g_tEngine[$ENGINE_LOGICAL_BITMAP] = _WinAPI_CreateDIB($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
            If $g_tEngine[$ENGINE_LOGICAL_BITMAP] <> 0 Then
                $g_tEngine[$ENGINE_LOGICAL_HBITMAP] = _WinAPI_SelectObject($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_tEngine[$ENGINE_LOGICAL_BITMAP])
                $g_tEngine[$ENGINE_LOGICAL_GFX] = _GDIPlus_GraphicsCreateFromHDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
            EndIf
            _WinAPI_SetStretchBltMode($g_tEngine[$ENGINE_PRESENT_DC], $COLORONCOLOR)
        EndIf
    EndIf
    $g_tEngine[$ENGINE_STATIC_BITMAP] = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    $g_tEngine[$ENGINE_STATIC_GFX] = _GDIPlus_ImageGetGraphicsContext($g_tEngine[$ENGINE_STATIC_BITMAP])
    $g_hSchoolForegroundBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $GDIP_PXF32PARGB)
    If $g_hSchoolForegroundBitmap <> 0 Then
        $g_hSchoolForegroundGraphics = _GDIPlus_ImageGetGraphicsContext($g_hSchoolForegroundBitmap)
    EndIf

    If $g_tEngine[$ENGINE_LOGICAL_GFX] <> 0 Then
        _GDIPlus_GraphicsSetInterpolationMode($g_tEngine[$ENGINE_LOGICAL_GFX], 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_tEngine[$ENGINE_LOGICAL_GFX], 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 0)
        _GDIPlus_GraphicsSetTextRenderingHint($g_tEngine[$ENGINE_LOGICAL_GFX], $TEXT_RENDER_HINT)
    EndIf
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

    Render_CreateGameViewTarget()
    Render_CreateHudCache()
    Render_DisposeRoomChronoTextCache()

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

Func Render_CreateGameViewTarget()
    Render_DisposeGameViewTarget()

    $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = _GDIPlus_BitmapCreateFromScan0($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $GDIP_PXF32PARGB)
    If $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0 Then
        Return
    EndIf

    $g_tEngine[$ENGINE_GAME_VIEW_GFX] = _GDIPlus_ImageGetGraphicsContext($g_tEngine[$ENGINE_GAME_VIEW_BITMAP])
    If $g_tEngine[$ENGINE_GAME_VIEW_GFX] = 0 Then
        _GDIPlus_BitmapDispose($g_tEngine[$ENGINE_GAME_VIEW_BITMAP])
        $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_tEngine[$ENGINE_GAME_VIEW_GFX], 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_tEngine[$ENGINE_GAME_VIEW_GFX], 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_tEngine[$ENGINE_GAME_VIEW_GFX], 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_tEngine[$ENGINE_GAME_VIEW_GFX], $TEXT_RENDER_HINT)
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

    Local $iHudHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_tEngine[$ENGINE_HUD_TOP]
    If $iHudHeight < 1 Then
        Return
    EndIf

    $g_hHudBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $iHudHeight, $GDIP_PXF32PARGB)
    If $g_hHudBitmap = 0 Then
        Return
    EndIf

    $g_hHudGraphics = _GDIPlus_ImageGetGraphicsContext($g_hHudBitmap)
    If $g_hHudGraphics = 0 Then
        _GDIPlus_BitmapDispose($g_hHudBitmap)
        $g_hHudBitmap = 0
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hHudGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hHudGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hHudGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hHudGraphics, $TEXT_RENDER_HINT)
    $g_sHudCacheKey = ""
EndFunc

Func Render_CreateDetailOverlayCache()
    Render_DisposeDetailOverlayCache()

    $g_hDetailOverlayBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $GDIP_PXF32PARGB)
    If $g_hDetailOverlayBitmap = 0 Then
        Return
    EndIf

    $g_hDetailOverlayGraphics = _GDIPlus_ImageGetGraphicsContext($g_hDetailOverlayBitmap)
    If $g_hDetailOverlayGraphics = 0 Then
        _GDIPlus_BitmapDispose($g_hDetailOverlayBitmap)
        $g_hDetailOverlayBitmap = 0
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hDetailOverlayGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hDetailOverlayGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hDetailOverlayGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hDetailOverlayGraphics, $TEXT_RENDER_HINT)
    $g_sDetailOverlayCacheKey = ""
EndFunc

Func Hud_SyncDisplayedResources()
    $g_fHudDisplayedHp = $g_tScene[$SCENE_PROF_HP]
    $g_fHudDisplayedTurnElapsed = $g_tScene[$SCENE_TURN_ELAPSED]
EndFunc

Func Render_CreateHoverCardCache()
    Render_DisposeHoverCardCache()

    $g_hHoverCardBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $GDIP_PXF32PARGB)
    If $g_hHoverCardBitmap = 0 Then
        Return
    EndIf

    $g_hHoverCardGraphics = _GDIPlus_ImageGetGraphicsContext($g_hHoverCardBitmap)
    If $g_hHoverCardGraphics = 0 Then
        _GDIPlus_BitmapDispose($g_hHoverCardBitmap)
        $g_hHoverCardBitmap = 0
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hHoverCardGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hHoverCardGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hHoverCardGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hHoverCardGraphics, $TEXT_RENDER_HINT)
    $g_sHoverCardCacheKey = ""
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
EndFunc

Func Render_DisposeDetailOverlayCache()
    If $g_hDetailOverlayGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hDetailOverlayGraphics)
    EndIf
    If $g_hDetailOverlayBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hDetailOverlayBitmap)
    EndIf
    $g_hDetailOverlayGraphics = 0
    $g_hDetailOverlayBitmap = 0
    $g_sDetailOverlayCacheKey = ""
EndFunc

Func Render_DisposeHoverCardCache()
    If $g_hHoverCardGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hHoverCardGraphics)
    EndIf
    If $g_hHoverCardBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHoverCardBitmap)
    EndIf
    $g_hHoverCardGraphics = 0
    $g_hHoverCardBitmap = 0
    $g_sHoverCardCacheKey = ""
EndFunc

Func Render_InvalidateAllCaches()
    Scene_InvalidateTableLayoutCache()
    Render_DisposeTableGroupCaches()
    Render_DisposeHudCache()
    Render_DisposeDetailOverlayCache()
    Render_DisposeHoverCardCache()
    Render_DisposeRoomPlanOtherCorridor1Cache()
    Render_DisposeRoomPlanOtherBackCache()
    Render_DisposeRoomPlanOtherCorridor2Cache()
    Render_DisposeRoomPlanRoom1Cache()
    Render_DisposeRoomPlanRoom2Cache()
    Render_DisposeRoomPlanRoom3Cache()
    Render_DisposeRoomPlanRoom4Cache()
    Render_DisposeRoomPlanOutsideCache()
    Render_DisposeActiveRoomMaskedWallCache()
    Render_RebuildStaticScene()
EndFunc

Func Render_DisposeHudEffectCaches()
    For $i = 0 To UBound($g_aHudGrayAssets) - 1
        If $g_aHudGrayAssets[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aHudGrayAssets[$i])
            $g_aHudGrayAssets[$i] = 0
        EndIf
        If $g_aSelectableWorldGlowAssets[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aSelectableWorldGlowAssets[$i])
            $g_aSelectableWorldGlowAssets[$i] = 0
        EndIf
        If $g_aSelectedWorldGlowAssets[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aSelectedWorldGlowAssets[$i])
            $g_aSelectedWorldGlowAssets[$i] = 0
        EndIf
        If $g_aSkillRouletteBlur[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aSkillRouletteBlur[$i])
            $g_aSkillRouletteBlur[$i] = 0
        EndIf
    Next
    If $g_hHudGlowSoftBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHudGlowSoftBitmap)
        $g_hHudGlowSoftBitmap = 0
    EndIf
    If $g_hHudGlowStrongBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHudGlowStrongBitmap)
        $g_hHudGlowStrongBitmap = 0
    EndIf
    If $g_hHudSkillAddGlowSoftBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHudSkillAddGlowSoftBitmap)
        $g_hHudSkillAddGlowSoftBitmap = 0
    EndIf
    If $g_hHudSkillAddGlowStrongBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHudSkillAddGlowStrongBitmap)
        $g_hHudSkillAddGlowStrongBitmap = 0
    EndIf
    If $g_hHudOrangeButtonGlowBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHudOrangeButtonGlowBitmap)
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
    $g_aAssets[$ASSET_WALLPART_2_0] = Render_LoadImage("assets/images/classroom/wall_door/mursolo2.png")
    $g_aAssets[$ASSET_WALLPART_2_1] = Render_LoadImage("assets/images/classroom/wall_door/mursolo2_close.png")
    $g_aAssets[$ASSET_WALLPART_2_2] = Render_LoadImage("assets/images/classroom/wall_door/mursolo2_fenetre.png")
    $g_aAssets[$ASSET_WALLPART_2_3] = Render_LoadImage("assets/images/classroom/wall_door/mursolo2_open.png")
    $g_aAssets[$ASSET_WALLPART_2_4] = Render_LoadImage("assets/images/classroom/wall_door/mursolo2_rupteur.png")
    $g_aAssets[$ASSET_WALLPART_2_5] = Render_LoadImage("assets/images/classroom/wall_door/mursolo2_scratch.png")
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
    $g_aAssets[$ASSET_CANAPE1] = Render_LoadImage("assets/images/home/canape.png")
    $g_aAssets[$ASSET_CANAPE2] = Render_LoadImage("assets/images/home/canape2.png")
    $g_aAssets[$ASSET_CANAPE3] = Render_LoadImage("assets/images/home/canape3.png")
    If $g_aAssets[$ASSET_CANAPE3] <> 0 Then
        $g_aAssets[$ASSET_CANAPE3_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_CANAPE3], Render_GetAssetWidth($ASSET_CANAPE3), Render_GetAssetHeight($ASSET_CANAPE3))
    EndIf
    $g_aAssets[$ASSET_CANAPE4] = Render_LoadImage("assets/images/home/canap4.png")
    $g_aAssets[$ASSET_HOME_LIT_5] = Render_LoadImage("assets/images/home/lit.png")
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
    $g_aAssets[$ASSET_HOME_CANAPE_3] = Render_LoadImage("assets/images/home/canape3.png")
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
    $g_aAssets[$ASSET_ASSIST_DWAYNE] = Render_LoadImage("assets/images/assistants/assist_dwayne.png")
    $g_aAssets[$ASSET_ASSIST_EDDY] = Render_LoadImage("assets/images/assistants/assist_eddy.png")
    $g_aAssets[$ASSET_ASSIST_MUZOT] = Render_LoadImage("assets/images/assistants/assist_muzot.png")
    $g_aAssets[$ASSET_ASSIST_NUKE] = Render_LoadImage("assets/images/assistants/assist_nuke.png")
    $g_aAssets[$ASSET_ASSIST_PEGGY] = Render_LoadImage("assets/images/assistants/assist_peggy.png")
    $g_aAssets[$ASSET_ASSIST_SHERLOCK] = Render_LoadImage("assets/images/assistants/assist_sherlock.png")
    $g_aAssets[$ASSET_ASSIST_TIPPEX] = Render_LoadImage("assets/images/assistants/assist_tippex.png")
    $g_aAssets[$ASSET_ASSIST_TIZOC] = Render_LoadImage("assets/images/assistants/assist_tizoc.png")

    Render_LoadWallFlipAsset($ASSET_WALLPART_0)
    Render_LoadWallFlipAsset($ASSET_WALLPART_1)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2)
    Render_LoadWallFlipAsset($ASSET_WALLPART_3)
    Render_LoadWallFlipAsset($ASSET_WALLPART_4)
    Render_LoadWallFlipAsset($ASSET_WALLPART_5)
    Render_LoadWallFlipAsset($ASSET_WALLPART_6)
    Render_LoadWallFlipAsset($ASSET_WALLPART_7)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2_0)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2_1)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2_2)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2_3)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2_4)
    Render_LoadWallFlipAsset($ASSET_WALLPART_2_5)
    Render_LoadWallReflectionAsset($ASSET_WALLPART_0, "assets/images/classroom/wall_door/mursolo_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_1, "assets/images/classroom/wall_door/mursolo_close_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2, "assets/images/classroom/wall_door/mursolo_fenetre_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_3, "assets/images/classroom/wall_door/mursolo_open_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_4, "assets/images/classroom/wall_door/mursolo_rupteur_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_5, "assets/images/classroom/wall_door/mursolo_scratch_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_6, "assets/images/classroom/wall_door/mursolo_corridor_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_7, "assets/images/classroom/wall_door/mursolo_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2_0, "assets/images/classroom/wall_door/mursolo2_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2_1, "assets/images/classroom/wall_door/mursolo2_close_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2_2, "assets/images/classroom/wall_door/mursolo2_fenetre_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2_3, "assets/images/classroom/wall_door/mursolo2_open_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2_4, "assets/images/classroom/wall_door/mursolo2_rupteur_reflect.png")
    Render_LoadWallReflectionAsset($ASSET_WALLPART_2_5, "assets/images/classroom/wall_door/mursolo2_scratch_reflect.png")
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
    $g_aAssets[$ASSET_HUD] = Render_LoadImage("assets/images/hud/hud.png")
    $g_aAssets[$ASSET_HUD_LIFE] = Render_LoadImage("assets/images/hud/hudLife.png")
    $g_aAssets[$ASSET_HUD_TIME_TOP] = Render_LoadImage("assets/images/hud/hudTime1.png")
    $g_aAssets[$ASSET_HUD_TIME_BOTTOM] = Render_LoadImage("assets/images/hud/hudTime2.png")
    $g_aAssets[$ASSET_HUD_CHRONO] = Render_LoadImage("assets/images/hud/chrono.png")
    $g_aAssets[$ASSET_HUD_ORANGE_BUTTON] = Render_LoadImage("assets/images/hud/orange_button.png")
    $g_aAssets[$ASSET_HUD_OVER] = Render_LoadImage("assets/images/hud/hudOver.png")
    $g_aAssets[$ASSET_PROF_BODY] = Render_LoadImage("assets/images/james/james.png")
    If $g_aAssets[$ASSET_PROF_BODY] <> 0 Then
        $g_hJamesFlip = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_PROF_BODY], $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT)
    EndIf
    $g_aAssets[$ASSET_PROF_HAT] = 0
    ; Chapeaux debloques par grade (issue #444) : charges depuis la table valeurs.
    Hats_LoadAssets()
    $g_aAssets[$ASSET_JAMES_DORT_1] = Render_LoadImage("assets/images/james/James_dort-1.png")
    $g_aAssets[$ASSET_JAMES_DORT_2] = Render_LoadImage("assets/images/james/James_dort-2.png")
    $g_aAssets[$ASSET_JAMES_MALADE] = Render_LoadImage("assets/images/james/james-malade.png")
    $g_aAssets[$ASSET_JAMES_SUPER_PIJ_1] = Render_LoadImage("assets/images/james/super-pij-1.png")
    $g_aAssets[$ASSET_JAMES_SUPER_PIJ_2] = Render_LoadImage("assets/images/james/super-pij-2.png")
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
    $g_aAssets[$ASSET_ANIM_PILL] = Render_LoadImage("assets/images/anim_objects/pill.png")
    $g_aAssets[$ASSET_ANIM_SPONGE] = Render_LoadImage("assets/images/anim_objects/sponge.png")
    $g_aAssets[$ASSET_HUD_ACTION_SWAP] = Render_LoadImage("assets/images/skills/special_actions/swap.png")
    $g_aAssets[$ASSET_HUD_ACTION_CHOOSE_PET] = Render_LoadImage("assets/images/skills/special_actions/ChoosePet.png")
    $g_aAssets[$ASSET_ICON_ITEM_0] = Render_LoadImage("assets/images/usables/Heal_0.png")
    $g_aAssets[$ASSET_ICON_ITEM_1] = Render_LoadImage("assets/images/usables/eponge.png")
    $g_aAssets[$ASSET_ICON_ITEM_2] = Render_LoadImage("assets/images/usables/bullet.png")
    $g_aAssets[$ASSET_ICON_ITEM_3] = Render_LoadImage("assets/images/usables/bg_icons.png")
    For $i = 0 To 31
        $g_aAssets[$ASSET_SKILL_0 + $i] = Render_LoadImage("assets/images/skills/active/" & $i & ".png")
    Next
    $g_aAssets[$ASSET_SKILL_ADD] = Render_LoadImage("assets/images/skills/active/add.png")
    $g_aAssets[$ASSET_SKILL_LOCK] = Render_LoadImage("assets/images/skills/active/lock.png")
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
    $g_aAssets[$ASSET_WWW_VICTORY_1] = Render_LoadImage("assets/images/www/victory1.png")
    $g_aAssets[$ASSET_WWW_VICTORY_2] = Render_LoadImage("assets/images/www/victory2.png")
    $g_aAssets[$ASSET_WWW_COIN] = Render_LoadImage("assets/images/www/coin.png")
    $g_aAssets[$ASSET_WWW_POINT] = Render_LoadImage("assets/images/www/point.png")
    $g_aAssets[$ASSET_WWW_ICON_WHAT] = Render_LoadImage("assets/images/www/icons/What.png")
    $g_aAssets[$ASSET_WWW_ICON_WHAT_FULL] = Render_LoadImage("assets/images/www/icons/WhatFull.png")
    $g_aAssets[$ASSET_WWW_ICON_EVOLV_UP] = Render_LoadImage("assets/images/www/icons/evolv_up.png")
    $g_aAssets[$ASSET_WWW_LOGO] = Render_LoadImage("assets/images/www/logo.png")
    $g_aAssets[$ASSET_WWW_MENU] = Render_LoadImage("assets/images/www/menu.png")
    $g_aAssets[$ASSET_WWW_GREEN_TICK_BIG] = Render_LoadImage("assets/images/www/green_tick_big.png")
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

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        Return
    EndIf

    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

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

Func Render_CreateTintedLayer($iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iTintColor)
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iSrcW, $iSrcH)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Local $iTintR = BitAND(BitShift($iTintColor, 16), 0xFF)
    Local $iTintG = BitAND(BitShift($iTintColor, 8), 0xFF)
    Local $iTintB = BitAND($iTintColor, 0xFF)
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

            DllStructSetData($tDstBytes, 1, Int(($iBlue * $iTintB) / 255), $iDstOffset + 1)
            DllStructSetData($tDstBytes, 1, Int(($iGreen * $iTintG) / 255), $iDstOffset + 2)
            DllStructSetData($tDstBytes, 1, Int(($iRed * $iTintR) / 255), $iDstOffset + 3)
            DllStructSetData($tDstBytes, 1, $iAlpha, $iDstOffset + 4)
        Next
    Next

    _GDIPlus_BitmapUnlockBits($hBitmap, $tDstData)
    _GDIPlus_BitmapUnlockBits($g_aAssets[$iAsset], $tSrcData)

    Return $hBitmap
EndFunc

Func Render_CreateHudScaledAssetBitmap($iAsset)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Then
        Return 0
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    Local $iScaledSize = Render_GetAssetHeight($iAsset)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iScaledSize, $iScaledSize, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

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

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iWidth, $iHeight)
    _GDIPlus_GraphicsDispose($hGraphics)

    Return $hBitmap
EndFunc

Func Render_SetGlowRingColor(ByRef $aKernelOffsets, $iKernelIndex, $iRing, $iRingColorRGB, $bSelected)
    Local $iRed = BitAND(BitShift($iRingColorRGB, 16), 0xFF)
    Local $iGreen = BitAND(BitShift($iRingColorRGB, 8), 0xFF)
    Local $iBlue = BitAND($iRingColorRGB, 0xFF)
    Local $iAlpha = 0x10

    If $bSelected Then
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

Func Render_BuildGlowKernelOffsets($iRadius, $iGlowColorRGB, $bSelected)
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
            Render_SetGlowRingColor($aKernelOffsets, $iKernelIndex, $iRing, $iGlowColorRGB, $bSelected)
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

Func Render_GetBitmapTintProc()
    Local $bProc
    If @AutoItX64 Then
        $bProc = Binary("0x4885c90f84e50000004c8b194989c84d85db0f84d600000041554154555756534c8b690c4d85ed0f84c40000008b412089c789c30fb6f4440fb6c88b411cc1ef18c1eb1085c00f84940000008b41184531e40fb6db400fb6f6bd818080806690418b5008490fafd44989d2418b50144889d1490fafcc85c074664d01d331d24d8d540d000f1f40008d0c950000000083c201420fb64419030fafc7480fafc548c1e8270fb6c0c1e00809d8c1e00809f0c1e0084409c84189040a418b401839c272c6418d542401413b501c73134d8b184d8b680c4983c401eb86660f1f4400005bb8010000005e5f5d415c415dc331c0c35b31c05e5f5d415c415dc3")
    Else
        $bProc = Binary("0x5557565383ec0c8b6c242085ed0f84dd0000008b750085f60f84d20000008b5d0885db0f84c70000008b451889c789c20fb6cc884424078b4514c1ea10890c24c1ef188854240685c00f848e000000c74424080000000089f28b4c24088b75048b45100faff10faf4d0c85c0746f669001d901d631db2e8db4260000000066900fb6549e03b88180808083c30183c1040fafd7f7e20fb64424078841fc0fb60424c1ea078841fd0fb64424068851ff8841fe8b451039c372c783442408018b7424083b7514731689f18b75048b55008b5d080faff10faf4d0c85c0759383c40cb8010000005b5e5f5dc204008d74260083c40c31c05b5e5f5dc20400")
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

Func Render_EnsureBitmapTintProc()
    If IsArray($g_aBitmapTintProc) And UBound($g_aBitmapTintProc) > 0 And $g_aBitmapTintProc[0] <> 0 Then
        Return True
    EndIf
    $g_aBitmapTintProc = Render_GetBitmapTintProc()
    Return (IsArray($g_aBitmapTintProc) And UBound($g_aBitmapTintProc) > 0 And $g_aBitmapTintProc[0] <> 0)
EndFunc

Func Render_ReleaseBitmapTintProc()
    If IsArray($g_aBitmapTintProc) And UBound($g_aBitmapTintProc) > 0 And $g_aBitmapTintProc[0] <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_aBitmapTintProc[0], "ulong_ptr", 0, "dword", 0x4000)
        $g_aBitmapTintProc = 0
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

Func Render_CreateGlowBitmapFromSource($hSourceBitmap, ByRef $aKernelOffsets, $iPadding, $iAlphaThreshold = 24)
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
    Local $hGlowBitmap = _GDIPlus_BitmapCreateFromScan0($iGlowWidth, $iGlowHeight)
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

    _GDIPlus_BitmapUnlockBits($hGlowBitmap, $tGlowData)
    _GDIPlus_BitmapUnlockBits($hSourceBitmap, $tSourceData)
    Return $hGlowBitmap
EndFunc

Func Render_CreateHudGrayscaleBitmap($iAsset)
    Local $hSourceBitmap = Render_CreateHudScaledAssetBitmap($iAsset)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hSourceBitmap)
    Local $iHeight = _GDIPlus_ImageGetHeight($hSourceBitmap)
    Local $hGrayBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight)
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
    Return $hGrayBitmap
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
    Local $aKernelOffsets = Render_GetJamesGlowKernel($JAMES_GLOW_COLOR_RGB)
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

Func Render_IsMouseOverWorldAsset($iAsset, $iWorldX, $iWorldY)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
    Return ($g_tEngine[$ENGINE_MOUSE_X] >= $iScreenX And $g_tEngine[$ENGINE_MOUSE_X] <= $iScreenX + $iWidth And _
            $g_tEngine[$ENGINE_MOUSE_Y] >= $iScreenY And $g_tEngine[$ENGINE_MOUSE_Y] <= $iScreenY + $iHeight)
EndFunc

Func Render_IsPointOverWorldAssetOpaque($iAsset, $iWorldX, $iWorldY, $iPointX, $iPointY)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iAssetWidth = Render_GetAssetWidth($iAsset)
    Local $iAssetHeight = Render_GetAssetHeight($iAsset)
    If $iAssetWidth < 1 Or $iAssetHeight < 1 Then
        Return False
    EndIf

    Local $iDrawWidth = Render_ScaledSize($iAssetWidth)
    Local $iDrawHeight = Render_ScaledSize($iAssetHeight)
    If $iPointX < $iScreenX Or $iPointX >= $iScreenX + $iDrawWidth Or $iPointY < $iScreenY Or $iPointY >= $iScreenY + $iDrawHeight Then
        Return False
    EndIf

    Local $iLocalX = Int(($iPointX - $iScreenX) / $WORLD_RENDER_SCALE)
    Local $iLocalY = Int(($iPointY - $iScreenY) / $WORLD_RENDER_SCALE)
    If $iLocalX < 0 Or $iLocalX >= $iAssetWidth Or $iLocalY < 0 Or $iLocalY >= $iAssetHeight Then
        Return False
    EndIf

    Local $tPixelData = _GDIPlus_BitmapLockBits($g_aAssets[$iAsset], $iLocalX, $iLocalY, 1, 1, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Or Not IsDllStruct($tPixelData) Then
        Return True
    EndIf

    Local $tPixel = DllStructCreate("byte[4]", DllStructGetData($tPixelData, "Scan0"))
    Local $iAlpha = DllStructGetData($tPixel, 1, 4)
    _GDIPlus_BitmapUnlockBits($g_aAssets[$iAsset], $tPixelData)
    Return ($iAlpha > 0)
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
    Local $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    Local $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)
    Local $iDstWidth = Render_ScaledSize($JAMES_FRAME_WIDTH)
    Local $iDstHeight = Render_ScaledSize($JAMES_FRAME_HEIGHT)
    If $iPointX < $iDstX Or $iPointX >= $iDstX + $iDstWidth Or $iPointY < $iDstY Or $iPointY >= $iDstY + $iDstHeight Then
        Return False
    EndIf

    Local $iLocalX = Int(($iPointX - $iDstX) / $WORLD_RENDER_SCALE)
    Local $iLocalY = Int(($iPointY - $iDstY) / $WORLD_RENDER_SCALE)
    If $iLocalX < 0 Or $iLocalX >= $JAMES_FRAME_WIDTH Or $iLocalY < 0 Or $iLocalY >= $JAMES_FRAME_HEIGHT Then
        Return False
    EndIf

    Local $hTeacherImage = $g_aAssets[$ASSET_PROF_BODY]
    If $g_tScene[$SCENE_PROF_FLIP_X] And $g_hJamesFlip <> 0 Then
        $hTeacherImage = $g_hJamesFlip
    EndIf

    Local $iSrcX = ($iFrame * $JAMES_FRAME_WIDTH) + $iLocalX
    Local $iSrcY = ($g_tScene[$SCENE_PROF_ANIM] * $JAMES_FRAME_HEIGHT) + $iLocalY
    Local $tPixelData = _GDIPlus_BitmapLockBits($hTeacherImage, $iSrcX, $iSrcY, 1, 1, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Or Not IsDllStruct($tPixelData) Then
        Return True
    EndIf

    Local $tPixel = DllStructCreate("byte[4]", DllStructGetData($tPixelData, "Scan0"))
    Local $iAlpha = DllStructGetData($tPixel, 1, 4)
    _GDIPlus_BitmapUnlockBits($hTeacherImage, $tPixelData)
    Return ($iAlpha > 0)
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
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGlowBitmap, $iGlowX, $iGlowY, $iGlowDrawWidth, $iGlowDrawHeight)
        Return
    EndIf

    Local $hAttributes = Render_CreateFadeImageAttributes($fAlpha)
    If $hAttributes = 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGlowBitmap, $iGlowX, $iGlowY, $iGlowDrawWidth, $iGlowDrawHeight)
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hGlowBitmap, 0, 0, $iGlowWidth, $iGlowHeight, $iGlowX, $iGlowY, $iGlowDrawWidth, $iGlowDrawHeight, $hAttributes)
    _GDIPlus_ImageAttributesDispose($hAttributes)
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

Func Render_DrawSelectableWorldGlowToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY, $iPhaseDivisorMs = 220)
    Local $bHovered = Render_IsMouseOverWorldAsset($iAsset, $iWorldX, $iWorldY)
    If $bHovered Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($iAsset), $iAsset, $iWorldX, $iWorldY, 1.0)
        Return
    EndIf

    Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectableWorldGlowAsset($iAsset), $iAsset, $iWorldX, $iWorldY, Render_GetWorldGlowPulseAlpha($iPhaseDivisorMs))
EndFunc

Func Data_LoadReferenceData()
    If $g_bReferenceDataLoaded Then Return

    Data_LoadCharacters()
    Data_LoadStudentAttacks()
    Data_LoadCharacterAttacks()
    Data_LoadStudentNames()
    Data_LoadMissionClassSizeRules()
    Data_LoadMissionBaseGradeWeights()
    Data_ValidateReferenceData()
    $g_bReferenceDataLoaded = True
EndFunc

Func Data_ValidateReferenceData()
    If UBound($g_aCharacters) = 0 Then
        Game_FatalStartupError("Aucun caractere n'a ete charge depuis la base.")
    EndIf
    If UBound($g_aStudentFirstNames) = 0 Then
        Game_FatalStartupError("Aucun prenom d'eleve n'a ete charge depuis la base.")
    EndIf
    If UBound($g_aStudentLastNames) = 0 Then
        Game_FatalStartupError("Aucun nom d'eleve n'a ete charge depuis la base.")
    EndIf
    If UBound($g_aMissionClassSizeRules) = 0 Then
        Game_FatalStartupError("Aucune regle de taille de classe n'a ete chargee depuis la base.")
    EndIf
    If UBound($g_aMissionBaseGradeWeights) = 0 Then
        Game_FatalStartupError("Aucune regle de note de base n'a ete chargee depuis la base.")
    EndIf
    If UBound($g_aItemDefs) = 0 Then
        Game_FatalStartupError("Aucun objet n'a ete charge depuis la base.")
    EndIf
    If Not Data_AreBaseGradeWeightsValid() Then
        Game_FatalStartupError("Les regles de note de base chargees depuis la base sont invalides.")
    EndIf
    If Data_GetBaseGradeTotalWeight() <= 0 Then
        Game_FatalStartupError("Les regles de note de base chargees depuis la base sont invalides.")
    EndIf
    If Mission_GetClassSizeRuleIndex(1) < 0 Or Mission_GetClassSizeRuleIndex(40) < 0 Then
        Game_FatalStartupError("Les regles de taille de classe chargees depuis la base sont incompletes.")
    EndIf

    Local $aCharacterIndexPool[0]
    Data_BuildAvailableCharacterIndexPool(1, $aCharacterIndexPool)
    If UBound($aCharacterIndexPool) = 0 Then
        Game_FatalStartupError("Aucun caractere de niveau 1 n'a ete charge depuis la base.")
    EndIf
EndFunc

Func Data_LoadMissionClassSizeRules()
    ReDim $g_aMissionClassSizeRules[0][4]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT level_min, level_max, student_min, student_max FROM mission_class_size_rules ORDER BY level_min", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aMissionClassSizeRules[$iCount + 1][4]
        $g_aMissionClassSizeRules[$iCount][0] = Int(Number($aRow[0]))
        $g_aMissionClassSizeRules[$iCount][1] = Int(Number($aRow[1]))
        $g_aMissionClassSizeRules[$iCount][2] = Int(Number($aRow[2]))
        $g_aMissionClassSizeRules[$iCount][3] = Int(Number($aRow[3]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_LoadMissionBaseGradeWeights()
    ReDim $g_aMissionBaseGradeWeights[0][3]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT note_min, note_max, weight FROM mission_base_grade_weights ORDER BY note_min, note_max", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aMissionBaseGradeWeights[$iCount + 1][3]
        $g_aMissionBaseGradeWeights[$iCount][$BASE_GRADE_RULE_NOTE_MIN] = Int(Number($aRow[0]))
        $g_aMissionBaseGradeWeights[$iCount][$BASE_GRADE_RULE_NOTE_MAX] = Int(Number($aRow[1]))
        $g_aMissionBaseGradeWeights[$iCount][$BASE_GRADE_RULE_WEIGHT] = Int(Number($aRow[2]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_GetBaseGradeTotalWeight()
    Local $iTotalWeight = 0
    For $i = 0 To UBound($g_aMissionBaseGradeWeights) - 1
        $iTotalWeight += Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_WEIGHT])
    Next
    Return $iTotalWeight
EndFunc

Func Data_AreBaseGradeWeightsValid()
    For $i = 0 To UBound($g_aMissionBaseGradeWeights) - 1
        Local $iNoteMin = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MIN])
        Local $iNoteMax = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MAX])
        Local $iWeight = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_WEIGHT])
        If $iNoteMin < 0 Or $iNoteMax > 20 Or $iNoteMax < $iNoteMin Or $iWeight <= 0 Then
            Return False
        EndIf
    Next
    Return True
EndFunc

Func Data_GetRandomBaseGrade()
    Local $iTotalWeight = Data_GetBaseGradeTotalWeight()
    If $iTotalWeight <= 0 Then
        Game_FatalStartupError("Impossible de tirer une note de base : regles invalides.")
    EndIf

    Local $iRoll = Random(1, $iTotalWeight, 1)
    Local $iCumulativeWeight = 0
    For $i = 0 To UBound($g_aMissionBaseGradeWeights) - 1
        $iCumulativeWeight += Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_WEIGHT])
        If $iRoll <= $iCumulativeWeight Then
            Local $iNoteMin = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MIN])
            Local $iNoteMax = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MAX])
            If $iNoteMax < $iNoteMin Then $iNoteMax = $iNoteMin
            Return Random($iNoteMin, $iNoteMax, 1)
        EndIf
    Next

    Game_FatalStartupError("Impossible de tirer une note de base : regles invalides.")
    Return 0
EndFunc

Func Data_LoadStudentNames()
    If $g_hSaveDb = 0 Then Return

    Data_LoadStudentFirstNames()
    Data_LoadStudentNameTable("noms", $g_aStudentLastNames)
EndFunc

; Charge les prenoms ET leur sexe associe (table prenoms) dans deux tableaux
; paralleles, afin que le sexe d'un eleve soit determine par son prenom.
Func Data_LoadStudentFirstNames()
    ReDim $g_aStudentFirstNames[0]
    ReDim $g_aStudentFirstNameSexes[0]

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT name, sexe FROM prenoms ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aStudentFirstNames[$iCount + 1]
        ReDim $g_aStudentFirstNameSexes[$iCount + 1]
        $g_aStudentFirstNames[$iCount] = String($aRow[0])
        $g_aStudentFirstNameSexes[$iCount] = Int(Number($aRow[1]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

; Renvoie le sexe (0 = garcon, 1 = fille) associe a un prenom. Defaut garcon si
; le prenom est introuvable (ne devrait pas arriver, les prenoms venant de la table).
Func Data_GetSexForFirstName($sName)
    For $i = 0 To UBound($g_aStudentFirstNames) - 1
        If $g_aStudentFirstNames[$i] = $sName Then
            Return Int($g_aStudentFirstNameSexes[$i])
        EndIf
    Next
    Return $STUDENT_SEX_MALE
EndFunc

Func Data_LoadStudentNameTable($sTableName, ByRef $aNames)
    ReDim $aNames[0]

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT name FROM " & $sTableName & " ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aNames[$iCount + 1]
        $aNames[$iCount] = String($aRow[0])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_AddStudentFirstName($sName)
    Local $iCount = UBound($g_aStudentFirstNames)
    ReDim $g_aStudentFirstNames[$iCount + 1]
    $g_aStudentFirstNames[$iCount] = $sName
EndFunc

Func Data_AddStudentLastName($sName)
    Local $iCount = UBound($g_aStudentLastNames)
    ReDim $g_aStudentLastNames[$iCount + 1]
    $g_aStudentLastNames[$iCount] = $sName
EndFunc

Func Data_GetRandomStudentFirstName()
    Return $g_aStudentFirstNames[Random(0, UBound($g_aStudentFirstNames) - 1, 1)]
EndFunc

Func Data_GetRandomStudentLastName()
    Return $g_aStudentLastNames[Random(0, UBound($g_aStudentLastNames) - 1, 1)]
EndFunc

Func Data_BuildShuffledNamePool(ByRef $aSourceNames, ByRef $aShuffledNames)
    Local $iCount = UBound($aSourceNames)
    ReDim $aShuffledNames[$iCount]

    For $i = 0 To $iCount - 1
        $aShuffledNames[$i] = $aSourceNames[$i]
    Next

    For $i = $iCount - 1 To 1 Step -1
        Local $iSwapIndex = Random(0, $i, 1)
        Local $sTempName = $aShuffledNames[$i]
        $aShuffledNames[$i] = $aShuffledNames[$iSwapIndex]
        $aShuffledNames[$iSwapIndex] = $sTempName
    Next
EndFunc

Func Data_LoadCharacters()
    ReDim $g_aCharacters[0][$CHARACTER_DEF_MAX]
    ; Vide la map id->index des le debut : si on sort en avance (db absente,
    ; requete en echec), elle reste coherente avec un tableau personnages vide.
    ReDim $g_aCharacterIdToIndex[0]
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, name, special_action, level, hostility, rare, uniqu FROM characters ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aCharacters[$iCount + 1][$CHARACTER_DEF_MAX]
        $g_aCharacters[$iCount][$CHARACTER_DEF_ID] = Int(Number($aRow[0]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_NAME] = String($aRow[1])
        $g_aCharacters[$iCount][$CHARACTER_DEF_SPECIAL_ACTION] = Int(Number($aRow[2]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_LEVEL] = Int(Number($aRow[3]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_HOSTILITY] = Int(Number($aRow[4]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_RARE] = Int(Number($aRow[5]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_UNIQUE] = Int(Number($aRow[6]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)

    Data_BuildCharacterIdIndex()
EndFunc

; Construit la map id -> index consultee par Data_GetCharacterIndexById
; (issue #488), sur le modele de Skills_BuildStaticIndexes. Tableau creux
; indexe par id ; -1 pour les ids absents.
Func Data_BuildCharacterIdIndex()
    Local $iMaxId = -1
    For $i = 0 To UBound($g_aCharacters) - 1
        Local $iId = Int($g_aCharacters[$i][$CHARACTER_DEF_ID])
        If $iId > $iMaxId Then
            $iMaxId = $iId
        EndIf
    Next

    If $iMaxId < 0 Then
        ReDim $g_aCharacterIdToIndex[0]
        Return
    EndIf

    ReDim $g_aCharacterIdToIndex[$iMaxId + 1]
    For $i = 0 To $iMaxId
        $g_aCharacterIdToIndex[$i] = -1
    Next
    For $i = 0 To UBound($g_aCharacters) - 1
        $g_aCharacterIdToIndex[Int($g_aCharacters[$i][$CHARACTER_DEF_ID])] = $i
    Next
EndFunc

Func Data_BuildAvailableCharacterIndexPool($iTeacherLevel, ByRef $aCharacterIndexes)
    If $iTeacherLevel < 1 Then $iTeacherLevel = 1
    ReDim $aCharacterIndexes[0]
    For $i = 0 To UBound($g_aCharacters) - 1
        If Int($g_aCharacters[$i][$CHARACTER_DEF_LEVEL]) <= Int($iTeacherLevel) Then
            Local $iCount = UBound($aCharacterIndexes)
            ReDim $aCharacterIndexes[$iCount + 1]
            $aCharacterIndexes[$iCount] = $i
        EndIf
    Next
EndFunc

Func Data_GetCharacterDrawWeightByRare($iRare)
    Switch Int($iRare)
        Case -1
            Return 12
        Case 0
            Return 8
        Case 1
            Return 5
        Case 2
            Return 3
        Case 3
            Return 2
        Case 4
            Return 1
    EndSwitch
    Return 1
EndFunc

Func Data_IsCharacterUnique($iCharacterIndex)
    If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
        Return False
    EndIf
    Return (Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_UNIQUE]) >= 2)
EndFunc

Func Data_IsCharacterAlreadyUsed(ByRef $aUsedUniqueCharacterIds, $iCharacterId)
    For $i = 0 To UBound($aUsedUniqueCharacterIds) - 1
        If Int($aUsedUniqueCharacterIds[$i]) = Int($iCharacterId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func Data_RegisterUniqueCharacterUse(ByRef $aUsedUniqueCharacterIds, $iCharacterIndex)
    If Not Data_IsCharacterUnique($iCharacterIndex) Then
        Return
    EndIf

    Local $iCharacterId = Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_ID])
    If Data_IsCharacterAlreadyUsed($aUsedUniqueCharacterIds, $iCharacterId) Then
        Return
    EndIf

    Local $iCount = UBound($aUsedUniqueCharacterIds)
    ReDim $aUsedUniqueCharacterIds[$iCount + 1]
    $aUsedUniqueCharacterIds[$iCount] = $iCharacterId
EndFunc

Func Data_GetWeightedRandomCharacterIndex(ByRef $aCharacterIndexes)
    If UBound($aCharacterIndexes) = 0 Then
        Return -1
    EndIf

    Local $iTotalWeight = 0
    For $i = 0 To UBound($aCharacterIndexes) - 1
        Local $iCharacterIndex = Int($aCharacterIndexes[$i])
        If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
            ContinueLoop
        EndIf
        $iTotalWeight += Data_GetCharacterDrawWeightByRare($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_RARE])
    Next

    If $iTotalWeight <= 0 Then
        Return Int($aCharacterIndexes[Random(0, UBound($aCharacterIndexes) - 1, 1)])
    EndIf

    Local $iRoll = Random(1, $iTotalWeight, 1)
    Local $iAccumulatedWeight = 0
    For $i = 0 To UBound($aCharacterIndexes) - 1
        Local $iCharacterIndex = Int($aCharacterIndexes[$i])
        If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
            ContinueLoop
        EndIf

        $iAccumulatedWeight += Data_GetCharacterDrawWeightByRare($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_RARE])
        If $iRoll <= $iAccumulatedWeight Then
            Return $iCharacterIndex
        EndIf
    Next

    Return Int($aCharacterIndexes[UBound($aCharacterIndexes) - 1])
EndFunc

Func Data_GetRandomCharacterIndexFromPool(ByRef $aCharacterIndexes, ByRef $aUsedUniqueCharacterIds)
    If UBound($aCharacterIndexes) = 0 Then Return -1

    Local $aCandidateIndexes[0]
    For $i = 0 To UBound($aCharacterIndexes) - 1
        Local $iCharacterIndex = Int($aCharacterIndexes[$i])
        If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
            ContinueLoop
        EndIf

        Local $iCharacterId = Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_ID])
        If Data_IsCharacterUnique($iCharacterIndex) And Data_IsCharacterAlreadyUsed($aUsedUniqueCharacterIds, $iCharacterId) Then
            ContinueLoop
        EndIf

        ReDim $aCandidateIndexes[UBound($aCandidateIndexes) + 1]
        $aCandidateIndexes[UBound($aCandidateIndexes) - 1] = $iCharacterIndex
    Next

    Local $iSelectedCharacterIndex = Data_GetWeightedRandomCharacterIndex($aCandidateIndexes)
    If $iSelectedCharacterIndex >= 0 Then
        Data_RegisterUniqueCharacterUse($aUsedUniqueCharacterIds, $iSelectedCharacterIndex)
    EndIf
    Return $iSelectedCharacterIndex
EndFunc

Func Data_GetCharacterIndexById($iCharacterId)
    ; Lookup O(1) via la map id -> index (issue #488), tenue coherente avec
    ; $g_aCharacters par Data_BuildCharacterIdIndex. Memes bornes que
    ; Skills_GetIndexById : id hors plage => -1.
    $iCharacterId = Int($iCharacterId)
    If $iCharacterId < 0 Or $iCharacterId >= UBound($g_aCharacterIdToIndex) Then
        Return -1
    EndIf
    Return Int($g_aCharacterIdToIndex[$iCharacterId])
EndFunc

Func Data_GetCharacterNameById($iCharacterId)
    Local $iIndex = Data_GetCharacterIndexById($iCharacterId)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Return String($g_aCharacters[$iIndex][$CHARACTER_DEF_NAME])
EndFunc

Func Data_GetCharacterSpecialActionId($iCharacterId)
    Local $iIndex = Data_GetCharacterIndexById($iCharacterId)
    If $iIndex < 0 Then
        Return -1
    EndIf
    Return Int($g_aCharacters[$iIndex][$CHARACTER_DEF_SPECIAL_ACTION])
EndFunc

Func Data_GetCharacterSpecialActionNameById($iCharacterId)
    Local $iSkillId = Data_GetCharacterSpecialActionId($iCharacterId)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_NAME, ""))
EndFunc

Func Data_GetCharacterSpecialActionDescById($iCharacterId)
    Local $iSkillId = Data_GetCharacterSpecialActionId($iCharacterId)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_DESC, ""))
EndFunc

Func Data_GetCharacterHostilityById($iCharacterId)
    Local $iIndex = Data_GetCharacterIndexById($iCharacterId)
    If $iIndex < 0 Then
        Return 1
    EndIf
    Return Int($g_aCharacters[$iIndex][$CHARACTER_DEF_HOSTILITY])
EndFunc

Func Data_GetStudentCharacterName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf
    Return Data_GetCharacterNameById($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

Func Data_GetStudentSpecialActionId($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return -1
    EndIf
    Return Data_GetCharacterSpecialActionId($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

Func Data_GetStudentSpecialActionName($iStudent)
    Local $iSkillId = Data_GetStudentSpecialActionId($iStudent)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_NAME, ""))
EndFunc

Func Data_GetStudentSpecialActionDesc($iStudent)
    Local $iSkillId = Data_GetStudentSpecialActionId($iStudent)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_DESC, ""))
EndFunc

Func Scene_BuildClassroom()
    Scene_GenerateTables()
    Scene_GenerateStudents()
    Student_BuildTintLayers()
    Skills_EnsureTeacherState()
    Skills_RollTurnHand()

    Scene_SyncCameraWorldBounds()
EndFunc

Func Scene_GenerateTables()
    ReDim $g_aTables[0][$TABLE_MAX]
    Scene_InvalidateTableLayoutCache()
    Local $aSeatMask[$CLASSROOM_LAYOUT_ROWS][$CLASSROOM_LAYOUT_COLS]
    Local $iRequiredSeats = Scene_GetRequiredStudentCount()

    For $iTry = 0 To 24
        ReDim $g_aTables[0][$TABLE_MAX]
        Scene_GenerateSeatMask($aSeatMask)

        For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
            For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
                If $aSeatMask[$iRow][$iCol] Then
                    Scene_AddTableFixed($iRow, $iCol)
                EndIf
            Next
        Next

        If UBound($g_aTables) >= $iRequiredSeats Then
            Return
        EndIf
    Next
EndFunc

Func Scene_GetRequiredStudentCount()
    If Mission_HasActive() And UBound($g_aMissionStudents) > 0 Then
        Return UBound($g_aMissionStudents)
    EndIf
    Return 0
EndFunc

Func Scene_GenerateSeatMask(ByRef $aSeatMask)
    Local $aColumnPatterns[11] = [ _
        "00XX0X00", _
        "00X0XX00", _
        "00XX0XX0", _
        "0X0XX0X0", _
        "XX0XX0XX", _
        "XX0XX0X0", _
        "X0XX0XX0", _
        "0XXX0X00", _
        "00X0XXX0", _
        "0XXX0XX0", _
        "0XX0XXX0" _
    ]
    Local $sPattern = $aColumnPatterns[Random(0, UBound($aColumnPatterns) - 1, 1)]

    For $iTry = 0 To 32
        For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
            For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
                $aSeatMask[$iRow][$iCol] = False
            Next
        Next

        Local $iSingleTableColumns = 0

        For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
            If StringMid($sPattern, $iCol + 1, 1) <> "X" Then
                ContinueLoop
            EndIf

            Local $iTableCount = Scene_RollColumnTableCount()
            If $iTableCount = 1 Then
                $iSingleTableColumns += 1
            EndIf
            Scene_ApplyColumnSeatMask($aSeatMask, $iCol, $iTableCount)
        Next

        If $iSingleTableColumns < 3 Then
            Return
        EndIf
    Next

    ; Fallback if all retries hit the mono-table constraint.
    For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
        If StringMid($sPattern, $iCol + 1, 1) = "X" Then
            Scene_ApplyColumnSeatMask($aSeatMask, $iCol, 2)
        EndIf
    Next
EndFunc

Func Scene_RollColumnTableCount()
    Local $iRoll = Random(1, 100, 1)
    If $iRoll <= 20 Then
        Return 1
    ElseIf $iRoll <= 75 Then
        Return 2
    EndIf
    Return 3
EndFunc

Func Scene_ApplyColumnSeatMask(ByRef $aSeatMask, $iCol, $iTableCount)
    Switch $iTableCount
        Case 1
            $aSeatMask[Random(0, $CLASSROOM_LAYOUT_ROWS - 1, 1)][$iCol] = True

        Case 2
            Local $iPair = Random(0, 2, 1)
            Switch $iPair
                Case 0
                    $aSeatMask[0][$iCol] = True
                    $aSeatMask[1][$iCol] = True
                Case 1
                    $aSeatMask[0][$iCol] = True
                    $aSeatMask[2][$iCol] = True
                Case 2
                    $aSeatMask[1][$iCol] = True
                    $aSeatMask[2][$iCol] = True
            EndSwitch

        Case Else
            For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
                $aSeatMask[$iRow][$iCol] = True
            Next
    EndSwitch
EndFunc

Func Scene_AddTableFixed($iRow, $iCol)
    Local $iSize = UBound($g_aTables)
    ReDim $g_aTables[$iSize + 1][$TABLE_MAX]

    $g_aTables[$iSize][$TABLE_ROW] = $iRow
    $g_aTables[$iSize][$TABLE_COL] = $iCol
    $g_aTables[$iSize][$TABLE_OCCUPANT] = -1
    Scene_InvalidateTableLayoutCache()
EndFunc

Func Scene_GenerateStudents()
    Local $bUseMissionStudents = (Mission_HasActive() And UBound($g_aMissionStudents) > 0)
    Local $iStudentCount = 3 + Int($g_tScene[$SCENE_PROF_LEVEL] / 5) + Random(0, 3, 1)
    If $bUseMissionStudents Then
        $iStudentCount = UBound($g_aMissionStudents)
    EndIf
    If $iStudentCount > UBound($g_aTables) Then
        $iStudentCount = UBound($g_aTables)
    EndIf
    If Not $bUseMissionStudents And $iStudentCount > 8 Then
        $iStudentCount = 8
    EndIf
    If $iStudentCount > UBound($g_aStudentFirstNames) Then
        $iStudentCount = UBound($g_aStudentFirstNames)
    EndIf
    If $iStudentCount > UBound($g_aStudentLastNames) Then
        $iStudentCount = UBound($g_aStudentLastNames)
    EndIf
    If $iStudentCount < 0 Then
        $iStudentCount = 0
    EndIf

    ReDim $g_aStudents[$iStudentCount][$STUDENT_MAX]
    State_ResetActiveStates()
    Local $aFirstNamePool[0]
    Local $aLastNamePool[0]
    Local $aCharacterIndexPool[0]
    Local $aUsedUniqueCharacterIds[0]
    Data_BuildShuffledNamePool($g_aStudentLastNames, $aLastNamePool)
    If $bUseMissionStudents Then
        ReDim $aFirstNamePool[$iStudentCount]
        For $i = 0 To $iStudentCount - 1
            $aFirstNamePool[$i] = String($g_aMissionStudents[$i][$MISSION_STUDENT_FIRST_NAME])
        Next
    Else
        Data_BuildShuffledNamePool($g_aStudentFirstNames, $aFirstNamePool)
        Data_BuildAvailableCharacterIndexPool(Int($g_tScene[$SCENE_PROF_LEVEL]), $aCharacterIndexPool)
    EndIf

    Local $aSeatOrder[UBound($g_aTables)]
    For $i = 0 To UBound($aSeatOrder) - 1
        $aSeatOrder[$i] = $i
    Next
    For $i = UBound($aSeatOrder) - 1 To 1 Step -1
        Local $iSwapIndex = Random(0, $i, 1)
        Local $iTempSeatIndex = $aSeatOrder[$i]
        $aSeatOrder[$i] = $aSeatOrder[$iSwapIndex]
        $aSeatOrder[$iSwapIndex] = $iTempSeatIndex
    Next

    For $i = 0 To $iStudentCount - 1
        Local $iSeatIndex = $aSeatOrder[$i]

        $g_aStudents[$i][$STUDENT_NAME] = $aFirstNamePool[$i]
        $g_aStudents[$i][$STUDENT_LAST_NAME] = $aLastNamePool[$i]
        If $bUseMissionStudents Then
            $g_aStudents[$i][$STUDENT_CHARACTER_ID] = Int($g_aMissionStudents[$i][$MISSION_STUDENT_CHARACTER_ID])
            $g_aStudents[$i][$STUDENT_GRADE] = Number($g_aMissionStudents[$i][$MISSION_STUDENT_BASE_GRADE])
        Else
            Local $iCharIndex = Data_GetRandomCharacterIndexFromPool($aCharacterIndexPool, $aUsedUniqueCharacterIds)
            If $iCharIndex < 0 Then
                Game_FatalStartupError("Le tirage des caracteres est impossible avec les contraintes rarete et unicite.")
            EndIf
            $g_aStudents[$i][$STUDENT_CHARACTER_ID] = Int($g_aCharacters[$iCharIndex][$CHARACTER_DEF_ID])
            $g_aStudents[$i][$STUDENT_GRADE] = Data_GetRandomBaseGrade()
        EndIf
        $g_aStudents[$i][$STUDENT_HP_MAX] = Random(3, 7, 1)
        $g_aStudents[$i][$STUDENT_BASE_HP] = Random(1, $g_aStudents[$i][$STUDENT_HP_MAX], 1)
        $g_aStudents[$i][$STUDENT_HP] = $g_aStudents[$i][$STUDENT_BASE_HP]
        $g_aStudents[$i][$STUDENT_BOREDOM_MAX] = Random(0, 4, 1)
        If $g_aStudents[$i][$STUDENT_BOREDOM_MAX] > 0 Then
            $g_aStudents[$i][$STUDENT_BASE_BOREDOM] = Random(0, $g_aStudents[$i][$STUDENT_BOREDOM_MAX], 1)
        Else
            $g_aStudents[$i][$STUDENT_BASE_BOREDOM] = 0
        EndIf
        $g_aStudents[$i][$STUDENT_BOREDOM] = $g_aStudents[$i][$STUDENT_BASE_BOREDOM]
        $g_aStudents[$i][$STUDENT_ATTACK_CHARGE] = 0
        $g_aStudents[$i][$STUDENT_ROW] = $g_aTables[$iSeatIndex][$TABLE_ROW]
        $g_aStudents[$i][$STUDENT_COL] = $g_aTables[$iSeatIndex][$TABLE_COL]
        $g_aStudents[$i][$STUDENT_SEATED] = True
        $g_aStudents[$i][$STUDENT_SPRITE_ID] = Mod($i, 8)
        $g_aStudents[$i][$STUDENT_SEX] = Data_GetSexForFirstName($aFirstNamePool[$i])
        $g_aStudents[$i][$STUDENT_HEAD_ID] = Random(0, 3, 1)
        $g_aStudents[$i][$STUDENT_BOTTOM_ID] = Random(0, 4, 1)
        $g_aStudents[$i][$STUDENT_HAIR_ID] = Random(0, 14, 1)
        $g_aStudents[$i][$STUDENT_TOP_ID] = Random(0, 11, 1)
        $g_aStudents[$i][$STUDENT_MOUTH_IDLE_ID] = 2;Random(9, 19, 1)
        $g_aStudents[$i][$STUDENT_EYES_ID] = Random(0, 14, 1)
        $g_aStudents[$i][$STUDENT_BOTTOM_TINT] = Student_RandomClothTint()
        $g_aStudents[$i][$STUDENT_HAIR_TINT] = Student_RandomHairTint()
        $g_aStudents[$i][$STUDENT_TOP_TINT] = Student_RandomClothTint()
        Scene_ApplyStudentSeatWorldPosition($i)

        $g_aTables[$iSeatIndex][$TABLE_OCCUPANT] = $i
    Next
    If Not $bUseMissionStudents Then
        Mission_SyncStudentsFromClass()
    EndIf
EndFunc

Func Scene_RepositionExistingStudents()
    Scene_GenerateTables()

    Local $iStudentCount = UBound($g_aStudents)
    Local $iTableCount = UBound($g_aTables)
    If $iStudentCount <= 0 Or $iTableCount <= 0 Then
        Return
    EndIf

    Local $aSeatOrder[$iTableCount]
    For $i = 0 To $iTableCount - 1
        $aSeatOrder[$i] = $i
    Next
    For $i = $iTableCount - 1 To 1 Step -1
        Local $iSwapIndex = Random(0, $i, 1)
        Local $iTempSeatIndex = $aSeatOrder[$i]
        $aSeatOrder[$i] = $aSeatOrder[$iSwapIndex]
        $aSeatOrder[$iSwapIndex] = $iTempSeatIndex
    Next

    Local $iAssignCount = $iStudentCount
    If $iAssignCount > $iTableCount Then
        $iAssignCount = $iTableCount
    EndIf

    For $i = 0 To $iAssignCount - 1
        Local $iSeatIndex = $aSeatOrder[$i]
        $g_aStudents[$i][$STUDENT_ROW] = $g_aTables[$iSeatIndex][$TABLE_ROW]
        $g_aStudents[$i][$STUDENT_COL] = $g_aTables[$iSeatIndex][$TABLE_COL]
        $g_aStudents[$i][$STUDENT_SEATED] = True
        Scene_ApplyStudentSeatWorldPosition($i)
        $g_aTables[$iSeatIndex][$TABLE_OCCUPANT] = $i
    Next
EndFunc

Func Game_Run()
    Local $hFrameTimer
    While $g_tEngine[$ENGINE_RUNNING]
        $hFrameTimer = TimerInit()
        Perf_Begin($PERF_SECTION_INPUT)
        Input_Handle()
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

    Return ($iMouseX >= $iX And $iMouseX < ($iX + $iWidth) And $iMouseY >= $iY And $iMouseY < ($iY + $iHeight))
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
        If $iMouseX >= $iX And $iMouseX < ($iX + $iWidth) And $iMouseY >= $iY And $iMouseY < ($iY + $iHeight) Then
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
        Student_ApplyHpDelta($iStudent, 1, True)
        Return True
    EndIf
    If Debug_IsPointInDetailHitRect($DETAIL_DEBUG_HIT_BOREDOM, $iMouseX, $iMouseY) Then
        Student_ApplyBoredomDelta($iStudent, 1, True)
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
    If (Not(Engine_IsGameWindowActive())) Then
        Return
    EndIf
    If CutsceneEditor_HandleKeyboard() Then
        CutsceneEditor_HandleMouse()
        Return
    EndIf
    If NodeEditor_HandleKeyboard() Then
        NodeEditor_HandleMouse()
        Return
    EndIf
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
    Static $bXDown = False
    Static $bEnterDown = False
    Static $hTempMoveTimer = 0
    Static $hTempMoveHoldTimer = 0
    Static $bMouseRightDown = False

    Local $bNumpadPlusNow = _IsPressed("6B")
    Local $bNumpadMinusNow = _IsPressed("6D")
    Local $bNumpadZeroNow = _IsPressed("60")
    Local $bNumpadOneNow = _IsPressed("61")
    Local $bNumpadTwoNow = _IsPressed("62")
    Local $bNumpadThreeNow = _IsPressed("63")
    Local $bF5Now = _IsPressed("74")
    Local $bF6Now = _IsPressed("75")
    Local $bF9Now = _IsPressed("78")
    Local $bF1Now = _IsPressed("70")
    Local $bF2Now = _IsPressed("71")
    Local $bF3Now = _IsPressed("72")
    Local $bF4Now = _IsPressed("73")
    Local $bBNow = _IsPressed("42")
    Local $bEnterNow = _IsPressed("0D")
    Local $bCtrlNow = (_IsPressed("11") Or _IsPressed("A2") Or _IsPressed("A3"))
    Local $bAltNow = (_IsPressed("12") Or _IsPressed("A4") Or _IsPressed("A5"))
    Local $bShiftNow = (_IsPressed("10") Or _IsPressed("A0") Or _IsPressed("A1"))
    Local $bArrowLeftNow = _IsPressed("25")
    Local $bArrowUpNow = _IsPressed("26")
    Local $bArrowRightNow = _IsPressed("27")
    Local $bArrowDownNow = _IsPressed("28")
    Local $iCameraSpeed = 5

    If $bNumpadPlusNow And Not $bNumpadPlusDown Then
        If $bShiftNow Then
            ; Debug (issue #367) : ajoute 10 points de confiscation.
            AssistantUnlock_DebugAddPoints(10)
        ElseIf $bAltNow Then
            Scene_AdjustProfPillCount(1)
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
        ElseIf $bAltNow Then
            Scene_AdjustProfPillCount(-1)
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
    ; F8 = NodeEditor (gere dans NodeEditor_HandleKeyboard)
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

    ; Debug : 'X' ajoute 10 XP en cours, uniquement quand le mode debug F1
    ; (random hand) est actif. Pratique pour tester le passage de niveau.
    Local $bXNow = _IsPressed("58")
    If $bXNow And Not $bXDown And Skills_IsDebugRandomHandEnabled() Then
        Teacher_AddExperience(10, False)
    EndIf
    $bXDown = $bXNow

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

        ; Overlay tableau "valeur" (issue #429) : modal. Tant qu'il est ouvert, un
        ; clic (gauche ou droit) n'importe ou le ferme et est consomme ; aucune
        ; autre action ne se declenche.
        If ValeurTableau_IsOpen() Then
            If $bLeftPressed Or $bRightPressed Then ValeurTableau_Close()
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Bandeau de menu superieur (issue #247) : hover + clic geres globalement,
        ; sur tous les ecrans, avant les autres handlers. La barre est en haut,
        ; hors de la game-view, donc un clic dedans n'est jamais "in game view".
        RenderOutGameUi_UpdateTopBarHover($iUiMouseX, $iUiMouseY)
        If $bLeftPressed And RenderOutGameUi_HandleTopBarClick($iUiMouseX, $iUiMouseY) Then
            $bEnterDown = $bEnterNow
            Return
        EndIf

        If _IsPressed("1B") Then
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

        ; Ecran « Chez soi » (issue #249) : read-only, seuls les onglets reagissent.
        ; Le bandeau (Jouer / Chez soi) est deja traite plus haut.
        If ChezSoi_IsActive() Then
            ChezSoi_UpdateXpHover($iUiMouseX, $iUiMouseY)
            ChezSoi_UpdateSkillHover($iUiMouseX, $iUiMouseY)
            If $bLeftPressed Then
                ChezSoi_HandleClick($iUiMouseX, $iUiMouseY)
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        ; Bouton « Grandes vacances » du hub (issue #391) : visible uniquement au
        ; plafond de grade, hors choix de mission. Un clic ouvre l'ecran Grandes
        ; vacances (retour vers le jeu).
        If $bLeftPressed And Not Mission_ShouldChooseOffer() And RenderOutGameUi_IsSeasonBreakRectHovered($iUiMouseX, $iUiMouseY) Then
            GrandesVacances_Enter(False)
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

        If $g_bSceneZoneDebugEnabled And $bEnterNow And Not $bEnterDown Then
            SceneZoneDebug_CommitCurrentPoint()
        EndIf

        If $g_tScene[$SCENE_SELECTION_MODE] <> 1 Then
            $g_tScene[$SCENE_SELECTION_MODE] = 0
        EndIf

        If $bMouseInGameView Then
            Hud_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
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
            EndIf
            $g_iOutUiHoveredStudent = -1
            $g_iOutUiHoveredXp = 0
            $g_iOutUiHoveredGrade = 0
        Else
            $g_iHudHoverType = $HUD_SLOT_NONE
            $g_iHudHoverIndex = -1
            $g_iRestRoomHoveredActionSkillId = -1
            $g_iHomeHoveredValeurId = -1
            RenderOutGameUi_UpdateHover($iUiMouseX, $iUiMouseY)
            $g_tEngine[$ENGINE_HOVER_STUDENT] = $g_iOutUiHoveredStudent
        EndIf

        If $g_bSceneZoneDebugEnabled Then
            If $bLeftPressed And $bMouseInGameView Then
                SceneZoneDebug_SelectHoveredAsset()
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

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
                ElseIf $g_tEngine[$ENGINE_HOVER_STUDENT] >= 0 Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = $g_tEngine[$ENGINE_HOVER_STUDENT]
                Else
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                EndIf
            EndIf
        ElseIf Scene_IsSchool() Then
            If $bLeftPressed Then
                If Debug_HandleDetailOverlayClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    ; Keep the detail overlay open while tweaking values in debug mode.
                ElseIf Hud_HandleLeftClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf Scene_HandleStudentItemClick($g_tEngine[$ENGINE_HOVER_STUDENT]) Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                ElseIf Scene_HandleDecorClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                Else
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                EndIf
            EndIf

            If $bRightPressed Then
                If $g_tEngine[$ENGINE_HOVER_STUDENT] >= 0 Then
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = $g_tEngine[$ENGINE_HOVER_STUDENT]
                Else
                    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
                EndIf
            EndIf
        Else
            $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
            $g_iOutUiHoveredStudent = -1
            If $bLeftPressed Then
                If Mission_IsCurrentSceneSickLeave() Then
                    ; Arret maladie (game over) : aucune action possible, seul le
                    ; bouton "Se lever !" (chrono) est cliquable.
                    Scene_HandleRoomGoToClassButtonClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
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
        $g_tEngine[$ENGINE_MOUSE_LEFT_DOWN] = False
        $g_iHudHoverType = $HUD_SLOT_NONE
        $g_iHudHoverIndex = -1
        $g_iRestRoomHoveredActionSkillId = -1
        $g_iHomeHoveredValeurId = -1
        $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
        $g_iOutUiHoveredStudent = -1
        $g_iOutUiHoveredXp = 0
        $g_iOutUiHoveredGrade = 0
        $bEnterDown = $bEnterNow
    EndIf
EndFunc

Func Scene_GetHoveredStudent($iMouseX, $iMouseY)
    For $i = UBound($g_aStudents) - 1 To 0 Step -1
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then
            ContinueLoop
        EndIf

        Local $iScreenX = Render_WorldToScreenX($g_aStudents[$i][$STUDENT_WORLD_X])
        Local $iScreenY = Render_WorldToScreenY($g_aStudents[$i][$STUDENT_WORLD_Y])

        If $iMouseX >= $iScreenX And $iMouseX <= $iScreenX + Render_ScaledSize(12) And $iMouseY >= $iScreenY And $iMouseY <= $iScreenY + Render_ScaledSize(22) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

Func Scene_FindTableIndex($iRow, $iCol)
    Scene_EnsureTableLayoutCache()
    If $iRow < 0 Or $iRow >= $CLASSROOM_LAYOUT_ROWS Or $iCol < 0 Or $iCol >= $CLASSROOM_LAYOUT_COLS Then
        Return -1
    EndIf
    Return $g_aTableIndexGrid[$iRow][$iCol]
EndFunc

Func Scene_ApplyStudentSeatWorldPosition($iStudentIndex)
    Local $iTableIndex = Scene_FindTableIndex($g_aStudents[$iStudentIndex][$STUDENT_ROW], $g_aStudents[$iStudentIndex][$STUDENT_COL])
    If $iTableIndex < 0 Then
        $g_aStudents[$iStudentIndex][$STUDENT_WORLD_X] = 0
        $g_aStudents[$iStudentIndex][$STUDENT_WORLD_Y] = 0
        Return False
    EndIf

    $g_aStudents[$iStudentIndex][$STUDENT_WORLD_X] = Scene_GetTableWorldX($iTableIndex) + 11
    $g_aStudents[$iStudentIndex][$STUDENT_WORLD_Y] = Scene_GetTableWorldY($iTableIndex) - 12
    Return True
EndFunc

Func Scene_RefreshStudentSeatWorldPositions()
    For $i = 0 To UBound($g_aStudents) - 1
        Scene_ApplyStudentSeatWorldPosition($i)
    Next
EndFunc

Func Scene_MoveStudentToTable($iStudent, $iTableIndex)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return False
    EndIf

    Local $iOldTableIndex = Scene_FindTableIndex($g_aStudents[$iStudent][$STUDENT_ROW], $g_aStudents[$iStudent][$STUDENT_COL])
    If $iOldTableIndex >= 0 And $iOldTableIndex < UBound($g_aTables) Then
        $g_aTables[$iOldTableIndex][$TABLE_OCCUPANT] = -1
    EndIf

    $g_aStudents[$iStudent][$STUDENT_ROW] = $g_aTables[$iTableIndex][$TABLE_ROW]
    $g_aStudents[$iStudent][$STUDENT_COL] = $g_aTables[$iTableIndex][$TABLE_COL]
    $g_aTables[$iTableIndex][$TABLE_OCCUPANT] = $iStudent
    Scene_ApplyStudentSeatWorldPosition($iStudent)
    Return True
EndFunc

Func Scene_SwapStudentsTables($iStudentA, $iStudentB)
    If $iStudentA < 0 Or $iStudentA >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $iStudentB < 0 Or $iStudentB >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $iStudentA = $iStudentB Then
        Return False
    EndIf

    Local $iTableA = Scene_FindTableIndex($g_aStudents[$iStudentA][$STUDENT_ROW], $g_aStudents[$iStudentA][$STUDENT_COL])
    Local $iTableB = Scene_FindTableIndex($g_aStudents[$iStudentB][$STUDENT_ROW], $g_aStudents[$iStudentB][$STUDENT_COL])
    If $iTableA < 0 Or $iTableB < 0 Then
        Return False
    EndIf

    Local $iRowA = $g_aStudents[$iStudentA][$STUDENT_ROW]
    Local $iColA = $g_aStudents[$iStudentA][$STUDENT_COL]
    $g_aStudents[$iStudentA][$STUDENT_ROW] = $g_aStudents[$iStudentB][$STUDENT_ROW]
    $g_aStudents[$iStudentA][$STUDENT_COL] = $g_aStudents[$iStudentB][$STUDENT_COL]
    $g_aStudents[$iStudentB][$STUDENT_ROW] = $iRowA
    $g_aStudents[$iStudentB][$STUDENT_COL] = $iColA

    $g_aTables[$iTableA][$TABLE_OCCUPANT] = $iStudentB
    $g_aTables[$iTableB][$TABLE_OCCUPANT] = $iStudentA

    Scene_ApplyStudentSeatWorldPosition($iStudentA)
    Scene_ApplyStudentSeatWorldPosition($iStudentB)
    Return True
EndFunc

Func Scene_ApplySwapActionCooldown()
    $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] = 2
EndFunc

Func Scene_InvalidateTableLayoutCache()
    $g_bTableCacheDirty = True
    $g_iTableCacheClassroom = -1
    $g_iTableCacheCount = -1
EndFunc

Func Scene_GetActiveClassroomGridOrigin(ByRef $iGridOriginX, ByRef $iGridOriginY)
    Local $iRoomX = 0
    Local $iRoomY = 0

    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            $iRoomX = $g_tScene[$SCENE_ROOM_2_X]
            $iRoomY = $g_tScene[$SCENE_ROOM_2_Y]
        Case 2
            $iRoomX = $g_tScene[$SCENE_ROOM_3_X]
            $iRoomY = $g_tScene[$SCENE_ROOM_3_Y]
        Case Else
            $iRoomX = $g_tScene[$SCENE_ROOM_1_X]
            $iRoomY = $g_tScene[$SCENE_ROOM_1_Y]
    EndSwitch

    $iGridOriginX = $iRoomX + 114
    $iGridOriginY = $iRoomY + 111
EndFunc

Func Scene_EnsureTableLayoutCache()
    Local $iTableCount = UBound($g_aTables)
    If Not $g_bTableCacheDirty And $g_iTableCacheClassroom = $g_tScene[$SCENE_ACTIVE_CLASSROOM] And $g_iTableCacheCount = $iTableCount Then
        Return
    EndIf

    ReDim $g_aTableWorldX[$iTableCount]
    ReDim $g_aTableWorldY[$iTableCount]
    ReDim $g_aTableDepthY[$iTableCount]
    ReDim $g_aTableOrder[$iTableCount]
    For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
        For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
            $g_aTableIndexGrid[$iRow][$iCol] = -1
        Next
    Next

    Local $iGridOriginX = 0
    Local $iGridOriginY = 0
    Local $iTableAsset = Render_GetClassroomTableAsset()
    Local $iTableHeight = Render_GetAssetHeight($iTableAsset)
    Scene_GetActiveClassroomGridOrigin($iGridOriginX, $iGridOriginY)

    For $i = 0 To $iTableCount - 1
        Local $iWorldX = $iGridOriginX + ($g_aTables[$i][$TABLE_ROW] * $g_tScene[$SCENE_GRID_STEP_X]) + ($g_aTables[$i][$TABLE_COL] * $g_tScene[$SCENE_COLUMN_STEP_X]) - 16
        Local $iWorldY = $iGridOriginY + ($g_aTables[$i][$TABLE_ROW] * $g_tScene[$SCENE_GRID_STEP_Y]) + ($g_aTables[$i][$TABLE_COL] * $g_tScene[$SCENE_COLUMN_STEP_Y]) - 38

        $g_aTableWorldX[$i] = $iWorldX
        $g_aTableWorldY[$i] = $iWorldY
        $g_aTableDepthY[$i] = ($iWorldY - 1) + $iTableHeight
        $g_aTableOrder[$i] = $i
        If $g_aTables[$i][$TABLE_ROW] >= 0 And $g_aTables[$i][$TABLE_ROW] < $CLASSROOM_LAYOUT_ROWS And $g_aTables[$i][$TABLE_COL] >= 0 And $g_aTables[$i][$TABLE_COL] < $CLASSROOM_LAYOUT_COLS Then
            $g_aTableIndexGrid[$g_aTables[$i][$TABLE_ROW]][$g_aTables[$i][$TABLE_COL]] = $i
        EndIf
    Next

    For $i = 0 To $iTableCount - 2
        For $j = $i + 1 To $iTableCount - 1
            Local $iTableA = $g_aTableOrder[$i]
            Local $iTableB = $g_aTableOrder[$j]
            If Render_CompareDepth($g_aTableDepthY[$iTableA], $g_aTableWorldX[$iTableA], $g_aTableDepthY[$iTableB], $g_aTableWorldX[$iTableB]) > 0 Then
                Local $iTemp = $g_aTableOrder[$i]
                $g_aTableOrder[$i] = $g_aTableOrder[$j]
                $g_aTableOrder[$j] = $iTemp
            EndIf
        Next
    Next

    $g_bTableCacheDirty = False
    $g_iTableCacheClassroom = $g_tScene[$SCENE_ACTIVE_CLASSROOM]
    $g_iTableCacheCount = $iTableCount
EndFunc

Func Scene_GetTableWorldX($iTableIndex)
    Scene_EnsureTableLayoutCache()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableWorldX) Then
        Return 0
    EndIf
    Return $g_aTableWorldX[$iTableIndex]
EndFunc

Func Scene_GetTableWorldY($iTableIndex)
    Scene_EnsureTableLayoutCache()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableWorldY) Then
        Return 0
    EndIf
    Return $g_aTableWorldY[$iTableIndex]
EndFunc

Func Scene_HandleDecorClick($iMouseX, $iMouseY)
    If HomeDecoMenu_HandleClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleRoomGoToClassButtonClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomRestCouchClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleHomeRestCouchClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleHomeCorrectCopiesClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleHomeShareExperienceClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleHomeValeurFrameClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomCorrectCopiesClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomShareExperienceClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomCoffeeClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomFileClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleSwapSeatClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleWallStreetWindowClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleSkullyClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleBonaparteClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleVideoprojecteurClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleAquariumClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    Return False
EndFunc

; Survol des objets d'action en rest room (issue #427) : renvoie l'id du skill
; off-class correspondant a l'objet survole (canape = repos, copies = correction,
; ordinateur = partage), ou -1. Mutualise les hitboxes des handlers de clic ;
; le mapping passe par la main off-class reelle, donc une action indisponible
; (ex. correction dans le hub post-mission) ne renvoie aucun skill.
Func Scene_GetHoveredRestRoomActionSkillId($iMouseX, $iMouseY)
    If Not Scene_IsRestRoom() Then
        Return -1
    EndIf

    If Scene_IsStaffRoomRestCouchHovered($iMouseX, $iMouseY) Or Scene_IsHomeRestCouchHovered($iMouseX, $iMouseY) Then
        Return Skills_GetOffClassSkillIdByLogicKey("offclass_rest")
    EndIf
    If Scene_IsStaffRoomCorrectCopiesHovered($iMouseX, $iMouseY) Or Scene_IsHomeCorrectCopiesHovered($iMouseX, $iMouseY) Then
        Return Skills_GetOffClassSkillIdByLogicKey("offclass_correct_copies")
    EndIf
    If Scene_IsStaffRoomShareExperienceHovered($iMouseX, $iMouseY) Or Scene_IsHomeShareExperienceHovered($iMouseX, $iMouseY) Then
        Return Skills_GetOffClassSkillIdByLogicKey("offclass_share_experience")
    EndIf

    Return -1
EndFunc

Func Scene_HandleSwapSeatClick($iMouseX, $iMouseY)
    If Not Hud_IsSwapActionSelected() Then
        Return False
    EndIf

    Local $iTableIndex = Scene_GetHoveredEmptySeatTableIndex($iMouseX, $iMouseY)
    If $iTableIndex < 0 Then
        Return False
    EndIf
    If $g_aTables[$iTableIndex][$TABLE_OCCUPANT] >= 0 Then
        Return False
    EndIf

    Return Skills_UseSelectedHudActionSkillOnEmptyTable($iTableIndex)
EndFunc

Func Scene_HandleWallStreetWindowClick($iMouseX, $iMouseY)
    Local $aWallWorldX[3] = [$g_tScene[$SCENE_ROOM_1_X] + 48, $g_tScene[$SCENE_ROOM_2_X] + 48, $g_tScene[$SCENE_ROOM_3_X] + 48]
    Local $aWallWorldY[3] = [$g_tScene[$SCENE_ROOM_1_Y] + 32, $g_tScene[$SCENE_ROOM_2_Y] + 31, $g_tScene[$SCENE_ROOM_3_Y] + 32]
    Local $iWindowWidth = 20
    Local $iWindowHeight = 15

    For $iWall = 0 To 2
        Local $iBaseScreenX = Render_WorldToScreenX($aWallWorldX[$iWall])
        Local $iBaseScreenY = Render_WorldToScreenY($aWallWorldY[$iWall])

        For $iWindow = 0 To 3
            Local $iBottomLeftX = $iBaseScreenX + Render_ScaledSize($g_aWallStreetWindowX[$iWindow])
            Local $iBottomLeftY = $iBaseScreenY + Render_ScaledSize($g_aWallStreetWindowY[$iWindow])

            If Scene_IsPointInsideIsoWallWindow($iMouseX, $iMouseY, $iBottomLeftX, $iBottomLeftY, $iWindowWidth, $iWindowHeight) Then
                $g_aWallStreetWindowSun[$iWall][$iWindow] = 1 - $g_aWallStreetWindowSun[$iWall][$iWindow]
                Render_RebuildStaticScene()
                Return True
            EndIf
        Next
    Next

    Return False
EndFunc

Func Scene_IsPointInsideIsoWallWindow($iPointX, $iPointY, $iBottomLeftX, $iBottomLeftY, $iWidth, $iHeight)
    Local $fU1 = Render_ScaledSize($iWidth)
    Local $fU2 = -Render_ScaledSize($iWidth / 2)
    Local $fV1 = 0
    Local $fV2 = -Render_ScaledSize($iHeight)
    Local $fDx = $iPointX - $iBottomLeftX
    Local $fDy = $iPointY - $iBottomLeftY

    If $fU1 = 0 Or $fV2 = 0 Then
        Return False
    EndIf

    Local $fA = $fDx / $fU1
    Local $fB = ($fDy - ($fA * $fU2)) / $fV2

    Return ($fA >= 0 And $fA <= 1 And $fB >= 0 And $fB <= 1)
EndFunc

Func Scene_HandleSkullyClick($iMouseX, $iMouseY)
    If Not Scene_IsPointInsideSkully($iMouseX, $iMouseY) Then
        Return False
    EndIf

    $g_tScene[$SCENE_SKULLY_FLIP] = Not $g_tScene[$SCENE_SKULLY_FLIP]
    Render_RebuildStaticScene()
    Return True
EndFunc

Func Scene_IsPointInsideSkully($iMouseX, $iMouseY)
    Local $iLeft = 0
    Local $iTop = 0
    Local $iRight = 0
    Local $iBottom = 0

    Render_GetSkullyScreenBounds($iLeft, $iTop, $iRight, $iBottom)
    If $iRight <= $iLeft Or $iBottom <= $iTop Then
        Return False
    EndIf

    Return ($iMouseX >= $iLeft And $iMouseX <= $iRight And $iMouseY >= $iTop And $iMouseY <= $iBottom)
EndFunc

Func Scene_HandleBonaparteClick($iMouseX, $iMouseY)
    If Not Scene_IsPointInsideBonaparte($iMouseX, $iMouseY) Then
        Return False
    EndIf

    $g_tScene[$SCENE_BONAPARTE_ALT_HEAD] = Not $g_tScene[$SCENE_BONAPARTE_ALT_HEAD]
    Render_RebuildStaticScene()
    Return True
EndFunc

Func Scene_IsPointInsideBonaparte($iMouseX, $iMouseY)
    Local $iLeft = 0
    Local $iTop = 0
    Local $iRight = 0
    Local $iBottom = 0

    Render_GetBonaparteScreenBounds($iLeft, $iTop, $iRight, $iBottom)
    If $iRight <= $iLeft Or $iBottom <= $iTop Then
        Return False
    EndIf

    Return ($iMouseX >= $iLeft And $iMouseX <= $iRight And $iMouseY >= $iTop And $iMouseY <= $iBottom)
EndFunc

Func Scene_HandleVideoprojecteurClick($iMouseX, $iMouseY)
    Local $iLeft = 0
    Local $iTop = 0
    Local $iRight = 0
    Local $iBottom = 0

    Render_GetVideoprojecteurScreenBoundsAt($g_tScene[$SCENE_ROOM_2_X] + 174, $g_tScene[$SCENE_ROOM_2_Y] + 132, $iLeft, $iTop, $iRight, $iBottom)
    If $iRight > $iLeft And $iBottom > $iTop Then
        If $iMouseX >= $iLeft And $iMouseX <= $iRight And $iMouseY >= $iTop And $iMouseY <= $iBottom Then
            $g_tScene[$SCENE_VIDEOPROJECTEUR_ON] = Not $g_tScene[$SCENE_VIDEOPROJECTEUR_ON]
            Render_RebuildStaticScene()
            Return True
        EndIf
    EndIf

    Render_GetVideoprojecteurScreenBoundsAt($g_tScene[$SCENE_ROOM_3_X] + 76, $g_tScene[$SCENE_ROOM_3_Y] + 94, $iLeft, $iTop, $iRight, $iBottom)
    If $iRight > $iLeft And $iBottom > $iTop Then
        If $iMouseX >= $iLeft And $iMouseX <= $iRight And $iMouseY >= $iTop And $iMouseY <= $iBottom Then
            $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2] = Not $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2]
            Render_RebuildStaticScene()
            Return True
        EndIf
    EndIf

    Return False
EndFunc

Func Scene_HandleAquariumClick($iMouseX, $iMouseY)
    Local $iLeft = 0
    Local $iTop = 0
    Local $iRight = 0
    Local $iBottom = 0

    Render_GetAquariumScreenBounds($iLeft, $iTop, $iRight, $iBottom)
    If $iRight <= $iLeft Or $iBottom <= $iTop Then
        Return False
    EndIf

    If $iMouseX >= $iLeft And $iMouseX <= $iRight And $iMouseY >= $iTop And $iMouseY <= $iBottom Then
        Sound_PlaySfx("assets/sounds/sfx/38__SFX_fishTank.wav")
        Return True
    EndIf

    Return False
EndFunc

Func Scene_AdjustTurnElapsed($iDelta)
    If $iDelta > 0 And Scene_IsSchool() And Mission_HasActive() And Not MissionEnd_IsActive() Then
        Local $iCause = Mission_ResolveEndOfCourse($iDelta)
        If $iCause <> $MISSION_END_CAUSE_NONE Then
            $g_iMissionPendingEndCause = $iCause
            Return
        EndIf
    EndIf
    Local $iPreviousTurn = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_tScene[$SCENE_TURN_ELAPSED] += $iDelta

    If $g_tScene[$SCENE_TURN_ELAPSED] < 0 Then
        $g_tScene[$SCENE_TURN_ELAPSED] = 0
    ElseIf $g_tScene[$SCENE_TURN_ELAPSED] > $g_tScene[$SCENE_TURN_MAX] Then
        $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
    EndIf

        If $g_tScene[$SCENE_TURN_ELAPSED] <> $iPreviousTurn Then
            Local $iTurnDelta = Abs($g_tScene[$SCENE_TURN_ELAPSED] - $iPreviousTurn)
            If $g_tScene[$SCENE_TURN_ELAPSED] > $iPreviousTurn Then
                Scene_ProcessTurnAdvance($g_tScene[$SCENE_TURN_ELAPSED] - $iPreviousTurn)
                Skills_OnTurnAdvance($iTurnDelta)
                CourseAssistant_OnTurnAdvance($iTurnDelta)
            EndIf
        If $iTurnDelta > 0 And $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] > 0 Then
            $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] -= $iTurnDelta
            If $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] < 0 Then
                $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] = 0
            EndIf
        EndIf
        Hud_ResetTurnItemUsage()
        Hud_ClearSelection()
    EndIf
EndFunc

Func Scene_AdjustProfHp($iDelta)
    $iDelta = Int($iDelta)
    If $iDelta < 0 And Scene_IsSchool() And CourseAssistant_IsActive($COURSE_ASSISTANT_EDDY) Then
        If Random(1, 100, 1) <= $COURSE_ASSISTANT_EDDY_BLOCK_CHANCE Then
            Teacher_ShowFloatingText("EDDY", 0xFFD7EEFF)
            Return
        EndIf
    EndIf
    If $iDelta < 0 And Scene_IsSchool() And Scene_HasForeignAssistant() Then
        Scene_AbsorbDamageWithForeignAssistant(-$iDelta)
        Return
    EndIf

    Local $iOldHp = $g_tScene[$SCENE_PROF_HP]
    $g_tScene[$SCENE_PROF_HP] += $iDelta

    If $g_tScene[$SCENE_PROF_HP] < 0 Then
        $g_tScene[$SCENE_PROF_HP] = 0
    ElseIf $g_tScene[$SCENE_PROF_HP] > $g_tScene[$SCENE_PROF_HP_MAX] Then
        $g_tScene[$SCENE_PROF_HP] = $g_tScene[$SCENE_PROF_HP_MAX]
    EndIf

    If Scene_IsSchool() And CourseAssistant_IsActive($COURSE_ASSISTANT_TIZOC) And Not $g_bCourseAssistantTizocUsed And $g_tScene[$SCENE_PROF_HP] <= 0 Then
        $g_bCourseAssistantTizocUsed = True
        $g_tScene[$SCENE_PROF_HP] = $COURSE_ASSISTANT_TIZOC_SAVE_HP
        If $g_tScene[$SCENE_PROF_HP] > $g_tScene[$SCENE_PROF_HP_MAX] Then
            $g_tScene[$SCENE_PROF_HP] = $g_tScene[$SCENE_PROF_HP_MAX]
        EndIf
        $g_iCourseAssistantActive = -1
        Teacher_ShowFloatingText("TIZOC", 0xFFB7F0A4)
    EndIf

    Local $iAppliedDelta = $g_tScene[$SCENE_PROF_HP] - $iOldHp
    If $iAppliedDelta <> 0 Then
        Teacher_AnimateHpChange($iAppliedDelta)
    EndIf
    If $iAppliedDelta > 0 Then
        Sound_PlaySfx("assets/sounds/sfx/69__SFX_heal01.wav")
    EndIf
EndFunc

Func Teacher_ShowFloatingText($sText, $iRgb, $iOutlineRgb = -1)
    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf
    Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $sText, $iRgb, $iOutlineRgb)
EndFunc

; Texte flottant "Twinoid" affiche a la fin de l'animation de prise de pilule :
; sommet de la tete, montee de 10px en fondu sur 1 seconde (constantes dediees).
Func Teacher_ShowTwinoidFloatingText()
    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf
    $iStartY -= 30
    Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $TWINOID_FLOAT_TEXT, $TWINOID_FLOAT_COLOR, _
            $TWINOID_FLOAT_OUTLINE, $TWINOID_FLOAT_RISE_PX, $TWINOID_FLOAT_DASH_MS, $TWINOID_FLOAT_FADE_MS, 0)
EndFunc

; Variante ancree sur l'assistant etranger (et non sur la tete de James), pour
; afficher les HP qu'il perd en absorbant des degats.
Func Teacher_ShowForeignAssistantFloatingText($sText, $iRgb, $iOutlineRgb = -1)
    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetForeignAssistantAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf
    Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $sText, $iRgb, $iOutlineRgb)
EndFunc

; $iRisePx / $iDashMs / $iFadeMs : montee verticale et duree de la courbe de
; fondu propres a CET item (defauts = comportement historique des pertes/gains HP),
; lus par item dans Render_DrawTeacherHpChanges (indices 11/12).
; $iDriftPx : derive horizontale (vers la gauche) pendant la phase de dash.
; Defaut = 18 (gains/pertes HP) ; passer 0 pour une montee strictement verticale.
Func Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $sText, $iRgb, $iOutlineRgb = -1, _
        $iRisePx = 8, $iDashMs = $TEACHER_HP_CHANGE_DASH_MS, $iFadeMs = $TEACHER_HP_CHANGE_FADE_MS, _
        $iDriftPx = 18)
    If $sText = "" Then
        Return
    EndIf

    Local $iBase = UBound($g_aTeacherHpChanges)
    ReDim $g_aTeacherHpChanges[$iBase + 1][13]
    $g_aTeacherHpChanges[$iBase][0] = $iStartX
    $g_aTeacherHpChanges[$iBase][1] = $iStartY
    $g_aTeacherHpChanges[$iBase][2] = 0
    $g_aTeacherHpChanges[$iBase][3] = ($iDashMs + $iFadeMs) / 1000
    $g_aTeacherHpChanges[$iBase][4] = $g_aTeacherHpChanges[$iBase][3]
    $g_aTeacherHpChanges[$iBase][5] = $TEACHER_HP_CHANGE_TYPE_GAIN
    $g_aTeacherHpChanges[$iBase][6] = $iStartX - Render_ScaledOffset($iDriftPx)
    $g_aTeacherHpChanges[$iBase][7] = $iStartY - Render_ScaledOffset($iRisePx)
    $g_aTeacherHpChanges[$iBase][8] = $sText
    $g_aTeacherHpChanges[$iBase][9] = $iRgb
    $g_aTeacherHpChanges[$iBase][10] = $iOutlineRgb
    $g_aTeacherHpChanges[$iBase][11] = $iDashMs
    $g_aTeacherHpChanges[$iBase][12] = $iFadeMs
EndFunc

; Sème un seul texte "tap" flottant a une position ecran donnee. $fDelaySeconds
; permet de differer son apparition (effet de frappe sequentielle).
Func Teacher_SpawnTapText($iScreenX, $iScreenY, $sText, $iRgb, $fDelaySeconds = 0, $iOutlineRgb = -1, $iFontSize = $TCS_TAP_TEXT_FONT_SIZE)
    If $sText = "" Then
        Return
    EndIf
    Local $iBase = UBound($g_aTeacherTapTexts)
    ReDim $g_aTeacherTapTexts[$iBase + 1][9]
    $g_aTeacherTapTexts[$iBase][0] = $iScreenX
    $g_aTeacherTapTexts[$iBase][1] = $iScreenY
    $g_aTeacherTapTexts[$iBase][2] = $sText
    $g_aTeacherTapTexts[$iBase][3] = $iRgb
    $g_aTeacherTapTexts[$iBase][4] = $TCS_TAP_TEXT_LIFE_MS / 1000
    $g_aTeacherTapTexts[$iBase][5] = $TCS_TAP_TEXT_LIFE_MS / 1000
    $g_aTeacherTapTexts[$iBase][6] = $fDelaySeconds
    $g_aTeacherTapTexts[$iBase][7] = $iOutlineRgb
    $g_aTeacherTapTexts[$iBase][8] = $iFontSize
EndFunc

; Sème une rafale de textes "tap" autour d'un node de la scene active.
; $iNode resolu en coord monde -> ecran, decale de ($iOffsetX, $iOffsetY).
; Chaque exemplaire est legerement eparpille (Random dans [-scatter, scatter])
; et apparait avec un petit decalage temporel croissant (effet de frappe).
Func Teacher_SpawnTapTextBurst($iNode, $iOffsetX, $iOffsetY, $sText, $iRgb, $iRepeat, $iScatter)
    If $sText = "" Then
        Return
    EndIf
    If $iRgb = 0 Then
        $iRgb = 0xFFFFFF
    EndIf
    If $iRepeat < 1 Then
        $iRepeat = 1
    EndIf

    Local $iSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    Local $iWorldX = ScenePath_GetNodeWorldX($iSceneType, $iNode)
    Local $iWorldY = ScenePath_GetNodeWorldY($iSceneType, $iNode)
    Local $iBaseX = Render_WorldToScreenX($iWorldX) + Render_ScaledOffset($iOffsetX)
    Local $iBaseY = Render_WorldToScreenY($iWorldY) + Render_ScaledOffset($iOffsetY)

    For $i = 0 To $iRepeat - 1
        Local $iSpawnX = $iBaseX
        Local $iSpawnY = $iBaseY
        If $iScatter > 0 Then
            $iSpawnX += Render_ScaledOffset(Random(-$iScatter, $iScatter, 1))
            $iSpawnY += Render_ScaledOffset(Random(-$iScatter, $iScatter, 1))
        EndIf
        Local $fDelay = ($i * $TCS_TAP_TEXT_STAGGER_MS) / 1000
        Teacher_SpawnTapText($iSpawnX, $iSpawnY, $sText, $iRgb, $fDelay)
    Next
EndFunc

Func Teacher_UpdateTapTexts()
    If UBound($g_aTeacherTapTexts) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $iWrite = 0
    Local $iCount = UBound($g_aTeacherTapTexts)
    For $i = 0 To $iCount - 1
        If $g_aTeacherTapTexts[$i][6] > 0 Then
            ; Encore en attente d'apparition : on consomme le delai sans vieillir.
            $g_aTeacherTapTexts[$i][6] -= $fDeltaSeconds
        Else
            $g_aTeacherTapTexts[$i][4] -= $fDeltaSeconds
        EndIf
        If $g_aTeacherTapTexts[$i][4] > 0 Then
            If $iWrite <> $i Then
                For $j = 0 To 8
                    $g_aTeacherTapTexts[$iWrite][$j] = $g_aTeacherTapTexts[$i][$j]
                Next
            EndIf
            $iWrite += 1
        EndIf
    Next

    If $iWrite <> $iCount Then
        ReDim $g_aTeacherTapTexts[$iWrite][9]
    EndIf
EndFunc

; Cinematique "correction des copies" : seme un "Prenom +0.5" flottant par
; eleve recompense (ceux de $g_aStudentsBeatenLastCourse), au-dessus de la tete
; de James, en apparition sequentielle. Couleurs texte + contour selon le genre.
Func Teacher_SpawnCorrectCopiesNames()
    Local $iCount = UBound($g_aStudentsBeatenLastCourse)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf

    Local $sBonus = " +" & Student_FormatGrade($GRADE_BONUS_PER_CORRECTED_COPY)
    Local $iShown = 0
    For $i = 0 To $iCount - 1
        Local $iStudent = $g_aStudentsBeatenLastCourse[$i]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        Local $iRgb = $TEACHER_CORRECT_NAME_BOY_COLOR
        Local $iOutline = $TEACHER_CORRECT_NAME_BOY_OUTLINE
        If Int($g_aStudents[$iStudent][$STUDENT_SEX]) = $STUDENT_SEX_FEMALE Then
            $iRgb = $TEACHER_CORRECT_NAME_GIRL_COLOR
            $iOutline = $TEACHER_CORRECT_NAME_GIRL_OUTLINE
        EndIf

        Local $sText = $g_aStudents[$iStudent][$STUDENT_NAME] & $sBonus
        Local $fDelay = ($iShown * $TEACHER_CORRECT_NAME_STAGGER_MS) / 1000
        Teacher_SpawnTapText($iStartX, $iStartY, $sText, $iRgb, $fDelay, $iOutline, $TEACHER_CORRECT_NAME_FONT_SIZE)
        $iShown += 1
    Next
EndFunc

; Prepare la montee sequentielle des notes (correction des copies) : une note par
; eleve recompense, appliquee avec le meme stagger que les prenoms flottants pour
; rester synchronisee. Demarre aussi le SFX d'ecriture en boucle (coupe en fin de
; correction par Room_OnCorrectEnd).
Func Teacher_StartCorrectCopiesGrades()
    ReDim $g_aCorrectCopiesGradeQueue[0][2]

    Local $iCount = UBound($g_aStudentsBeatenLastCourse)
    Local $iShown = 0
    For $i = 0 To $iCount - 1
        Local $iStudent = $g_aStudentsBeatenLastCourse[$i]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        Local $iBase = UBound($g_aCorrectCopiesGradeQueue)
        ReDim $g_aCorrectCopiesGradeQueue[$iBase + 1][2]
        $g_aCorrectCopiesGradeQueue[$iBase][0] = $iStudent
        $g_aCorrectCopiesGradeQueue[$iBase][1] = ($iShown * $TEACHER_CORRECT_NAME_STAGGER_MS) / 1000
        $iShown += 1
    Next

    If UBound($g_aCorrectCopiesGradeQueue) > 0 Then
        Sound_PlaySfxLoop($TEACHER_CORRECT_WRITE_SFX_LOOP)
    EndIf
EndFunc

; Applique chaque bonus de note quand son delai est ecoule (= apparition du prenom
; correspondant), et joue le SFX levelUp a ce moment-la.
Func Teacher_UpdateCorrectCopiesGrades()
    Local $iCount = UBound($g_aCorrectCopiesGradeQueue)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        $g_aCorrectCopiesGradeQueue[$i][1] -= $fDeltaSeconds
        If $g_aCorrectCopiesGradeQueue[$i][1] <= 0 Then
            Student_ApplyGradeDelta(Int($g_aCorrectCopiesGradeQueue[$i][0]), $GRADE_BONUS_PER_CORRECTED_COPY)
            Sound_PlaySfx($TEACHER_CORRECT_GRADE_SFX)
        Else
            If $iWrite <> $i Then
                $g_aCorrectCopiesGradeQueue[$iWrite][0] = $g_aCorrectCopiesGradeQueue[$i][0]
                $g_aCorrectCopiesGradeQueue[$iWrite][1] = $g_aCorrectCopiesGradeQueue[$i][1]
            EndIf
            $iWrite += 1
        EndIf
    Next

    If $iWrite <> $iCount Then
        ReDim $g_aCorrectCopiesGradeQueue[$iWrite][2]
    EndIf
EndFunc

Func Teacher_AnimateGradeGain($fGradeDelta)
    If $fGradeDelta <= 0 Then
        Return
    EndIf

    Teacher_ShowFloatingText("+" & Student_FormatGrade($fGradeDelta), $GRADE_CHANGE_COLOR)
EndFunc

Func Teacher_AnimateXpGain($iXpDelta)
    If $iXpDelta <= 0 Then
        Return
    EndIf

    Teacher_ShowFloatingText("+" & Int($iXpDelta) & "XP", $TEACHER_XP_CHANGE_COLOR, $TEACHER_XP_CHANGE_OUTLINE_COLOR)
    Sound_PlaySfx($TEACHER_XP_GAIN_SFX)
EndFunc

Func Teacher_AddExperience($iXpDelta, $bTrackInClass = True)
    If $iXpDelta <= 0 Then
        Return False
    EndIf

    If Not Progression_CanTeacherGainExperience() Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_XP] += Int($iXpDelta)
    If $bTrackInClass And Scene_IsSchool() And Mission_HasActive() Then
        $g_tScene[$SCENE_PROF_XP_EARNED_IN_CLASS] += Int($iXpDelta)
    EndIf

    ; Le passage de niveau n'est plus appliqué ici (issue #379) : la barre d'XP
    ; reste pleine et un choix de skill est mis en attente. C'est le choix du
    ; skill (Teacher_ValidateLevelUp) qui validera le niveau et fera redescendre
    ; l'XP. L'XP continue de s'accumuler tant que le choix n'est pas fait.
    Teacher_RefreshPendingLevelUp()

    Teacher_AnimateXpGain($iXpDelta)
    Return True
EndFunc

; Crée un choix de skill en attente quand la barre d'XP est pleine (XP >= requis)
; sans toucher au niveau ni à l'XP : la barre reste pleine jusqu'au choix. On ne
; crée qu'un seul choix à la fois ; les niveaux suivants s'enchaînent à la
; validation (Teacher_ValidateLevelUp).
;
; Cas particulier : si aucun skill n'est proposable (tous déjà débloqués),
; SkillChoice_OnLevelUp ne crée aucun choix. On valide alors le niveau
; immédiatement (comportement historique) pour ne jamais bloquer la progression
; — sans choix possible, la barre resterait pleine à l'infini.
Func Teacher_RefreshPendingLevelUp()
    While Not SkillChoice_HasPending()
        If Not Progression_CanTeacherGainExperience() Then
            Return
        EndIf

        Local $iXpRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
        If $iXpRequired <= 0 Or $g_tScene[$SCENE_PROF_XP] < $iXpRequired Then
            Return
        EndIf

        ; La ligne du niveau courant (celui quitté) porte le type de skill proposé.
        Local $iBefore = UBound($g_aSkillChoices)
        Local $sRewardType = Progression_GetRewardTypeForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
        SkillChoice_OnLevelUp(Int($g_tScene[$SCENE_PROF_LEVEL]) + 1, $sRewardType)
        If UBound($g_aSkillChoices) > $iBefore Then
            ; Choix créé : on attend que le joueur le valide (barre pleine).
            Return
        EndIf

        ; Aucun skill proposable : montée de niveau immédiate, puis on boucle
        ; pour enchaîner d'éventuels niveaux suivants.
        $g_tScene[$SCENE_PROF_XP] -= $iXpRequired
        $g_tScene[$SCENE_PROF_LEVEL] += 1
        If Progression_IsTeacherAtGradeCap() Then
            $g_tScene[$SCENE_PROF_XP] = 0
            Return
        EndIf
    WEnd
EndFunc

; Valide le passage de niveau au moment du choix du skill (issue #379) :
; incrémente le niveau, retire l'XP requise, gère le grade cap, puis ré-évalue
; pour enchaîner un éventuel niveau suivant (la barre reste pleine entre chaque
; choix tant que l'XP accumulée le permet).
Func Teacher_ValidateLevelUp()
    Local $iXpRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    If $iXpRequired <= 0 Or $g_tScene[$SCENE_PROF_XP] < $iXpRequired Then
        Return
    EndIf

    $g_tScene[$SCENE_PROF_XP] -= $iXpRequired
    $g_tScene[$SCENE_PROF_LEVEL] += 1

    If Progression_IsTeacherAtGradeCap() Then
        $g_tScene[$SCENE_PROF_XP] = 0
        Return
    EndIf

    Teacher_RefreshPendingLevelUp()
EndFunc

Func Scene_AdjustProfPillCount($iDelta)
    $g_tScene[$SCENE_PROF_PILL_COUNT] += $iDelta

    If $g_tScene[$SCENE_PROF_PILL_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_PILL_COUNT] = 0
    EndIf
EndFunc

Func Teacher_GetDrinkTypeBase()
    Local $iDrinkType = Int($g_tScene[$SCENE_PROF_DRINK_TYPE])
    If $iDrinkType < $PROF_DRINK_TYPE_GLASS Then
        Return $PROF_DRINK_TYPE_GLASS
    EndIf
    If $iDrinkType > $PROF_DRINK_TYPE_JERRICAN Then
        Return $PROF_DRINK_TYPE_JERRICAN
    EndIf
    Return $iDrinkType
EndFunc

Func Teacher_GetDrinkType()
    ; batoit_upgrade : verre -> bouteille -> jerrican (cumul par niveau, plafonne au jerrican).
    Local $iDrinkType = Teacher_GetDrinkTypeBase() + SkillChoice_GetPassiveTotal("batoit_upgrade")
    If $iDrinkType > $PROF_DRINK_TYPE_JERRICAN Then
        Return $PROF_DRINK_TYPE_JERRICAN
    EndIf
    Return $iDrinkType
EndFunc

Func Teacher_SetDrinkType($iDrinkType)
    $g_tScene[$SCENE_PROF_DRINK_TYPE] = $iDrinkType
    $g_tScene[$SCENE_PROF_DRINK_TYPE] = Teacher_GetDrinkTypeBase()
EndFunc

Func Teacher_GetDrinkHudAsset($iDrinkType = -1)
    If $iDrinkType < 0 Then
        $iDrinkType = Teacher_GetDrinkType()
    EndIf

    Switch $iDrinkType
        Case $PROF_DRINK_TYPE_BOTTLE
            Return $ASSET_HUD_ITEM_HEAL_1

        Case $PROF_DRINK_TYPE_JERRICAN
            Return $ASSET_HUD_ITEM_HEAL_2
    EndSwitch

    Return $ASSET_HUD_ITEM_HEAL
EndFunc

Func Teacher_GetDrinkAnimation($iDrinkType = -1)
    If $iDrinkType < 0 Then
        $iDrinkType = Teacher_GetDrinkType()
    EndIf

    Switch $iDrinkType
        Case $PROF_DRINK_TYPE_BOTTLE
            Return $JAMES_ANIM_DRINK_BOTTLE

        Case $PROF_DRINK_TYPE_JERRICAN
            Return $JAMES_ANIM_DRINK_JERRICAN
    EndSwitch

    Return $JAMES_ANIM_DRINK_GLASS
EndFunc

Func Scene_GetProfItemCount($iIndex)
    Switch $iIndex
        Case 0
            Return $g_tScene[$SCENE_PROF_DRINK_COUNT]
        Case 1
            Return $g_tScene[$SCENE_PROF_SPONGE_COUNT]
        Case 2
            Return $g_tScene[$SCENE_PROF_PILL_COUNT]
    EndSwitch

    Return 0
EndFunc

Func Scene_SetProfItemCount($iIndex, $iValue)
    If $iValue < 0 Then
        $iValue = 0
    EndIf

    Switch $iIndex
        Case 0
            $g_tScene[$SCENE_PROF_DRINK_COUNT] = $iValue
        Case 1
            $g_tScene[$SCENE_PROF_SPONGE_COUNT] = $iValue
        Case 2
            $g_tScene[$SCENE_PROF_PILL_COUNT] = $iValue
    EndSwitch
EndFunc

Func Teacher_AnimateHpChange($iDelta)
    If $iDelta = 0 Then
        Return
    EndIf

    If $iDelta > 0 Then
        Local $iFeetX = 0
        Local $iFeetY = 0
        Local $iHeadX = 0
        Local $iHeadY = 0
        If Teacher_GetDrinkParticlePathPoints($iFeetX, $iFeetY, $iHeadX, $iHeadY) Then
            Particles_SpawnDrinkStream($iFeetX, $iFeetY, $iHeadX, $iHeadY)
        EndIf
    EndIf

    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf

    Local $iBase = UBound($g_aTeacherHpChanges)
    ReDim $g_aTeacherHpChanges[$iBase + 1][13]
    $g_aTeacherHpChanges[$iBase][0] = $iStartX
    $g_aTeacherHpChanges[$iBase][1] = $iStartY
    $g_aTeacherHpChanges[$iBase][2] = Abs($iDelta)
    $g_aTeacherHpChanges[$iBase][3] = ($TEACHER_HP_CHANGE_DASH_MS + $TEACHER_HP_CHANGE_FADE_MS) / 1000
    $g_aTeacherHpChanges[$iBase][4] = $g_aTeacherHpChanges[$iBase][3]
    If $iDelta > 0 Then
        $g_aTeacherHpChanges[$iBase][5] = $TEACHER_HP_CHANGE_TYPE_GAIN
    Else
        $g_aTeacherHpChanges[$iBase][5] = $TEACHER_HP_CHANGE_TYPE_LOSS
    EndIf
    $g_aTeacherHpChanges[$iBase][6] = $iStartX - Render_ScaledOffset(18)
    $g_aTeacherHpChanges[$iBase][7] = $iStartY - Render_ScaledOffset(8)
    If $iDelta > 0 Then
        $g_aTeacherHpChanges[$iBase][8] = "+" & Abs($iDelta)
        $g_aTeacherHpChanges[$iBase][9] = 0xFF8080
    Else
        $g_aTeacherHpChanges[$iBase][8] = "-" & Abs($iDelta)
        $g_aTeacherHpChanges[$iBase][9] = 0xFF5C5C
    EndIf
    $g_aTeacherHpChanges[$iBase][10] = -1
    $g_aTeacherHpChanges[$iBase][11] = $TEACHER_HP_CHANGE_DASH_MS
    $g_aTeacherHpChanges[$iBase][12] = $TEACHER_HP_CHANGE_FADE_MS
EndFunc

Func Teacher_UpdateHpChanges()
    If UBound($g_aTeacherHpChanges) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $iWrite = 0
    Local $iCount = UBound($g_aTeacherHpChanges)
    Local $iCols = UBound($g_aTeacherHpChanges, 2)
    For $i = 0 To $iCount - 1
        $g_aTeacherHpChanges[$i][3] -= $fDeltaSeconds
        If $g_aTeacherHpChanges[$i][3] > 0 Then
            If $iWrite <> $i Then
                For $j = 0 To $iCols - 1
                    $g_aTeacherHpChanges[$iWrite][$j] = $g_aTeacherHpChanges[$i][$j]
                Next
            EndIf
            $iWrite += 1
        EndIf
    Next

    If $iWrite <> $iCount Then
        ReDim $g_aTeacherHpChanges[$iWrite][$iCols]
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

    $g_tEngine[$ENGINE_FRAME_COUNTER] += 1
    If TimerDiff($g_tEngine[$ENGINE_FPS_TIMER]) >= 1000 Then
        $g_tEngine[$ENGINE_LAST_FPS] = $g_tEngine[$ENGINE_FRAME_COUNTER]
        $g_tEngine[$ENGINE_FRAME_COUNTER] = 0
        $g_tEngine[$ENGINE_FPS_TIMER] = TimerInit()
    EndIf

    Engine_UpdateFpsWatchdog()

    ; Audio : la musique d'ambiance suit la scene active et boucle. Place avant
    ; le return « Chez soi » pour que la musique continue meme sur cet ecran fige.
    ; Hors des ecrans ecole / staff / home, on met la musique en pause (issue #329).
    Sound_UpdateSceneMusic(Game_IsMusicBlocked())
    Sound_Update()

    ; Ecran « Chez soi » (issue #249) : la home est un decor read-only fige,
    ; aucune simulation ne tourne tant qu'il est ouvert. Idem pour l'ecran
    ; « Grandes vacances » (issue #391), statique tant qu'il est affiche.
    If ChezSoi_IsActive() Or GrandesVacances_IsActive() Then
        Return
    EndIf

    Teacher_Update()
    Camera_Update()
    Hud_UpdateDisplayedResources()
    Teacher_UpdateHpChanges()
    Teacher_UpdateTapTexts()
    Teacher_UpdateCorrectCopiesGrades()
    Student_UpdateGradeFlashes()
    Particles_Update()
    Shockwaves_Update()
    RenderOutGameUi_UpdateHoverArrowAnimation()
    SkillRoulette_Update()

    If Scene_IsSchool() Then
        ReplayText_Update()
        Bus_Update()
        Student_UpdateLossIcons()
        Student_UpdateGradeFloats()
        Student_UpdatePendingDefeatBoredomClears()
        StudentAttacks_DispatchPendingTurn()
        StudentAttacks_UpdatePopup()
        Skills_EnsureTurnHand()
        If $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Then
            If MissionEnd_IsActive() Then
                $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE
            ElseIf UBound($g_aStudentLossIcons) = 0 And UBound($g_aStudentPendingDefeatBoredomClears) = 0 Then
                MissionEnd_Trigger($g_iMissionPendingEndCause)
                $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE
            EndIf
        EndIf
    EndIf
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

Func Hud_UpdateDisplayedResources()
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $fHpTarget = $g_tScene[$SCENE_PROF_HP]
    Local $fLerpFactor = 1 - Exp(-8 * $fDeltaSeconds)

    $g_fHudDisplayedHp += ($fHpTarget - $g_fHudDisplayedHp) * $fLerpFactor
    If Abs($g_fHudDisplayedHp - $fHpTarget) < 0.02 Then
        $g_fHudDisplayedHp = $fHpTarget
    EndIf

    ; Sablier (turn HUD) freeze pendant les special anims ET pendant la
    ; periode de repos (prof_resting). Evite de drainer visuellement le
    ; compteur de tours pendant qu'une cutscene tourne ou que James est
    ; assis dans le RELAX (la consommation de tour intervient a la fin
    ; du timer rest, dans Teacher_Update). Le lerp reprend une fois les
    ; deux etats relaches, ce qui synchronise visuellement le drain du
    ; sablier avec l'apparition du chrono via Render_DrawRoomChrono.
    If Teacher_HasSpecialAnimation() Or $g_tScene[$SCENE_PROF_RESTING] Then
        Return
    EndIf

    Local $fTurnTarget = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_fHudDisplayedTurnElapsed += ($fTurnTarget - $g_fHudDisplayedTurnElapsed) * $fLerpFactor
    If Abs($g_fHudDisplayedTurnElapsed - $fTurnTarget) < 0.02 Then
        $g_fHudDisplayedTurnElapsed = $fTurnTarget
    EndIf
EndFunc

Func Engine_UpdateFpsWatchdog()
    Local $iLastFps = $g_tEngine[$ENGINE_LAST_FPS]
    If $iLastFps <= 0 Then
        Return
    EndIf

    If $iLastFps < $FPS_WATCHDOG_THRESHOLD Then
        $g_tEngine[$ENGINE_FPS_WATCHDOG_LOW_MS] += $g_tEngine[$ENGINE_DELTA_MS]
    Else
        $g_tEngine[$ENGINE_FPS_WATCHDOG_LOW_MS] = 0
    EndIf

    $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE] = ($g_tEngine[$ENGINE_FPS_WATCHDOG_LOW_MS] >= $FPS_WATCHDOG_TRIGGER_MS)
EndFunc

Func Engine_IsGameWindowActive()
    If $g_tEngine[$ENGINE_GUI] = 0 Then
        Return False
    EndIf
    Return (_WinAPI_GetForegroundWindow() = $g_tEngine[$ENGINE_GUI])
EndFunc

Func Teacher_Update()
    If Teacher_UpdateSpecialAnimation() Then
        Return
    EndIf

    If NodeEditor_IsActive() And $g_iSceneMovePathCount > 0 Then
        If Teacher_FollowSceneMovePath() Then
            ScenePath_ClearCurrentPath()
        EndIf
        Teacher_UpdateAnimationFrame()
        Return
    EndIf

    Local $bMoveUpLeft = _IsPressed("51")
    Local $bMoveDownRight = _IsPressed("44")
    Local $bMoveUpRight = _IsPressed("5A")
    Local $bMoveDownLeft = _IsPressed("53")
    Local $fMoveX = 0
    Local $fMoveY = 0
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $fIsoStepX = $JAMES_MOVE_SPEED * $fDeltaSeconds
    Local $fIsoStepY = ($JAMES_MOVE_SPEED * 0.5) * $fDeltaSeconds
    Local $bCtrlNow = (_IsPressed("11") Or _IsPressed("A2") Or _IsPressed("A3"))

    ; Clamp abnormally large frame deltas to avoid teleporting after a stall.
    If $fDeltaSeconds > 0.05 Then
        $fDeltaSeconds = 0.05
        $fIsoStepX = $JAMES_MOVE_SPEED * $fDeltaSeconds
        $fIsoStepY = ($JAMES_MOVE_SPEED * 0.5) * $fDeltaSeconds
    EndIf

    If $bCtrlNow Then
        Teacher_SetAnimation($JAMES_ANIM_STAND_FACE)
        Teacher_UpdateAnimationFrame()
        Return
    EndIf

    If $g_tScene[$SCENE_PROF_RESTING] And ($bMoveUpLeft Or $bMoveDownRight Or $bMoveUpRight Or $bMoveDownLeft) Then
        $g_tScene[$SCENE_PROF_RESTING] = False
        $g_tScene[$SCENE_PROF_REST_TIMER] = 0
    ElseIf $g_tScene[$SCENE_PROF_RESTING] And $g_tScene[$SCENE_PROF_REST_TIMER] <> 0 Then
        If TimerDiff($g_tScene[$SCENE_PROF_REST_TIMER]) >= $TEACHER_REST_DURATION_MS Then
            $g_tScene[$SCENE_PROF_RESTING] = False
            $g_tScene[$SCENE_PROF_REST_TIMER] = 0
            ; Teleporte au point de sortie REST de la scene courante (resolu
            ; dynamiquement pour supporter staff_room ET home).
            Local $iSceneType, $iCouchNode, $iExitNode
            If Teacher_ResolveCurrentRestContext($iSceneType, $iCouchNode, $iExitNode) Then
                $g_tScene[$SCENE_PROF_X] = ScenePath_GetNodeWorldX($iSceneType, $iExitNode)
                $g_tScene[$SCENE_PROF_Y] = ScenePath_GetNodeWorldY($iSceneType, $iExitNode)
            EndIf
            $g_tScene[$SCENE_PROF_FACING_BACK] = False
            $g_tScene[$SCENE_PROF_FLIP_X] = False
            Scene_AdjustTurnElapsed(1)
        EndIf
    EndIf

    If Engine_IsGameWindowActive() Then
        ; Touche « c » : change le chapeau porte (cycle nu + debloques, issue #444).
        Static Local $bHatKeyDown = False
        Local $bHatKeyNow = _IsPressed("43")
        If $bHatKeyNow And Not $bHatKeyDown Then
            Hats_CycleSelected()
        EndIf
        $bHatKeyDown = $bHatKeyNow

        If $bMoveUpLeft Then
            $fMoveX -= $fIsoStepX
            $fMoveY -= $fIsoStepY
            $g_tScene[$SCENE_PROF_FLIP_X] = True
            $g_tScene[$SCENE_PROF_FACING_BACK] = True
        EndIf
        If $bMoveDownRight Then
            $fMoveX += $fIsoStepX
            $fMoveY += $fIsoStepY
            $g_tScene[$SCENE_PROF_FLIP_X] = False
            $g_tScene[$SCENE_PROF_FACING_BACK] = False
        EndIf
        If $bMoveUpRight Then
            $fMoveX += $fIsoStepX
            $fMoveY -= $fIsoStepY
            $g_tScene[$SCENE_PROF_FACING_BACK] = True
            $g_tScene[$SCENE_PROF_FLIP_X] = False
        EndIf
        If $bMoveDownLeft Then
            $fMoveX -= $fIsoStepX
            $fMoveY += $fIsoStepY
            $g_tScene[$SCENE_PROF_FACING_BACK] = False
            $g_tScene[$SCENE_PROF_FLIP_X] = True
        EndIf

        $g_tScene[$SCENE_PROF_X] += $fMoveX
        $g_tScene[$SCENE_PROF_Y] += $fMoveY
        If($fMoveX <> 0 Or $fMoveY <> 0) Then
            ;ConsoleWrite("James : " & $g_tScene[$SCENE_PROF_X] + $g_tScene[$SCENE_ACTIVE_ROOM_X] & ", " & $g_tScene[$SCENE_PROF_Y] + $g_tScene[$SCENE_ACTIVE_ROOM_Y] & @CRLF)
        EndIf
        if(_IsPressed("DE")) then
            ClipPut(Round($g_tScene[$SCENE_PROF_X]) & ", " & Round($g_tScene[$SCENE_PROF_Y]))
        EndIf

        If $g_tScene[$SCENE_PROF_X] < 0 Then
            $g_tScene[$SCENE_PROF_X] = 0
        EndIf
        If $g_tScene[$SCENE_PROF_Y] < 0 Then
            $g_tScene[$SCENE_PROF_Y] = 0
        EndIf
        If $g_tScene[$SCENE_PROF_X] > $g_tScene[$SCENE_WORLD_WIDTH] - $JAMES_FRAME_WIDTH Then
            $g_tScene[$SCENE_PROF_X] = $g_tScene[$SCENE_WORLD_WIDTH] - $JAMES_FRAME_WIDTH
        EndIf
        If $g_tScene[$SCENE_PROF_Y] > $g_tScene[$SCENE_WORLD_HEIGHT] - $JAMES_FRAME_HEIGHT Then
            $g_tScene[$SCENE_PROF_Y] = $g_tScene[$SCENE_WORLD_HEIGHT] - $JAMES_FRAME_HEIGHT
        EndIf
    EndIf

    ; En classe et pile sur le node tableau, James ecrit par defaut quand
    ; il ne fait rien. Ailleurs (dont en school hors-tableau), pose neutre.
    Local $iNextAnim
    If Teacher_IsAtSchoolBackboard() Then
        $iNextAnim = $JAMES_ANIM_WRITE
    ElseIf $g_tScene[$SCENE_PROF_FACING_BACK] Then
        $iNextAnim = $JAMES_ANIM_STAND_BACK
    Else
        $iNextAnim = $JAMES_ANIM_STAND_FACE
    EndIf

    If $fMoveX <> 0 Or $fMoveY <> 0 Then
        If $g_tScene[$SCENE_PROF_FACING_BACK] Then
            $iNextAnim = $JAMES_ANIM_WALK_BACK
        Else
            $iNextAnim = $JAMES_ANIM_WALK_FACE
        EndIf
    ElseIf $g_tScene[$SCENE_PROF_RESTING] Then
        $iNextAnim = $JAMES_ANIM_RELAX
        $g_tScene[$SCENE_PROF_FACING_BACK] = False
        $g_tScene[$SCENE_PROF_FLIP_X] = True
    EndIf

    ; Chez soi, apres une action, James est en pyjama : ses deplacements (et la
    ; pose immobile) basculent sur les anims pyjama. Pas d'anim pyjama dediee a
    ; l'arret -> on gele la frame 0 de l'anim de marche correspondante. Le repos
    ; (RELAX) garde sa propre anim et n'est pas concerne.
    If $g_bHomePyjama And Scene_IsHome() And Not $g_tScene[$SCENE_PROF_RESTING] Then
        Local $bMovingNow = ($fMoveX <> 0 Or $fMoveY <> 0)
        If $g_tScene[$SCENE_PROF_FACING_BACK] Then
            $iNextAnim = $JAMES_ANIM_PIJAMA_WALK_BACK
        Else
            $iNextAnim = $JAMES_ANIM_PIJAMA_WALK_FACE
        EndIf
        Teacher_SetAnimation($iNextAnim)
        If Not $bMovingNow Then
            $g_tScene[$SCENE_PROF_FRAME] = 0
            $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
        Else
            Teacher_UpdateAnimationFrame()
        EndIf
        Return
    EndIf

    Teacher_SetAnimation($iNextAnim)
    Teacher_UpdateAnimationFrame()
EndFunc

Func Teacher_HasSpecialAnimation()
    If TeacherCutscene_IsActive() Then Return True
    If CutsceneEditor_IsActive() Then Return True
    Return ($g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_NONE)
EndFunc

Func Teacher_StartPillAnimation()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If $g_tScene[$SCENE_PROF_PILL_COUNT] <= 0 Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_PILL_COUNT] -= 1
    If $g_tScene[$SCENE_PROF_PILL_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_PILL_COUNT] = 0
    EndIf
    $g_aProfItemUsedThisTurn[2] = 1
    Hud_ClearSelection()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_PILL
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = False
    $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_TWINOID
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
    Return True
EndFunc

Func Teacher_StartDrinkAnimation()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If $g_tScene[$SCENE_PROF_DRINK_COUNT] <= 0 Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_DRINK_COUNT] -= 1
    If $g_tScene[$SCENE_PROF_DRINK_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_DRINK_COUNT] = 0
    EndIf
    $g_aProfItemUsedThisTurn[0] = 1
    Hud_ClearSelection()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_DRINK
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = False
    $g_tScene[$SCENE_PROF_ANIM] = Teacher_GetDrinkAnimation()
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
    Return True
EndFunc

; Resout le triplet (scene_type, couch_node, exit_node) du REST pour la scene
; active. Renvoie True si la scene courante supporte REST (staff_room ou
; home), False sinon. Les nodes references sont initialises par
; ScenePath_EnsureGraphsInitialized (appele au boot via Game_Init).
Func Teacher_ResolveCurrentRestContext(ByRef $iSceneType, ByRef $iCouchNode, ByRef $iExitNode)
    If Scene_IsStaffRoom() Then
        $iSceneType = $SCENE_TYPE_STAFF_ROOM
        $iCouchNode = $STAFF_ROOM_PATH_NODE_REST_COUCH
        $iExitNode = $STAFF_ROOM_PATH_NODE_REST_EXIT
        Return True
    ElseIf Scene_IsHome() Then
        $iSceneType = $SCENE_TYPE_HOME
        $iCouchNode = $HOME_PATH_NODE_REST_COUCH
        $iExitNode = $HOME_PATH_NODE_REST_EXIT
        Return True
    EndIf
    Return False
EndFunc

; Demarre la cutscene REST pour la scene+node donnes apres les checks et le
; setup d'etat communs (special anim, turns restants, reset des flags REST).
Func Teacher_StartRoomRestAction($iSceneType, $iCouchNode)
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_bTeacherSickLeaveAction = False
    $g_tScene[$SCENE_PROF_RESTING] = False
    $g_tScene[$SCENE_PROF_REST_TIMER] = 0
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_REST
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    Room_StartRestCutscene($iSceneType, $iCouchNode)
    Return True
EndFunc

; Wrapper "scene-aware" : resout le contexte selon la scene active puis lance
; le REST. Utilise par le click sur canape (staff_room ou home) et par la
; skill action offclass_rest.
Func Teacher_StartRestAction()
    Local $iSceneType, $iCouchNode, $iExitNode
    If Not Teacher_ResolveCurrentRestContext($iSceneType, $iCouchNode, $iExitNode) Then Return False
    Return Teacher_StartRoomRestAction($iSceneType, $iCouchNode)
EndFunc

Func Teacher_StartSickLeaveAction()
    If Not Teacher_StartRestAction() Then
        Return False
    EndIf

    $g_bTeacherSickLeaveAction = True
    Teacher_ShowFloatingText("ARRET", 0xFFFFD27A)
    Return True
EndFunc

Func Teacher_GetSickLeaveTargetHp()
    Local $iHpMax = Int($g_tScene[$SCENE_PROF_HP_MAX])
    Local $iTargetHp = Int((($iHpMax * 2) + 2) / 3)
    If $iTargetHp < 1 Then
        $iTargetHp = 1
    EndIf
    If $iTargetHp > $iHpMax Then
        $iTargetHp = $iHpMax
    EndIf
    Return $iTargetHp
EndFunc

; Resout (scene_type, chair_node, exit_node) pour CORRECT selon la scene active.
Func Teacher_ResolveCurrentCorrectContext(ByRef $iSceneType, ByRef $iChairNode, ByRef $iExitNode)
    If Scene_IsStaffRoom() Then
        $iSceneType = $SCENE_TYPE_STAFF_ROOM
        $iChairNode = $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR
        $iExitNode  = $STAFF_ROOM_PATH_NODE_CORRECT_EXIT
        Return True
    ElseIf Scene_IsHome() Then
        $iSceneType = $SCENE_TYPE_HOME
        $iChairNode = $HOME_PATH_NODE_CORRECT_CHAIR
        $iExitNode  = $HOME_PATH_NODE_CORRECT_CHAIR_EXIT
        Return True
    EndIf
    Return False
EndFunc

; Resout (scene_type, computer_exit_node, computer_node) pour
; SHARE_EXPERIENCE.
Func Teacher_ResolveCurrentShareContext(ByRef $iSceneType, ByRef $iComputerExitNode, ByRef $iComputerNode)
    If Scene_IsStaffRoom() Then
        $iSceneType = $SCENE_TYPE_STAFF_ROOM
        $iComputerExitNode = $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT
        $iComputerNode = $STAFF_ROOM_PATH_NODE_COMPUTER
        Return True
    ElseIf Scene_IsHome() Then
        $iSceneType = $SCENE_TYPE_HOME
        $iComputerExitNode = $HOME_PATH_NODE_COMPUTER_EXIT
        $iComputerNode = $HOME_PATH_NODE_COMPUTER
        Return True
    EndIf
    Return False
EndFunc

Func Teacher_StartCorrectCopiesAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    Local $iSceneType, $iChairNode, $iExitNode
    If Not Teacher_ResolveCurrentCorrectContext($iSceneType, $iChairNode, $iExitNode) Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_CORRECT
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    Room_StartCorrectCutscene($iSceneType, $iChairNode, $iExitNode)
    Return True
EndFunc

Func Teacher_StartShareExperienceAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    Local $iSceneType, $iComputerExitNode, $iComputerNode
    If Not Teacher_ResolveCurrentShareContext($iSceneType, $iComputerExitNode, $iComputerNode) Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    Room_StartShareExperienceCutscene($iSceneType, $iComputerExitNode, $iComputerNode)
    Return True
EndFunc

Func Teacher_StartGoToClassAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    ; Dispatch home -> goToBed cutscene (sleep -> next class).
    If Scene_IsHome() Then
        If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
            Return False
        EndIf
        ; Hub post-mission (mission validee) : le bouton « Nouvelle mission »
        ; joue la meme cinematique « aller au lit » que « Aller en cours »,
        ; puis ouvre l'ecran de choix de mission a la fin du fondu.
        If Not Mission_HasActive() Then
            Return Teacher_StartGoToBedAction(True)
        EndIf
        ; Level-up en inter-cours : le choix de skill s'intercale desormais
        ; APRES la cinematique (cf. Home_OnGoToBedEnd), pas au clic.
        Return Teacher_StartGoToBedAction()
    EndIf
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
        Return False
    EndIf

    ; Le choix de skill (level-up) s'intercale desormais APRES la cinematique
    ; (cf. StaffRoom_OnGoToClassEnd), pas au clic.
    Hud_ClearSelection()
    $g_bStaffRoomDoorOpen = False
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    StaffRoom_StartGoToClassCutscene()
    Return True
EndFunc

; $bNewMission = True : hub post-mission, le bouton « Nouvelle mission » joue la
; meme cinematique mais ouvre l'ecran de choix de mission a la fin (au lieu
; d'enchainer sur le prochain cours).
Func Teacher_StartGoToBedAction($bNewMission = False)
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Scene_IsHome() Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    Home_StartGoToBedCutscene($bNewMission)
    Return True
EndFunc

; Arret maladie (game over) : clic sur "Se lever !". Lance la cinematique de
; reveil "super James" (saut hors du lit, replique, gain de vie, cape super-pij)
; qui enchaine ensuite sur le prochain cours (cf. SickLeave_OnGetUpEnd).
Func Teacher_StartSickLeaveGetUpAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Mission_IsCurrentSceneSickLeave() Then
        Return False
    EndIf

    Hud_ClearSelection()
    ; Consomme l'arret maladie sur la cellule de pause courante : le home ne
    ; reaffichera plus le skin malade / "Se lever !" sur cette cellule, meme si
    ; le hub post-mission y est rendu apres validation (issue #403).
    Mission_RecordConsumedSickLeaveCell(RenderOutGameUi_GetActiveTimelineCell())
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    SickLeave_StartGetUpCutscene()
    Return True
EndFunc

Func Scene_HandleStudentItemClick($iStudent)
    If $iStudent < 0 Then
        Return False
    EndIf

    If Skills_IsSelectedHudSkillAwaitingStudentTarget() Then
        Return Skills_UseSelectedHudSkillOnStudent($iStudent)
    EndIf

    If Skills_IsSelectedHudActionSkillAwaitingStudentTarget() Or Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
        Return Skills_UseSelectedHudActionSkillOnStudent($iStudent)
    EndIf

    If Hud_IsSwapActionSelected() Then
        Return Skills_UseSelectedHudActionSkillOnStudent($iStudent)
    EndIf

    If $g_iHudSelectedType <> $HUD_SLOT_ITEM Then
        Return False
    EndIf

    Switch $g_iHudSelectedIndex
        Case 1
            Return Teacher_StartSpongeAnimation($iStudent)
    EndSwitch

    Return False
EndFunc

Func Scene_IsStudentSelectionMode()
    If Skills_IsSelectedHudSkillAwaitingStudentTarget() Then
        Return True
    EndIf

    If Skills_IsSelectedHudActionSkillAwaitingStudentTarget() Or Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
        Return True
    EndIf

    If $g_iHudSelectedType = $HUD_SLOT_ITEM Then
        Switch $g_iHudSelectedIndex
            Case 1
                Return True
        EndSwitch
    EndIf

    If Hud_IsSwapActionSelected() Then
        Return True
    EndIf

    Return False
EndFunc

Func Teacher_StartSpongeAnimation($iStudent)
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $g_tScene[$SCENE_PROF_SPONGE_COUNT] <= 0 Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_SPONGE_COUNT] -= 1
    If $g_tScene[$SCENE_PROF_SPONGE_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_SPONGE_COUNT] = 0
    EndIf
    $g_aProfItemUsedThisTurn[1] = 1
    Hud_ClearSelection()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SPONGE
    $g_iTeacherSpecialTargetStudent = $iStudent
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = ($g_aStudents[$iStudent][$STUDENT_WORLD_X] < $g_tScene[$SCENE_PROF_X])
    $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_FINGER
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
    Return True
EndFunc

; True si James est en classe ET pile sur le node BACKBOARD. Sert a
; declencher l'animation WRITE par defaut quand il ne fait rien d'autre :
; si on a quitte le tableau, on retombe sur STAND_FACE/STAND_BACK normal.
Func Teacher_IsAtSchoolBackboard()
    If Not Scene_IsSchool() Then Return False
    Return Teacher_IsAtNode($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD)
EndFunc

Func Teacher_IsAtNode($iSceneType, $iNodeId)
    Local $iNodeX = ScenePath_GetNodeWorldX($iSceneType, $iNodeId)
    Local $iNodeY = ScenePath_GetNodeWorldY($iSceneType, $iNodeId)
    Return (Abs($g_tScene[$SCENE_PROF_X] - $iNodeX) < 1 _
            And Abs($g_tScene[$SCENE_PROF_Y] - $iNodeY) < 1)
EndFunc

Func Teacher_StopSpecialAnimation()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
    $g_bCorrectCopiesOverTable = False
    $g_hTeacherSpecialAnimTimer = 0
    $g_iTeacherSpecialTargetStudent = -1
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    ScenePath_ClearCurrentPath()
    If $g_tScene[$SCENE_PROF_RESTING] Then
        Teacher_SetAnimation($JAMES_ANIM_RELAX)
        Return
    EndIf
    If Teacher_IsAtSchoolBackboard() Then
        Teacher_SetAnimation($JAMES_ANIM_WRITE)
    ElseIf $g_tScene[$SCENE_PROF_FACING_BACK] Then
        Teacher_SetAnimation($JAMES_ANIM_STAND_BACK)
    Else
        Teacher_SetAnimation($JAMES_ANIM_STAND_FACE)
    EndIf
EndFunc

Func Teacher_MoveTowardTarget($iTargetX, $iTargetY)
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        $fDeltaSeconds = 0.016
    ElseIf $fDeltaSeconds > 0.05 Then
        $fDeltaSeconds = 0.05
    EndIf

    Local $fSpeed = $JAMES_MOVE_SPEED * $fDeltaSeconds
    If TeacherCutscene_IsActive() Then
        $fSpeed *= TeacherCutscene_GetMoveSpeedMult()
    EndIf
    Local $fDeltaX = $iTargetX - $g_tScene[$SCENE_PROF_X]
    Local $fDeltaY = $iTargetY - $g_tScene[$SCENE_PROF_Y]
    Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))

    If $fDistance <= $fSpeed Or $fDistance < 1 Then
        $g_tScene[$SCENE_PROF_X] = $iTargetX
        $g_tScene[$SCENE_PROF_Y] = $iTargetY
        Return True
    EndIf

    Local $fStepRatio = $fSpeed / $fDistance
    $g_tScene[$SCENE_PROF_X] += $fDeltaX * $fStepRatio
    $g_tScene[$SCENE_PROF_Y] += $fDeltaY * $fStepRatio

    $g_tScene[$SCENE_PROF_FACING_BACK] = ($fDeltaY < 0)
    $g_tScene[$SCENE_PROF_FLIP_X] = ($fDeltaX <= 0)
    ; Hors cutscene on force toujours WALK_*. Pendant une cutscene, le step
    ; MOVE_* en cours decide (col 5 du step) de forcer ou non.
    Local $bForceWalkAnim = True
    If TeacherCutscene_IsActive() Then
        $bForceWalkAnim = $g_bTeacherCutsceneMoveUsesWalkAnim
    EndIf
    If $bForceWalkAnim Then
        ; Chez soi en pyjama (apres une action ou pendant l'aller-au-lit) : les
        ; deplacements pilotes par cutscene utilisent les anims de marche pyjama.
        ; Double garde Scene_IsHome() : le flag est deja vide en quittant home
        ; (Scene_SetActiveScene), mais on s'assure que le pyjama ne fuite jamais
        ; vers une autre scene.
        If $g_bHomePyjama And Scene_IsHome() Then
            If $g_tScene[$SCENE_PROF_FACING_BACK] Then
                $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_PIJAMA_WALK_BACK
            Else
                $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_PIJAMA_WALK_FACE
            EndIf
        ElseIf $g_tScene[$SCENE_PROF_FACING_BACK] Then
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_WALK_BACK
        Else
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_WALK_FACE
        EndIf
    EndIf
    Teacher_UpdateAnimationFrame()
    Return False
EndFunc

Func ScenePath_ClearCurrentPath()
    $g_iSceneMovePathCount = 0
    $g_iSceneMovePathIndex = 0
EndFunc

Func ScenePath_AddCurrentPathPoint($iX, $iY)
    If $g_iSceneMovePathCount >= $SCENE_PATH_MAX_POINTS Then
        Return False
    EndIf

    $g_aSceneMovePath[$g_iSceneMovePathCount][0] = $iX
    $g_aSceneMovePath[$g_iSceneMovePathCount][1] = $iY
    $g_iSceneMovePathCount += 1
    Return True
EndFunc

; Nombre de slots nodes utilisables (les indices vont de 1 a ScenePath_GetCapacity()).
Func ScenePath_GetCapacity()
    Return UBound($g_aScenePathNodeWorldX, 2) - 1
EndFunc

; Garantit que les arrays peuvent stocker au moins $iMinNodes (croissance par chunks).
; Le tableau de noeuds (2D) est ReDim sur la derniere dim (preservation OK en AutoIt).
; Le tableau de liens (3D) est reconstruit a la main car ReDim ne preserve que la
; derniere dimension : on doit grandir les 2 dims node-side ensemble.
Func ScenePath_EnsureCapacity($iMinNodes)
    Local $iCurrent = ScenePath_GetCapacity()
    If $iMinNodes <= $iCurrent Then Return

    Local $iNew = $iCurrent
    If $iNew < 1 Then $iNew = 0
    While $iNew < $iMinNodes
        $iNew += $SCENE_PATH_NODE_CHUNK
    WEnd

    Local $iSceneCount = $SCENE_TYPE_HOME + 1
    ReDim $g_aScenePathNodeWorldX[$iSceneCount][$iNew + 1]
    ReDim $g_aScenePathNodeWorldY[$iSceneCount][$iNew + 1]
    ReDim $g_aScenePathNodeType[$iSceneCount][$iNew + 1]
    ReDim $g_aScenePathNodeName[$iSceneCount][$iNew + 1]

    Local $aNewLinks[$iSceneCount][$iNew + 1][$iNew + 1]
    For $s = 0 To $iSceneCount - 1
        For $i = 0 To $iCurrent
            For $j = 0 To $iCurrent
                $aNewLinks[$s][$i][$j] = $g_aScenePathLinks[$s][$i][$j]
            Next
        Next
    Next
    $g_aScenePathLinks = $aNewLinks
EndFunc

Func ScenePath_AddLink($iSceneType, $iNodeA, $iNodeB)
    Local $iMax = $iNodeA
    If $iNodeB > $iMax Then $iMax = $iNodeB
    ScenePath_EnsureCapacity($iMax)
    $g_aScenePathLinks[$iSceneType][$iNodeA][$iNodeB] = 1
    $g_aScenePathLinks[$iSceneType][$iNodeB][$iNodeA] = 1
EndFunc

Func ScenePath_SetNode($iSceneType, $iNodeId, $iX, $iY, $iNodeType = $SCENE_PATH_NODE_TYPE_INTEREST)
    ScenePath_EnsureCapacity($iNodeId)
    $g_aScenePathNodeWorldX[$iSceneType][$iNodeId] = $iX
    $g_aScenePathNodeWorldY[$iSceneType][$iNodeId] = $iY
    $g_aScenePathNodeType[$iSceneType][$iNodeId] = $iNodeType
EndFunc

; Coord monde absolue d'un node, recomposee a partir du storage. Pour SCHOOL,
; les nodes sont stockes en relatif a la classroom active : on ajoute l'offset
; $SCENE_ACTIVE_ROOM_X/Y a la lecture pour que le pathfinding et le rendering
; obtiennent la coord world reelle. Slot vide -> renvoie 0 (compatible avec
; les checks "(X=0 et Y=0) = vide" mais prefer ScenePath_IsNodeEmpty).
Func ScenePath_GetNodeWorldX($iSceneType, $iNodeId)
    Local $iRawX = $g_aScenePathNodeWorldX[$iSceneType][$iNodeId]
    Local $iRawY = $g_aScenePathNodeWorldY[$iSceneType][$iNodeId]
    If $iRawX = 0 And $iRawY = 0 Then Return 0
    If $iSceneType = $SCENE_TYPE_SCHOOL Then Return $iRawX + $g_tScene[$SCENE_ACTIVE_ROOM_X]
    Return $iRawX
EndFunc

Func ScenePath_GetNodeWorldY($iSceneType, $iNodeId)
    Local $iRawX = $g_aScenePathNodeWorldX[$iSceneType][$iNodeId]
    Local $iRawY = $g_aScenePathNodeWorldY[$iSceneType][$iNodeId]
    If $iRawX = 0 And $iRawY = 0 Then Return 0
    If $iSceneType = $SCENE_TYPE_SCHOOL Then Return $iRawY + $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    Return $iRawY
EndFunc

; Stocke un node a partir d'une coord world absolue (typiquement venue d'un
; clic souris dans l'editeur). Pour SCHOOL, soustrait l'offset classroom avant
; storage pour que la coord soit classroom-invariante.
Func ScenePath_SetNodeWorldPos($iSceneType, $iNodeId, $iWorldX, $iWorldY, $iNodeType = $SCENE_PATH_NODE_TYPE_INTEREST)
    If $iSceneType = $SCENE_TYPE_SCHOOL Then
        $iWorldX -= $g_tScene[$SCENE_ACTIVE_ROOM_X]
        $iWorldY -= $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    EndIf
    ScenePath_SetNode($iSceneType, $iNodeId, $iWorldX, $iWorldY, $iNodeType)
EndFunc

; Slot vide = (raw_x=0, raw_y=0). Convention partagee avec ScenePath_AddNamedNode.
Func ScenePath_IsNodeEmpty($iSceneType, $iNodeId)
    Return ($g_aScenePathNodeWorldX[$iSceneType][$iNodeId] = 0 _
            And $g_aScenePathNodeWorldY[$iSceneType][$iNodeId] = 0)
EndFunc

Func ScenePath_SetNodeName($iSceneType, $iNodeId, $sName)
    ScenePath_EnsureCapacity($iNodeId)
    $g_aScenePathNodeName[$iSceneType][$iNodeId] = String($sName)
EndFunc

Func ScenePath_GetNodeName($iSceneType, $iNodeId)
    If $iNodeId < 1 Or $iNodeId > ScenePath_GetCapacity() Then Return ""
    Return String($g_aScenePathNodeName[$iSceneType][$iNodeId])
EndFunc

; Ajoute un node dans le 1er slot libre de la scene (par convention "vide" =
; x=0 et y=0). Retourne l'ID assigne. Garantit la croissance de capacite si
; tous les slots existants sont occupes. Le label est optionnel : present, il
; sert a la fois pour l'export Au3 (forme nommee) et pour l'affichage F8.
Func ScenePath_AddNamedNode($iSceneType, $iX, $iY, $sName = "", $iNodeType = $SCENE_PATH_NODE_TYPE_INTEREST)
    Local $iCapacity = ScenePath_GetCapacity()
    For $i = 1 To $iCapacity
        If ScenePath_IsNodeEmpty($iSceneType, $i) Then
            ScenePath_SetNode($iSceneType, $i, $iX, $iY, $iNodeType)
            ScenePath_SetNodeName($iSceneType, $i, $sName)
            Return $i
        EndIf
    Next
    ; Aucun slot libre : on grandit, et on prend le 1er nouveau (= ancien capacity + 1).
    ScenePath_EnsureCapacity($iCapacity + 1)
    Local $iNewId = $iCapacity + 1
    ScenePath_SetNode($iSceneType, $iNewId, $iX, $iY, $iNodeType)
    ScenePath_SetNodeName($iSceneType, $iNewId, $sName)
    Return $iNewId
EndFunc

Func ScenePath_EnsureGraphsInitialized()
    If $g_bScenePathGraphsInitialized Then
        Return
    EndIf

    ; === STAFF_ROOM === ID assignes au runtime via AddNamedNode. L'ordre
    ; d'insertion fixe les IDs ; les variables globales nommees deviennent
    ; la seule source de verite pour les references depuis les cutscenes.
    ; Les waypoints intermediaires (PATH_11..19) n'ont pas de label car ils
    ; ne sont jamais references depuis les cutscenes : on capture juste leur
    ; ID dans des locales pour batir les liens.

     ; === STAFF_ROOM === (NodeEditor F8 export)
    ; Les nodes labelises requierent une declaration globale
    ;   Global $STAFF_ROOM_PATH_NODE_<LABEL> = 0
    ; hors de cette fonction. Les anonymes restent locaux.

    $STAFF_ROOM_PATH_NODE_SPAWN               = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 265, 103, "SPAWN")
    $STAFF_ROOM_PATH_NODE_REST_COUCH          = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 137, 131, "REST_COUCH")
    $STAFF_ROOM_PATH_NODE_REST_EXIT           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 142, 133, "REST_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR       = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 178, 131, "CORRECT_CHAIR")
    $STAFF_ROOM_PATH_NODE_CORRECT_EXIT        = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 182, 116, "CORRECT_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    ;$STAFF_ROOM_PATH_NODE_COMPUTER            = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 240, 97, "COMPUTER")
    $STAFF_ROOM_PATH_NODE_COMPUTER            = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 239, 92, "COMPUTER")
    $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT       = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 255, 100, "COMPUTER_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $STAFF_ROOM_PATH_NODE_COMPUTER_WAIT_CHAIR = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 248, 93, "COMPUTER_WAIT_CHAIR")
    $STAFF_ROOM_PATH_NODE_GO_TO_CLASS         = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 252, 111, "GO_TO_CLASS")
    $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT    = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 273, 103, "GO_TO_CLASS_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $STAFF_ROOM_PATH_NODE_COFFEE              = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 295, 121, "COFFEE")
    Local $iNode_13                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 241, 120, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_14                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 236, 153, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_15                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 204, 170, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_16                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 179, 185, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_17                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 137, 165, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_18                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 137, 147, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_19                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 123, 140, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_20                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 196, 103, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_21                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 227, 109, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)

    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $STAFF_ROOM_PATH_NODE_COFFEE)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $iNode_13)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $iNode_20)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $iNode_21)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_COUCH, $STAFF_ROOM_PATH_NODE_REST_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $iNode_19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $iNode_20)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT, $iNode_20)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER, $STAFF_ROOM_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $STAFF_ROOM_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $iNode_13)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $iNode_21)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $STAFF_ROOM_PATH_NODE_COFFEE)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $iNode_13)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $iNode_21)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COFFEE, $iNode_13)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_13, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_13, $iNode_21)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_14, $iNode_15)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_15, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_16, $iNode_17)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_17, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_18, $iNode_19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_20, $iNode_21)


    ; === HOME === (NodeEditor F8 export)
    ; Les nodes labelises requierent une declaration globale
    ;   Global $HOME_PATH_NODE_<LABEL> = 0
    ; hors de cette fonction. Les anonymes restent locaux.

    $HOME_PATH_NODE_SPAWN               = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 34, $HOME_RENDER_Y + 27, "SPAWN")
    $HOME_PATH_NODE_COMPUTER            = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 120, $HOME_RENDER_Y + 31, "COMPUTER")
    $HOME_PATH_NODE_COMPUTER_EXIT       = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 132, $HOME_RENDER_Y + 38, "COMPUTER_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_COMPUTER_WAIT_CHAIR = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 132, $HOME_RENDER_Y + 38, "COMPUTER_WAIT_CHAIR", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_REST_COUCH          = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 153, $HOME_RENDER_Y + 42, "REST_COUCH")
    $HOME_PATH_NODE_REST_EXIT           = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 148, $HOME_RENDER_Y + 49, "REST_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_CORRECT_CHAIR       = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 99, $HOME_RENDER_Y + 58, "CORRECT_CHAIR")
    $HOME_PATH_NODE_CORRECT_CHAIR_EXIT  = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 106, $HOME_RENDER_Y + 47, "CORRECT_CHAIR_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_ENTER_BED           = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 49, $HOME_RENDER_Y + 33, "ENTER_BED")
    $HOME_PATH_NODE_BED                 = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 66, $HOME_RENDER_Y + 20, "BED")
    $HOME_PATH_NODE_INTERRUPTEUR        = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 40, $HOME_RENDER_Y + 25, "INTERRUPTEUR")
    $HOME_PATH_NODE_SDB                 = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 68, $HOME_RENDER_Y + 74, "SDB")
    $HOME_PATH_NODE_BAIGNOIRE           = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 27, $HOME_RENDER_Y + 76, "BAIGNOIRE")
    Local $iNode_14                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 71, $HOME_RENDER_Y + 47, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_15                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 109, $HOME_RENDER_Y + 29, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_16                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 79, $HOME_RENDER_Y + 11, "")
    Local $iNode_18                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 87, $HOME_RENDER_Y + 54, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)

    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SPAWN, $HOME_PATH_NODE_ENTER_BED)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SPAWN, $HOME_PATH_NODE_INTERRUPTEUR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SPAWN, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER, $HOME_PATH_NODE_COMPUTER_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER, $HOME_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_REST_COUCH)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_REST_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_REST_COUCH, $HOME_PATH_NODE_REST_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $HOME_PATH_NODE_SDB)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT, $iNode_15)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, $HOME_PATH_NODE_BED)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, $HOME_PATH_NODE_INTERRUPTEUR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB, $HOME_PATH_NODE_BAIGNOIRE)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_14, $iNode_15)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_14, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_15, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_15, $iNode_18)

    ; Coords stockees en RELATIF a la classroom active : la coord world
    ; absolue est recomposee a la lecture via ScenePath_GetNodeWorldX/Y
    ; en ajoutant $g_tScene[$SCENE_ACTIVE_ROOM_X/Y]. Permet d'utiliser le
    ; meme jeu de nodes pour les 3 classrooms (room_1/2/3) du school.

    ; === SCHOOL === (NodeEditor F8 export)
    ; Les nodes labelises requierent une declaration globale
    ;   Global $SCHOOL_PATH_NODE_<LABEL> = 0
    ; hors de cette fonction. Les anonymes restent locaux.

    $SCHOOL_PATH_NODE_BACKBOARD     = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 102, 137, "BACKBOARD")
    $SCHOOL_PATH_NODE_DESKTOP       = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 110, 124, "DESKTOP")
    $SCHOOL_PATH_NODE_DOOR          = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 63, 91, "DOOR")
    $SCHOOL_PATH_NODE_ATTACK        = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 120, 131, "ATTACK")
    $SCHOOL_PATH_NODE_DOOR_EXT      = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 38, 64, "DOOR_EXT")
    $SCHOOL_PATH_NODE_JAMES_COULOIR = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, -60, 113, "JAMES_COULOIR")
    $SCHOOL_PATH_NODE_BONJOUR       = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 92, 101, "BONJOUR")
    Local $iNode_8                  = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 89, 105, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_9                  = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 109, 133, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_10                 = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 103, 107, "")
    Local $iNode_11                 = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 99, 117, "")

    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, $iNode_9)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DESKTOP, $iNode_9)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DESKTOP, $iNode_11)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR, $SCHOOL_PATH_NODE_DOOR_EXT)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR, $SCHOOL_PATH_NODE_BONJOUR)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, $iNode_9)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR_EXT, $SCHOOL_PATH_NODE_JAMES_COULOIR)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BONJOUR, $iNode_8)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BONJOUR, $iNode_10)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $iNode_8, $iNode_11)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $iNode_10, $iNode_11)


    $g_bScenePathGraphsInitialized = True
EndFunc

Func ScenePath_GetClosestNode($iSceneType, $iWorldX, $iWorldY)
    ScenePath_EnsureGraphsInitialized()

    Local $iCapacity = ScenePath_GetCapacity()
    Local $iBestNode = 0
    Local $fBestDistance = 9999999
    For $i = 1 To $iCapacity
        If ScenePath_IsNodeEmpty($iSceneType, $i) Then
            ContinueLoop
        EndIf
        Local $iNodeX = ScenePath_GetNodeWorldX($iSceneType, $i)
        Local $iNodeY = ScenePath_GetNodeWorldY($iSceneType, $i)
        Local $fDeltaX = $iNodeX - $iWorldX
        Local $fDeltaY = $iNodeY - $iWorldY
        Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))
        If $fDistance < $fBestDistance Then
            $fBestDistance = $fDistance
            $iBestNode = $i
        EndIf
    Next
    Return $iBestNode
EndFunc

Func ScenePath_BuildTeacherPathToNode($iSceneType, $iTargetNodeId)
    ScenePath_ClearCurrentPath()
    ScenePath_EnsureGraphsInitialized()

    Local $iCapacity = ScenePath_GetCapacity()
    If $iTargetNodeId < 1 Or $iTargetNodeId > $iCapacity Then
        Return False
    EndIf

    Local $iStartNodeId = ScenePath_GetClosestNode($iSceneType, $g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y])
    If $iStartNodeId = 0 Then
        Return False
    EndIf
    If $iStartNodeId = $iTargetNodeId Then
        ScenePath_AddCurrentPathPoint(ScenePath_GetNodeWorldX($iSceneType, $iTargetNodeId), ScenePath_GetNodeWorldY($iSceneType, $iTargetNodeId))
        Return True
    EndIf

    Local $aPrev[$iCapacity + 1]
    Local $aVisited[$iCapacity + 1]
    Local $aDistance[$iCapacity + 1]
    For $i = 1 To $iCapacity
        $aDistance[$i] = 9999999
    Next
    $aDistance[$iStartNodeId] = 0

    While True
        Local $iCurrentNode = 0
        Local $fCurrentDistance = 9999999
        For $i = 1 To $iCapacity
            If $aVisited[$i] Then
                ContinueLoop
            EndIf
            If $aDistance[$i] < $fCurrentDistance Then
                $fCurrentDistance = $aDistance[$i]
                $iCurrentNode = $i
            EndIf
        Next

        If $iCurrentNode = 0 Then
            ExitLoop
        EndIf

        $aVisited[$iCurrentNode] = 1
        If $iCurrentNode = $iTargetNodeId Then
            ExitLoop
        EndIf

        For $i = 1 To $iCapacity
            If $g_aScenePathLinks[$iSceneType][$iCurrentNode][$i] = 0 Or $aVisited[$i] Then
                ContinueLoop
            EndIf

            Local $fDeltaX = ScenePath_GetNodeWorldX($iSceneType, $i) - ScenePath_GetNodeWorldX($iSceneType, $iCurrentNode)
            Local $fDeltaY = ScenePath_GetNodeWorldY($iSceneType, $i) - ScenePath_GetNodeWorldY($iSceneType, $iCurrentNode)
            Local $fLinkDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))
            Local $fNewDistance = $aDistance[$iCurrentNode] + $fLinkDistance
            If $fNewDistance < $aDistance[$i] Then
                $aDistance[$i] = $fNewDistance
                $aPrev[$i] = $iCurrentNode
            EndIf
        Next
    WEnd

    If Not $aVisited[$iTargetNodeId] Then
        Return False
    EndIf

    Local $aNodePath[$iCapacity + 1]
    Local $iNodePathCount = 0
    Local $iTraceNode = $iTargetNodeId
    While $iTraceNode <> 0
        $aNodePath[$iNodePathCount] = $iTraceNode
        $iNodePathCount += 1
        If $iTraceNode = $iStartNodeId Then
            ExitLoop
        EndIf
        $iTraceNode = $aPrev[$iTraceNode]
    WEnd

    For $i = $iNodePathCount - 2 To 0 Step -1
        Local $iNodeId = $aNodePath[$i]
        ScenePath_AddCurrentPathPoint(ScenePath_GetNodeWorldX($iSceneType, $iNodeId), ScenePath_GetNodeWorldY($iSceneType, $iNodeId))
    Next
    Return ($g_iSceneMovePathCount > 0)
EndFunc

Func Teacher_FollowSceneMovePath()
    If $g_iSceneMovePathIndex >= $g_iSceneMovePathCount Then
        Return True
    EndIf

    Local $iTargetX = $g_aSceneMovePath[$g_iSceneMovePathIndex][0]
    Local $iTargetY = $g_aSceneMovePath[$g_iSceneMovePathIndex][1]
    $g_tScene[$SCENE_PROF_AUTO_TARGET_X] = $iTargetX
    $g_tScene[$SCENE_PROF_AUTO_TARGET_Y] = $iTargetY

    If Not Teacher_MoveTowardTarget($iTargetX, $iTargetY) Then
        Return False
    EndIf

    $g_iSceneMovePathIndex += 1
    Return ($g_iSceneMovePathIndex >= $g_iSceneMovePathCount)
EndFunc

Func ScenePath_GetHoveredNode($iSceneType)
    If Not NodeEditor_IsActive() Then
        Return 0
    EndIf

    ScenePath_EnsureGraphsInitialized()

    Local $iCapacity = ScenePath_GetCapacity()
    Local $iHoverRadius = Render_ScaledSize($SCENE_PATH_DEBUG_HOVER_RADIUS)
    Local $iBestNode = 0
    Local $fBestDistance = 9999999
    For $i = 1 To $iCapacity
        If ScenePath_IsNodeEmpty($iSceneType, $i) Then
            ContinueLoop
        EndIf

        Local $iScreenX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $i))
        Local $iScreenY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $i))
        Local $fDeltaX = $g_tEngine[$ENGINE_MOUSE_X] - $iScreenX
        Local $fDeltaY = $g_tEngine[$ENGINE_MOUSE_Y] - $iScreenY
        Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))
        If $fDistance <= $iHoverRadius And $fDistance < $fBestDistance Then
            $fBestDistance = $fDistance
            $iBestNode = $i
        EndIf
    Next

    Return $iBestNode
EndFunc

Func SceneZoneDebug_GetAssetName($iAsset)
    Switch $iAsset
        Case $ASSET_EARTH
            Return "ASSET_EARTH"
        Case $ASSET_HORLOGE
            Return "ASSET_HORLOGE"
        Case $ASSET_SALLE_PROF
            Return "ASSET_SALLE_PROF"
        Case $ASSET_CORBEILLE
            Return "ASSET_CORBEILLE"
        Case $ASSET_DOSSIER_METAL
            Return "ASSET_DOSSIER_METAL"
        Case $ASSET_DESK_ORDI
            Return "ASSET_DESK_ORDI"
        Case $ASSET_DECO_DISTRIBUTEUR
            Return "ASSET_DECO_DISTRIBUTEUR"
        Case $ASSET_MACHINE_CAFE
            Return "ASSET_MACHINE_CAFE"
        Case $ASSET_PAPER_1_FLIP
            Return "ASSET_PAPER_1_FLIP"
        Case $ASSET_DOSSIER_METAL_FLIP
            Return "ASSET_DOSSIER_METAL_FLIP"
        Case $ASSET_TABLEAU_LIEGE
            Return "ASSET_TABLEAU_LIEGE"
        Case $ASSET_CHAIR
            Return "ASSET_CHAIR"
        Case $ASSET_TABLE_REU
            Return "ASSET_TABLE_REU"
        Case $ASSET_BN
            Return "ASSET_BN"
        Case $ASSET_CHAISE_METAL_FLIP
            Return "ASSET_CHAISE_METAL_FLIP"
        Case $ASSET_CHAISE_METAL
            Return "ASSET_CHAISE_METAL"
        Case $ASSET_TABLE_2_FLIP
            Return "ASSET_TABLE_2_FLIP"
        Case $ASSET_PAPER_1
            Return "ASSET_PAPER_1"
        Case $ASSET_MUR_SALLE_PROF
            Return "ASSET_MUR_SALLE_PROF"
        Case $ASSET_ORDI
            Return "ASSET_ORDI"
        Case $ASSET_CHAISE_PROF
            Return "ASSET_CHAISE_PROF"
        Case $ASSET_CANAPE3_FLIP
            Return "ASSET_CANAPE3_FLIP"
        Case $ASSET_LOCKER_YELLOW
            Return "ASSET_LOCKER_YELLOW"
    EndSwitch

    Return "ASSET_" & String($iAsset)
EndFunc

Func SceneZoneDebug_TryPickAsset($iAsset, $iWorldX, $iWorldY, ByRef $iPickedAsset, ByRef $sPickedName, ByRef $iPickedWorldX, ByRef $iPickedWorldY)
    If Not Render_IsPointOverWorldAssetOpaque($iAsset, $iWorldX, $iWorldY, $g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
        Return False
    EndIf

    $iPickedAsset = $iAsset
    $sPickedName = SceneZoneDebug_GetAssetName($iAsset)
    $iPickedWorldX = $iWorldX
    $iPickedWorldY = $iWorldY
    Return True
EndFunc

Func SceneZoneDebug_GetHoveredAsset(ByRef $sPickedName, ByRef $iPickedWorldX, ByRef $iPickedWorldY)
    $sPickedName = ""
    $iPickedWorldX = 0
    $iPickedWorldY = 0
    If Render_IsPointOverTeacherOpaque($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
        $sPickedName = "JAMES"
        $iPickedWorldX = $g_tScene[$SCENE_PROF_X]
        $iPickedWorldY = $g_tScene[$SCENE_PROF_Y]
        Return -2000
    EndIf

    If Not Scene_IsStaffRoom() Then
        Return -1
    EndIf

    Local $iPickedAsset = -1

    ; Reverse visual order so the topmost clicked sprite wins.
    If SceneZoneDebug_TryPickAsset($ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 189, $STAFF_ROOM_RENDER_Y + 64, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_PAPER_1_FLIP, $STAFF_ROOM_RENDER_X + 132, $STAFF_ROOM_RENDER_Y + 17, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_TABLE_2_FLIP, $STAFF_ROOM_RENDER_X + 187, $STAFF_ROOM_RENDER_Y + 74, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_METAL, $STAFF_ROOM_RENDER_X + 77, $STAFF_ROOM_RENDER_Y + 103, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 106, $STAFF_ROOM_RENDER_Y + 103, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 134, $STAFF_ROOM_RENDER_Y + 89, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_BN, $STAFF_ROOM_RENDER_X + 125, $STAFF_ROOM_RENDER_Y + 56, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_TABLE_REU, $STAFF_ROOM_RENDER_X + 76, $STAFF_ROOM_RENDER_Y + 65, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 93, $STAFF_ROOM_RENDER_Y + 65, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 6, $STAFF_ROOM_RENDER_Y + 74, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 22, $STAFF_ROOM_RENDER_Y + 76, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 70, $STAFF_ROOM_RENDER_Y + 43, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_TABLEAU_LIEGE, $STAFF_ROOM_RENDER_X + 84, $STAFF_ROOM_RENDER_Y + 30, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 108, $STAFF_ROOM_RENDER_Y + 22, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 118, $STAFF_ROOM_RENDER_Y + 18, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_MACHINE_CAFE, $STAFF_ROOM_RENDER_X + 226, $STAFF_ROOM_RENDER_Y + 45, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DECO_DISTRIBUTEUR, $STAFF_ROOM_RENDER_X + 212, $STAFF_ROOM_RENDER_Y + 37, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DESK_ORDI, $STAFF_ROOM_RENDER_X + 161, $STAFF_ROOM_RENDER_Y + 18, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL, $STAFF_ROOM_RENDER_X + 158, $STAFF_ROOM_RENDER_Y + 9, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CORBEILLE, $STAFF_ROOM_RENDER_X + 151, $STAFF_ROOM_RENDER_Y + 23, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_HORLOGE, $STAFF_ROOM_RENDER_X + 215, $STAFF_ROOM_RENDER_Y + 90, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_EARTH, $STAFF_ROOM_RENDER_X + 0, $STAFF_ROOM_RENDER_Y - 6, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_ORDI, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_PROF, $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X, $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CANAPE3_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_LOCKER_YELLOW, $STAFF_ROOM_RENDER_X + 31, $STAFF_ROOM_RENDER_Y + 61, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_MUR_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y + 49, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset

    Return -1
EndFunc

Func SceneZoneDebug_SelectHoveredAsset()
    Local $sPickedName = ""
    Local $iPickedWorldX = 0
    Local $iPickedWorldY = 0
    Local $iPickedAsset = SceneZoneDebug_GetHoveredAsset($sPickedName, $iPickedWorldX, $iPickedWorldY)
    If $iPickedAsset = -1 Then
        Return False
    EndIf

    $g_iSceneZoneDebugSelectedAsset = $iPickedAsset
    $g_sSceneZoneDebugSelectedAssetName = $sPickedName
    $g_iSceneZoneDebugSelectedAssetWorldX = $iPickedWorldX
    $g_iSceneZoneDebugSelectedAssetWorldY = $iPickedWorldY
    $g_iSceneZoneDebugPointCount = 0
    ConsoleWrite($g_sSceneZoneDebugSelectedAssetName & " selected" & @CRLF)
    Return True
EndFunc

Func SceneZoneDebug_CommitCurrentPoint()
    If Not $g_bSceneZoneDebugEnabled Or $g_iSceneZoneDebugSelectedAsset = -1 Then
        Return False
    EndIf

    Local $iCursorX = $g_iSceneZoneDebugCursorX
    Local $iCursorY = $g_iSceneZoneDebugCursorY
    If $g_iSceneZoneDebugPointCount < 1 Then
        $g_iSceneZoneDebugPoint1X = $iCursorX
        $g_iSceneZoneDebugPoint1Y = $iCursorY
        $g_iSceneZoneDebugPointCount = 1
        SceneZoneDebug_LogCurrentSelection()
        Return True
    EndIf

    If $g_iSceneZoneDebugPointCount = 1 Then
        Local $iLeftX = $g_iSceneZoneDebugPoint1X
        Local $iLeftY = $g_iSceneZoneDebugPoint1Y
        Local $iRightX = $iCursorX
        Local $iRightY = $iCursorY
        If $iRightX < $iLeftX Then
            Local $iTmp = $iLeftX
            $iLeftX = $iRightX
            $iRightX = $iTmp
            $iTmp = $iLeftY
            $iLeftY = $iRightY
            $iRightY = $iTmp
        EndIf

        $g_iSceneZoneDebugPoint1X = $iLeftX
        $g_iSceneZoneDebugPoint1Y = $iLeftY
        $g_iSceneZoneDebugPoint2X = $iRightX
        $g_iSceneZoneDebugPoint2Y = $iRightY
        $g_iSceneZoneDebugPointCount = 2
        SceneZoneDebug_LogCurrentSelection()
        Return True
    EndIf

    $g_iSceneZoneDebugPoint1X = $iCursorX
    $g_iSceneZoneDebugPoint1Y = $iCursorY
    $g_iSceneZoneDebugPointCount = 1
    SceneZoneDebug_LogCurrentSelection()
    Return True
EndFunc

Func SceneZoneDebug_GetDiamondVertices($iLeftX, $iLeftY, $iRightX, $iRightY, ByRef $iTopX, ByRef $iTopY, ByRef $iBottomX, ByRef $iBottomY)
    Local $fTopX = (($iLeftX + $iRightX) / 2) + ($iLeftY - $iRightY)
    Local $fTopY = (($iLeftY + $iRightY) / 2) - (($iRightX - $iLeftX) / 4)
    Local $fBottomX = (($iLeftX + $iRightX) / 2) - ($iLeftY - $iRightY)
    Local $fBottomY = (($iLeftY + $iRightY) / 2) + (($iRightX - $iLeftX) / 4)

    $iTopX = Int($fTopX + 0.5)
    $iTopY = Int($fTopY + 0.5)
    $iBottomX = Int($fBottomX + 0.5)
    $iBottomY = Int($fBottomY + 0.5)
EndFunc

Func SceneZoneDebug_LogCurrentSelection()
    If $g_sSceneZoneDebugSelectedAssetName = "" Or $g_iSceneZoneDebugPointCount < 1 Then
        Return
    EndIf

    If $g_iSceneZoneDebugPointCount = 1 Then
        ConsoleWrite($g_sSceneZoneDebugSelectedAssetName & " point 1: " & _
                ($g_iSceneZoneDebugPoint1X - $g_iSceneZoneDebugSelectedAssetWorldX) & ", " & _
                ($g_iSceneZoneDebugPoint1Y - $g_iSceneZoneDebugSelectedAssetWorldY) & @CRLF)
        Return
    EndIf

    ConsoleWrite($g_sSceneZoneDebugSelectedAssetName & " : " & _
            ($g_iSceneZoneDebugPoint1X - $g_iSceneZoneDebugSelectedAssetWorldX) & ", " & _
            ($g_iSceneZoneDebugPoint1Y - $g_iSceneZoneDebugSelectedAssetWorldY) & ", " & _
            ($g_iSceneZoneDebugPoint2X - $g_iSceneZoneDebugSelectedAssetWorldX) & ", " & _
            ($g_iSceneZoneDebugPoint2Y - $g_iSceneZoneDebugSelectedAssetWorldY) & @CRLF)
EndFunc

Func Teacher_UpdateSpecialAnimation()
    If TeacherCutscene_IsActive() Then
        TeacherCutscene_Update()
        Return True
    EndIf
    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE Then
        Return False
    EndIf

    Switch $g_iTeacherSpecialAnim
        Case $TEACHER_SPECIAL_ANIM_DRINK
            Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
            Local $iDrinkAnim = Teacher_GetDrinkAnimation()
            Local $iFrameCount = Teacher_GetAnimationFrameCount($iDrinkAnim)
            If $iFrameCount < 1 Then
                $iFrameCount = 1
            EndIf
            Local $iFrame = 0
            Local $iPreHoldMs = 0
            Local $iParticlesStartMs = 0

            If $iFrameCount > 1 Then
                $iParticlesStartMs += Teacher_GetDrinkFrameDurationMs($iDrinkAnim, 0)
            EndIf
            If $iFrameCount > 2 Then
                $iParticlesStartMs += Teacher_GetDrinkFrameDurationMs($iDrinkAnim, 1)
            EndIf

            For $i = 0 To $iFrameCount - 1
                Local $iFrameEndMs = $iPreHoldMs + Teacher_GetDrinkFrameDurationMs($iDrinkAnim, $i)
                If $iElapsedMs < $iFrameEndMs Then
                    $iFrame = $i
                    ExitLoop
                EndIf
                $iPreHoldMs = $iFrameEndMs
                $iFrame = $i
            Next

            $g_tScene[$SCENE_PROF_ANIM] = $iDrinkAnim
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame

            If Not $g_bTeacherSpecialImpactTriggered And $iElapsedMs >= $iParticlesStartMs Then
                Scene_AdjustProfHp(Teacher_GetDrinkHealAmount($iDrinkAnim))
                $g_bTeacherSpecialImpactTriggered = True
            EndIf

            If $iElapsedMs >= Teacher_GetDrinkAnimationTotalDurationMs($iDrinkAnim) Then
                Teacher_StopSpecialAnimation()
            EndIf
            Return True

        Case $TEACHER_SPECIAL_ANIM_PILL
            Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
            Local $iFrame = 0
            If $iElapsedMs >= ($JAMES_PILL_ANIM_FRAME_MS * 2) Then
                $iFrame = 2
            ElseIf $iElapsedMs >= $JAMES_PILL_ANIM_FRAME_MS Then
                $iFrame = 1
            EndIf

            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_TWINOID
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame

            ; Jet de la pilule en l'air (depart du projectile) : whoosh court.
            If Not $g_bTeacherSpecialThrowSoundTriggered And $iElapsedMs >= ($JAMES_PILL_ANIM_FRAME_MS * 2) Then
                Sound_PlaySfx("assets/sounds/sfx/45__SFX_windShort.wav")
                $g_bTeacherSpecialThrowSoundTriggered = True
            EndIf

            If Not $g_bTeacherSpecialImpactTriggered And $iElapsedMs >= (($JAMES_PILL_ANIM_FRAME_MS * 2) + $JAMES_PILL_FRAME_HOLD_MS) Then
                Local $iBurstX = 0
                Local $iBurstY = 0
                If Teacher_GetPillBurstScreenPoint($iBurstX, $iBurstY) Then
                    Particles_SpawnBurst($iBurstX, $iBurstY, $JAMES_GLOW_COLOR_RGB)
                EndIf
                Shockwaves_SpawnPillGroundWave($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y])
                Sound_PlaySfx("assets/sounds/sfx/103__SFX_explosion03.wav")
                $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = Not $g_tScene[$SCENE_PROF_GLOW_ACTIVE]
                $g_iTeacherTwinoidUsedActions = 0
                Teacher_ShowTwinoidFloatingText()
                $g_bTeacherSpecialImpactTriggered = True
            EndIf

            If $iElapsedMs >= (($JAMES_PILL_ANIM_FRAME_MS * 2) + $JAMES_PILL_FRAME_HOLD_MS) Then
                Teacher_StopSpecialAnimation()
            EndIf
            Return True

        Case $TEACHER_SPECIAL_ANIM_SPONGE
            Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
            Local $iFrame = Int($iElapsedMs / $JAMES_SPONGE_THROW_FRAME_MS)
            If $iFrame > 3 Then
                $iFrame = 3
            EndIf

            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_FINGER
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame

            ; Jet de l'eponge (depart du projectile, fin des frames de lancer) : whoosh long.
            If Not $g_bTeacherSpecialThrowSoundTriggered And $iElapsedMs >= (3 * $JAMES_SPONGE_THROW_FRAME_MS) Then
                Sound_PlaySfx("assets/sounds/sfx/93__SFX_windLong.wav")
                $g_bTeacherSpecialThrowSoundTriggered = True
            EndIf

            If Not $g_bTeacherSpecialImpactTriggered And $iElapsedMs >= ((3 * $JAMES_SPONGE_THROW_FRAME_MS) + $JAMES_SPONGE_TO_TARGET_MS) Then
                Local $iImpactX = 0
                Local $iImpactY = 0
                If Student_GetHeadScreenPoint($g_iTeacherSpecialTargetStudent, $iImpactX, $iImpactY) Then
                    Particles_SpawnBurst($iImpactX, $iImpactY)
                EndIf
                Student_ApplySpongeEffect($g_iTeacherSpecialTargetStudent)
                $g_bTeacherSpecialImpactTriggered = True
            EndIf

            If $iElapsedMs >= ((3 * $JAMES_SPONGE_THROW_FRAME_MS) + $JAMES_SPONGE_TO_TARGET_MS + $JAMES_SPONGE_RETURN_MS) Then
                Teacher_StopSpecialAnimation()
            EndIf
            Return True

    EndSwitch

    Return False
EndFunc

Func Teacher_GetDrinkHealAmount($iAnim)
    Switch $iAnim
        Case $JAMES_ANIM_DRINK_BOTTLE
            Return Items_GetDrinkHealAmountByDrinkType($PROF_DRINK_TYPE_BOTTLE)
        Case $JAMES_ANIM_DRINK_JERRICAN
            Return Items_GetDrinkHealAmountByDrinkType($PROF_DRINK_TYPE_JERRICAN)
        Case Else
            Return Items_GetDrinkHealAmountByDrinkType($PROF_DRINK_TYPE_GLASS)
    EndSwitch
EndFunc

Func Teacher_GetDrinkFrameDurationMs($iAnim, $iFrame)
    Switch $iAnim
        Case $JAMES_ANIM_DRINK_GLASS
            Local $aGlassDurations[4] = [250, 250, 1000, 250]
            If $iFrame >= 0 And $iFrame < UBound($aGlassDurations) Then
                Return $aGlassDurations[$iFrame]
            EndIf

        Case $JAMES_ANIM_DRINK_BOTTLE
            Local $aBottleDurations[3] = [500, 500, 1500]
            If $iFrame >= 0 And $iFrame < UBound($aBottleDurations) Then
                Return $aBottleDurations[$iFrame]
            EndIf

        Case $JAMES_ANIM_DRINK_JERRICAN
            Local $aJerricanDurations[5] = [250, 250, 1000, 250, 500]
            If $iFrame >= 0 And $iFrame < UBound($aJerricanDurations) Then
                Return $aJerricanDurations[$iFrame]
            EndIf
    EndSwitch

    Return 250
EndFunc

Func Teacher_GetDrinkAnimationTotalDurationMs($iAnim)
    Local $iFrameCount = Teacher_GetAnimationFrameCount($iAnim)
    If $iFrameCount < 1 Then
        Return 0
    EndIf

    Local $iTotalMs = 0
    For $i = 0 To $iFrameCount - 1
        $iTotalMs += Teacher_GetDrinkFrameDurationMs($iAnim, $i)
    Next
    Return $iTotalMs
EndFunc

Func Teacher_GetDrinkParticlePathPoints(ByRef $iFeetX, ByRef $iFeetY, ByRef $iHeadX, ByRef $iHeadY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    Local $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)

    $iFeetX = $iDstX + Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    $iFeetY = $iDstY + Render_ScaledSize($JAMES_FRAME_HEIGHT) - Render_ScaledOffset(4)
    $iHeadX = $iFeetX
    $iHeadY = $iDstY + Render_ScaledOffset(7)
    Return True
EndFunc

Func Teacher_SetAnimation($iAnim)
    If $g_tScene[$SCENE_PROF_ANIM] = $iAnim Then
        Return
    EndIf

    $g_tScene[$SCENE_PROF_ANIM] = $iAnim
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
EndFunc

Func Teacher_UpdateAnimationFrame()
    ; Frame fige par une cinematique (TCS_JUMP_NODE / TCS_ANIM_ONCE) : on ne fait
    ; pas avancer le frame courant (le step le pilote lui-meme si besoin).
    If $g_bTeacherCutsceneAnimFrozen Then
        Return
    EndIf

    Local $iFrameCount = Teacher_GetAnimationFrameCount($g_tScene[$SCENE_PROF_ANIM])
    If $iFrameCount <= 1 Then
        $g_tScene[$SCENE_PROF_FRAME] = 0
        Return
    EndIf

    Local $iFrameMs = 120
    If $g_iTeacherCutsceneAnimFrameMs > 0 Then
        $iFrameMs = $g_iTeacherCutsceneAnimFrameMs
    EndIf

    If TimerDiff($g_tScene[$SCENE_PROF_ANIM_TIMER]) < $iFrameMs Then
        Return
    EndIf

    $g_tScene[$SCENE_PROF_FRAME] = Mod($g_tScene[$SCENE_PROF_FRAME] + 1, $iFrameCount)
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
EndFunc

Func Teacher_GetAnimationFrameCount($iAnim)
    If $iAnim < 0 Or $iAnim >= UBound($g_aJamesFrameCounts) Then
        Return 1
    EndIf
    Return $g_aJamesFrameCounts[$iAnim]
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

    $g_tCamera[$CAMERA_TARGET_X] = $iBaseTargetX + $g_tCamera[$CAMERA_MANUAL_OFFSET_X]
    $g_tCamera[$CAMERA_TARGET_Y] = $iBaseTargetY + $g_tCamera[$CAMERA_MANUAL_OFFSET_Y]

    $g_tCamera[$CAMERA_X] += ($g_tCamera[$CAMERA_TARGET_X] - $g_tCamera[$CAMERA_X]) * 0.11
    $g_tCamera[$CAMERA_Y] += ($g_tCamera[$CAMERA_TARGET_Y] - $g_tCamera[$CAMERA_Y]) * 0.11

    If $g_tCamera[$CAMERA_X] < 0 Then
        $g_tCamera[$CAMERA_X] = 0
    EndIf
    If $g_tCamera[$CAMERA_Y] < 0 Then
        $g_tCamera[$CAMERA_Y] = 0
    EndIf
    If $g_tCamera[$CAMERA_X] > $iMaxCameraX Then
        $g_tCamera[$CAMERA_X] = $iMaxCameraX
    EndIf
    If $g_tCamera[$CAMERA_Y] > $iMaxCameraY Then
        $g_tCamera[$CAMERA_Y] = $iMaxCameraY
    EndIf
EndFunc

Func Render_Frame()
    RenderOutGameUi_UpdateLayout()
    Local Static $bLastFpsWatchdogActive = False
    ; Les ecrans plein ecran (chez soi, choix de skill, bilan) recouvrent toute
    ; l'UI hors-jeu sans toucher sa cle de cache : on l'invalide tant qu'ils sont
    ; affiches pour forcer un redraw complet au retour dans la scene (sinon seule
    ; la zone de jeu est redessinee et l'overlay reste visible) (issue #347).
    If ChezSoi_IsActive() Or SkillChoice_IsActive() Or MissionEnd_IsActive() Or GrandesVacances_IsActive() Then
        RenderOutGameUi_RequestRedraw()
    EndIf
    If GrandesVacances_IsActive() Then
        ; Ecran statique : deux panneaux papier en cache plein ecran (issue #391).
        ; Le bandeau superieur est dessine a part comme pour Chez soi / le bilan.
        GrandesVacances_Render()
        RenderOutGameUi_DrawTopBarCached()
        Render_DrawFpsWatchdog()
        $bLastFpsWatchdogActive = $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE]
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If ChezSoi_IsActive() Then
        ; Ecran statique : home read-only + liste des deblocages (issue #249).
        ; Le bandeau est dessine dans la page defilante par ChezSoi_Render.
        ChezSoi_Render()
        ; Popup d'experience au survol, dessinee hors cache par-dessus l'ecran
        ; (le cache plein ecran est re-blitte chaque frame) (issue #383).
        ChezSoi_DrawXpPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Popup nom + description au survol d'une competence debloquee (issue #387),
        ; egalement hors cache plein ecran.
        ChezSoi_DrawSkillPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawFpsWatchdog()
        $bLastFpsWatchdogActive = $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE]
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If SkillChoice_IsActive() Then
        ; Ecran statique : meme strategie de couche en cache que le bilan.
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_SKILL_CHOICE, SkillChoice_BuildCacheKey(), True)
        RenderOutGameUi_DrawTopBarCached()
        Render_DrawFpsWatchdog()
        $bLastFpsWatchdogActive = $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE]
        Render_Present()
        Show_Fps()
        Return
    EndIf
    If MissionEnd_IsActive() Then
        ; Ecran statique : pre-compose dans une couche en cache (blit SourceCopy)
        ; au lieu de re-tiler fond/papier et re-creer fonts/brushes a chaque frame.
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_MISSION_END, MissionEnd_BuildCacheKey(), True)
        ; Le bandeau du haut est dessine avant les popups pour qu'elles s'affichent
        ; par dessus lui (issue #419).
        RenderOutGameUi_DrawTopBarCached()
        ; Popup d'experience au survol, dessinee hors cache par-dessus le bilan
        ; (le calque est blit a chaque frame, le survol se rafraichit donc seul) (issue #349).
        MissionEnd_DrawXpPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawFpsWatchdog()
        $bLastFpsWatchdogActive = $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE]
        Render_Present()
        Show_Fps()
        Return
    EndIf
    Perf_Begin($PERF_SECTION_OUTUI)
    Local $bCanClearOnlyGameView = Not Mission_ShouldChooseOffer()
    Local $bRedrawOutGameUi = (Not $bCanClearOnlyGameView) Or RenderOutGameUi_ShouldRedraw()
    If $bRedrawOutGameUi Then
        _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_LOGICAL_GFX], $BG_COLOR)
        RenderOutGameUi_Draw(True)
    Else
        RenderOutGameUi_ClearGameViewRect()
    EndIf
    Perf_End($PERF_SECTION_OUTUI)
    RenderOutGameUi_DrawGameView()
    ; Boutons de volume Musique / Sons, dessines APRES le blit de la game view
    ; pour rester visibles en bas a droite de la zone de jeu (issue #323).
    RenderOutGameUi_DrawVolumeButtons($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawFpsWatchdog()
    $bLastFpsWatchdogActive = $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE]
    Perf_Begin($PERF_SECTION_PRESENT)
    Render_Present()
    Perf_End($PERF_SECTION_PRESENT)
    Show_Fps()
EndFunc

Func Render_DrawFpsWatchdog()
    If Not $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE] Then
        Return
    EndIf

    Local $iScale = 5
    Local $iTextWidth = Render_MeasureBitmapFontTextWidth($FPS_WATCHDOG_TEXT, $iScale)
    Local $iX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTextWidth - 8
    Local $iY = 8
    If $iX < 0 Then
        $iX = 0
    EndIf

    Render_DrawBitmapFontTextToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $FPS_WATCHDOG_TEXT, $iX, $iY, $iScale, -1, $FPS_WATCHDOG_COLOR)
EndFunc

Func Show_Fps()
    Local Static $lastFps = Null
    Local Static $sLastPerfSummary = ""
    Local $sPerfSummary = Perf_GetSummary()
    If $g_tEngine[$ENGINE_LAST_FPS] <> $lastFps Or $sPerfSummary <> $sLastPerfSummary Then
        $lastFps = $g_tEngine[$ENGINE_LAST_FPS]
        $sLastPerfSummary = $sPerfSummary
        Local $sTitle = $GAME_TITLE & " " & $g_tEngine[$ENGINE_LAST_FPS] & "fps"
        If $sPerfSummary <> "" Then
            $sTitle &= " | " & $sPerfSummary
        EndIf
        WinSetTitle($g_tEngine[$ENGINE_GUI], "", $sTitle)
    EndIf
EndFunc

Func Render_DrawScenePathDebug($hGraphics)
    If Not NodeEditor_IsActive() Or $hGraphics = 0 Then
        Return
    EndIf

    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    ScenePath_EnsureGraphsInitialized()

    Local $iCapacity = ScenePath_GetCapacity()
    Local $iHoveredNode = ScenePath_GetHoveredNode($iSceneType)
    Local $hLinkPen = _GDIPlus_PenCreate($SCENE_PATH_DEBUG_LINK_COLOR, 1)
    If $hLinkPen <> 0 And $iHoveredNode > 0 Then
        Local $iHoveredScreenX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $iHoveredNode))
        Local $iHoveredScreenY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $iHoveredNode))
        For $i = 1 To $iCapacity
            If $g_aScenePathLinks[$iSceneType][$iHoveredNode][$i] = 0 Then
                ContinueLoop
            EndIf
            Local $iLinkedScreenX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $i))
            Local $iLinkedScreenY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $i))
            _GDIPlus_GraphicsDrawLine($hGraphics, $iHoveredScreenX, $iHoveredScreenY, $iLinkedScreenX, $iLinkedScreenY, $hLinkPen)
        Next
    EndIf
    If $hLinkPen <> 0 Then
        _GDIPlus_PenDispose($hLinkPen)
    EndIf

    Local $iNodeSize = Render_ScaledSize($SCENE_PATH_DEBUG_NODE_SIZE)
    If $iNodeSize < 4 Then
        $iNodeSize = 4
    EndIf
    Local $iNodeRadius = Int($iNodeSize / 2)
    Local $iHoveredSize = $iNodeSize + Render_ScaledSize(2)
    Local $iHoveredRadius = Int($iHoveredSize / 2)

    For $i = 1 To $iCapacity
        If ScenePath_IsNodeEmpty($iSceneType, $i) Then
            ContinueLoop
        EndIf

        Local $iColor = $SCENE_PATH_DEBUG_IMPORTANT_COLOR
        Switch $g_aScenePathNodeType[$iSceneType][$i]
            Case $SCENE_PATH_NODE_TYPE_WAYPOINT
                $iColor = $SCENE_PATH_DEBUG_INTERMEDIATE_COLOR
            Case $SCENE_PATH_NODE_TYPE_EXIT
                $iColor = $SCENE_PATH_DEBUG_EXIT_COLOR
        EndSwitch

        Local $hBrush = Render_CreateSolidBrush($iColor)
        If $hBrush = 0 Then
            ContinueLoop
        EndIf

        Local $iScreenX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $i))
        Local $iScreenY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $i))
        Local $iDrawRadius = $iNodeRadius
        Local $iDrawSize = $iNodeSize
        If $i = $iHoveredNode Then
            $iDrawRadius = $iHoveredRadius
            $iDrawSize = $iHoveredSize
        EndIf
        _GDIPlus_GraphicsFillEllipse($hGraphics, $iScreenX - $iDrawRadius, $iScreenY - $iDrawRadius, $iDrawSize, $iDrawSize, $hBrush)
        _GDIPlus_BrushDispose($hBrush)

        Local $sNodeId = String($i)
        Local $aLabelMeasure = Render_MeasureSmallText($hGraphics, $sNodeId, 1)
        If IsArray($aLabelMeasure) Then
            Local $iLabelX = $iScreenX - Int($aLabelMeasure[0] / 2)
            Local $iLabelY = $iScreenY - $iDrawRadius - $aLabelMeasure[1] - Render_ScaledOffset(2)
            Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sNodeId, $iLabelX, $iLabelY, 1, 0xFFFFFFFF, 0xFF000000)
        EndIf
    Next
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
    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sDebugLabel, $iCursorScreenX + Render_ScaledOffset(0), $iCursorScreenY + Render_ScaledOffset(10), 1, 0xFFFFFFFF, 0xFF000000)
EndFunc

Func Render_DrawScene()
    Perf_Begin($PERF_SECTION_STATIC)
    Render_DrawStaticScene()
    Perf_End($PERF_SECTION_STATIC)
    Render_DrawShockwaves()

    If Scene_IsSchool() Then
        ; Bus d'ambiance dans la rue (issue #309) : dessine par-dessus le decor
        ; exterieur fige (donc devant l'abri), avant les entites de la classe.
        Bus_DrawToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Perf_Begin($PERF_SECTION_CLASSROOM)
        Render_DrawDepthSortedClassroom()
        Perf_End($PERF_SECTION_CLASSROOM)
        Perf_Begin($PERF_SECTION_FOREGROUND)
        If $g_hSchoolForegroundBitmap <> 0 Then
            _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hSchoolForegroundBitmap, 0, 0)
        Else
            Render_DrawRoomsForegroundToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) + 2)
        EndIf
        Perf_End($PERF_SECTION_FOREGROUND)
        Render_DrawOutUiHoveredStudentArrowToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawParticles()
        Render_DrawTeacherHpChanges()
        Render_DrawTeacherTapTexts()
        Render_DrawStudentLossIcons()
        Render_DrawStudentGradeFloats()
        Render_DrawGridSelection()
        Render_DrawScenePathDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        Return
    EndIf

    If Scene_IsHome() Then
        Render_DrawHomeInteractiveGlows($g_tEngine[$ENGINE_LOGICAL_GFX])
        ; Le groupe mur SDB n'est plus dans la couche statique : il se dessine
        ; toujours apres les elements de la piece principale (glows compris),
        ; avant ou apres James selon sa position.
        If Not Render_ShouldDrawHomeSdbWallInFrontOfTeacher() Then
            Render_DrawHomeSdbWallToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        EndIf
        Render_DrawTeacher()
        Render_DrawHomeFrontLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawParticles()
        Render_DrawTeacherHpChanges()
        Render_DrawTeacherTapTexts()
        Render_DrawRoomChrono()
        HomeDecoMenu_Render($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawScenePathDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        Return
    EndIf

    Render_DrawStaffRoomMeetingLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], False)
    Render_DrawStaffRoomInteractiveGlows($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawTeacher()
    Render_DrawStaffRoomMeetingLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], True)
    Render_DrawStaffRoomFrontLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawMeetingDepthDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawParticles()
    Render_DrawTeacherHpChanges()
    Render_DrawTeacherTapTexts()
    Render_DrawRoomChrono()
    Render_DrawScenePathDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Teacher_GetSpongeAnimationProgress()
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_SPONGE Then
        Return -1
    EndIf

    Local $iStartMs = 3 * $JAMES_SPONGE_THROW_FRAME_MS
    Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
    If $iElapsedMs < $iStartMs Then
        Return -1
    EndIf

    Return ($iElapsedMs - $iStartMs)
EndFunc

Func Render_DrawStateArrow($iX, $iY, $bPositive)
    If $g_aAssets[$ASSET_ETATS] = 0 Then
        Return
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($ASSET_ETATS)
    Local $iSheetHeight = Render_GetAssetHeight($ASSET_ETATS)
    Local $iSpriteWidth = Int($iSheetWidth / 2)
    Local $iSrcX = 0

    If $bPositive Then
        $iSrcX = $iSpriteWidth
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$ASSET_ETATS], $iSrcX, 0, $iSpriteWidth, $iSheetHeight, $iX, $iY, $iSpriteWidth, $iSheetHeight)
EndFunc

Func Render_DrawGridSelection()
    If $g_tScene[$SCENE_SELECTION_MODE] = 1 Then
        If Hud_IsSwapActionSelected() Then
            For $i = 0 To UBound($g_aTables) - 1
                If $g_aTables[$i][$TABLE_OCCUPANT] >= 0 Then
                    ContinueLoop
                EndIf
                Render_DrawEmptySeatGhost($i)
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

    Local $iSrcX = 0
    If Scene_IsEmptySeatHovered($iTableIndex) Then
        $iSrcX = $iFrameWidth
    EndIf

    Local $iWidth = Render_ScaledSize($iFrameWidth)
    Local $iHeight = Render_ScaledSize($iSheetHeight)
    Local $iDrawX = $iScreenX + Int((Render_ScaledOffset(12) - $iWidth) / 2)
    Local $iDrawY = $iScreenY + Render_ScaledOffset(-2)
    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$ASSET_STUDENT_GHOST], _
            $iSrcX, 0, $iFrameWidth, $iSheetHeight, $iDrawX, $iDrawY, $iWidth, $iHeight)
EndFunc

Func Scene_IsEmptySeatHovered($iTableIndex)
    Return Scene_IsPointInsideEmptySeatGhost($iTableIndex, $g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
EndFunc

Func Scene_IsPointInsideEmptySeatGhost($iTableIndex, $iMouseX, $iMouseY)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return False
    EndIf

    If $g_aAssets[$ASSET_STUDENT_GHOST] = 0 Then
        Return False
    EndIf

    Local $iX = Scene_GetTableWorldX($iTableIndex) + 11
    Local $iY = Scene_GetTableWorldY($iTableIndex) - 12
    Local $iScreenX = Render_WorldToScreenX($iX)
    Local $iScreenY = Render_WorldToScreenY($iY)
    Local $iFrameWidth = Int(Render_GetAssetWidth($ASSET_STUDENT_GHOST) / 2)
    Local $iWidth = Render_ScaledSize($iFrameWidth)
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_STUDENT_GHOST))
    If $iWidth < 1 Or $iHeight < 1 Then
        Return False
    EndIf

    Local $iDrawX = $iScreenX + Int((Render_ScaledOffset(12) - $iWidth) / 2)
    Local $iDrawY = $iScreenY + Render_ScaledOffset(-2)

    Return ($iMouseX >= $iDrawX And _
            $iMouseX < ($iDrawX + $iWidth) And _
            $iMouseY >= $iDrawY And _
            $iMouseY < ($iDrawY + $iHeight))
EndFunc

Func Scene_GetHoveredEmptySeatTableIndex($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aTables) - 1
        If $g_aTables[$i][$TABLE_OCCUPANT] >= 0 Then
            ContinueLoop
        EndIf
        If Scene_IsPointInsideEmptySeatGhost($i, $iMouseX, $iMouseY) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Scene_ColumnHasStudent($iCol)
    For $i = 0 To UBound($g_aStudents) - 1
        If $g_aStudents[$i][$STUDENT_COL] = $iCol Then
            Return True
        EndIf
    Next

    Return False
EndFunc

Func Scene_GetHoveredSelectionColumn($bAllowEmptyGridCell)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_SELECTION))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_SELECTION))

    For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
        If Not Scene_ColumnHasStudent($iCol) Then
            ContinueLoop
        EndIf

        For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
            Local $iWorldX = 0
            Local $iWorldY = 0
            If $bAllowEmptyGridCell Then
                Scene_GetGridCellWorldPosition($iRow, $iCol, $iWorldX, $iWorldY)
            ElseIf Not Scene_GetTableWorldPosition($iRow, $iCol, $iWorldX, $iWorldY) Then
                ContinueLoop
            EndIf

            Local $iScreenX = Render_WorldToScreenX($iWorldX) + Render_ScaledSize(2)
            Local $iScreenY = Render_WorldToScreenY($iWorldY) + Render_ScaledSize(6)
            If Scene_IsPointInIsoDiamond($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y], $iScreenX, $iScreenY, $iWidth, $iHeight) Then
                Return $iCol
            EndIf
        Next
    Next

    Return -1
EndFunc

Func Scene_IsPointInIsoDiamond($iPointX, $iPointY, $iDiamondX, $iDiamondY, $iDiamondWidth, $iDiamondHeight)
    Local $fHalfWidth = $iDiamondWidth / 2
    Local $fHalfHeight = $iDiamondHeight / 2
    If $fHalfWidth <= 0 Or $fHalfHeight <= 0 Then
        Return False
    EndIf

    Local $fCenterX = $iDiamondX + $fHalfWidth
    Local $fCenterY = $iDiamondY + $fHalfHeight
    Local $fNormX = Abs($iPointX - $fCenterX) / $fHalfWidth
    Local $fNormY = Abs($iPointY - $fCenterY) / $fHalfHeight

    Return ($fNormX + $fNormY) <= 1
EndFunc

Func Render_DrawGridCell($iRow, $iCol, $iColor, $bActive = False)
    Render_DrawGridCellAtPosition($iRow, $iCol, $iColor, False, $bActive)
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

Func Scene_GetGridCellWorldPosition($iRow, $iCol, ByRef $iWorldX, ByRef $iWorldY)
    Local $iGridOriginX = 0
    Local $iGridOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iGridOriginX, $iGridOriginY)
    $iWorldX = $iGridOriginX + ($iRow * $g_tScene[$SCENE_GRID_STEP_X]) + ($iCol * $g_tScene[$SCENE_COLUMN_STEP_X]) - 17
    $iWorldY = $iGridOriginY + ($iRow * $g_tScene[$SCENE_GRID_STEP_Y]) + ($iCol * $g_tScene[$SCENE_COLUMN_STEP_Y]) - 43
EndFunc

Func Scene_GetTableWorldPosition($iRow, $iCol, ByRef $iWorldX, ByRef $iWorldY)
    Local $iTableIndex = Scene_FindTableIndex($iRow, $iCol)
    If $iTableIndex >= 0 Then
        $iWorldX = Scene_GetTableWorldX($iTableIndex)
        $iWorldY = Scene_GetTableWorldY($iTableIndex)
        Return True
    EndIf
    Return False
EndFunc

Func Hud_UpdateHover($iMouseX, $iMouseY)
    If Hud_AreInteractionsLocked() Then
        $g_iHudHoverType = $HUD_SLOT_NONE
        $g_iHudHoverIndex = -1
        Return
    EndIf
    If $iMouseY < $g_tEngine[$ENGINE_HUD_TOP] Then
        $g_iHudHoverType = $HUD_SLOT_NONE
        $g_iHudHoverIndex = -1
        Return
    EndIf

    Local $iType = $HUD_SLOT_NONE
    Local $iIndex = -1
    If Hud_FindSlotAt($iMouseX, $iMouseY, $iType, $iIndex) Then
        $g_iHudHoverType = $iType
        $g_iHudHoverIndex = $iIndex
        Return
    EndIf

    $g_iHudHoverType = $HUD_SLOT_NONE
    $g_iHudHoverIndex = -1
EndFunc

Func Hud_HandleLeftClick($iMouseX, $iMouseY)
    If $iMouseY < $g_tEngine[$ENGINE_HUD_TOP] Then
        Return False
    EndIf

    Local $iType = $HUD_SLOT_NONE
    Local $iIndex = -1
    If Not Hud_FindSlotAt($iMouseX, $iMouseY, $iType, $iIndex) Then
        Return False
    EndIf
    If Hud_AreInteractionsLocked() Then
        Return True
    EndIf
    If $iType = $HUD_SLOT_SKILL_ADD Then
        If Skills_IsHudAddSlotUsable() Then
            Return Skills_TryUseHudAddSlot()
        EndIf
        Return True
    EndIf
    If Scene_IsSchool() And $iType = $HUD_SLOT_ITEM And $iIndex >= 0 And $iIndex < 3 And Scene_GetProfItemCount($iIndex) <= 0 Then
        Scene_SetProfItemCount($iIndex, 10)
        Return True
    EndIf
    If Not Hud_IsSlotAvailable($iType, $iIndex) Then
        Return False
    EndIf

    If $iType = $HUD_SLOT_ITEM And $iIndex = 2 Then
        Return Teacher_StartPillAnimation()
    EndIf
    If $iType = $HUD_SLOT_ITEM And $iIndex = 0 Then
        Return Teacher_StartDrinkAnimation()
    EndIf
    If $iType = $HUD_SLOT_SKILL Then
        Local $iHudSkillId = Skills_GetHudSlotSkillId($iIndex)
        If Scene_IsRestRoom() And Skills_IsAssistantSlotClickTargetRequired($iHudSkillId) Then
            ; Keep the skill selected, the assistant slot click will resolve it.
        ElseIf Not Skills_IsStudentClickTargetRequired($iHudSkillId) Then
            Return Skills_TryUseHudSlot($iIndex)
        EndIf
    EndIf
    If $iType = $HUD_SLOT_ACTION And Scene_IsRestRoom() Then
        If Skills_IsSelectedHudSkillAwaitingAssistantSlot() Then
            Return Skills_UseSelectedHudSkillOnAssistantSlot($iIndex)
        EndIf
        ; En rest room, les slots d'action sont les assistants proposes : un clic
        ; choisit directement l'assistant (pas de pre-selection "en attente").
        StaffRoom_SelectAssistantSlot($iIndex)
        Return True
    EndIf
    If $iType = $HUD_SLOT_ACTION And Scene_IsSchool() Then
        Local $iActionSkillId = Skills_GetHudActionSlotSkillId($iIndex)
        If $iActionSkillId >= 0 And Not Skills_IsSelectedHudActionSkillAwaitingStudentTarget() And Not Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
            If Not Skills_IsStudentClickTargetRequired($iActionSkillId) And _
                    Not SkillsModel_TargetRequiresTwoStudents(Skills_GetSkillTargetType($iActionSkillId)) Then
                Return Skills_TryUseHudActionSlot($iIndex)
            EndIf
        EndIf
    EndIf

    If $g_iHudSelectedType = $iType And $g_iHudSelectedIndex = $iIndex Then
        Hud_ClearSelection()
    Else
        $g_iHudSelectedType = $iType
        $g_iHudSelectedIndex = $iIndex
        If Hud_IsSwapActionSelected() Then
            $g_tScene[$SCENE_SELECTION_MODE] = 1
        Else
            $g_tScene[$SCENE_SELECTION_MODE] = 0
            Student_ClearActiveGlowSelection()
        EndIf
        ; SFX : un skill vient d'etre selectionne et attend sa cible.
        If Skills_IsSelectedHudSkillAwaitingStudentTarget() _
                Or Skills_IsSelectedHudActionSkillAwaitingStudentTarget() _
                Or Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() _
                Or Skills_IsSelectedHudSkillAwaitingAssistantSlot() Then
            Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        EndIf
    EndIf

    Return True
EndFunc

Func Hud_ClearSelection()
    $g_iHudSelectedType = $HUD_SLOT_NONE
    $g_iHudSelectedIndex = -1
    $g_tScene[$SCENE_SELECTION_MODE] = 0
    Student_ClearActiveGlowSelection()
EndFunc

Func Hud_AreInteractionsLocked()
    Return (Teacher_HasSpecialAnimation() Or ($g_tScene[$SCENE_PROF_RESTING] And $g_tScene[$SCENE_PROF_REST_TIMER] <> 0) Or _
            ($g_tScene[$SCENE_PROF_ACTION_PHASE] <> $TEACHER_ACTION_PHASE_NONE) Or SkillRoulette_IsActive() Or _
            $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Or Skills_IsAwaitingNextTurnHand())
EndFunc

Func Hud_IsSlotSelected($iType, $iIndex)
    ; L'assistant choisi reste dessine en couche de base (grise via
    ; Hud_ShouldDrawInteractiveSlotGrayscale), il ne doit donc pas etre traite
    ; comme un slot "selectionne" (qui serait masque de la base).
    Return ($g_iHudSelectedType = $iType And $g_iHudSelectedIndex = $iIndex)
EndFunc

Func Hud_IsSwapActionSelected()
    If Scene_IsRestRoom() Then
        Return False
    EndIf
    If $g_iHudSelectedType <> $HUD_SLOT_ACTION Then
        Return False
    EndIf

    Local $iSkillId = Skills_GetHudActionSlotSkillId($g_iHudSelectedIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return (StringLower(String(Skills_GetSkillLogicKey($iSkillId))) = "swap_students")
EndFunc

Func Hud_ResetTurnItemUsage()
    For $i = 0 To UBound($g_aProfItemUsedThisTurn) - 1
        $g_aProfItemUsedThisTurn[$i] = 0
    Next
EndFunc

Func Hud_ValidateSelection()
    If $g_iHudSelectedType = $HUD_SLOT_NONE Then
        Return
    EndIf
    If Not Hud_IsSlotAvailable($g_iHudSelectedType, $g_iHudSelectedIndex) Then
        Hud_ClearSelection()
    EndIf
EndFunc

Func Hud_GetSkillRowMetrics(ByRef $iTopRowX, ByRef $iTopRowY, ByRef $iSlotWidth, ByRef $iSlotHeight, ByRef $iSlotStep, ByRef $iVisibleSkillCount)
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iAddSlotCount = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()

    $iVisibleSkillCount = 0
    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iVisibleSkillCount += 1
        EndIf
    Next

    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        $iAddSlotCount = 1
    EndIf

    Local $iSlotCount = $iVisibleSkillCount + $iAddSlotCount
    Local $iRowWidth = 0
    If $iSlotCount > 0 Then
        $iRowWidth = ($iSlotCount * $iSlotSize) + (($iSlotCount - 1) * $iSlotGap)
    EndIf

    $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
    $iTopRowY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled(31.5)
    $iSlotWidth = Render_HudScaled($iSlotSize)
    $iSlotHeight = Render_HudScaled($iSlotSize)
    $iSlotStep = Render_HudScaled($iSlotSize + $iSlotGap)
EndFunc

Func Hud_FindSkillSlotAt($iMouseX, $iMouseY, ByRef $iType, ByRef $iIndex)
    Local $iTopRowX = 0
    Local $iTopRowY = 0
    Local $iSlotWidth = 0
    Local $iSlotHeight = 0
    Local $iSlotStep = 0
    Local $iVisibleSkillCount = 0
    Hud_GetSkillRowMetrics($iTopRowX, $iTopRowY, $iSlotWidth, $iSlotHeight, $iSlotStep, $iVisibleSkillCount)

    If $iSlotWidth < 1 Or $iSlotHeight < 1 Then
        Return False
    EndIf
    If $iMouseY < $iTopRowY Or $iMouseY > ($iTopRowY + $iSlotHeight) Then
        Return False
    EndIf

    Local $iBaseSlotX = Render_HudScaled($iTopRowX) + 1
    Local $iDrawOrder = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()
    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) < 0 Then
            ContinueLoop
        EndIf

        Local $iSlotX = $iBaseSlotX + ($iDrawOrder * $iSlotStep)
        If $iMouseX >= $iSlotX And $iMouseX <= ($iSlotX + $iSlotWidth) Then
            $iType = $HUD_SLOT_SKILL
            $iIndex = $i
            Return True
        EndIf
        $iDrawOrder += 1
    Next

    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        Local $iAddSlotX = $iBaseSlotX + ($iVisibleSkillCount * $iSlotStep)
        If $iMouseX >= $iAddSlotX And $iMouseX <= ($iAddSlotX + $iSlotWidth) Then
            $iType = $HUD_SLOT_SKILL_ADD
            $iIndex = 0
            Return True
        EndIf
    EndIf

    Return False
EndFunc

Func Hud_FindSlotAt($iMouseX, $iMouseY, ByRef $iType, ByRef $iIndex)
    Local $iX = 0
    Local $iY = 0
    Local $iWidth = 0
    Local $iHeight = 0

    If Hud_FindSkillSlotAt($iMouseX, $iMouseY, $iType, $iIndex) Then
        Return True
    EndIf

    For $i = 0 To 2
        Hud_GetSlotRect($HUD_SLOT_ITEM, $i, $iX, $iY, $iWidth, $iHeight)
        If $iMouseX >= $iX And $iMouseX <= $iX + $iWidth And $iMouseY >= $iY And $iMouseY <= $iY + $iHeight Then
            $iType = $HUD_SLOT_ITEM
            $iIndex = $i
            Return True
        EndIf
    Next

    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Hud_GetSlotAsset($HUD_SLOT_ACTION, $i) < 0 Then
            ContinueLoop
        EndIf
        Hud_GetSlotRect($HUD_SLOT_ACTION, $i, $iX, $iY, $iWidth, $iHeight)
        If $iMouseX >= $iX And $iMouseX <= $iX + $iWidth And $iMouseY >= $iY And $iMouseY <= $iY + $iHeight Then
            $iType = $HUD_SLOT_ACTION
            $iIndex = $i
            Return True
        EndIf
    Next

    Return False
EndFunc

Func Hud_GetSlotRect($iType, $iIndex, ByRef $iX, ByRef $iY, ByRef $iWidth, ByRef $iHeight)
    $iWidth = Render_HudScaled(20)
    $iHeight = Render_HudScaled(20)
    Local $iTopRowY = 31.5
    Local $iBottomRowX = Hud_GetBottomRowX()
    Local $iBottomRowY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iDrawOrder = 0
    Local $iSkillCount = 0
    Local $iAddSlotCount = 0
    Local $iRowWidth = 0
    Local $iTopRowX = 0

    Switch $iType
        Case $HUD_SLOT_SKILL
            $iDrawOrder = Hud_GetSkillDrawOrder($iIndex)
            $iSkillCount = Hud_GetVisibleSkillCount()
            If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
                $iAddSlotCount = 1
            EndIf
            $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
            $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
            $iX = Render_HudScaled($iTopRowX + ($iDrawOrder * ($iSlotSize + $iSlotGap))) + 1
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iTopRowY)

        Case $HUD_SLOT_SKILL_ADD
            If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) < 0 Then
                $iX = -1000
                $iY = -1000
                Return
            EndIf
            $iSkillCount = Hud_GetVisibleSkillCount()
            $iAddSlotCount = 1
            $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
            $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
            $iX = Render_HudScaled($iTopRowX + ($iSkillCount * ($iSlotSize + $iSlotGap))) + 1
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iTopRowY)

        Case $HUD_SLOT_ITEM
            $iX = Render_HudScaled($iBottomRowX + ($iIndex * ($iSlotSize + $iSlotGap)))
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iBottomRowY)

        Case $HUD_SLOT_ACTION
            $iX = Render_HudScaled($iBottomRowX + (($iIndex + 3) * ($iSlotSize + $iSlotGap)))
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iBottomRowY)

        Case Else
            $iX = -1000
            $iY = -1000
    EndSwitch
EndFunc

Func Hud_GetVisibleSkillCount()
    Local $iCount = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()

    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iCount += 1
        EndIf
    Next

    Return $iCount
EndFunc

Func Hud_GetSkillDrawOrder($iSkillSlotIndex)
    Local $iDrawOrder = 0
    For $i = 0 To $iSkillSlotIndex - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iDrawOrder += 1
        EndIf
    Next
    Return $iDrawOrder
EndFunc

Func Hud_GetSlotAsset($iType, $iIndex)
    Switch $iType
        Case $HUD_SLOT_SKILL
            Return Skills_GetHudSlotAsset($iIndex)

        Case $HUD_SLOT_ITEM
            Local $aItemIcons[3] = [Teacher_GetDrinkHudAsset(), $ASSET_HUD_ITEM_EPONGE, $ASSET_HUD_ITEM_TWINOIDE]
            If $iIndex < 0 Or $iIndex >= UBound($aItemIcons) Then
                Return -1
            EndIf
            Return $aItemIcons[$iIndex]

        Case $HUD_SLOT_ACTION
            If Scene_IsRestRoom() Then
                Return StaffRoom_GetAssistantAsset($iIndex)
            EndIf
            Return Skills_GetHudActionSlotAsset($iIndex)

        Case $HUD_SLOT_SKILL_ADD
            If Scene_IsRestRoom() Or $iIndex <> 0 Or $g_aAssets[$ASSET_SKILL_ADD] = 0 Then
                Return -1
            EndIf
            If Skills_GetHudAddSlotSkillId() < 0 Then
                Return -1
            EndIf
            Return $ASSET_SKILL_ADD
    EndSwitch

    Return -1
EndFunc

Func Hud_IsSlotAvailable($iType, $iIndex)
    If Hud_AreInteractionsLocked() Then
        Return False
    EndIf

    Local $iAsset = Hud_GetSlotAsset($iType, $iIndex)
    If $iAsset < 0 Or $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf

    Switch $iType
        Case $HUD_SLOT_SKILL
            Return Skills_IsHudSlotUsable($iIndex)
        Case $HUD_SLOT_SKILL_ADD
            Return Skills_IsHudAddSlotUsable()
        Case $HUD_SLOT_ITEM
            If $iIndex < 0 Or $iIndex >= 3 Then
                Return False
            EndIf
            If Scene_IsRestRoom() And $iIndex > 0 Then
                Return False
            EndIf
            If $g_aProfItemUsedThisTurn[$iIndex] <> 0 Then
                Return False
            EndIf
        Case $HUD_SLOT_ACTION
            If Scene_IsRestRoom() Then
                ; Plus selectionnable une fois un assistant choisi.
                Return ($g_iStaffRoomSelectedAssistant < 0)
            EndIf
            Return Skills_IsHudActionSlotUsable($iIndex)
    EndSwitch

    Return True
EndFunc

Func Hud_ShouldDrawItemGrayscale($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aProfItemUsedThisTurn) Then
        Return False
    EndIf
    If Hud_AreInteractionsLocked() Then
        Return True
    EndIf
    If Scene_IsRestRoom() And $iIndex > 0 Then
        Return True
    EndIf
    If Scene_GetProfItemCount($iIndex) <= 0 Then
        Return False
    EndIf
    Return ($g_aProfItemUsedThisTurn[$iIndex] <> 0)
EndFunc

Func Hud_ShouldDrawInteractiveSlotGrayscale($iType, $iIndex = -1)
    If Hud_AreInteractionsLocked() Then
        Return True
    EndIf
    If $iType = $HUD_SLOT_ITEM Then
        Return Hud_ShouldDrawItemGrayscale($iIndex)
    EndIf
    If $iType = $HUD_SLOT_SKILL And Not Scene_IsRestRoom() Then
        Return (Not Skills_IsHudSlotUsable($iIndex))
    EndIf
    If $iType = $HUD_SLOT_ACTION Then
        If Scene_IsRestRoom() Then
            ; Tous les assistants grises une fois un choix effectue.
            Return ($g_iStaffRoomSelectedAssistant >= 0)
        EndIf
        Return (Not Skills_IsHudActionSlotUsable($iIndex))
    EndIf
    If $iType = $HUD_SLOT_SKILL_ADD Then
        Return (Not Skills_IsHudAddSlotUsable())
    EndIf
    Return False
EndFunc

Func Hud_CanDrawSlotGlow($iType, $iIndex)
    If Hud_AreInteractionsLocked() Then
        Return False
    EndIf
    If Hud_GetSlotAsset($iType, $iIndex) < 0 Then
        Return False
    EndIf
    Return (Not Hud_ShouldDrawInteractiveSlotGrayscale($iType, $iIndex))
EndFunc

Func Hud_GetBottomItemIndex($iSlotX, $iSlotY)
    Local $iBaseX = Hud_GetBottomRowX()
    Local $iBaseY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    For $i = 0 To 2
        If Abs($iSlotX - ($iBaseX + ($i * ($iSlotSize + $iSlotGap)))) < 0.01 And Abs($iSlotY - $iBaseY) < 0.01 Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Nombre de slots d'action de la rangee basse du HUD : 2 en cours, et en
; inter-cours autant que d'assistants proposes (passif extra_assistant).
Func Hud_GetActionSlotCount()
    If Scene_IsRestRoom() Then
        Return UBound($g_aStaffRoomAssistantSlots)
    EndIf
    Return 2
EndFunc

; X (logique, avant Render_HudScaled) du 1er slot de la rangee basse du HUD.
; La rangee = 3 objets + N actions/assistants ; le bloc complet est recentre
; horizontalement quel que soit le nombre d'assistants (centre 170.5, qui
; reproduit l'ancrage 119.5 d'origine pour le cas 3 objets + 2 actions).
Func Hud_GetBottomRowX()
    Local $iSlotSize = 20
    Local $iSlotStep = $iSlotSize + 0.5
    Local $iTotalSlots = 3 + Hud_GetActionSlotCount()
    Local $iRowSpan = (($iTotalSlots - 1) * $iSlotStep) + $iSlotSize
    Return 170.5 - ($iRowSpan / 2)
EndFunc

Func Hud_GetBottomActionIndex($iSlotX, $iSlotY)
    Local $iBaseX = Hud_GetBottomRowX()
    Local $iBaseY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Abs($iSlotX - ($iBaseX + (($i + 3) * ($iSlotSize + $iSlotGap)))) < 0.01 And Abs($iSlotY - $iBaseY) < 0.01 Then
            Return $i
        EndIf
    Next
    Return -1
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
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGlowBitmap, $iGlowX, $iGlowY, $iGlowWidth, $iGlowHeight)
EndFunc

Func Render_DrawPixelDigit($sDigit, $iX, $iY, $iScale, $iColor)
    Render_DrawPixelDigitToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sDigit, $iX, $iY, $iScale, $iColor)
EndFunc

Func Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iX, $iY, $iScale, $iColor)
    Local $aGlyphs[10][8] = [ _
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
    Local $hBrush = Render_CreateSolidBrush($iColor)

    For $iRow = 0 To 7
        For $iCol = 1 To 5
            If StringMid($aGlyphs[$iDigit][$iRow], $iCol, 1) = "1" Then
                _GDIPlus_GraphicsFillRect($hGraphics, $iX + (($iCol - 1) * $iScale), $iY + ($iRow * $iScale), $iScale, $iScale, $hBrush)
            EndIf
        Next
    Next

    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawOverlays()
    If Not Scene_IsSchool() Then
        Return
    EndIf

    If $g_tEngine[$ENGINE_DETAIL_STUDENT] >= 0 Then
        Render_DrawDetailOverlay($g_tEngine[$ENGINE_DETAIL_STUDENT])
    ElseIf $g_tEngine[$ENGINE_HOVER_STUDENT] >= 0 Then
        Render_DrawHoverCard($g_tEngine[$ENGINE_HOVER_STUDENT])
    EndIf

    StudentAttacks_DrawPopupOverlay($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_Present()
    If $g_tEngine[$ENGINE_PRESENT_DC] = 0 Or $g_tEngine[$ENGINE_PRESENT_MEM_DC] = 0 Then
        Return
    EndIf

    _WinAPI_StretchBlt($g_tEngine[$ENGINE_PRESENT_DC], 0, 0, $g_tEngine[$ENGINE_WINDOW_WIDTH], $g_tEngine[$ENGINE_WINDOW_HEIGHT], _
            $g_tEngine[$ENGINE_PRESENT_MEM_DC], 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $SRCCOPY)
EndFunc

Func Game_WMEraseBkgnd($hWnd, $iMsg, $wParam, $lParam)
    Return 1
EndFunc

Func Game_WMMouseWheel($hWnd, $iMsg, $wParam, $lParam)
    Local $iWheelDelta = BitShift(BitAND($wParam, 0xFFFF0000), 16)
    If $iWheelDelta > 32767 Then $iWheelDelta -= 65536
    If ChezSoi_HandleScroll($iWheelDelta) Then
        Return 0
    EndIf
    If SkillChoice_HandleScroll($iWheelDelta) Then
        Return 0
    EndIf
    If RenderOutGameUi_HandleMissionChoiceScroll($iWheelDelta) Then
        Return 0
    EndIf
    Return $GUI_RUNDEFMSG
EndFunc

Func Game_SyncFrame($hFrameTimer)
    Local $iElapsed = TimerDiff($hFrameTimer)
    Local $iSleep = Floor($GAME_FRAME_MS - $iElapsed)

    If $iSleep > 0 Then
        _HighPrecisionSleep($iSleep*1000, $hDllNtdll)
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
    Render_RegisterDisposer("Render_DisposeHoverCardCache")
    Render_RegisterDisposer("Render_DisposeDetailOverlayCache")
    Render_RegisterDisposer("Render_DisposeGameViewTarget")
    Render_RegisterDisposer("RenderOutGameUi_DisposeCache")
    Render_RegisterDisposer("AssistantComposit_Dispose")
    Render_RegisterDisposer("Render_DisposeHudEffectCaches")
    Render_RegisterDisposer("Render_DisposeTeacherGlowCache")
    Render_RegisterDisposer("Render_DisposeRoomPlanOtherCorridor1Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanOtherBackCache")
    Render_RegisterDisposer("Render_DisposeRoomPlanOtherCorridor2Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom1Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom2Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom3Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanRoom4Cache")
    Render_RegisterDisposer("Render_DisposeRoomPlanOutsideCache")
    Render_RegisterDisposer("Render_DisposeActiveRoomMaskedWallCache")
    Render_RegisterDisposer("Render_DisposeRoomChronoTextCache")
    Render_RegisterDisposer("Render_ReleaseAlphaProc")
    Render_RegisterDisposer("Render_ReleaseGlowApplyProc")
    Render_RegisterDisposer("Render_ReleaseMemsetProc")
    Render_RegisterDisposer("Render_ReleaseBitmapTintProc")
    Render_RegisterDisposer("Render_ReleaseBitmapGrayscaleProc")
    Render_RegisterDisposer("Render_DisposeBitmapFont")
EndFunc

Func Game_Shutdown()
    Sound_Shutdown()
    Save_SaveGame()
    Save_Shutdown()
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

    If $g_tEngine[$ENGINE_LOGICAL_GFX] <> 0 Then
        _GDIPlus_GraphicsDispose($g_tEngine[$ENGINE_LOGICAL_GFX])
    EndIf
    If $g_tEngine[$ENGINE_STATIC_GFX] <> 0 Then
        _GDIPlus_GraphicsDispose($g_tEngine[$ENGINE_STATIC_GFX])
    EndIf
    If $g_tEngine[$ENGINE_LOGICAL_BITMAP] <> 0 Then
        If $g_tEngine[$ENGINE_PRESENT_MEM_DC] <> 0 And $g_tEngine[$ENGINE_LOGICAL_HBITMAP] <> 0 Then
            _WinAPI_SelectObject($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_tEngine[$ENGINE_LOGICAL_HBITMAP])
        EndIf
        _WinAPI_DeleteObject($g_tEngine[$ENGINE_LOGICAL_BITMAP])
    EndIf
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

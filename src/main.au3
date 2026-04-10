#pragma compile(Icon, icon.ico)

#include <File.au3>
#include <Date.au3>
#include <GUIConstantsEx.au3>
#include <GDIPlus.au3>
#include <Misc.au3>
#include <ScreenCapture.au3>
#include <SQLite.au3>
#include <SQLite.dll.au3>
#include <WindowsConstants.au3>
#include <WinAPI.au3>
#include <WinAPIGdi.au3>

Opt("GUIOnEventMode", 1)

Global Const $GAME_TITLE = "Teacher Story"
Global Const $GAME_TARGET_FPS = 500
Global Const $GAME_FRAME_MS = 1000 / $GAME_TARGET_FPS
Global Const $GAME_DEFAULT_SCALE = 2 ; Zoom final
Global Const $WORLD_RENDER_SCALE = 2
Global Const $GAME_BASE_WIDTH = 340 * 2;* ($GAME_DEFAULT_SCALE == 1 ? 6 : 1)
Global Const $GAME_BASE_HEIGHT = 195 * 2;* ($GAME_DEFAULT_SCALE == 1 ? 6 : 1)
;Global Const $GAME_BASE_WIDTH = 880*2;* ($GAME_DEFAULT_SCALE == 1 ? 6 : 1)
;Global Const $GAME_BASE_HEIGHT = 450*2;* ($GAME_DEFAULT_SCALE == 1 ? 6 : 1)
Global Const $BG_COLOR = 0xFFA4B5C0
Global Const $TEXT_RENDER_HINT = 5
Global Const $TEXT_RENDER_HINT_SMALL = 1
Global Const $SMALL_TEXT_PADDING_X = 2
Global Const $SMALL_TEXT_PADDING_Y = 2
Global Const $HUD_SOURCE_WIDTH = 340
Global Const $HUD_SOURCE_HEIGHT = 79
Global Const $HUD_LOGICAL_SCALE = Int($GAME_BASE_WIDTH / $HUD_SOURCE_WIDTH)
Global Const $CLASSROOM_LAYOUT_ROWS = 3
Global Const $CLASSROOM_LAYOUT_COLS = 8
Global Const $JAMES_FRAME_WIDTH = 26
Global Const $JAMES_FRAME_HEIGHT = 37
Global Const $JAMES_MOVE_SPEED = 40
Global Const $JAMES_ANIM_DRINK_GLASS = 3
Global Const $JAMES_ANIM_COMPUTER = 13
Global Const $JAMES_ANIM_IDLE = 16
Global Const $JAMES_ANIM_POINT = 17
Global Const $JAMES_ANIM_STOMP_BACK = 18
Global Const $JAMES_ANIM_PHONE = 19
Global Const $JAMES_ANIM_HANGUP = 20
Global Const $JAMES_ANIM_YAWN = 21
Global Const $JAMES_ANIM_WALK_BACK = 22
Global Const $JAMES_ANIM_DRINK_BOTTLE = 23
Global Const $JAMES_ANIM_STRETCH_BACK = 24
Global Const $JAMES_ANIM_THROW = 25
Global Const $JAMES_ANIM_DRINK_JERRICAN = 27
Global Const $JAMES_ANIM_STAND_FACE = 29
Global Const $JAMES_ANIM_STAND_BACK = 30
Global Const $JAMES_ANIM_SIT_COUCH = 33
Global Const $JAMES_ANIM_STOP = 34
Global Const $JAMES_ANIM_WALK_FACE = 35
Global Const $PROF_DRINK_TYPE_GLASS = 0
Global Const $PROF_DRINK_TYPE_BOTTLE = 1
Global Const $PROF_DRINK_TYPE_JERRICAN = 2
Global Const $STUDENT_SEX_MALE = 0
Global Const $STUDENT_SEX_FEMALE = 1
Global Const $STUDENT_EFFECT_TYPE_POSITIVE = "positive"
Global Const $STUDENT_EFFECT_TYPE_NEGATIVE = "negative"
Global Const $STUDENT_EFFECT_TYPE_CRITICAL = "critical"
Global Const $STUDENT_EFFECT_CATEGORY_POSITIVE = "effet positif"
Global Const $STUDENT_EFFECT_CATEGORY_NEGATIVE = "effet_negatif"
Global Const $STUDENT_EFFECT_RECORD_SEP = Chr(30)
Global Const $STUDENT_EFFECT_FIELD_SEP = Chr(31)
Global $g_aJamesFrameCounts[36] = [4, 2, 1, 4, 2, 5, 6, 2, 1, 2, 3, 3, 3, 4, 6, 3, 8, 4, 5, 10, 2, 3, 3, 3, 3, 3, 1, 5, 1, 1, 1, 3, 3, 1, 2, 2]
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
Global Const $JAMES_SPONGE_THROW_FRAME_MS = 120
Global Const $JAMES_GO_TO_CLASS_THROW_LAST_FRAME_MS = 2000
Global Const $JAMES_SPONGE_TO_TARGET_MS = 180
Global Const $JAMES_SPONGE_RETURN_MS = 420
Global Const $JAMES_SPONGE_RETURN_ARC_HEIGHT = 20
Global Const $JAMES_SPONGE_IMPACT_OFFSET_X = -8
Global Const $JAMES_SPONGE_IMPACT_OFFSET_Y = -6
Global Const $JAMES_SPONGE_END_OFFSET_X = -20
Global Const $JAMES_SPONGE_END_OFFSET_Y = 2
Global Const $FPS_WATCHDOG_THRESHOLD = 120
Global Const $FPS_WATCHDOG_TRIGGER_MS = 2100
Global Const $FPS_WATCHDOG_TEXT = "Low FPS"
Global Const $FPS_WATCHDOG_COLOR = 0xFFFF2020
Global Const $STUDENT_LOSS_ICON_MOVE_MS = 260
Global Const $STUDENT_LOSS_ICON_FADE_MS = 1000
Global Const $STUDENT_LOSS_ICON_TYPE_HP = 0
Global Const $STUDENT_LOSS_ICON_TYPE_BOREDOM = 1
Global Const $TEACHER_HP_CHANGE_DASH_MS = 180
Global Const $TEACHER_HP_CHANGE_FADE_MS = 900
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
Global Const $PARTICLE_TYPE_BURST = 0
Global Const $PARTICLE_TYPE_DRINK = 1
Global Const $SCENE_TYPE_SCHOOL = 0
Global Const $SCENE_TYPE_STAFF_ROOM = 1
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
Global Const $SCENE_PATH_MAX_NODES = 19
Global Const $SCENE_PATH_MAX_POINTS = 20
Global Const $SCENE_PATH_NODE_TYPE_INTEREST = 0
Global Const $SCENE_PATH_NODE_TYPE_WAYPOINT = 1
Global Const $SCENE_PATH_NODE_TYPE_EXIT = 2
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
Global Const $STAFF_ROOM_PATH_NODE_SPAWN = 1
Global Const $STAFF_ROOM_PATH_NODE_REST_COUCH = 2
Global Const $STAFF_ROOM_PATH_NODE_REST_EXIT = 3
Global Const $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR = 4
Global Const $STAFF_ROOM_PATH_NODE_CORRECT_EXIT = 5
Global Const $STAFF_ROOM_PATH_NODE_COMPUTER = 6
Global Const $STAFF_ROOM_PATH_NODE_SHARE_EXIT = 7
Global Const $STAFF_ROOM_PATH_NODE_GO_TO_CLASS = 8
Global Const $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT = 9
Global Const $STAFF_ROOM_PATH_NODE_COFFEE = 10
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_TRIGGER = 10
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_X = -6
Global Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_Y = 2
Global Const $TEACHER_XP_CHANGE_COLOR = 0x5BD0FF
Global Const $GRADE_BONUS_PER_CORRECTED_COPY = 0.5
Global Const $GRADE_CHANGE_COLOR = 0xFFC90E
Global $tempMoveX = 160
Global $tempMoveY = 10

Global Enum _
    $ENGINE_GUI = 0, _
    $ENGINE_PRESENT_DC, _
    $ENGINE_PRESENT_MEM_DC, _
    $ENGINE_LOGICAL_BITMAP, _
    $ENGINE_LOGICAL_GFX, _
    $ENGINE_LOGICAL_HBITMAP, _
    $ENGINE_STATIC_BITMAP, _
    $ENGINE_STATIC_GFX, _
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
    $SCENE_WORLD_WIDTH = 0, _
    $SCENE_WORLD_HEIGHT, _
    $SCENE_ACTIVE_TYPE, _
    $SCENE_ACTIVE_CLASSROOM, _
    $SCENE_ACTIVE_ROOM_X, _
    $SCENE_ACTIVE_ROOM_Y, _
    $SCENE_ROOM_WIDTH, _
    $SCENE_ROOM_HEIGHT, _
    $SCENE_ROOM_CENTER_X, _
    $SCENE_ROOM_CENTER_Y, _
    $SCENE_ROOM_1_X, _
    $SCENE_ROOM_1_Y, _
    $SCENE_ROOM_2_X, _
    $SCENE_ROOM_2_Y, _
    $SCENE_ROOM_3_X, _
    $SCENE_ROOM_3_Y, _
    $SCENE_PROF_X, _
    $SCENE_PROF_Y, _
    $SCENE_GRID_STEP_X, _
    $SCENE_GRID_STEP_Y, _
    $SCENE_COLUMN_STEP_X, _
    $SCENE_COLUMN_STEP_Y, _
    $SCENE_SELECTION_MODE, _
    $SCENE_PROF_ANIM, _
    $SCENE_PROF_FRAME, _
    $SCENE_PROF_ANIM_TIMER, _
    $SCENE_PROF_FACING_BACK, _
    $SCENE_PROF_FLIP_X, _
    $SCENE_PROF_LEVEL, _
    $SCENE_PROF_SKILL_COUNT, _
    $SCENE_PROF_HP, _
    $SCENE_PROF_HP_MAX, _
    $SCENE_PROF_DRINK_TYPE, _
    $SCENE_PROF_DRINK_COUNT, _
    $SCENE_PROF_SPONGE_COUNT, _
    $SCENE_PROF_PILL_COUNT, _
    $SCENE_PROF_AUTO_TARGET_X, _
    $SCENE_PROF_AUTO_TARGET_Y, _
    $SCENE_PROF_RESTING, _
    $SCENE_PROF_REST_TIMER, _
    $SCENE_PROF_ACTION_PHASE, _
    $SCENE_PROF_ACTION_TIMER, _
    $SCENE_PROF_SWAP_COOLDOWN, _
    $SCENE_PROF_GLOW_ACTIVE, _
    $SCENE_TURN_ELAPSED, _
    $SCENE_TURN_MAX, _
    $SCENE_BONAPARTE_ALT_HEAD, _
    $SCENE_SKULLY_FLIP, _
    $SCENE_VIDEOPROJECTEUR_ON, _
    $SCENE_VIDEOPROJECTEUR_ON_2, _
    $SCENE_STAFF_ROOM_GO_TO_CLASS_USED, _
    $SCENE_MAX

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
    $ASSET_DOOR_CLOSE, _
    $ASSET_DOOR_CLOSE_FLIP, _
    $ASSET_DOOR_OPEN, _
    $ASSET_DOOR_OPEN_FLIP, _
    $ASSET_WALL_FRONT, _
    $ASSET_DESK, _
    $ASSET_DESK_ORDI, _
    $ASSET_DESK_ORDI_FLIP, _
    $ASSET_DESK_STUFF, _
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
    $ASSET_SKILL_ADD, _
    $ASSET_SKILL_OFFCLASS_REPOS, _
    $ASSET_SKILL_OFFCLASS_CORRECT, _
    $ASSET_SKILL_OFFCLASS_REDIGER_COURS_2, _
    $ASSET_SKILL_OFFCLASS_MALADIE, _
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
    $ASSET_CANAPE2_FLIP, _
    $ASSET_CANAPE3, _
    $ASSET_CANAPE4, _
    $ASSET_ASSIST_DWAYNE, _
    $ASSET_ASSIST_EDDY, _
    $ASSET_ASSIST_MUZOT, _
    $ASSET_ASSIST_NUKE, _
    $ASSET_ASSIST_PEGGY, _
    $ASSET_ASSIST_SHERLOCK, _
    $ASSET_ASSIST_TIPPEX, _
    $ASSET_ASSIST_TIZOC, _
    $ASSET_MAX

Global Enum _
    $STUDENT_NAME = 0, _
    $STUDENT_CHARACTER, _
    $STUDENT_SKILL, _
    $STUDENT_SKILL_DESC, _
    $STUDENT_GRADE, _
    $STUDENT_HP, _
    $STUDENT_HP_MAX, _
    $STUDENT_BOREDOM, _
    $STUDENT_BOREDOM_MAX, _
    $STUDENT_EFFECTS, _
    $STUDENT_ROW, _
    $STUDENT_COL, _
    $STUDENT_SEATED, _
    $STUDENT_SPRITE_ID, _
    $STUDENT_SEX, _
    $STUDENT_HEAD_ID, _
    $STUDENT_BOTTOM_ID, _
    $STUDENT_HAIR_ID, _
    $STUDENT_TOP_ID, _
    $STUDENT_MOUTH_IDLE_ID, _
    $STUDENT_EYES_ID, _
    $STUDENT_BOTTOM_TINT, _
    $STUDENT_HAIR_TINT, _
    $STUDENT_TOP_TINT, _
    $STUDENT_WORLD_X, _
    $STUDENT_WORLD_Y, _
    $STUDENT_MAX

Global Enum _
    $TABLE_ROW = 0, _
    $TABLE_COL, _
    $TABLE_OCCUPANT, _
    $TABLE_MAX

Global Const $TEACHER_SPECIAL_ANIM_NONE = 0
Global Const $TEACHER_SPECIAL_ANIM_PILL = 1
Global Const $TEACHER_SPECIAL_ANIM_SPONGE = 2
Global Const $TEACHER_SPECIAL_ANIM_DRINK = 3
Global Const $TEACHER_SPECIAL_ANIM_REST = 4
Global Const $TEACHER_SPECIAL_ANIM_CORRECT = 5
Global Const $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE = 6
Global Const $TEACHER_SPECIAL_ANIM_GO_TO_CLASS = 7
Global Const $TEACHER_ACTION_PHASE_NONE = 0
Global Const $TEACHER_ACTION_PHASE_MOVE_TO_TARGET = 1
Global Const $TEACHER_ACTION_PHASE_HOLD = 2
Global Const $TEACHER_ACTION_PHASE_MOVE_TO_EXIT = 3
Global Const $TEACHER_ACTION_PHASE_FADE_OUT = 4
Global Const $TEACHER_ACTION_PHASE_POST_EXIT_WAIT = 5

Global $g_tEngine = Engine_CreateState()
Global $g_tCamera = Camera_CreateState()
Global $g_tScene = Scene_CreateState()
Global $g_aAssets[$ASSET_MAX]
Global $g_aAssetWidths[$ASSET_MAX]
Global $g_aAssetHeights[$ASSET_MAX]
Global $g_aWallFlipAssets[$ASSET_MAX]
Global $g_aWallReflectionAssets[$ASSET_MAX]
Global $g_aWallReflectionWidths[$ASSET_MAX]
Global $g_aWallReflectionHeights[$ASSET_MAX]
Global $g_aWallReflectionFlipAssets[$ASSET_MAX]
Global $g_hFontFamily = 0
Global $g_hSmallFontFamily = 0
Global $g_hSmallFontCollection = 0
Global $g_hDigitalFontCollection = 0
Global $g_hDigitalFontFamily = 0
Global $g_hStringFormat = 0
Global $g_aFonts[65]
Global $g_aSmallFonts[65]
Global $g_aDigitalFonts[65]
Global $g_sSmallFontInternalName = ""
Global $g_sDigitalFontInternalName = ""
Global $g_hJamesFlip = 0
Global $g_bScenePathGraphsInitialized = False
Global $g_aScenePathNodeWorldX[$SCENE_TYPE_STAFF_ROOM + 1][$SCENE_PATH_MAX_NODES + 1]
Global $g_aScenePathNodeWorldY[$SCENE_TYPE_STAFF_ROOM + 1][$SCENE_PATH_MAX_NODES + 1]
Global $g_aScenePathNodeType[$SCENE_TYPE_STAFF_ROOM + 1][$SCENE_PATH_MAX_NODES + 1]
Global $g_aScenePathLinks[$SCENE_TYPE_STAFF_ROOM + 1][$SCENE_PATH_MAX_NODES + 1][$SCENE_PATH_MAX_NODES + 1]
Global $g_aSceneMovePath[$SCENE_PATH_MAX_POINTS][2]
Global $g_iSceneMovePathCount = 0
Global $g_iSceneMovePathIndex = 0
Global $g_bScenePathDebugEnabled = False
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
Global $g_aCharacters[0][2]
Global $g_aSkills[0][3]
Global $g_iSchoolTurnElapsedBeforeStaffRoom = -1
Global $g_iSchoolTurnMaxBeforeStaffRoom = -1
Global $g_sStaffRoomDeadline = ""
Global $g_aStudents[0][$STUDENT_MAX]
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
Global $g_aStudentBarsBitmap[0]
Global $g_aStudentBarsWidth[0]
Global $g_aStudentBarsHeight[0]
Global $g_aStudentBarsOffsetX[0]
Global $g_aStudentBarsAnchorOffsetX[0]
Global $g_aStudentBarsStateAreaWidth[0]
Global $g_aStudentBarsValuesStartOffsetX[0]
Global $g_aStudentBarsHp[0]
Global $g_aStudentBarsBoredom[0]
Global $g_aStudentBarsState[0]
Global $g_aStudentLossIcons[0][13]
Global $g_aTeacherHpChanges[0][10]
Global $g_aParticles[0][13]
Global $g_aShockwaves[0][4]
Global $g_aStudentsBeatenLastCourse[0]
Global $g_aTables[0][$TABLE_MAX]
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
Global $g_sHudCacheKey = ""
Global $g_hHoverCardBitmap = 0
Global $g_hHoverCardGraphics = 0
Global $g_sHoverCardCacheKey = ""
Global $g_hDetailOverlayBitmap = 0
Global $g_hDetailOverlayGraphics = 0
Global $g_sDetailOverlayCacheKey = ""
Global $g_hStaffRoomChronoTextBitmap = 0
Global $g_sStaffRoomChronoTextCacheKey = ""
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
Global Const $HUD_SLOT_NONE = -1
Global Const $HUD_SLOT_SKILL = 0
Global Const $HUD_SLOT_ITEM = 1
Global Const $HUD_SLOT_ACTION = 2
Global Const $HUD_SLOT_SKILL_ADD = 3
Global $g_aProfItemUsedThisTurn[3] = [0, 0, 0]
Global $g_aProfSkillUnlocked[7] = [1, 1, 1, 1, 1, 1, 0]
Global $g_aProfTurnSkills[3] = [0, 1, 2]
Global $g_iProfSkillHandTurnMarker = -1
Global $g_aProfCollectibles[8] = [0, 0, 0, 0, 0, 0, 0, 0]
Global $g_aWallStreetWindowSun[3][4]
Global $g_iHudHoverType = $HUD_SLOT_NONE
Global $g_iHudHoverIndex = -1
Global $g_iHudSelectedType = $HUD_SLOT_NONE
Global $g_iHudSelectedIndex = -1
Global $g_aStaffRoomAssistantSlots[2] = [-1, -1]
Global $g_aHudGrayAssets[$ASSET_MAX]
Global $g_aSelectableWorldGlowAssets[$ASSET_MAX]
Global $g_aSelectedWorldGlowAssets[$ASSET_MAX]
Global $g_hHudGlowSoftBitmap = 0
Global $g_hHudGlowStrongBitmap = 0
Global $g_hHudSkillAddGlowSoftBitmap = 0
Global $g_hHudSkillAddGlowStrongBitmap = 0
Global $g_hHudOrangeButtonGlowBitmap = 0
Global $g_aHudGlowKernelSoft[0][6]
Global $g_aHudGlowKernelStrong[0][6]
Global $g_aJamesGlowBitmap[36][$JAMES_GLOW_MAX_FRAMES]
Global $g_aJamesGlowFlipBitmap[36][$JAMES_GLOW_MAX_FRAMES]
Global $g_aJamesGlowKernel[0][6]
Global $g_iJamesGlowKernelColorRGB = -1
Global $g_aStudentHoverGlowKernel[0][6]
Global $g_aStudentSelectableGlowKernel[0][6]

Global $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
Global $g_hTeacherSpecialAnimTimer = 0
Global $g_iTeacherSpecialTargetStudent = -1
Global $g_bTeacherSpecialImpactTriggered = False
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
Global $g_hRoomPlanRoom2CacheBitmap = 0
Global $g_hRoomPlanRoom2CacheGraphics = 0
Global $g_iRoomPlanRoom2CacheCameraX = -100000
Global $g_iRoomPlanRoom2CacheCameraY = -100000
Global $g_hRoomPlanOtherCorridor2CacheBitmap = 0
Global $g_hRoomPlanOtherCorridor2CacheGraphics = 0
Global $g_iRoomPlanOtherCorridor2CacheCameraX = -100000
Global $g_iRoomPlanOtherCorridor2CacheCameraY = -100000
Global $g_hRoomPlanRoom1CacheBitmap = 0
Global $g_hRoomPlanRoom1CacheGraphics = 0
Global $g_iRoomPlanRoom1CacheCameraX = -100000
Global $g_iRoomPlanRoom1CacheCameraY = -100000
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
Global $g_hSaveDb = 0
Global Const $SAVE_DB_PATH = @ScriptDir & "\savegame.db"
Global Const $BONAPARTE_ROOM_OFFSET_X = 136
Global Const $BONAPARTE_ROOM_OFFSET_Y = 25

Global Const $hDll = DllOpen("ntdll.dll")

Main()

Func Main()
    Game_Init()
    Game_Run()
    Game_Shutdown()
EndFunc

Func Engine_CreateState()
    Local $tState[$ENGINE_MAX]

    $tState[$ENGINE_LOGICAL_WIDTH] = $GAME_BASE_WIDTH
    $tState[$ENGINE_LOGICAL_HEIGHT] = $GAME_BASE_HEIGHT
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
    $tState[$ENGINE_HUD_TOP] = $tState[$ENGINE_LOGICAL_HEIGHT] - ($HUD_SOURCE_HEIGHT * $HUD_LOGICAL_SCALE)
    $tState[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($tState[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)
    $tState[$ENGINE_HUD_PRESENT_X] = 0
    $tState[$ENGINE_HUD_PRESENT_Y] = $tState[$ENGINE_WINDOW_HEIGHT] - ($HUD_SOURCE_HEIGHT * $HUD_LOGICAL_SCALE * $tState[$ENGINE_DISPLAY_SCALE])
    $tState[$ENGINE_STATIC_CAMERA_X] = -100000
    $tState[$ENGINE_STATIC_CAMERA_Y] = -100000
    $tState[$ENGINE_STATIC_PROF_X] = -100000
    $tState[$ENGINE_STATIC_PROF_Y] = -100000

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

    $tState[$SCENE_ACTIVE_CLASSROOM] = 2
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
    $tState[$SCENE_PROF_ANIM] = $JAMES_ANIM_IDLE
    $tState[$SCENE_PROF_FRAME] = 0
    $tState[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    $tState[$SCENE_PROF_FACING_BACK] = False
    $tState[$SCENE_PROF_FLIP_X] = False
    $tState[$SCENE_PROF_LEVEL] = 1
    $tState[$SCENE_PROF_SKILL_COUNT] = 3
    $tState[$SCENE_PROF_HP] = 30
    $tState[$SCENE_PROF_HP_MAX] = 30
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
    $tState[$SCENE_TURN_MAX] = 10
    $tState[$SCENE_BONAPARTE_ALT_HEAD] = False
    $tState[$SCENE_SKULLY_FLIP] = False
    $tState[$SCENE_VIDEOPROJECTEUR_ON] = False
    $tState[$SCENE_VIDEOPROJECTEUR_ON_2] = False
    $tState[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False
    Scene_ApplySchoolLayout($tState, $tState[$SCENE_ACTIVE_CLASSROOM])
    Return $tState
EndFunc

Func Scene_ApplySchoolLayout(ByRef $tState, $iClassroomIndex)
    $tState[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_SCHOOL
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

Func Scene_IsSchool()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_SCHOOL)
EndFunc

Func Scene_IsStaffRoom()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM)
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

Func StaffRoom_FormatRemainingTime()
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

Func Student_CaptureBeatenLastCourse()
    ReDim $g_aStudentsBeatenLastCourse[0]

    For $i = 0 To UBound($g_aStudents) - 1
        ; In staff room context, consider a student beaten if both visible resources reached zero.
        If ($g_aStudents[$i][$STUDENT_HP] + $g_aStudents[$i][$STUDENT_BOREDOM]) > 0 Then
            ContinueLoop
        EndIf

        Local $iCount = UBound($g_aStudentsBeatenLastCourse)
        ReDim $g_aStudentsBeatenLastCourse[$iCount + 1]
        $g_aStudentsBeatenLastCourse[$iCount] = $i
    Next
EndFunc

Func StaffRoom_GetAssistantAsset($iSlotIndex)
    Local $aAssistantAssets[8] = [$ASSET_ASSIST_DWAYNE, $ASSET_ASSIST_EDDY, $ASSET_ASSIST_MUZOT, $ASSET_ASSIST_NUKE, $ASSET_ASSIST_PEGGY, $ASSET_ASSIST_SHERLOCK, $ASSET_ASSIST_TIPPEX, $ASSET_ASSIST_TIZOC]
    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aStaffRoomAssistantSlots) Then
        Return -1
    EndIf

    Local $iAssistantIndex = $g_aStaffRoomAssistantSlots[$iSlotIndex]
    If $iAssistantIndex < 0 Or $iAssistantIndex >= UBound($aAssistantAssets) Then
        Return -1
    EndIf

    Return $aAssistantAssets[$iAssistantIndex]
EndFunc

Func Hud_GetSkillSlotCount()
    If Scene_IsStaffRoom() Then
        Return 4
    EndIf

    Local $iProfSkillCount = $g_tScene[$SCENE_PROF_SKILL_COUNT]
    If $iProfSkillCount < 1 Then
        Return 1
    EndIf
    If $iProfSkillCount > UBound($g_aProfTurnSkills) Then
        Return UBound($g_aProfTurnSkills)
    EndIf
    Return $iProfSkillCount
EndFunc

Func Scene_SyncCameraWorldBounds()
    $g_tCamera[$CAMERA_WORLD_WIDTH] = $g_tScene[$SCENE_WORLD_WIDTH]
    $g_tCamera[$CAMERA_WORLD_HEIGHT] = $g_tScene[$SCENE_WORLD_HEIGHT]
EndFunc

Func Scene_SetActiveScene($iSceneType)
    $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = 0
    $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = 0
    $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
    $g_iHudHoverType = $HUD_SLOT_NONE
    $g_iHudHoverIndex = -1
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
    $g_hTeacherSpecialAnimTimer = 0
    $g_iTeacherSpecialTargetStudent = -1
    $g_bTeacherSpecialImpactTriggered = False
    $g_tScene[$SCENE_PROF_AUTO_TARGET_X] = 0
    $g_tScene[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $g_tScene[$SCENE_PROF_RESTING] = False
    $g_tScene[$SCENE_PROF_REST_TIMER] = 0
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    ScenePath_ClearCurrentPath()
    Hud_ClearSelection()
    Student_ClearActiveGlowSelection()

    Switch $iSceneType
        Case $SCENE_TYPE_STAFF_ROOM
            $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
            $g_iSchoolTurnMaxBeforeStaffRoom = $g_tScene[$SCENE_TURN_MAX]
            Student_CaptureBeatenLastCourse()
            StaffRoom_EnsureChronoStarted()
            Scene_ApplyStaffRoomLayout($g_tScene)
        Case Else
            Scene_ApplySchoolLayout($g_tScene, $g_tScene[$SCENE_ACTIVE_CLASSROOM])
            If $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
                $g_tScene[$SCENE_TURN_ELAPSED] = $g_iSchoolTurnElapsedBeforeStaffRoom
            EndIf
            If $g_iSchoolTurnMaxBeforeStaffRoom > 0 Then
                $g_tScene[$SCENE_TURN_MAX] = $g_iSchoolTurnMaxBeforeStaffRoom
            EndIf
    EndSwitch

    Scene_SyncCameraWorldBounds()
    $g_tCamera[$CAMERA_INTRO_TIMER] = TimerInit()
    Render_InvalidateAllCaches()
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
    Scene_ApplySchoolLayout($g_tScene, $iClassroomIndex)
    Scene_SyncCameraWorldBounds()
    Scene_InvalidateTableLayoutCache()
    Scene_RefreshStudentSeatWorldPositions()
    Render_RebuildStaticScene()
EndFunc

Func Game_Init()
    _GDIPlus_Startup()
    Game_SetTimerPrecision(True)
    Save_Init()
    Game_CreateWindow()
    Render_LoadBitmapFont()
    Render_CreateTargets()
    Game_ShowLoadingScreen()
    Render_LoadAssets()
    Render_PrewarmHudEffectCaches()
    Render_PrewarmTeacherGlowCache()
    Data_LoadReferenceData()
    If Not Save_LoadGame() Then
        Scene_BuildClassroom()
    EndIf
    Hud_SyncDisplayedResources()

    $g_tCamera[$CAMERA_X] = 270
    $g_tCamera[$CAMERA_Y] = 90
    $g_tCamera[$CAMERA_INTRO_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FRAME_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FPS_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FPS_WATCHDOG_LOW_MS] = 0
    $g_tEngine[$ENGINE_FPS_WATCHDOG_ACTIVE] = False
    Render_RebuildStaticScene()
EndFunc

Func Game_CreateWindow()
    $g_tEngine[$ENGINE_GUI] = GUICreate($GAME_TITLE, $g_tEngine[$ENGINE_WINDOW_WIDTH], $g_tEngine[$ENGINE_WINDOW_HEIGHT], Default, ($g_tEngine[$ENGINE_WINDOW_HEIGHT] < @DesktopHeight ? Default : -26))
    GUISetOnEvent($GUI_EVENT_CLOSE, Game_Stop, $g_tEngine[$ENGINE_GUI])
    GUISetBkColor(0x111116, $g_tEngine[$ENGINE_GUI])
    GUIRegisterMsg($WM_ERASEBKGND, Game_WMEraseBkgnd)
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

    Local $sLoading = "Chargement..."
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
            $g_tEngine[$ENGINE_LOGICAL_BITMAP] = _WinAPI_CreateCompatibleBitmap($g_tEngine[$ENGINE_PRESENT_DC], $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
            If $g_tEngine[$ENGINE_LOGICAL_BITMAP] <> 0 Then
                $g_tEngine[$ENGINE_LOGICAL_HBITMAP] = _WinAPI_SelectObject($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_tEngine[$ENGINE_LOGICAL_BITMAP])
                $g_tEngine[$ENGINE_LOGICAL_GFX] = _GDIPlus_GraphicsCreateFromHDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
            EndIf
            _WinAPI_SetStretchBltMode($g_tEngine[$ENGINE_PRESENT_DC], $COLORONCOLOR)
        EndIf
    EndIf
    $g_tEngine[$ENGINE_STATIC_BITMAP] = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    $g_tEngine[$ENGINE_STATIC_GFX] = _GDIPlus_ImageGetGraphicsContext($g_tEngine[$ENGINE_STATIC_BITMAP])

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

    Render_CreateHudCache()
    Render_DisposeStaffRoomChronoTextCache()

    $g_hFontFamily = _GDIPlus_FontFamilyCreate("Arial")
    $g_hSmallFontFamily = Render_CreatePrivateFontFamily("assets/fonts/1893_small.ttf", $g_hSmallFontCollection, $g_sSmallFontInternalName, "small")
    If $g_hSmallFontFamily = 0 Then
        $g_hSmallFontFamily = _GDIPlus_FontFamilyCreate("Arial")
    EndIf
    $g_hDigitalFontFamily = Render_CreatePrivateFontFamily("assets/fonts/537_DS-Digital.ttf", $g_hDigitalFontCollection, $g_sDigitalFontInternalName, "DS-Digital")
    If $g_hDigitalFontFamily = 0 Then
        $g_hDigitalFontFamily = _GDIPlus_FontFamilyCreate("Arial")
    EndIf
    $g_hStringFormat = _GDIPlus_StringFormatCreate()
EndFunc

Func Render_CreateHudCache()
    Render_DisposeHudCache()

    Local $iHudHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_tEngine[$ENGINE_HUD_TOP]
    If $iHudHeight < 1 Then
        Return
    EndIf

    $g_hHudBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $iHudHeight)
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

    $g_hDetailOverlayBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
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

    $g_hHoverCardBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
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
    $g_aAssets[$ASSET_DOOR_CLOSE] = Render_LoadImage("assets/images/classroom/door_close.png")
    If $g_aAssets[$ASSET_DOOR_CLOSE] <> 0 Then
        $g_aAssets[$ASSET_DOOR_CLOSE_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DOOR_CLOSE], Render_GetAssetWidth($ASSET_DOOR_CLOSE), Render_GetAssetHeight($ASSET_DOOR_CLOSE))
    EndIf
    $g_aAssets[$ASSET_DOOR_OPEN] = Render_LoadImage("assets/images/classroom/door_open.png")
    If $g_aAssets[$ASSET_DOOR_OPEN] <> 0 Then
        $g_aAssets[$ASSET_DOOR_OPEN_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DOOR_OPEN], Render_GetAssetWidth($ASSET_DOOR_OPEN), Render_GetAssetHeight($ASSET_DOOR_OPEN))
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
    If $g_aAssets[$ASSET_CANAPE2] <> 0 Then
        $g_aAssets[$ASSET_CANAPE2_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_CANAPE2], Render_GetAssetWidth($ASSET_CANAPE2), Render_GetAssetHeight($ASSET_CANAPE2))
    EndIf
    
    $g_aAssets[$ASSET_CANAPE3] = Render_LoadImage("assets/images/home/canape3.png")
    $g_aAssets[$ASSET_CANAPE4] = Render_LoadImage("assets/images/home/canap4.png")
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
    $g_aAssets[$ASSET_DESK_ORDI] = Render_LoadImage("assets/images/classroom/deco_bureau_ordi.png")
    If $g_aAssets[$ASSET_DESK_ORDI] <> 0 Then
        $g_aAssets[$ASSET_DESK_ORDI_FLIP] = Render_CreateMirroredSpriteSheet($g_aAssets[$ASSET_DESK_ORDI], Render_GetAssetWidth($ASSET_DESK_ORDI), Render_GetAssetHeight($ASSET_DESK_ORDI))
    EndIf
    $g_aAssets[$ASSET_DESK_STUFF] = Render_LoadImage("assets/images/classroom/deco_stuff-desktop.png")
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
    $g_aAssets[$ASSET_HUD_ACTION_SWAP] = Render_LoadImage("assets/images/special_actions/swap.png")
    $g_aAssets[$ASSET_HUD_ACTION_CHOOSE_PET] = Render_LoadImage("assets/images/special_actions/ChoosePet.png")
    $g_aAssets[$ASSET_ICON_ITEM_0] = Render_LoadImage("assets/images/usables/Heal_0.png")
    $g_aAssets[$ASSET_ICON_ITEM_1] = Render_LoadImage("assets/images/usables/eponge.png")
    $g_aAssets[$ASSET_ICON_ITEM_2] = Render_LoadImage("assets/images/usables/bullet.png")
    $g_aAssets[$ASSET_ICON_ITEM_3] = Render_LoadImage("assets/images/usables/bg_icons.png")
    $g_aAssets[$ASSET_SKILL_0] = Render_LoadImage("assets/images/skills/active/0.png")
    $g_aAssets[$ASSET_SKILL_1] = Render_LoadImage("assets/images/skills/active/1.png")
    $g_aAssets[$ASSET_SKILL_2] = Render_LoadImage("assets/images/skills/active/2.png")
    $g_aAssets[$ASSET_SKILL_3] = Render_LoadImage("assets/images/skills/active/3.png")
    $g_aAssets[$ASSET_SKILL_4] = Render_LoadImage("assets/images/skills/active/4.png")
    $g_aAssets[$ASSET_SKILL_5] = Render_LoadImage("assets/images/skills/active/5.png")
    $g_aAssets[$ASSET_SKILL_6] = Render_LoadImage("assets/images/skills/active/6.png")
    $g_aAssets[$ASSET_SKILL_ADD] = Render_LoadImage("assets/images/skills/active/add.png")
    $g_aAssets[$ASSET_SKILL_OFFCLASS_REPOS] = Render_LoadImage("assets/images/skills/off_class/repos.png")
    $g_aAssets[$ASSET_SKILL_OFFCLASS_CORRECT] = Render_LoadImage("assets/images/skills/off_class/correct.png")
    $g_aAssets[$ASSET_SKILL_OFFCLASS_REDIGER_COURS_2] = Render_LoadImage("assets/images/skills/off_class/redigerCours2.png")
    $g_aAssets[$ASSET_SKILL_OFFCLASS_MALADIE] = Render_LoadImage("assets/images/skills/off_class/maladie.png")
    $g_aAssets[$ASSET_SCREEN_1] = Render_LoadImage("assets/images/gfx/screen-1.png")
    $g_aAssets[$ASSET_SCREEN_2] = Render_LoadImage("assets/images/gfx/screen-2.png")
    $g_hRoomMaskImage = Render_LoadImage("assets/images/classroom/mask.png")
EndFunc

Func Render_LoadImage($sPath)
    Local $sFullPath = Game_ProjectPath($sPath)
    If Not FileExists($sFullPath) Then
        Return 0
    EndIf

    Local $hImage = _GDIPlus_ImageLoadFromFile($sFullPath)
    If $hImage = 0 Then
        Return 0
    EndIf

    Return $hImage
EndFunc

Func Render_LoadBitmapFont()
    Render_DisposeBitmapFont()

    $g_hBitmapFontImage = Render_LoadImage("assets/fonts/teacher_story_pixel.png")
    If $g_hBitmapFontImage = 0 Then
        Return
    EndIf

    Local $sJsonPath = Game_ProjectPath("assets/fonts/teacher_story_pixel.json")
    If Not FileExists($sJsonPath) Then
        Return
    EndIf

    Local $sJson = FileRead($sJsonPath)
    If @error Or $sJson = "" Then
        Return
    EndIf

    Local $aMatch = StringRegExp($sJson, '"lineHeight"\s*:\s*(\d+)', 1)
    If IsArray($aMatch) Then
        $g_iBitmapFontLineHeight = Number($aMatch[0])
    EndIf
    $aMatch = StringRegExp($sJson, '"baselineBottomPadding"\s*:\s*(\d+)', 1)
    If IsArray($aMatch) Then
        $g_iBitmapFontBaselineBottomPadding = Number($aMatch[0])
    EndIf
    $aMatch = StringRegExp($sJson, '"defaultLetterSpacing"\s*:\s*(\d+)', 1)
    If IsArray($aMatch) Then
        $g_iBitmapFontLetterSpacing = Number($aMatch[0])
    EndIf

    Local $aGlyphMatches = StringRegExp($sJson, '(?s)"((?:[^"\\]|\\.)+)":\s*\{\s*"x":\s*(-?\d+),\s*"y":\s*(-?\d+),\s*"w":\s*(\d+),\s*"h":\s*(\d+),\s*"xAdvance":\s*(\d+),\s*"xOffset":\s*(-?\d+),\s*"yOffset":\s*(-?\d+)', 3)
    If Not IsArray($aGlyphMatches) Then
        Return
    EndIf

    Local $iGlyphCount = Int(UBound($aGlyphMatches) / 8)
    ReDim $g_aBitmapFontChars[$iGlyphCount]
    ReDim $g_aBitmapFontGlyphs[$iGlyphCount][7]

    Local $iWrite = 0
    For $i = 0 To UBound($aGlyphMatches) - 8 Step 8
        $g_aBitmapFontChars[$iWrite] = Render_DecodeJsonString($aGlyphMatches[$i])
        $g_aBitmapFontGlyphs[$iWrite][0] = Number($aGlyphMatches[$i + 1]) ; x
        $g_aBitmapFontGlyphs[$iWrite][1] = Number($aGlyphMatches[$i + 2]) ; y
        $g_aBitmapFontGlyphs[$iWrite][2] = Number($aGlyphMatches[$i + 3]) ; w
        $g_aBitmapFontGlyphs[$iWrite][3] = Number($aGlyphMatches[$i + 4]) ; h
        $g_aBitmapFontGlyphs[$iWrite][4] = Number($aGlyphMatches[$i + 5]) ; xAdvance
        $g_aBitmapFontGlyphs[$iWrite][5] = Number($aGlyphMatches[$i + 6]) ; xOffset
        $g_aBitmapFontGlyphs[$iWrite][6] = Number($aGlyphMatches[$i + 7]) ; yOffset
        $iWrite += 1
    Next
EndFunc

Func Render_DisposeBitmapFont()
    If $g_hBitmapFontImage <> 0 Then
        _GDIPlus_ImageDispose($g_hBitmapFontImage)
    EndIf
    For $i = 0 To UBound($g_aBitmapFontTintImages) - 1
        If $g_aBitmapFontTintImages[$i] <> 0 Then
            _GDIPlus_ImageDispose($g_aBitmapFontTintImages[$i])
        EndIf
    Next
    $g_hBitmapFontImage = 0
    ReDim $g_aBitmapFontChars[0]
    ReDim $g_aBitmapFontGlyphs[0][7]
    ReDim $g_aBitmapFontTintColors[0]
    ReDim $g_aBitmapFontTintImages[0]
    $g_iBitmapFontLineHeight = 0
    $g_iBitmapFontBaselineBottomPadding = 0
    $g_iBitmapFontLetterSpacing = 1
EndFunc

Func Render_DecodeJsonString($sValue)
    $sValue = StringReplace($sValue, '\"', '"')
    $sValue = StringReplace($sValue, "\\", Chr(92))
    Return $sValue
EndFunc

Func Render_FindBitmapFontGlyphIndex($sChar)
    For $i = 0 To UBound($g_aBitmapFontChars) - 1
        If $g_aBitmapFontChars[$i] == $sChar Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Render_CreateTintedBitmapFontImage($iColor)
    If $g_hBitmapFontImage = 0 Then
        Return 0
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($g_hBitmapFontImage)
    Local $iHeight = _GDIPlus_ImageGetHeight($g_hBitmapFontImage)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    Local $hTintedBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight)
    If $hTintedBitmap = 0 Then
        Return 0
    EndIf

    Local $tSourceData, $tTintedData
    $tSourceData = _GDIPlus_BitmapLockBits($g_hBitmapFontImage, 0, 0, $iWidth, $iHeight, $tSourceData, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hTintedBitmap)
        Return 0
    EndIf

    $tTintedData = _GDIPlus_BitmapLockBits($hTintedBitmap, 0, 0, $iWidth, $iHeight, $tTintedData, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($g_hBitmapFontImage, $tSourceData)
        _GDIPlus_BitmapDispose($hTintedBitmap)
        Return 0
    EndIf

    Local $iSourceStride = Abs(DllStructGetData($tSourceData, "Stride"))
    Local $iTintedStride = Abs(DllStructGetData($tTintedData, "Stride"))
    Local $tSourceBuffer = DllStructCreate("byte[" & ($iSourceStride * $iHeight) & "]", DllStructGetData($tSourceData, "Scan0"))
    Local $tTintedBuffer = DllStructCreate("byte[" & ($iTintedStride * $iHeight) & "]", DllStructGetData($tTintedData, "Scan0"))
    Local $iColorA = BitAND(BitShift($iColor, 24), 0xFF)
    Local $iColorR = BitAND(BitShift($iColor, 16), 0xFF)
    Local $iColorG = BitAND(BitShift($iColor, 8), 0xFF)
    Local $iColorB = BitAND($iColor, 0xFF)
    Local $bTinted = False

    If Render_EnsureBitmapTintProc() Then
        Local $tParams = DllStructCreate("align 1;" & _
                "ptr Source;" & _
                "dword SourceStride;" & _
                "ptr Dest;" & _
                "dword DestStride;" & _
                "dword Width;" & _
                "dword Height;" & _
                "dword Color")
        DllStructSetData($tParams, "Source", DllStructGetData($tSourceData, "Scan0"))
        DllStructSetData($tParams, "SourceStride", $iSourceStride)
        DllStructSetData($tParams, "Dest", DllStructGetData($tTintedData, "Scan0"))
        DllStructSetData($tParams, "DestStride", $iTintedStride)
        DllStructSetData($tParams, "Width", $iWidth)
        DllStructSetData($tParams, "Height", $iHeight)
        DllStructSetData($tParams, "Color", $iColor)
        Local $aResult = DllCallAddress("uint", $g_aBitmapTintProc[0], "ptr", DllStructGetPtr($tParams))
        $bTinted = (Not @error And IsArray($aResult) And $aResult[0] <> 0)
    EndIf

    If Not $bTinted Then
        For $y = 0 To $iHeight - 1
            Local $iSourceRow = ($y * $iSourceStride) + 1
            Local $iTintedRow = ($y * $iTintedStride) + 1
            For $x = 0 To $iWidth - 1
                Local $iSourcePixel = $iSourceRow + ($x * 4)
                Local $iTintedPixel = $iTintedRow + ($x * 4)
                Local $iSourceAlpha = DllStructGetData($tSourceBuffer, 1, $iSourcePixel + 3)
                Local $iFinalAlpha = Int(($iSourceAlpha * $iColorA) / 255)

                DllStructSetData($tTintedBuffer, 1, $iColorB, $iTintedPixel)
                DllStructSetData($tTintedBuffer, 1, $iColorG, $iTintedPixel + 1)
                DllStructSetData($tTintedBuffer, 1, $iColorR, $iTintedPixel + 2)
                DllStructSetData($tTintedBuffer, 1, $iFinalAlpha, $iTintedPixel + 3)
            Next
        Next
    EndIf

    _GDIPlus_BitmapUnlockBits($hTintedBitmap, $tTintedData)
    _GDIPlus_BitmapUnlockBits($g_hBitmapFontImage, $tSourceData)
    Return $hTintedBitmap
EndFunc

Func Render_GetBitmapFontImageForColor($iColor = 0xFFFFFFFF)
    If $iColor = 0xFFFFFFFF Then
        Return $g_hBitmapFontImage
    EndIf

    For $i = 0 To UBound($g_aBitmapFontTintColors) - 1
        If $g_aBitmapFontTintColors[$i] = $iColor Then
            Return $g_aBitmapFontTintImages[$i]
        EndIf
    Next

    Local $hTintedBitmap = Render_CreateTintedBitmapFontImage($iColor)
    If $hTintedBitmap = 0 Then
        Return $g_hBitmapFontImage
    EndIf

    Local $iNewIndex = UBound($g_aBitmapFontTintColors)
    ReDim $g_aBitmapFontTintColors[$iNewIndex + 1]
    ReDim $g_aBitmapFontTintImages[$iNewIndex + 1]
    $g_aBitmapFontTintColors[$iNewIndex] = $iColor
    $g_aBitmapFontTintImages[$iNewIndex] = $hTintedBitmap
    Return $hTintedBitmap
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

Func Render_NormalizeFontSize($iSize)
    $iSize = Int($iSize)
    If $iSize < 1 Then
        $iSize = 1
    EndIf
    Return $iSize * 6
EndFunc

Func Render_GetFont($iSize)
    $iSize = Int($iSize)
    If $iSize < 1 Then
        $iSize = 1
    EndIf
    If $iSize >= UBound($g_aFonts) Then
        Return _GDIPlus_FontCreate($g_hFontFamily, $iSize, 0)
    EndIf
    If $g_aFonts[$iSize] = 0 Then
        $g_aFonts[$iSize] = _GDIPlus_FontCreate($g_hFontFamily, $iSize, 0)
    EndIf
    Return $g_aFonts[$iSize]
EndFunc

Func Render_GetSmallFont($iSize)
    If $g_hSmallFontFamily = 0 Then
        Return Render_GetFont($iSize)
    EndIf
    $iSize = Render_NormalizeFontSize($iSize)
    If $iSize >= UBound($g_aSmallFonts) Then
        Return _GDIPlus_FontCreate($g_hSmallFontFamily, $iSize, 0)
    EndIf
    If $g_aSmallFonts[$iSize] = 0 Then
        $g_aSmallFonts[$iSize] = _GDIPlus_FontCreate($g_hSmallFontFamily, $iSize, 0)
    EndIf
    Return $g_aSmallFonts[$iSize]
EndFunc

Func Render_GetDigitalFont($iSize)
    If $g_hDigitalFontFamily = 0 Then
        Return Render_GetFont($iSize)
    EndIf
    $iSize = Int($iSize)
    If $iSize < 1 Then
        $iSize = 1
    EndIf
    If $iSize >= UBound($g_aDigitalFonts) Then
        Return _GDIPlus_FontCreate($g_hDigitalFontFamily, $iSize, 0)
    EndIf
    If $g_aDigitalFonts[$iSize] = 0 Then
        $g_aDigitalFonts[$iSize] = _GDIPlus_FontCreate($g_hDigitalFontFamily, $iSize, 0)
    EndIf
    Return $g_aDigitalFonts[$iSize]
EndFunc

Func Render_CreatePrivateFontFamily($sRelativeFontPath, ByRef $hFontCollection, ByRef $sFontInternalName, $sFallbackFamilyName = "")
    If $hFontCollection <> 0 Then
        _GDIPlus_FontPrivateCollectionDispose($hFontCollection)
        $hFontCollection = 0
    EndIf

    $sFontInternalName = ""

    Local $sFontPath = Game_ProjectPath($sRelativeFontPath)
    If Not FileExists($sFontPath) Then
        Return 0
    EndIf

    $sFontInternalName = _WinAPI_GetFontResourceInfo($sFontPath, Default, 1)
    If $sFontInternalName = "" Then
        $sFontInternalName = $sFallbackFamilyName
    EndIf

    $hFontCollection = _GDIPlus_FontPrivateCreateCollection()
    If $hFontCollection = 0 Then
        Return 0
    EndIf

    _GDIPlus_FontPrivateAddFont($hFontCollection, $sFontPath)

    Local $hFontFamily = 0
    If $sFontInternalName <> "" Then
        $hFontFamily = _GDIPlus_FontFamilyCreateFromCollection($sFontInternalName, $hFontCollection)
    EndIf
    If $hFontFamily = 0 And $sFallbackFamilyName <> "" And $sFallbackFamilyName <> $sFontInternalName Then
        $hFontFamily = _GDIPlus_FontFamilyCreateFromCollection($sFallbackFamilyName, $hFontCollection)
    EndIf
    Return $hFontFamily
EndFunc

Func Render_MeasureSmallText($hGraphics, $sText, $iSize)
    If $g_hStringFormat = 0 Then
        Return SetError(1, 0, 0)
    EndIf
    Local $hFont = Render_GetSmallFont($iSize)
    If $hFont = 0 Then
        Return SetError(2, 0, 0)
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return SetError(3, 0, 0)
    EndIf

    Local $aMeasure[2]
    $aMeasure[0] = Int(DllStructGetData($aInfo[0], "Width") + 0.5) + ($SMALL_TEXT_PADDING_X * 2)
    $aMeasure[1] = Int(DllStructGetData($aInfo[0], "Height") + 0.5) + ($SMALL_TEXT_PADDING_Y * 2)
    Return $aMeasure
EndFunc

Func Render_DrawSmallTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetSmallFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX + $SMALL_TEXT_PADDING_X, $iY + $SMALL_TEXT_PADDING_Y, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT_SMALL)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)

    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iOutlineColor, $fAlpha = 1.0, $iOutlineOffset = 1)
    If $hGraphics = 0 Or $sText = "" Then
        Return
    EndIf
    If $iOutlineOffset < 0 Then
        $iOutlineOffset = 0
    EndIf

    Local $aMeasure = Render_MeasureSmallText($hGraphics, $sText, $iSize)
    If Not IsArray($aMeasure) Then
        Return
    EndIf

    Local $iTextWidth = $aMeasure[0]
    Local $iTextHeight = $aMeasure[1]
    If $iTextWidth < 1 Then
        $iTextWidth = Render_NormalizeFontSize($iSize)
    EndIf
    If $iTextHeight < 1 Then
        $iTextHeight = Render_NormalizeFontSize($iSize)
    EndIf

    Local $iBitmapWidth = $iTextWidth + ($iOutlineOffset * 2)
    Local $iBitmapHeight = $iTextHeight + ($iOutlineOffset * 2)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iBitmapWidth, $iBitmapHeight)
    If $hBitmap = 0 Then
        Return
    EndIf

    Local $hBitmapGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hBitmapGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hBitmapGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hBitmapGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hBitmapGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hBitmapGraphics, $TEXT_RENDER_HINT_SMALL)
    _GDIPlus_GraphicsClear($hBitmapGraphics, 0x00000000)

    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, 0, $iOutlineOffset, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset * 2, $iOutlineOffset, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset, 0, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset, $iOutlineOffset * 2, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset, $iOutlineOffset, $iSize, $iColor, $iTextWidth, $iTextHeight)

    Local $iDrawX = $iX - $iOutlineOffset
    Local $iDrawY = $iY - $iOutlineOffset
    If $fAlpha >= 0.999 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight)
    Else
        Local $hAttributes = Render_CreateFadeImageAttributes($fAlpha)
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight, $hAttributes)
            _GDIPlus_ImageAttributesDispose($hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight)
        EndIf
    EndIf

    _GDIPlus_GraphicsDispose($hBitmapGraphics)
    _GDIPlus_BitmapDispose($hBitmap)
EndFunc

Func Render_DrawDigitalTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetDigitalFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)

    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sText, $iRightX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    Local $iTextWidth = Render_MeasureDigitalTextWidth($hGraphics, $sText, $iSize)
    Local $iDrawX = $iRightX - $iTextWidth
    If $iLayoutWidth < $iTextWidth Then
        $iLayoutWidth = $iTextWidth
    EndIf
    Render_DrawDigitalTextOnGraphics($hGraphics, $sText, $iDrawX, $iY, $iSize, $iColor, $iLayoutWidth, $iLayoutHeight)
EndFunc

Func Render_MeasureDigitalTextWidth($hGraphics, $sText, $iSize)
    If $g_hStringFormat = 0 Then
        Return 0
    EndIf
    Local $hFont = Render_GetDigitalFont($iSize)
    If $hFont = 0 Then
        Return 0
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf

    Return Int(DllStructGetData($aInfo[0], "Width"))
EndFunc

Func Render_DisposeStaffRoomChronoTextCache()
    If $g_hStaffRoomChronoTextBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hStaffRoomChronoTextBitmap)
    EndIf
    $g_hStaffRoomChronoTextBitmap = 0
    $g_sStaffRoomChronoTextCacheKey = ""
EndFunc

Func Render_EnsureStaffRoomChronoTextCache($sTime, $iWidth, $iHeight, $iMainSize, $iSmallSize)
    If $sTime = $g_sStaffRoomChronoTextCacheKey And $g_hStaffRoomChronoTextBitmap <> 0 Then
        Return
    EndIf

    Render_DisposeStaffRoomChronoTextCache()

    If $iWidth < 1 Or $iHeight < 1 Then
        Return
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight)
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
    $g_hStaffRoomChronoTextBitmap = $hBitmap
    $g_sStaffRoomChronoTextCacheKey = $sTime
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

Func Render_CreateMirroredSpriteSheet($hSourceImage, $iFrameWidth, $iFrameHeight)
    If $hSourceImage = 0 Then
        Return 0
    EndIf

    Local $iSheetWidth = _GDIPlus_ImageGetWidth($hSourceImage)
    Local $iSheetHeight = _GDIPlus_ImageGetHeight($hSourceImage)
    If $iSheetWidth < 1 Or $iSheetHeight < 1 Then
        Return 0
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iSheetWidth, $iSheetHeight)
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
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

    Local $iRows = Int($iSheetHeight / $iFrameHeight)
    Local $iCols = Int($iSheetWidth / $iFrameWidth)

    For $iRow = 0 To $iRows - 1
        For $iCol = 0 To $iCols - 1
            Local $iSrcX = $iCol * $iFrameWidth
            Local $iSrcY = $iRow * $iFrameHeight
            Local $iDstX = $iSrcX

            _GDIPlus_GraphicsTranslateTransform($hGraphics, $iDstX + $iFrameWidth, 0)
            _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSourceImage, $iSrcX, $iSrcY, $iFrameWidth, $iFrameHeight, 0, $iSrcY, $iFrameWidth, $iFrameHeight)
            _GDIPlus_GraphicsResetTransform($hGraphics)
        Next
    Next

    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

Func Render_CreateFadedSpriteSheet($hSourceImage, $iFrameWidth, $iFrameHeight, $iAlpha = 30)
    If $hSourceImage = 0 Then
        Return 0
    EndIf

    Local $iSheetWidth = _GDIPlus_ImageGetWidth($hSourceImage)
    Local $iSheetHeight = _GDIPlus_ImageGetHeight($hSourceImage)
    If $iSheetWidth < 1 Or $iSheetHeight < 1 Then
        Return 0
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iSheetWidth, $iSheetHeight)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Local $iRows = Int($iSheetHeight / $iFrameHeight)
    Local $iCols = Int($iSheetWidth / $iFrameWidth)
    Local $tSrcData = _GDIPlus_BitmapLockBits($hSourceImage, 0, 0, $iSheetWidth, $iSheetHeight, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Local $tDstData = _GDIPlus_BitmapLockBits($hBitmap, 0, 0, $iSheetWidth, $iSheetHeight, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($hSourceImage, $tSrcData)
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Local $iSrcStride = Abs($tSrcData.Stride)
    Local $iDstStride = Abs($tDstData.Stride)
    Local $tSrcBytes = DllStructCreate("byte[" & ($iSrcStride * $iSheetHeight) & "]", $tSrcData.Scan0)
    Local $tDstBytes = DllStructCreate("byte[" & ($iDstStride * $iSheetHeight) & "]", $tDstData.Scan0)

    For $iRow = 0 To $iRows - 1
        For $iCol = 0 To $iCols - 1
            Local $iFrameX = $iCol * $iFrameWidth
            Local $iFrameY = $iRow * $iFrameHeight

            For $y = 0 To $iFrameHeight - 1
                Local $iSrcRow = $iFrameY + $y
                Local $iDstRow = $iFrameY + $y
                Local $iSrcRowOffset = $iSrcRow * $iSrcStride
                Local $iDstRowOffset = $iDstRow * $iDstStride
                If $tSrcData.Stride < 0 Then
                    $iSrcRowOffset = ($iSheetHeight - 1 - $iSrcRow) * $iSrcStride
                EndIf
                If $tDstData.Stride < 0 Then
                    $iDstRowOffset = ($iSheetHeight - 1 - $iDstRow) * $iDstStride
                EndIf

                For $x = 0 To $iFrameWidth - 1
                    Local $iColOffset = $iFrameX + $x
                    Local $iSrcOffset = $iSrcRowOffset + ($iColOffset * 4)
                    Local $iAlphaValue = DllStructGetData($tSrcBytes, 1, $iSrcOffset + 4)
                    If $iAlphaValue = 0 Then
                        ContinueLoop
                    EndIf

                    Local $iDstOffset = $iDstRowOffset + ($iColOffset * 4)
                    DllStructSetData($tDstBytes, 1, DllStructGetData($tSrcBytes, 1, $iSrcOffset + 1), $iDstOffset + 1)
                    DllStructSetData($tDstBytes, 1, DllStructGetData($tSrcBytes, 1, $iSrcOffset + 2), $iDstOffset + 2)
                    DllStructSetData($tDstBytes, 1, DllStructGetData($tSrcBytes, 1, $iSrcOffset + 3), $iDstOffset + 3)
                    DllStructSetData($tDstBytes, 1, Int(($iAlphaValue * $iAlpha) / 255), $iDstOffset + 4)
                Next
            Next
        Next
    Next

    _GDIPlus_BitmapUnlockBits($hBitmap, $tDstData)
    _GDIPlus_BitmapUnlockBits($hSourceImage, $tSrcData)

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
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iScaledSize, $iScaledSize)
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

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight)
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

Func Render_GetHudGlowRingCount($bSelected)
    If $bSelected Then
        Return 5
    EndIf
    Return 3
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

Func Render_GetHudGlowKernel($bSelected)
    If $bSelected Then
        If UBound($g_aHudGlowKernelStrong, 1) = 0 Then
            $g_aHudGlowKernelStrong = Render_BuildGlowKernelOffsets(Render_GetHudGlowRingCount(True), 0xFFEF7C, True)
        EndIf
        Return $g_aHudGlowKernelStrong
    EndIf

    If UBound($g_aHudGlowKernelSoft, 1) = 0 Then
        $g_aHudGlowKernelSoft = Render_BuildGlowKernelOffsets(Render_GetHudGlowRingCount(False), 0xFFEF7C, False)
    EndIf
    Return $g_aHudGlowKernelSoft
EndFunc

Func Render_GetJamesGlowKernel($iGlowColorRGB)
    If UBound($g_aJamesGlowKernel, 1) = 0 Or $g_iJamesGlowKernelColorRGB <> $iGlowColorRGB Then
        $g_aJamesGlowKernel = Render_BuildGlowKernelOffsets($JAMES_GLOW_RING_COUNT, $iGlowColorRGB, True)
        $g_iJamesGlowKernelColorRGB = $iGlowColorRGB
    EndIf
    Return $g_aJamesGlowKernel
EndFunc

Func Render_GetStudentHoverGlowKernel()
    If UBound($g_aStudentHoverGlowKernel, 1) = 0 Then
        Local $iRadius = 3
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

                Switch $iRing
                    Case 1
                        $aKernelOffsets[$iKernelIndex][2] = 0xFF
                        $aKernelOffsets[$iKernelIndex][3] = 0xFF
                        $aKernelOffsets[$iKernelIndex][4] = 0xFF
                        $aKernelOffsets[$iKernelIndex][5] = 0xFF
                    Case 2
                        $aKernelOffsets[$iKernelIndex][2] = 0xFF
                        $aKernelOffsets[$iKernelIndex][3] = 0xFF
                        $aKernelOffsets[$iKernelIndex][4] = 0xA0
                        $aKernelOffsets[$iKernelIndex][5] = 0xA0
                    Case Else
                        $aKernelOffsets[$iKernelIndex][2] = 0xFF
                        $aKernelOffsets[$iKernelIndex][3] = 0xFF
                        $aKernelOffsets[$iKernelIndex][4] = 0xA0
                        $aKernelOffsets[$iKernelIndex][5] = 0x10
                EndSwitch
            Next
        Next

        $g_aStudentHoverGlowKernel = $aKernelOffsets
    EndIf
    Return $g_aStudentHoverGlowKernel
EndFunc

Func Render_GetStudentSelectableGlowKernel()
    If UBound($g_aStudentSelectableGlowKernel, 1) = 0 Then
        Local $iRadius = $JAMES_GLOW_RING_COUNT - Render_ScaledSize(1)
        If $iRadius < 1 Then
            $iRadius = 1
        EndIf
        $g_aStudentSelectableGlowKernel = Render_BuildGlowKernelOffsets($iRadius, $STUDENT_GLOW_COLOR_RGB, False)
    EndIf
    Return $g_aStudentSelectableGlowKernel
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

    Local $tSourceData, $tGlowData
    $tSourceData = _GDIPlus_BitmapLockBits($hSourceBitmap, 0, 0, $iSourceWidth, $iSourceHeight, $tSourceData, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hGlowBitmap)
        Return 0
    EndIf

    $tGlowData = _GDIPlus_BitmapLockBits($hGlowBitmap, 0, 0, $iGlowWidth, $iGlowHeight, $tGlowData, $GDIP_PXF32ARGB)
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

    Local $tSourceData, $tGrayData
    $tSourceData = _GDIPlus_BitmapLockBits($hSourceBitmap, 0, 0, $iWidth, $iHeight, $tSourceData, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hGrayBitmap)
        _GDIPlus_BitmapDispose($hSourceBitmap)
        Return 0
    EndIf

    $tGrayData = _GDIPlus_BitmapLockBits($hGrayBitmap, 0, 0, $iWidth, $iHeight, $tGrayData, $GDIP_PXF32ARGB)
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

Func Render_GetHudOrangeButtonGlowAsset()
    If $g_hHudOrangeButtonGlowBitmap = 0 Then
        $g_hHudOrangeButtonGlowBitmap = Render_CreateHudOrangeButtonGlowBitmap()
    EndIf
    Return $g_hHudOrangeButtonGlowBitmap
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

Func Render_DrawStaffRoomInteractiveGlows($hGraphics)
    Local $iStaffRoomGlowPulseMs = 80
    Local $bSharingExperience = ($g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD)
    Local $bCanGlowRest = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 0)
    Local $bCanGlowCorrect = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1)
    Local $bCanGlowShare = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 2)
    Local $iChairWorldX = $STAFF_ROOM_RENDER_X + 159
    Local $iChairWorldY = $STAFF_ROOM_RENDER_Y + 28

    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET Then
        Local $fDeltaX = $STAFF_ROOM_SHARE_EXPERIENCE_X - $g_tScene[$SCENE_PROF_X]
        Local $fDeltaY = $STAFF_ROOM_SHARE_EXPERIENCE_Y - $g_tScene[$SCENE_PROF_Y]
        Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))
        If $fDistance < $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_TRIGGER Then
            Local $fPushRatio = 1 - ($fDistance / $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_TRIGGER)
            Local $fChairPushX = 0
            Local $fChairPushY = 0
            If $fPushRatio < 0 Then
                $fPushRatio = 0
            ElseIf $fPushRatio > 1 Then
                $fPushRatio = 1
            EndIf
            $fChairPushX = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_X * $fPushRatio
            $fChairPushY = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_Y * $fPushRatio
            If $fChairPushX >= 0 Then
                $iChairWorldX += Int($fChairPushX + 0.5)
            Else
                $iChairWorldX += Int($fChairPushX - 0.5)
            EndIf
            If $fChairPushY >= 0 Then
                $iChairWorldY += Int($fChairPushY + 0.5)
            Else
                $iChairWorldY += Int($fChairPushY - 0.5)
            EndIf
        EndIf
    EndIf

    If $bCanGlowShare And Not $bSharingExperience Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_ORDI, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18, $iStaffRoomGlowPulseMs)
    EndIf
    If $bCanGlowRest Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_CANAPE2_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54, $iStaffRoomGlowPulseMs)
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ORDI, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18)
    If $bSharingExperience Then
        Render_DrawStaffRoomComputerScreenToGraphics($hGraphics, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18)
    Else
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iChairWorldX, $iChairWorldY)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CANAPE2_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW, $STAFF_ROOM_RENDER_X + 31, $STAFF_ROOM_RENDER_Y + 61)
EndFunc

Func Render_DrawStaffRoomComputerScreenToGraphics($hGraphics, $iWorldX, $iWorldY)
    Local $iScreenAsset = $ASSET_SCREEN_1
    If $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 Then
        If Mod(Int(TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) / 140), 2) = 1 Then
            $iScreenAsset = $ASSET_SCREEN_2
        EndIf
    EndIf
    If $g_aAssets[$iScreenAsset] = 0 Then
        Return
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $iScreenAsset, $iWorldX, $iWorldY - 1)
EndFunc

Func Render_DrawStaffRoomDoorToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf

    Local $iDoorX = $STAFF_ROOM_RENDER_X + 198
    Local $iDoorY = $STAFF_ROOM_RENDER_Y + 28
    Local $iDoorAsset = $ASSET_DOOR_CLOSE_FLIP
    If $g_bStaffRoomDoorOpen Then
        $iDoorAsset = $ASSET_DOOR_OPEN_FLIP
        $iDoorX += Render_GetAssetWidth($ASSET_DOOR_CLOSE_FLIP) - Render_GetAssetWidth($ASSET_DOOR_OPEN_FLIP)/2 + 1
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $iDoorAsset, $iDoorX, $iDoorY)
EndFunc

Func Render_CreateBitmapFromImageFrame($hImage, $iSrcX, $iSrcY, $iSrcWidth, $iSrcHeight)
    If $hImage = 0 Or $iSrcWidth < 1 Or $iSrcHeight < 1 Then
        Return 0
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iSrcWidth, $iSrcHeight)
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
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, $iSrcX, $iSrcY, $iSrcWidth, $iSrcHeight, 0, 0, $iSrcWidth, $iSrcHeight)
    _GDIPlus_GraphicsDispose($hGraphics)

    Return $hBitmap
EndFunc

Func Render_CreateMirroredBitmap($hSourceBitmap)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hSourceBitmap)
    Local $iHeight = _GDIPlus_ImageGetHeight($hSourceBitmap)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight)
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
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    _GDIPlus_GraphicsTranslateTransform($hGraphics, $iWidth, 0)
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hSourceBitmap, 0, 0, $iWidth, $iHeight)
    _GDIPlus_GraphicsResetTransform($hGraphics)
    _GDIPlus_GraphicsDispose($hGraphics)

    Return $hBitmap
EndFunc

Func Render_CreateJamesGlowBitmap($hSourceBitmap, $iGlowColorRGB = $JAMES_GLOW_COLOR_RGB)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iRadius = $JAMES_GLOW_RING_COUNT
    Local $iPadding = $JAMES_GLOW_PADDING
    Local $aKernelOffsets = Render_GetJamesGlowKernel($iGlowColorRGB)
    Return Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
EndFunc

Func Render_DisposeTeacherGlowCache()
    For $iAnim = 0 To UBound($g_aJamesGlowBitmap) - 1
        For $iFrame = 0 To UBound($g_aJamesGlowBitmap, 2) - 1
            If $g_aJamesGlowBitmap[$iAnim][$iFrame] <> 0 Then
                _GDIPlus_BitmapDispose($g_aJamesGlowBitmap[$iAnim][$iFrame])
                $g_aJamesGlowBitmap[$iAnim][$iFrame] = 0
            EndIf
            If $g_aJamesGlowFlipBitmap[$iAnim][$iFrame] <> 0 Then
                _GDIPlus_BitmapDispose($g_aJamesGlowFlipBitmap[$iAnim][$iFrame])
                $g_aJamesGlowFlipBitmap[$iAnim][$iFrame] = 0
            EndIf
        Next
    Next
EndFunc

Func Render_PrewarmTeacherGlowCache()
    Render_DisposeTeacherGlowCache()
    If $g_aAssets[$ASSET_PROF_BODY] = 0 Then
        Return
    EndIf

    For $iAnim = 0 To UBound($g_aJamesFrameCounts) - 1
        Local $iFrameCount = Teacher_GetAnimationFrameCount($iAnim)
        If $iFrameCount < 1 Then
            ContinueLoop
        EndIf
        If $iFrameCount > $JAMES_GLOW_MAX_FRAMES Then
            $iFrameCount = $JAMES_GLOW_MAX_FRAMES
        EndIf

        For $iFrame = 0 To $iFrameCount - 1
            Local $hFrameBitmap = Render_CreateBitmapFromImageFrame($g_aAssets[$ASSET_PROF_BODY], $iFrame * $JAMES_FRAME_WIDTH, $iAnim * $JAMES_FRAME_HEIGHT, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT)
            If $hFrameBitmap = 0 Then
                ContinueLoop
            EndIf

            $g_aJamesGlowBitmap[$iAnim][$iFrame] = Render_CreateJamesGlowBitmap($hFrameBitmap)
            If $g_aJamesGlowBitmap[$iAnim][$iFrame] <> 0 Then
                $g_aJamesGlowFlipBitmap[$iAnim][$iFrame] = Render_CreateMirroredBitmap($g_aJamesGlowBitmap[$iAnim][$iFrame])
            EndIf
            _GDIPlus_BitmapDispose($hFrameBitmap)
        Next
    Next
EndFunc

Func Render_GetTeacherGlowBitmap($iAnim, $iFrame, $bFlipX = False)
    If $iAnim < 0 Or $iAnim >= UBound($g_aJamesGlowBitmap) Then
        Return 0
    EndIf
    If $iFrame < 0 Or $iFrame >= UBound($g_aJamesGlowBitmap, 2) Then
        Return 0
    EndIf

    If $bFlipX Then
        Return $g_aJamesGlowFlipBitmap[$iAnim][$iFrame]
    EndIf
    Return $g_aJamesGlowBitmap[$iAnim][$iFrame]
EndFunc

Func Data_LoadReferenceData()
    Data_LoadCharacters("docs/caracteres.csv")
    Data_LoadSkills("docs/capacites.csv")
EndFunc

Func Data_LoadCharacters($sPath)
    Local $aLines
    If Not _FileReadToArray(Game_ProjectPath($sPath), $aLines) Then
        Return
    EndIf

    ReDim $g_aCharacters[$aLines[0] - 1][2]
    Local $iWrite = 0

    For $i = 2 To $aLines[0]
        Local $aCols = StringSplit($aLines[$i], ";", 2)
        If UBound($aCols) >= 2 Then
            $g_aCharacters[$iWrite][0] = $aCols[0]
            $g_aCharacters[$iWrite][1] = $aCols[1]
            $iWrite += 1
        EndIf
    Next

    ReDim $g_aCharacters[$iWrite][2]
EndFunc

Func Data_LoadSkills($sPath)
    Local $aLines
    If Not _FileReadToArray(Game_ProjectPath($sPath), $aLines) Then
        Return
    EndIf

    ReDim $g_aSkills[$aLines[0] - 1][3]
    Local $iWrite = 0

    For $i = 2 To $aLines[0]
        Local $aCols = StringSplit($aLines[$i], ";", 2)
        If UBound($aCols) >= 3 Then
            $g_aSkills[$iWrite][0] = $aCols[0]
            $g_aSkills[$iWrite][1] = $aCols[1]
            $g_aSkills[$iWrite][2] = $aCols[2]
            $iWrite += 1
        EndIf
    Next

    ReDim $g_aSkills[$iWrite][3]
EndFunc

Func Scene_BuildClassroom()
    Scene_GenerateTables()
    Scene_GenerateStudents()
    Student_BuildTintLayers()
    Skills_RollTurnHand()

    Scene_SyncCameraWorldBounds()
EndFunc

Func Scene_GenerateTables()
    ReDim $g_aTables[0][$TABLE_MAX]
    Scene_InvalidateTableLayoutCache()
    Local $aSeatMask[$CLASSROOM_LAYOUT_ROWS][$CLASSROOM_LAYOUT_COLS]
    Scene_GenerateSeatMask($aSeatMask)

    For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
        For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
            If $aSeatMask[$iRow][$iCol] Then
                Scene_AddTableFixed($iRow, $iCol)
            EndIf
        Next
    Next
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
    Local $aNamePool = StringSplit("Agathe|Josephine|Nadia|Romain|Basile|Melissa|Lina|Hugo|Salome|Axel|Yanis|Chloe|Sofiane|Noemie|Luna|Malik", "|", 2)
    Local $iStudentCount = 3 + Int($g_tScene[$SCENE_PROF_LEVEL] / 5) + Random(0, 3, 1)
    If UBound($g_aCharacters) = 0 Then
        ReDim $g_aCharacters[3][2]
        $g_aCharacters[0][0] = "Violent"
        $g_aCharacters[0][1] = "Demenageur"
        $g_aCharacters[1][0] = "Coeur tendre"
        $g_aCharacters[1][1] = "Reconfort"
        $g_aCharacters[2][0] = "Curieux"
        $g_aCharacters[2][1] = "Gros cerveau"
    EndIf
    If $iStudentCount > UBound($g_aTables) Then
        $iStudentCount = UBound($g_aTables)
    EndIf
    If $iStudentCount > 8 Then
        $iStudentCount = 8
    EndIf
    If $iStudentCount < 0 Then
        $iStudentCount = 0
    EndIf

    ReDim $g_aStudents[$iStudentCount][$STUDENT_MAX]

    For $i = 0 To $iStudentCount - 1
        Local $iCharIndex = Mod($i + Random(0, UBound($g_aCharacters) - 1, 1), UBound($g_aCharacters))
        Local $sCharacter = $g_aCharacters[$iCharIndex][0]
        Local $sSkill = $g_aCharacters[$iCharIndex][1]
        Local $iSeatIndex = $i
        Local $sSkillDesc = Data_GetSkillDescription($sSkill)

        $g_aStudents[$i][$STUDENT_NAME] = $aNamePool[Mod($i, UBound($aNamePool))]
        $g_aStudents[$i][$STUDENT_CHARACTER] = $sCharacter
        $g_aStudents[$i][$STUDENT_SKILL] = $sSkill
        $g_aStudents[$i][$STUDENT_SKILL_DESC] = $sSkillDesc
        $g_aStudents[$i][$STUDENT_GRADE] = Random(0, 20, 1)
        $g_aStudents[$i][$STUDENT_HP_MAX] = Random(3, 7, 1)
        $g_aStudents[$i][$STUDENT_HP] = Random(1, $g_aStudents[$i][$STUDENT_HP_MAX], 1)
        $g_aStudents[$i][$STUDENT_BOREDOM_MAX] = Random(0, 4, 1)
        If $g_aStudents[$i][$STUDENT_BOREDOM_MAX] > 0 Then
            $g_aStudents[$i][$STUDENT_BOREDOM] = Random(0, $g_aStudents[$i][$STUDENT_BOREDOM_MAX], 1)
        Else
            $g_aStudents[$i][$STUDENT_BOREDOM] = 0
        EndIf
        $g_aStudents[$i][$STUDENT_EFFECTS] = Scene_RandomStudentEffects()
        $g_aStudents[$i][$STUDENT_ROW] = $g_aTables[$iSeatIndex][$TABLE_ROW]
        $g_aStudents[$i][$STUDENT_COL] = $g_aTables[$iSeatIndex][$TABLE_COL]
        $g_aStudents[$i][$STUDENT_SEATED] = True
        $g_aStudents[$i][$STUDENT_SPRITE_ID] = Mod($i, 8)
        $g_aStudents[$i][$STUDENT_SEX] = Random(0, 1, 1)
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
EndFunc

Func Skills_EnsureTurnHand()
    If $g_iProfSkillHandTurnMarker <> $g_tScene[$SCENE_TURN_ELAPSED] Then
        Skills_RollTurnHand()
    EndIf
EndFunc

Func Skills_RollTurnHand()
    Local $aUnlocked[0]

    For $i = 0 To UBound($g_aProfSkillUnlocked) - 1
        If $g_aProfSkillUnlocked[$i] <> 0 Then
            ReDim $aUnlocked[UBound($aUnlocked) + 1]
            $aUnlocked[UBound($aUnlocked) - 1] = $i
        EndIf
    Next

    If UBound($aUnlocked) = 0 Then
        For $i = 0 To UBound($g_aProfTurnSkills) - 1
            $g_aProfTurnSkills[$i] = -1
        Next
        $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
        Return
    EndIf

    Local $iHandSize = $g_tScene[$SCENE_PROF_SKILL_COUNT]
    If $iHandSize < 1 Then
        $iHandSize = 1
    ElseIf $iHandSize > UBound($g_aProfTurnSkills) Then
        $iHandSize = UBound($g_aProfTurnSkills)
    EndIf

    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        $g_aProfTurnSkills[$i] = -1
    Next

    Local $aPool = $aUnlocked
    For $i = 0 To $iHandSize - 1
        If UBound($aPool) = 0 Then
            ExitLoop
        EndIf

        Local $iPick = Random(0, UBound($aPool) - 1, 1)
        $g_aProfTurnSkills[$i] = $aPool[$iPick]

        For $j = $iPick To UBound($aPool) - 2
            $aPool[$j] = $aPool[$j + 1]
        Next
        ReDim $aPool[UBound($aPool) - 1]
    Next

    $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
    Hud_ValidateSelection()
EndFunc

Func Skills_ResetUnlockedDefaults()
    For $i = 0 To UBound($g_aProfSkillUnlocked) - 1
        $g_aProfSkillUnlocked[$i] = 0
    Next

    For $i = 0 To 5
        $g_aProfSkillUnlocked[$i] = 1
    Next
EndFunc

Func Student_RandomHairTint()
    Local $aColors[8] = [0xFF22170F, 0xFF4A2B16, 0xFF6F4525, 0xFF8A5B2A, 0xFFB27A3A, 0xFFC9B16A, 0xFF5A221E, 0xFF2B2B30]
    Return $aColors[Random(0, UBound($aColors) - 1, 1)]
EndFunc

Func Student_RandomClothTint()
    Local $aColors[12] = [0xFF4C78D1, 0xFFD15A4C, 0xFF4FAF6B, 0xFFD1A84C, 0xFF8A62D1, 0xFF3AA7A3, 0xFFC46A9B, 0xFF5C7A8A, 0xFFB55A3C, 0xFF758C42, 0xFF6C5AAE, 0xFFB84F72]
    Return $aColors[Random(0, UBound($aColors) - 1, 1)]
EndFunc

Func Student_BuildTintLayers()
    Student_DisposeTintLayers()
    ReDim $g_aStudentTintLayers[UBound($g_aStudents)][3]
    ReDim $g_aStudentTintWidths[UBound($g_aStudents)][3]
    ReDim $g_aStudentTintHeights[UBound($g_aStudents)][3]

    For $i = 0 To UBound($g_aStudents) - 1
        Local $iSexRow = $g_aStudents[$i][$STUDENT_SEX]
        $g_aStudentTintLayers[$i][0] = Render_CreateTintedLayer($ASSET_STUDENT_BAS, $g_aStudents[$i][$STUDENT_BOTTOM_ID] * 11, $iSexRow * 6, 11, 6, $g_aStudents[$i][$STUDENT_BOTTOM_TINT])
        $g_aStudentTintLayers[$i][1] = Render_CreateTintedLayer($ASSET_STUDENT_TOPS, $g_aStudents[$i][$STUDENT_TOP_ID] * 13, $iSexRow * 11, 13, 11, $g_aStudents[$i][$STUDENT_TOP_TINT])
        $g_aStudentTintLayers[$i][2] = Render_CreateTintedLayer($ASSET_STUDENT_HAIR, $g_aStudents[$i][$STUDENT_HAIR_ID] * 23, $iSexRow * 19, 23, 19, $g_aStudents[$i][$STUDENT_HAIR_TINT])
        $g_aStudentTintWidths[$i][0] = 11
        $g_aStudentTintWidths[$i][1] = 13
        $g_aStudentTintWidths[$i][2] = 23
        $g_aStudentTintHeights[$i][0] = 6
        $g_aStudentTintHeights[$i][1] = 11
        $g_aStudentTintHeights[$i][2] = 19
    Next

    Student_RebuildCompositeCache()
EndFunc

Func Student_DisposeTintLayers()
    For $i = 0 To UBound($g_aStudentTintLayers) - 1
        For $j = 0 To 2
            If $g_aStudentTintLayers[$i][$j] <> 0 Then
                _GDIPlus_BitmapDispose($g_aStudentTintLayers[$i][$j])
            EndIf
        Next
    Next
    ReDim $g_aStudentTintLayers[0][3]
    ReDim $g_aStudentTintWidths[0][3]
    ReDim $g_aStudentTintHeights[0][3]
EndFunc

Func Student_DisposeCompositeCache()
    For $i = 0 To UBound($g_aStudentCompositeLower) - 1
        If $g_aStudentCompositeLower[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentCompositeLower[$i])
        EndIf
        If $g_aStudentCompositeUpper[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentCompositeUpper[$i])
        EndIf
        If $i < UBound($g_aStudentGlowBitmap) And $g_aStudentGlowBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentGlowBitmap[$i])
        EndIf
        If $i < UBound($g_aStudentActiveGlowBitmap) And $g_aStudentActiveGlowBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentActiveGlowBitmap[$i])
        EndIf
        If $i < UBound($g_aStudentSelectableGlowBitmap) And $g_aStudentSelectableGlowBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentSelectableGlowBitmap[$i])
        EndIf
    Next
    ReDim $g_aStudentCompositeLower[0]
    ReDim $g_aStudentCompositeUpper[0]
    ReDim $g_aStudentCompositeLowerWidth[0]
    ReDim $g_aStudentCompositeLowerHeight[0]
    ReDim $g_aStudentCompositeUpperWidth[0]
    ReDim $g_aStudentCompositeUpperHeight[0]
    ReDim $g_aStudentGlowBitmap[0]
    ReDim $g_aStudentActiveGlowBitmap[0]
    ReDim $g_aStudentSelectableGlowBitmap[0]
    ReDim $g_aStudentGlowActive[0]
EndFunc

Func Student_DisposeBarsCache()
    For $i = 0 To UBound($g_aStudentBarsBitmap) - 1
        If $g_aStudentBarsBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentBarsBitmap[$i])
        EndIf
    Next
    ReDim $g_aStudentBarsBitmap[0]
    ReDim $g_aStudentBarsWidth[0]
    ReDim $g_aStudentBarsHeight[0]
    ReDim $g_aStudentBarsOffsetX[0]
    ReDim $g_aStudentBarsAnchorOffsetX[0]
    ReDim $g_aStudentBarsStateAreaWidth[0]
    ReDim $g_aStudentBarsValuesStartOffsetX[0]
    ReDim $g_aStudentBarsHp[0]
    ReDim $g_aStudentBarsBoredom[0]
    ReDim $g_aStudentBarsState[0]
EndFunc

Func Student_InitBarsCache()
    Student_DisposeBarsCache()
    ReDim $g_aStudentBarsBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentBarsWidth[UBound($g_aStudents)]
    ReDim $g_aStudentBarsHeight[UBound($g_aStudents)]
    ReDim $g_aStudentBarsOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentBarsAnchorOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentBarsStateAreaWidth[UBound($g_aStudents)]
    ReDim $g_aStudentBarsValuesStartOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentBarsHp[UBound($g_aStudents)]
    ReDim $g_aStudentBarsBoredom[UBound($g_aStudents)]
    ReDim $g_aStudentBarsState[UBound($g_aStudents)]

    For $i = 0 To UBound($g_aStudents) - 1
        Local $iAsset = 0
        Local $iSpriteWidth = 0
        Local $iSpriteHeight = 0
        Local $iDrawSpriteWidth = 0
        Local $iDrawSpriteHeight = 0
        Local $iStepWidth = 0
        Local $iPadLeft = 0
        Local $iPadRight = 0
        Local $iStateWidth = 0
        Local $iTotalWidth = 0
        Local $iStateMask = Student_EffectTypeMask(String($g_aStudents[$i][$STUDENT_EFFECTS]))
        If Student_GetBarLayoutMetrics($g_aStudents[$i][$STUDENT_HP] + $g_aStudents[$i][$STUDENT_BOREDOM], $iStateMask, $iAsset, $iSpriteWidth, $iSpriteHeight, $iDrawSpriteWidth, $iDrawSpriteHeight, $iStepWidth, $iPadLeft, $iPadRight, $iStateWidth, $iTotalWidth) Then
            $g_aStudentBarsAnchorOffsetX[$i] = Int($iTotalWidth / 2) + $iPadLeft
            $g_aStudentBarsStateAreaWidth[$i] = $iStateWidth
            $g_aStudentBarsValuesStartOffsetX[$i] = $g_aStudentBarsAnchorOffsetX[$i] - $iPadLeft - $iStateWidth
        Else
            $g_aStudentBarsAnchorOffsetX[$i] = 0
            $g_aStudentBarsStateAreaWidth[$i] = 0
            $g_aStudentBarsValuesStartOffsetX[$i] = 0
        EndIf

        $g_aStudentBarsHp[$i] = -1
        $g_aStudentBarsBoredom[$i] = -1
        $g_aStudentBarsState[$i] = -999
    Next
EndFunc

Func Student_RebuildCompositeCache()
    Student_DisposeCompositeCache()
    ReDim $g_aStudentCompositeLower[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeUpper[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeLowerWidth[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeLowerHeight[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeUpperWidth[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeUpperHeight[UBound($g_aStudents)]
    ReDim $g_aStudentGlowBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentActiveGlowBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentSelectableGlowBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentGlowActive[UBound($g_aStudents)]

    For $i = 0 To UBound($g_aStudents) - 1
        $g_aStudentCompositeLower[$i] = Student_CreateCompositeLowerBitmap($i)
        $g_aStudentCompositeUpper[$i] = Student_CreateCompositeUpperBitmap($i)
        $g_aStudentGlowBitmap[$i] = Student_CreateGlowBitmap($i)
        $g_aStudentActiveGlowBitmap[$i] = Student_CreateActiveGlowBitmap($i)
        $g_aStudentSelectableGlowBitmap[$i] = Student_CreateSelectableGlowBitmap($i)
        $g_aStudentGlowActive[$i] = False
        $g_aStudentCompositeLowerWidth[$i] = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
        $g_aStudentCompositeLowerHeight[$i] = Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT)
        $g_aStudentCompositeUpperWidth[$i] = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
        $g_aStudentCompositeUpperHeight[$i] = Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT)
    Next

    Student_InitBarsCache()
EndFunc

Func Student_CreateGlowSourceBitmap($iIndex)
    Local $iWidth = $STUDENT_COMPOSITE_WIDTH
    Local $iHeight = $STUDENT_COMPOSITE_HEIGHT
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight)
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
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

    If $g_aStudentCompositeLower[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aStudentCompositeLower[$iIndex], 0, 0, _GDIPlus_ImageGetWidth($g_aStudentCompositeLower[$iIndex]), _GDIPlus_ImageGetHeight($g_aStudentCompositeLower[$iIndex]), 0, 0, $iWidth, $iHeight)
    Else
        Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, -$STUDENT_COMPOSITE_LEFT, -$STUDENT_COMPOSITE_TOP)
    EndIf

    If $g_aStudentCompositeUpper[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aStudentCompositeUpper[$iIndex], 0, 0, _GDIPlus_ImageGetWidth($g_aStudentCompositeUpper[$iIndex]), _GDIPlus_ImageGetHeight($g_aStudentCompositeUpper[$iIndex]), 0, 0, $iWidth, $iHeight)
    Else
        Student_DrawCompositeUpperToGraphics($hGraphics, $iIndex, -$STUDENT_COMPOSITE_LEFT, -$STUDENT_COMPOSITE_TOP)
    EndIf

    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

Func Student_CreateGlowBitmap($iIndex)
    Local $hSourceBitmap = Student_CreateGlowSourceBitmap($iIndex)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_GetStudentHoverGlowKernel()
    Local $iPadding = 5
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Student_CreateActiveGlowBitmap($iIndex)
    Local $hSourceBitmap = Student_CreateGlowSourceBitmap($iIndex)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_GetJamesGlowKernel($JAMES_GLOW_COLOR_RGB)
    Local $iPadding = $JAMES_GLOW_PADDING
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Student_CreateSelectableGlowBitmap($iIndex)
    Local $hSourceBitmap = Student_CreateGlowSourceBitmap($iIndex)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_GetStudentSelectableGlowKernel()
    Local $iPadding = $JAMES_GLOW_PADDING - 1
    If $iPadding < 1 Then
        $iPadding = 1
    EndIf
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Student_ShouldGlow($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowActive) Then
        Return False
    EndIf
    Return ($g_aStudentGlowActive[$iIndex] Or (Scene_IsStudentSelectionMode() And $iIndex = $g_tEngine[$ENGINE_HOVER_STUDENT]))
EndFunc

Func Student_ClearActiveGlowSelection()
    For $i = 0 To UBound($g_aStudentGlowActive) - 1
        $g_aStudentGlowActive[$i] = False
    Next
EndFunc

Func Student_GetActiveGlowSelectedIndex()
    For $i = 0 To UBound($g_aStudentGlowActive) - 1
        If $g_aStudentGlowActive[$i] Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Student_ToggleActiveGlowSelection($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowActive) Then
        Return False
    EndIf

    If $g_aStudentGlowActive[$iIndex] Then
        $g_aStudentGlowActive[$iIndex] = False
        Return True
    EndIf

    Student_ClearActiveGlowSelection()
    $g_aStudentGlowActive[$iIndex] = True
    Return True
EndFunc

Func Student_ShouldShowSelectableGlow($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $g_aStudentGlowActive[$iIndex] Then
        Return False
    EndIf
    If $iIndex = $g_tEngine[$ENGINE_HOVER_STUDENT] Then
        Return False
    EndIf
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_NONE Then
        Return False
    EndIf
    Return Scene_IsStudentSelectionMode()
EndFunc

Func Student_CreateCompositeLowerBitmap($iIndex)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0(Render_ScaledSize($STUDENT_COMPOSITE_WIDTH), Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT))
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
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

    Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, Render_ScaledOffset(-$STUDENT_COMPOSITE_LEFT), Render_ScaledOffset(-$STUDENT_COMPOSITE_TOP))

    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

Func Student_CreateCompositeUpperBitmap($iIndex)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0(Render_ScaledSize($STUDENT_COMPOSITE_WIDTH), Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT))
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
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

    Student_DrawCompositeUpperToGraphics($hGraphics, $iIndex, Render_ScaledOffset(-$STUDENT_COMPOSITE_LEFT), Render_ScaledOffset(-$STUDENT_COMPOSITE_TOP))

    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

Func Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    Local $iFootFrame = 0
    If Not $g_aStudents[$iIndex][$STUDENT_SEATED] Then
        $iFootFrame = Int(Mod(@MSEC + ($iIndex * 70), 720) / 120)
    EndIf

    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_LEGS, 0, 0, 8, 5, $iDstX + Render_ScaledSize(2), $iDstY + Render_ScaledSize(15))
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_TORSO, 0, 0, 10, 5, $iDstX + Render_ScaledSize(1), $iDstY + Render_ScaledSize(10))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iIndex][1], $g_aStudentTintWidths[$iIndex][1], $g_aStudentTintHeights[$iIndex][1], $iDstX + Render_ScaledOffset(0), $iDstY + Render_ScaledOffset(9))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iIndex][0], $g_aStudentTintWidths[$iIndex][0], $g_aStudentTintHeights[$iIndex][0], $iDstX + Render_ScaledSize(1), $iDstY + Render_ScaledSize(15))
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_FOOT, $iFootFrame * 11, 0, 11, 5, $iDstX + Render_ScaledSize(2), $iDstY + Render_ScaledSize(15))
EndFunc

Func Student_DrawCompositeUpperToGraphics($hGraphics, $iIndex, $iDstX, $iDstY, $iArmsIndex = 8)
    Local $iSexRow = $g_aStudents[$iIndex][$STUDENT_SEX]

    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_ARMS, $iArmsIndex * 17, $iSexRow * 19, 17, 19, $iDstX + Render_ScaledOffset(-3), $iDstY + Render_ScaledOffset(0))
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_HEAD, $g_aStudents[$iIndex][$STUDENT_HEAD_ID] * 12, 0, 12, 10, $iDstX - 1, $iDstY)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_EYES, $g_aStudents[$iIndex][$STUDENT_EYES_ID] * 8, 0, 8, 5, $iDstX + Render_ScaledOffset(1), $iDstY + Render_ScaledOffset(2))
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_MOUTH, $g_aStudents[$iIndex][$STUDENT_MOUTH_IDLE_ID] * 7, $iSexRow * 5, 7, 5, $iDstX + Render_ScaledOffset(2), $iDstY + Render_ScaledOffset(7))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iIndex][2], $g_aStudentTintWidths[$iIndex][2], $g_aStudentTintHeights[$iIndex][2], $iDstX + Render_ScaledOffset(-4), $iDstY + Render_ScaledOffset(-6))
EndFunc

Func Scene_RandomStudentEffects()
    Local $iRoll = Random(0, 100, 1)
    If $iRoll < 25 Then
        Local $array = [$STUDENT_EFFECT_TYPE_NEGATIVE, $STUDENT_EFFECT_CATEGORY_NEGATIVE, "Agite", "Perturbe la concentration de l'eleve.", 2]
        Return Student_BuildEffectsString($array)
    ElseIf $iRoll > 75 Then
        Local $array = [$STUDENT_EFFECT_TYPE_POSITIVE, $STUDENT_EFFECT_CATEGORY_POSITIVE, "Motive", "L'eleve se sent motive.", 2]
        Return Student_BuildEffectsString($array)
    EndIf
    Return ""
EndFunc

Func Student_BuildEffectRecord($sType, $sCategory, $sTitle, $sDescription, $iDuration)
    Return $sType & $STUDENT_EFFECT_FIELD_SEP & $sCategory & $STUDENT_EFFECT_FIELD_SEP & $sTitle & $STUDENT_EFFECT_FIELD_SEP & $sDescription & $STUDENT_EFFECT_FIELD_SEP & Int($iDuration)
EndFunc

Func Student_BuildEffectsString($aValues)
    If UBound($aValues) < 5 Then
        Return ""
    EndIf

    Local $sResult = ""
    For $i = 0 To UBound($aValues) - 5 Step 5
        If $sResult <> "" Then
            $sResult &= $STUDENT_EFFECT_RECORD_SEP
        EndIf
        $sResult &= Student_BuildEffectRecord($aValues[$i], $aValues[$i + 1], $aValues[$i + 2], $aValues[$i + 3], $aValues[$i + 4])
    Next
    Return $sResult
EndFunc

Func Student_EffectTypeMask($sEffects)
    If $sEffects = "" Then
        Return 0
    EndIf

    Local $aRecords = StringSplit($sEffects, $STUDENT_EFFECT_RECORD_SEP, 2)
    Local $iMask = 0
    For $i = 0 To UBound($aRecords) - 1
        If $aRecords[$i] = "" Then
            ContinueLoop
        EndIf
        Local $aFields = StringSplit($aRecords[$i], $STUDENT_EFFECT_FIELD_SEP, 2)
        If UBound($aFields) < 5 Then
            ContinueLoop
        EndIf
        Switch StringLower($aFields[0])
            Case $STUDENT_EFFECT_TYPE_POSITIVE
                $iMask = BitOR($iMask, 1)
            Case $STUDENT_EFFECT_TYPE_NEGATIVE, $STUDENT_EFFECT_TYPE_CRITICAL
                $iMask = BitOR($iMask, 2)
        EndSwitch
    Next
    Return $iMask
EndFunc

Func Student_ClearNegativeAndCriticalEffects($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $sEffects = String($g_aStudents[$iStudent][$STUDENT_EFFECTS])
    If $sEffects = "" Then
        Return
    EndIf

    Local $aRecords = StringSplit($sEffects, $STUDENT_EFFECT_RECORD_SEP, 2)
    Local $sKept = ""
    For $i = 0 To UBound($aRecords) - 1
        If $aRecords[$i] = "" Then
            ContinueLoop
        EndIf
        Local $aFields = StringSplit($aRecords[$i], $STUDENT_EFFECT_FIELD_SEP, 2)
        If UBound($aFields) < 5 Then
            ContinueLoop
        EndIf
        If StringLower($aFields[0]) <> $STUDENT_EFFECT_TYPE_POSITIVE Then
            ContinueLoop
        EndIf
        If $sKept <> "" Then
            $sKept &= $STUDENT_EFFECT_RECORD_SEP
        EndIf
        $sKept &= $aRecords[$i]
    Next

    $g_aStudents[$iStudent][$STUDENT_EFFECTS] = $sKept
EndFunc

Func Data_GetSkillDescription($sSkill)
    For $i = 0 To UBound($g_aSkills) - 1
        If $g_aSkills[$i][0] = $sSkill Then
            Return $g_aSkills[$i][1]
        EndIf
    Next

    Return ""
EndFunc

Func Data_GetSkillAsset($sSkill)
    For $i = 0 To UBound($g_aSkills) - 1
        If $g_aSkills[$i][0] = $sSkill Then
            If $i >= 0 And $i <= 6 Then
                Return $ASSET_SKILL_0 + $i
            EndIf
            ExitLoop
        EndIf
    Next

    Return -1
EndFunc

Func Game_Run()
    Local $hFrameTimer
    While $g_tEngine[$ENGINE_RUNNING]
        $hFrameTimer = TimerInit()
        Input_Handle()
        Game_Update()
        Render_Frame()
        Game_SyncFrame($hFrameTimer)
    WEnd
EndFunc

Func Input_Handle()
    If (Not(Engine_IsGameWindowActive())) Then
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
    Static $bF7Down = False
    Static $bF8Down = False
    Static $bF9Down = False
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
    Local $bF7Now = _IsPressed("76")
    Local $bF8Now = _IsPressed("77")
    Local $bF9Now = _IsPressed("78")
    Local $bEnterNow = _IsPressed("0D")
    Local $bCtrlNow = (_IsPressed("11") Or _IsPressed("A2") Or _IsPressed("A3"))
    Local $bAltNow = (_IsPressed("12") Or _IsPressed("A4") Or _IsPressed("A5"))
    Local $iCameraSpeed = 5

    If $bNumpadPlusNow And Not $bNumpadPlusDown Then
        If $bAltNow Then
            Scene_AdjustProfPillCount(1)
        ElseIf $bCtrlNow Then
            Scene_AdjustProfHp(1)
        Else
            Scene_AdjustTurnElapsed(1)
        EndIf
    EndIf
    If $bNumpadMinusNow And Not $bNumpadMinusDown Then
        If $bAltNow Then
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
        Scene_SetActiveScene($SCENE_TYPE_STAFF_ROOM)
    EndIf
    If $bF7Now And Not $bF7Down Then
        ; Temporary debug toggle until the pill gameplay state is wired in.
        $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = Not $g_tScene[$SCENE_PROF_GLOW_ACTIVE]
    EndIf
    If $bF8Now And Not $bF8Down Then
        $g_bScenePathDebugEnabled = Not $g_bScenePathDebugEnabled
    EndIf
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

    If $bCtrlNow Then
        If _IsPressed("25") Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_X] -= $iCameraSpeed
        EndIf
        If _IsPressed("27") Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_X] += $iCameraSpeed
        EndIf
        If _IsPressed("26") Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] -= $iCameraSpeed
        EndIf
        If _IsPressed("28") Then
            $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] += $iCameraSpeed
        EndIf
    Else
        Local $bArrowPressed = (_IsPressed("25") Or _IsPressed("27") Or _IsPressed("26") Or _IsPressed("28"))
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
                If _IsPressed("25") Then
                    $g_iSceneZoneDebugPoint1X -= 1
                    If $g_iSceneZoneDebugPointCount >= 2 Then
                        $g_iSceneZoneDebugPoint2X -= 1
                    EndIf
                    $bTempMoveChanged = True
                EndIf
                If _IsPressed("27") Then
                    $g_iSceneZoneDebugPoint1X += 1
                    If $g_iSceneZoneDebugPointCount >= 2 Then
                        $g_iSceneZoneDebugPoint2X += 1
                    EndIf
                    $bTempMoveChanged = True
                EndIf
                If _IsPressed("26") Then
                    $g_iSceneZoneDebugPoint1Y -= 1
                    If $g_iSceneZoneDebugPointCount >= 2 Then
                        $g_iSceneZoneDebugPoint2Y -= 1
                    EndIf
                    $bTempMoveChanged = True
                EndIf
                If _IsPressed("28") Then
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
                If _IsPressed("25") Then
                    $tempMoveX -= 1
                    $bTempMoveChanged = True
                    ConsoleWrite($tempMoveX & ", " & $tempMoveY & @CRLF)
                EndIf
                If _IsPressed("27") Then
                    $tempMoveX += 1
                    $bTempMoveChanged = True
                    ConsoleWrite($tempMoveX & ", " & $tempMoveY & @CRLF)
                EndIf
                If _IsPressed("26") Then
                    $tempMoveY -= 1
                    $bTempMoveChanged = True
                    ConsoleWrite($tempMoveX & ", " & $tempMoveY & @CRLF)
                EndIf
                If _IsPressed("28") Then
                    $tempMoveY += 1
                    $bTempMoveChanged = True
                    ConsoleWrite($tempMoveX & ", " & $tempMoveY & @CRLF)
                EndIf
            EndIf

            If $bTempMoveChanged And Not $g_bSceneZoneDebugEnabled Then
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
    $bF5Down = $bF5Now
    $bF6Down = $bF6Now
    $bF7Down = $bF7Now
    $bF8Down = $bF8Now
    $bF9Down = $bF9Now

    Local $aCursor = GUIGetCursorInfo($g_tEngine[$ENGINE_GUI])
    If IsArray($aCursor) Then
        $g_tEngine[$ENGINE_MOUSE_X] = Int($aCursor[0] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
        $g_tEngine[$ENGINE_MOUSE_Y] = Int($aCursor[1] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
        If $g_bSceneZoneDebugEnabled Then
            $g_iSceneZoneDebugCursorX = Render_ScreenToWorldX($g_tEngine[$ENGINE_MOUSE_X])
            $g_iSceneZoneDebugCursorY = Render_ScreenToWorldY($g_tEngine[$ENGINE_MOUSE_Y])
        EndIf
        Local $bLeftDown = ($aCursor[2] <> 0)
        Local $bLeftPressed = ($bLeftDown And Not $g_tEngine[$ENGINE_MOUSE_LEFT_DOWN])
        Local $bRightDown = ($aCursor[3] <> 0)
        Local $bRightPressed = ($bRightDown And Not $bMouseRightDown)
        $g_tEngine[$ENGINE_MOUSE_LEFT_DOWN] = $bLeftDown
        $bMouseRightDown = $bRightDown

        If _IsPressed("1B") Then
            $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
        EndIf
        If $g_bSceneZoneDebugEnabled And $bEnterNow And Not $bEnterDown Then
            SceneZoneDebug_CommitCurrentPoint()
        EndIf

        If $g_tScene[$SCENE_SELECTION_MODE] <> 1 Then
            $g_tScene[$SCENE_SELECTION_MODE] = 0
        EndIf

        Hud_UpdateHover($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])

        If $g_bSceneZoneDebugEnabled Then
            If $bLeftPressed Then
                SceneZoneDebug_SelectHoveredAsset()
            EndIf
            $bEnterDown = $bEnterNow
            Return
        EndIf

        If Scene_IsSchool() Then
            $g_tEngine[$ENGINE_HOVER_STUDENT] = Scene_GetHoveredStudent($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])

            If $bLeftPressed Then
                If Hud_HandleLeftClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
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
            If $bLeftPressed Then
                If Not Hud_HandleLeftClick($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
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
        $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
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
    If Scene_HandleStaffRoomGoToClassButtonClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomRestCouchClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomCorrectCopiesClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomShareExperienceClick($iMouseX, $iMouseY) Then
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

    Return False
EndFunc

Func Scene_HandleSwapSeatClick($iMouseX, $iMouseY)
    If Not Hud_IsSwapActionSelected() Then
        Return False
    EndIf

    Local $iSourceStudent = Student_GetActiveGlowSelectedIndex()
    If $iSourceStudent < 0 Then
        Return False
    EndIf

    Local $iTableIndex = Scene_GetHoveredEmptySeatTableIndex($iMouseX, $iMouseY)
    If $iTableIndex < 0 Then
        Return False
    EndIf
    If $g_aTables[$iTableIndex][$TABLE_OCCUPANT] >= 0 Then
        Return False
    EndIf

    Local $bMoved = Scene_MoveStudentToTable($iSourceStudent, $iTableIndex)
    If $bMoved Then
        Scene_ApplySwapActionCooldown()
        Hud_ClearSelection()
    EndIf
    Return $bMoved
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

Func Scene_AdjustTurnElapsed($iDelta)
    Local $iPreviousTurn = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_tScene[$SCENE_TURN_ELAPSED] += $iDelta

    If $g_tScene[$SCENE_TURN_ELAPSED] < 0 Then
        $g_tScene[$SCENE_TURN_ELAPSED] = 0
    ElseIf $g_tScene[$SCENE_TURN_ELAPSED] > $g_tScene[$SCENE_TURN_MAX] Then
        $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
    EndIf

    If $g_tScene[$SCENE_TURN_ELAPSED] <> $iPreviousTurn Then
        Local $iTurnDelta = Abs($g_tScene[$SCENE_TURN_ELAPSED] - $iPreviousTurn)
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
    Local $iOldHp = $g_tScene[$SCENE_PROF_HP]
    $g_tScene[$SCENE_PROF_HP] += $iDelta

    If $g_tScene[$SCENE_PROF_HP] < 0 Then
        $g_tScene[$SCENE_PROF_HP] = 0
    ElseIf $g_tScene[$SCENE_PROF_HP] > $g_tScene[$SCENE_PROF_HP_MAX] Then
        $g_tScene[$SCENE_PROF_HP] = $g_tScene[$SCENE_PROF_HP_MAX]
    EndIf

    Local $iAppliedDelta = $g_tScene[$SCENE_PROF_HP] - $iOldHp
    If $iAppliedDelta <> 0 Then
        Teacher_AnimateHpChange($iAppliedDelta)
    EndIf
EndFunc

Func Student_FormatGrade($fGrade)
    Local $fRounded = Round(Number($fGrade) * 10) / 10
    If Abs($fRounded - Round($fRounded)) < 0.001 Then
        Return String(Int(Round($fRounded)))
    EndIf
    Return $fRounded
EndFunc

Func Teacher_ShowFloatingText($sText, $iRgb)
    If $sText = "" Then
        Return
    EndIf

    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHpChangeScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf

    Local $iBase = UBound($g_aTeacherHpChanges)
    ReDim $g_aTeacherHpChanges[$iBase + 1][10]
    $g_aTeacherHpChanges[$iBase][0] = $iStartX
    $g_aTeacherHpChanges[$iBase][1] = $iStartY
    $g_aTeacherHpChanges[$iBase][2] = 0
    $g_aTeacherHpChanges[$iBase][3] = ($TEACHER_HP_CHANGE_DASH_MS + $TEACHER_HP_CHANGE_FADE_MS) / 1000
    $g_aTeacherHpChanges[$iBase][4] = $g_aTeacherHpChanges[$iBase][3]
    $g_aTeacherHpChanges[$iBase][5] = $TEACHER_HP_CHANGE_TYPE_GAIN
    $g_aTeacherHpChanges[$iBase][6] = $iStartX - Render_ScaledOffset(18)
    $g_aTeacherHpChanges[$iBase][7] = $iStartY - Render_ScaledOffset(8)
    $g_aTeacherHpChanges[$iBase][8] = $sText
    $g_aTeacherHpChanges[$iBase][9] = $iRgb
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

    Teacher_ShowFloatingText("+" & Int($iXpDelta) & "XP", $TEACHER_XP_CHANGE_COLOR)
EndFunc

Func Teacher_AddExperience($iXpDelta)
    If $iXpDelta <= 0 Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_LEVEL] += Int($iXpDelta)
    Teacher_AnimateXpGain($iXpDelta)
    Return True
EndFunc

Func Student_ApplyGradeDelta($iStudent, $fDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $fDelta = 0 Then
        Return
    EndIf

    $g_aStudents[$iStudent][$STUDENT_GRADE] = Round((Number($g_aStudents[$iStudent][$STUDENT_GRADE]) + $fDelta) * 10) / 10
    If $g_aStudents[$iStudent][$STUDENT_GRADE] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_GRADE] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_GRADE] > 20 Then
        $g_aStudents[$iStudent][$STUDENT_GRADE] = 20
    EndIf
EndFunc

Func Student_ApplyCorrectCopiesGradeBonus()
    Local $iAppliedCount = 1
    For $i = 0 To UBound($g_aStudentsBeatenLastCourse) - 1
        Local $iStudent = $g_aStudentsBeatenLastCourse[$i]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        Student_ApplyGradeDelta($iStudent, $GRADE_BONUS_PER_CORRECTED_COPY)
        $iAppliedCount += 1
    Next

    If $iAppliedCount > 0 Then
        Teacher_AnimateGradeGain($GRADE_BONUS_PER_CORRECTED_COPY)
    EndIf
    Return $iAppliedCount
EndFunc

Func Scene_AdjustProfPillCount($iDelta)
    $g_tScene[$SCENE_PROF_PILL_COUNT] += $iDelta

    If $g_tScene[$SCENE_PROF_PILL_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_PILL_COUNT] = 0
    EndIf
EndFunc

Func Teacher_GetDrinkType()
    Local $iDrinkType = Int($g_tScene[$SCENE_PROF_DRINK_TYPE])
    If $iDrinkType < $PROF_DRINK_TYPE_GLASS Or $iDrinkType > $PROF_DRINK_TYPE_JERRICAN Then
        Return $PROF_DRINK_TYPE_GLASS
    EndIf
    Return $iDrinkType
EndFunc

Func Teacher_SetDrinkType($iDrinkType)
    $g_tScene[$SCENE_PROF_DRINK_TYPE] = $iDrinkType
    $g_tScene[$SCENE_PROF_DRINK_TYPE] = Teacher_GetDrinkType()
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

Func Teacher_GetHpChangeScreenPoint(ByRef $iX, ByRef $iY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    Local $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)

    $iX = $iDstX + Render_ScaledOffset(8)
    $iY = $iDstY + Render_ScaledOffset(15)
    Return True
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
    If Not Teacher_GetHpChangeScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf

    Local $iBase = UBound($g_aTeacherHpChanges)
    ReDim $g_aTeacherHpChanges[$iBase + 1][10]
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
EndFunc

Func Teacher_UpdateHpChanges()
    If UBound($g_aTeacherHpChanges) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $iWrite = 0
    Local $iCount = UBound($g_aTeacherHpChanges)
    For $i = 0 To $iCount - 1
        $g_aTeacherHpChanges[$i][3] -= $fDeltaSeconds
        If $g_aTeacherHpChanges[$i][3] > 0 Then
            If $iWrite <> $i Then
                For $j = 0 To 9
                    $g_aTeacherHpChanges[$iWrite][$j] = $g_aTeacherHpChanges[$i][$j]
                Next
            EndIf
            $iWrite += 1
        EndIf
    Next

    If $iWrite <> $iCount Then
        ReDim $g_aTeacherHpChanges[$iWrite][10]
    EndIf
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
    Teacher_Update()
    Camera_Update()
    Hud_UpdateDisplayedResources()
    Teacher_UpdateHpChanges()
    Particles_Update()
    Shockwaves_Update()

    If Scene_IsSchool() Then
        Student_UpdateLossIcons()
        Skills_EnsureTurnHand()
    EndIf
EndFunc

Func Student_UpdateLossIcons()
    If UBound($g_aStudentLossIcons) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aStudentLossIcons) - 1
        Local $fLife = $g_aStudentLossIcons[$i][3] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        $g_aStudentLossIcons[$i][3] = $fLife
        If $iWrite <> $i Then
            For $j = 0 To 12
                $g_aStudentLossIcons[$iWrite][$j] = $g_aStudentLossIcons[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentLossIcons[$iWrite][13]
EndFunc

Func Hud_UpdateDisplayedResources()
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $fHpTarget = $g_tScene[$SCENE_PROF_HP]
    Local $fTurnTarget = $g_tScene[$SCENE_TURN_ELAPSED]
    Local $fLerpFactor = 1 - Exp(-8 * $fDeltaSeconds)

    $g_fHudDisplayedHp += ($fHpTarget - $g_fHudDisplayedHp) * $fLerpFactor
    $g_fHudDisplayedTurnElapsed += ($fTurnTarget - $g_fHudDisplayedTurnElapsed) * $fLerpFactor

    If Abs($g_fHudDisplayedHp - $fHpTarget) < 0.02 Then
        $g_fHudDisplayedHp = $fHpTarget
    EndIf
    If Abs($g_fHudDisplayedTurnElapsed - $fTurnTarget) < 0.02 Then
        $g_fHudDisplayedTurnElapsed = $fTurnTarget
    EndIf
EndFunc

Func Particles_Update()
    If UBound($g_aParticles) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    Local $fBaseGravity = Render_ScaledOffset(110)
    For $i = 0 To UBound($g_aParticles) - 1
        Local $fSpawnDelay = $g_aParticles[$i][12]
        If $fSpawnDelay > 0 Then
            $fSpawnDelay -= $fDeltaSeconds
            If $fSpawnDelay < 0 Then
                $fSpawnDelay = 0
            EndIf
            $g_aParticles[$i][12] = $fSpawnDelay
            If $iWrite <> $i Then
                For $j = 0 To 12
                    $g_aParticles[$iWrite][$j] = $g_aParticles[$i][$j]
                Next
            EndIf
            $iWrite += 1
            ContinueLoop
        EndIf

        Local $fLife = $g_aParticles[$i][4] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        Local $fLifeMax = $g_aParticles[$i][5]
        Local $fAgeRatio = 0
        If $fLifeMax > 0 Then
            $fAgeRatio = 1 - ($fLife / $fLifeMax)
            If $fAgeRatio < 0 Then
                $fAgeRatio = 0
            ElseIf $fAgeRatio > 1 Then
                $fAgeRatio = 1
            EndIf
        EndIf
        Switch $g_aParticles[$i][9]
            Case $PARTICLE_TYPE_DRINK
                Local $fMoveRatio = 1 - ($fLife / $fLifeMax)
                If $fMoveRatio < 0 Then
                    $fMoveRatio = 0
                ElseIf $fMoveRatio > 1 Then
                    $fMoveRatio = 1
                EndIf
                ; Ease-out so the particle slows down as it approaches James's head.
                Local $fEasedRatio = 1 - ((1 - $fMoveRatio) * (1 - $fMoveRatio))
                $g_aParticles[$i][1] = $g_aParticles[$i][10] + (($g_aParticles[$i][11] - $g_aParticles[$i][10]) * $fEasedRatio)

            Case Else
                Local $fGravity = $fBaseGravity * (0.65 + (1.35 * $fAgeRatio))
                $g_aParticles[$i][0] += $g_aParticles[$i][2] * $fDeltaSeconds
                $g_aParticles[$i][1] += $g_aParticles[$i][3] * $fDeltaSeconds
                $g_aParticles[$i][3] += $fGravity * $fDeltaSeconds
                If $g_aParticles[$i][3] > 0 Then
                    Local $fHorizontalDamping = 1 - (($g_aParticles[$i][3] / Render_ScaledOffset(220)) * $fDeltaSeconds * 6)
                    If $fHorizontalDamping < 0.78 Then
                        $fHorizontalDamping = 0.78
                    EndIf
                    $g_aParticles[$i][2] *= $fHorizontalDamping
                EndIf
        EndSwitch
        $g_aParticles[$i][4] = $fLife

        If $iWrite <> $i Then
            For $j = 0 To 12
                $g_aParticles[$iWrite][$j] = $g_aParticles[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aParticles[$iWrite][13]
EndFunc

Func Shockwaves_Update()
    If UBound($g_aShockwaves) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aShockwaves) - 1
        Local $fLife = $g_aShockwaves[$i][2] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        $g_aShockwaves[$i][2] = $fLife
        If $iWrite <> $i Then
            For $j = 0 To 3
                $g_aShockwaves[$iWrite][$j] = $g_aShockwaves[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aShockwaves[$iWrite][4]
EndFunc

Func Shockwaves_SpawnPillGroundWave($iWorldX, $iWorldY)
    Local $iBase = UBound($g_aShockwaves)
    ReDim $g_aShockwaves[$iBase + 1][4]
    $g_aShockwaves[$iBase][0] = $iWorldX
    $g_aShockwaves[$iBase][1] = $iWorldY
    $g_aShockwaves[$iBase][2] = $JAMES_PILL_SHOCKWAVE_DURATION_MS / 1000
    $g_aShockwaves[$iBase][3] = $g_aShockwaves[$iBase][2]
EndFunc

Func Particles_SpawnBurst($iX, $iY, $iGlowColorRGB = 0xA0FFFF)
    Local $iBase = UBound($g_aParticles)
    Local $iCount = 30
    Local $fSpeedMin = Render_ScaledOffset(5)
    Local $fSpeedRange = Render_ScaledOffset(60)
    Local $fHalfSpreadRadians = 1.2217304764 ; 70 degrees
    ReDim $g_aParticles[$iBase + $iCount][13]

    For $i = 0 To $iCount - 1
        Local $fNormalizedIndex = ($i + 0.5) / $iCount
        Local $fAngle = (-1.57079632679 - $fHalfSpreadRadians) + ((2 * $fHalfSpreadRadians) * $fNormalizedIndex)
        $fAngle += Random(-0.04, 0.04)
        Local $fSpeed = $fSpeedMin + Random(0, $fSpeedRange)
        $g_aParticles[$iBase + $i][0] = $iX
        $g_aParticles[$iBase + $i][1] = $iY
        $g_aParticles[$iBase + $i][2] = Cos($fAngle) * $fSpeed
        $g_aParticles[$iBase + $i][3] = Sin($fAngle) * $fSpeed
        $g_aParticles[$iBase + $i][4] = 0.68 + (Random(0, 24) / 100)
        $g_aParticles[$iBase + $i][5] = $g_aParticles[$iBase + $i][4]
        $g_aParticles[$iBase + $i][6] = Render_ScaledOffset(1)
        $g_aParticles[$iBase + $i][7] = BitAND($iGlowColorRGB, 0x00FFFFFF)
        $g_aParticles[$iBase + $i][8] = Random(0, 6.28318530718)
        $g_aParticles[$iBase + $i][9] = $PARTICLE_TYPE_BURST
        $g_aParticles[$iBase + $i][10] = $iY
        $g_aParticles[$iBase + $i][11] = $iY
        $g_aParticles[$iBase + $i][12] = 0
    Next
EndFunc

Func Particles_SpawnDrinkStream($iFeetX, $iFeetY, $iHeadX, $iHeadY)
    Local $iBase = UBound($g_aParticles)
    Local $iCount = 14
    ReDim $g_aParticles[$iBase + $iCount][13]

    For $i = 0 To $iCount - 1
        Local $iX = $iFeetX + Render_ScaledOffset(Random(-8, 8, 1))
        Local $iStartY = $iFeetY + Render_ScaledOffset(Random(-1, 2, 1))
        Local $iTargetY = $iHeadY + Render_ScaledOffset(Random(-2, 2, 1))
        Local $fLife = 1.1 + (Random(0, 25) / 100)
        $g_aParticles[$iBase + $i][0] = $iX
        $g_aParticles[$iBase + $i][1] = $iStartY
        $g_aParticles[$iBase + $i][2] = 0
        $g_aParticles[$iBase + $i][3] = 0
        $g_aParticles[$iBase + $i][4] = $fLife
        $g_aParticles[$iBase + $i][5] = $fLife
        $g_aParticles[$iBase + $i][6] = Render_ScaledOffset(1)
        $g_aParticles[$iBase + $i][7] = 0xFF8080
        $g_aParticles[$iBase + $i][8] = 0
        $g_aParticles[$iBase + $i][9] = $PARTICLE_TYPE_DRINK
        $g_aParticles[$iBase + $i][10] = $iStartY
        $g_aParticles[$iBase + $i][11] = $iTargetY
        $g_aParticles[$iBase + $i][12] = (0.5 * $i) / $iCount
    Next
EndFunc

Func Student_AnimateLossIcons($iStudent, $iType, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iAmount <= 0 Then
        Return
    EndIf

    Local $iAsset = $ASSET_LIFE_ENNUI
    If $iTotalBeforeLoss > 8 Then
        $iAsset = $ASSET_LIFE_ENNUI_SMALL1
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($iAsset)
    Local $iSheetHeight = Render_GetAssetHeight($iAsset)
    Local $iSpriteWidth = Int($iSheetWidth / 2)
    Local $iSrcX = 0
    If $iType = $STUDENT_LOSS_ICON_TYPE_BOREDOM Then
        $iSrcX = $iSpriteWidth
    EndIf

    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
    Local $iDrawSpriteWidth = Render_ScaledSize($iSpriteWidth) * $multi
    Local $iStepWidth = Render_ScaledSize($iSpriteWidth - 1) * $multi
    Local $iTotalWidth = ($iAmount * $iStepWidth) + ($iDrawSpriteWidth - $iStepWidth)

    Local $iBase = UBound($g_aStudentLossIcons)
    ReDim $g_aStudentLossIcons[$iBase + 1][13]
    $g_aStudentLossIcons[$iBase][0] = $iStudent
    $g_aStudentLossIcons[$iBase][1] = $iType
    $g_aStudentLossIcons[$iBase][2] = $iAmount
    $g_aStudentLossIcons[$iBase][3] = ($STUDENT_LOSS_ICON_MOVE_MS + $STUDENT_LOSS_ICON_FADE_MS) / 1000
    $g_aStudentLossIcons[$iBase][4] = $g_aStudentLossIcons[$iBase][3]
    $g_aStudentLossIcons[$iBase][5] = $iAsset
    $g_aStudentLossIcons[$iBase][6] = $iSrcX
    $g_aStudentLossIcons[$iBase][7] = $iSpriteWidth
    $g_aStudentLossIcons[$iBase][8] = $iSheetHeight
    $g_aStudentLossIcons[$iBase][9] = $iTotalWidth
    $g_aStudentLossIcons[$iBase][10] = $iOldHp
    $g_aStudentLossIcons[$iBase][11] = $iOldBoredom
    $g_aStudentLossIcons[$iBase][12] = $iOldStateMask
EndFunc

Func Student_AnimateHpLoss($iStudent, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
    Student_AnimateLossIcons($iStudent, $STUDENT_LOSS_ICON_TYPE_HP, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
EndFunc

Func Student_AnimateBoredomLoss($iStudent, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
    Student_AnimateLossIcons($iStudent, $STUDENT_LOSS_ICON_TYPE_BOREDOM, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
EndFunc

Func Student_ApplyHpDelta($iStudent, $iDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return
    EndIf

    Local $iOldHp = $g_aStudents[$iStudent][$STUDENT_HP]
    Local $iOldTotal = $iOldHp + $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldBoredom = $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldStateMask = Student_EffectTypeMask(String($g_aStudents[$iStudent][$STUDENT_EFFECTS]))
    $g_aStudents[$iStudent][$STUDENT_HP] += $iDelta
    If $g_aStudents[$iStudent][$STUDENT_HP] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_HP] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_HP] > $g_aStudents[$iStudent][$STUDENT_HP_MAX] Then
        $g_aStudents[$iStudent][$STUDENT_HP] = $g_aStudents[$iStudent][$STUDENT_HP_MAX]
    EndIf

    If $g_aStudents[$iStudent][$STUDENT_HP] < $iOldHp Then
        Student_AnimateHpLoss($iStudent, $iOldHp - $g_aStudents[$iStudent][$STUDENT_HP], $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask)
    EndIf
EndFunc

Func Student_ApplyBoredomDelta($iStudent, $iDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return
    EndIf

    Local $iOldBoredom = $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldTotal = $g_aStudents[$iStudent][$STUDENT_HP] + $iOldBoredom
    Local $iOldHp = $g_aStudents[$iStudent][$STUDENT_HP]
    Local $iOldStateMask = Student_EffectTypeMask(String($g_aStudents[$iStudent][$STUDENT_EFFECTS]))
    $g_aStudents[$iStudent][$STUDENT_BOREDOM] += $iDelta
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_BOREDOM] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_BOREDOM] > $g_aStudents[$iStudent][$STUDENT_BOREDOM_MAX] Then
        $g_aStudents[$iStudent][$STUDENT_BOREDOM] = $g_aStudents[$iStudent][$STUDENT_BOREDOM_MAX]
    EndIf

    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] < $iOldBoredom Then
        Student_AnimateBoredomLoss($iStudent, $iOldBoredom - $g_aStudents[$iStudent][$STUDENT_BOREDOM], $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask)
    EndIf
EndFunc

Func Render_DrawParticles()
    If UBound($g_aParticles) = 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aParticles) - 1
        If $g_aParticles[$i][12] > 0 Then
            ContinueLoop
        EndIf
        Local $fLife = $g_aParticles[$i][4]
        Local $fLifeMax = $g_aParticles[$i][5]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fAlphaRatio = $fLife / $fLifeMax
        If $fAlphaRatio < 0 Then
            $fAlphaRatio = 0
        ElseIf $fAlphaRatio > 1 Then
            $fAlphaRatio = 1
        EndIf

        Local $iSize = $g_aParticles[$i][6]
        Local $fX = $g_aParticles[$i][0]
        Local $fY = $g_aParticles[$i][1]

        Switch $g_aParticles[$i][9]
            Case $PARTICLE_TYPE_DRINK
                Local $iOuterPad = Render_ScaledOffset(2)
                Local $iInnerPad = Render_ScaledOffset(1)
                If $iOuterPad < 1 Then
                    $iOuterPad = 1
                EndIf
                If $iInnerPad < 1 Then
                    $iInnerPad = 1
                EndIf

                Local $iGlowOuterAlpha = Int(0x30 * $fAlphaRatio)
                Local $iGlowInnerAlpha = Int(0x80 * $fAlphaRatio)
                Local $iCenterAlpha = Int(255 * $fAlphaRatio)

                Local $iGlowOuterColor = BitOR(BitShift($iGlowOuterAlpha, -24), 0x00FF8080)
                Local $iGlowInnerColor = BitOR(BitShift($iGlowInnerAlpha, -24), 0x00FF8080)
                Local $iCenterColor = BitOR(BitShift($iCenterAlpha, -24), 0x00FFFFFF)

                Local $hGlowOuterBrush = Render_CreateSolidBrush($iGlowOuterColor)
                Local $hGlowInnerBrush = Render_CreateSolidBrush($iGlowInnerColor)
                Local $hCenterBrush = Render_CreateSolidBrush($iCenterColor)

                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iOuterPad), Int($fY - $iOuterPad), $iSize + ($iOuterPad * 2), $iSize + ($iOuterPad * 2), $hGlowOuterBrush)
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iInnerPad), Int($fY - $iInnerPad), $iSize + ($iInnerPad * 2), $iSize + ($iInnerPad * 2), $hGlowInnerBrush)
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX), Int($fY), $iSize, $iSize, $hCenterBrush)

                _GDIPlus_BrushDispose($hGlowOuterBrush)
                _GDIPlus_BrushDispose($hGlowInnerBrush)
                _GDIPlus_BrushDispose($hCenterBrush)

            Case Else
                Local $fBlinkProgress = (($fLifeMax - $fLife) * 24) + $g_aParticles[$i][8]
                Local $fBlinkRatio = 0.45 + (0.55 * ((Sin($fBlinkProgress) + 1) * 0.5))
                $fAlphaRatio *= $fBlinkRatio

                Local $iOuterPad = Render_ScaledOffset(2)
                Local $iInnerPad = Render_ScaledOffset(1)
                If $iOuterPad < 1 Then
                    $iOuterPad = 1
                EndIf
                If $iInnerPad < 1 Then
                    $iInnerPad = 1
                EndIf

                Local $iGlowOuterAlpha = Int(40 * $fAlphaRatio)
                Local $iGlowInnerAlpha = Int(96 * $fAlphaRatio)
                Local $iCenterAlpha = Int(255 * $fAlphaRatio)

                Local $iGlowOuterColor = BitOR(BitShift($iGlowOuterAlpha, -24), BitAND($g_aParticles[$i][7], 0x00FFFFFF))
                Local $iGlowInnerColor = BitOR(BitShift($iGlowInnerAlpha, -24), BitAND($g_aParticles[$i][7], 0x00FFFFFF))
                Local $iCenterColor = BitOR(BitShift($iCenterAlpha, -24), 0x00FFFFFF)

                Local $hGlowOuterBrush = Render_CreateSolidBrush($iGlowOuterColor)
                Local $hGlowInnerBrush = Render_CreateSolidBrush($iGlowInnerColor)
                Local $hCenterBrush = Render_CreateSolidBrush($iCenterColor)

                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iOuterPad), Int($fY - $iOuterPad), $iSize + ($iOuterPad * 2), $iSize + ($iOuterPad * 2), $hGlowOuterBrush)
                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iInnerPad), Int($fY - $iInnerPad), $iSize + ($iInnerPad * 2), $iSize + ($iInnerPad * 2), $hGlowInnerBrush)
                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX), Int($fY), $iSize, $iSize, $hCenterBrush)

                _GDIPlus_BrushDispose($hGlowOuterBrush)
                _GDIPlus_BrushDispose($hGlowInnerBrush)
                _GDIPlus_BrushDispose($hCenterBrush)
        EndSwitch
    Next
EndFunc

Func Render_DrawShockwaves()
    If UBound($g_aShockwaves) = 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aShockwaves) - 1
        Local $fLife = $g_aShockwaves[$i][2]
        Local $fLifeMax = $g_aShockwaves[$i][3]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fProgress = 1 - ($fLife / $fLifeMax)
        If $fProgress < 0 Then
            $fProgress = 0
        ElseIf $fProgress > 1 Then
            $fProgress = 1
        EndIf

        Local $iCenterX = Render_WorldToScreenX($g_aShockwaves[$i][0])
        Local $iCenterY = Render_WorldToScreenY($g_aShockwaves[$i][1])
        Local $iRadiusX = Int($JAMES_PILL_SHOCKWAVE_MAX_RADIUS * $fProgress)
        Local $iDiameterX = $iRadiusX * 2
        Local $iDiameterY = Int($iDiameterX * 0.5)
        Local $iRadiusY = Int($iDiameterY / 2)
        If $iRadiusY < 1 Then
            $iRadiusY = 1
        EndIf

        Local $iAlphaOuter = Int(150 * (1 - $fProgress))
        Local $iAlphaInner = Int(255 * (1 - $fProgress))
        Render_DrawShockwaveEllipseScaled($g_tEngine[$ENGINE_LOGICAL_GFX], $iCenterX, $iCenterY, $iRadiusX, $iRadiusY, $iAlphaOuter, $iAlphaInner)
    Next
EndFunc

Func Render_DrawShockwaveEllipseScaled($hGraphics, $iCenterX, $iCenterY, $iRadiusX, $iRadiusY, $iAlphaOuter, $iAlphaInner)
    If $hGraphics = 0 Or $iRadiusX <= 0 Or $iRadiusY <= 0 Then
        Return
    EndIf

    Local $iOffset = 1
    Local $iSrcWidth = ($iRadiusX * 2) + ($iOffset * 2)
    Local $iSrcHeight = ($iRadiusY * 2) + ($iOffset * 2)
    Local $hBitmap = _GDIPlus_BitmapCreateFromGraphics($iSrcWidth, $iSrcHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return
    EndIf

    Local $hBitmapGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hBitmapGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hBitmapGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hBitmapGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hBitmapGraphics, 0)
    _GDIPlus_GraphicsClear($hBitmapGraphics, 0x00000000)

    Local $hOuterBrush = _GDIPlus_BrushCreateSolid(BitOR(BitShift($iAlphaOuter, -24), 0x00FFEF7C))
    Local $hInnerPen = _GDIPlus_PenCreate(BitOR(BitShift($iAlphaInner, -24), 0x00FFFFFF), 1)

    _GDIPlus_GraphicsFillEllipse($hBitmapGraphics, 0, 0, $iSrcWidth, $iSrcHeight, $hOuterBrush)
    _GDIPlus_GraphicsDrawEllipse($hBitmapGraphics, $iOffset, $iOffset, $iRadiusX * 2, $iRadiusY * 2, $hInnerPen)

    Local $iDstWidth = Render_ScaledSize($iSrcWidth)
    Local $iDstHeight = Render_ScaledSize($iSrcHeight)
    Local $iDstX = $iCenterX - Int($iDstWidth / 2)
    Local $iDstY = $iCenterY - Int($iDstHeight / 2)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iSrcWidth, $iSrcHeight, $iDstX, $iDstY, $iDstWidth, $iDstHeight)

    _GDIPlus_BrushDispose($hOuterBrush)
    _GDIPlus_PenDispose($hInnerPen)
    _GDIPlus_GraphicsDispose($hBitmapGraphics)
    _GDIPlus_BitmapDispose($hBitmap)
EndFunc

Func Render_CreateFadeImageAttributes($fAlpha)
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf

    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then
        Return 0
    EndIf

    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    Return $hAttributes
EndFunc

Func Student_GetBarLayoutMetrics($iTotal, $iStateMask, ByRef $iAsset, ByRef $iSpriteWidth, ByRef $iSpriteHeight, ByRef $iDrawSpriteWidth, ByRef $iDrawSpriteHeight, ByRef $iStepWidth, ByRef $iPadLeft, ByRef $iPadRight, ByRef $iStateWidth, ByRef $iTotalWidth)
    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5

    $iAsset = $ASSET_LIFE_ENNUI
    If $iTotal > 8 Then
        $iAsset = $ASSET_LIFE_ENNUI_SMALL1
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf

    Local $bHasPositiveState = BitAND($iStateMask, 1) <> 0
    Local $bHasNegativeState = BitAND($iStateMask, 2) <> 0
    Local $iStateCount = 0
    If $bHasNegativeState Then
        $iStateCount += 1
    EndIf
    If $bHasPositiveState Then
        $iStateCount += 1
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($iAsset)
    Local $iSheetHeight = Render_GetAssetHeight($iAsset)
    $iSpriteWidth = Int($iSheetWidth / 2)
    $iSpriteHeight = $iSheetHeight
    $iDrawSpriteWidth = Render_ScaledSize($iSpriteWidth) * $multi
    $iDrawSpriteHeight = Render_ScaledSize($iSheetHeight) * $multi
    $iStepWidth = Render_ScaledSize($iSpriteWidth - 1) * $multi
    $iPadRight = $iDrawSpriteWidth - $iStepWidth
    If $iPadRight < 0 Then
        $iPadRight = 0
    EndIf

    $iStateWidth = 0
    $iPadLeft = 0
    If $iStateCount > 0 And $g_aAssets[$ASSET_ETATS] <> 0 Then
        $iStateWidth = Render_ScaledSize(Int(Render_GetAssetWidth($ASSET_ETATS) / 2)) * $multi * $iStateCount
        If $iStateWidth > 0 Then
            $iPadLeft = Render_ScaledSize(2) * $multi
        EndIf
    EndIf

    $iTotalWidth = ($iTotal * $iStepWidth) + $iStateWidth
    Return True
EndFunc

Func Render_DrawStudentLossIcons()
    If UBound($g_aStudentLossIcons) = 0 Then
        Return
    EndIf

    Local $iMoveMs = $STUDENT_LOSS_ICON_MOVE_MS
    Local $iFadeMs = $STUDENT_LOSS_ICON_FADE_MS

    For $i = 0 To UBound($g_aStudentLossIcons) - 1
        Local $iStudent = $g_aStudentLossIcons[$i][0]
        Local $iAsset = $g_aStudentLossIcons[$i][5]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf
        If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
            ContinueLoop
        EndIf

        Local $fLife = $g_aStudentLossIcons[$i][3]
        Local $fLifeMax = $g_aStudentLossIcons[$i][4]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $iElapsedMs = Int(($fLifeMax - $fLife) * 1000)
        Local $fMoveProgress = 1
        Local $fFadeRatio = 1
        If $iElapsedMs < $iMoveMs Then
            $fMoveProgress = $iElapsedMs / $iMoveMs
        ElseIf $iFadeMs > 0 Then
            $fFadeRatio = 1 - (($iElapsedMs - $iMoveMs) / $iFadeMs)
        EndIf

        If $fFadeRatio < 0 Then
            $fFadeRatio = 0
        ElseIf $fFadeRatio > 1 Then
            $fFadeRatio = 1
        EndIf

        Student_EnsureBarsBitmap($iStudent)

        Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
        Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
        Local $iBarX = $iBaseX + Render_ScaledSize(6)
        Local $iBarY = $iBaseY - Render_ScaledSize(5)
        Local $iSrcWidth = $g_aStudentLossIcons[$i][7]
        Local $iSrcHeight = $g_aStudentLossIcons[$i][8]
        Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
        Local $iDrawSpriteWidth = Render_ScaledSize($iSrcWidth) * $multi
        Local $iDrawSpriteHeight = Render_ScaledSize($iSrcHeight) * $multi
        Local $iStepWidth = Render_ScaledSize($iSrcWidth - 1) * $multi
        Local $iTotalWidth = $g_aStudentLossIcons[$i][9]
        Local $iEndX = $iBarX - $g_aStudentBarsValuesStartOffsetX[$iStudent]
        If $g_aStudentLossIcons[$i][1] = $STUDENT_LOSS_ICON_TYPE_BOREDOM Then
            $iEndX += $g_aStudents[$iStudent][$STUDENT_HP] * $iStepWidth
        EndIf
        Local $iEndY = $iBarY - $iDrawSpriteHeight
        Local $iOldHp = $g_aStudentLossIcons[$i][10]
        Local $iOldBoredom = $g_aStudentLossIcons[$i][11]
        Local $iOldAsset = 0
        Local $iOldSpriteWidth = 0
        Local $iOldSpriteHeight = 0
        Local $iOldDrawSpriteWidth = 0
        Local $iOldDrawSpriteHeight = 0
        Local $iOldStepWidth = 0
        Local $iOldPadLeft = 0
        Local $iOldPadRight = 0
        Local $iOldStateWidth = 0
        Local $iOldTotalWidth = 0
        If Not Student_GetBarLayoutMetrics($iOldHp + $iOldBoredom, 3, $iOldAsset, $iOldSpriteWidth, $iOldSpriteHeight, $iOldDrawSpriteWidth, $iOldDrawSpriteHeight, $iOldStepWidth, $iOldPadLeft, $iOldPadRight, $iOldStateWidth, $iOldTotalWidth) Then
            ContinueLoop
        EndIf

        Local $iValuesStartX = $iBarX - $g_aStudentBarsValuesStartOffsetX[$iStudent]
        Local $iStartY = $iBarY
        Local $iDrawY = Int($iStartY + (($iEndY - $iStartY) * $fMoveProgress))

        Local $hAttributes = Render_CreateFadeImageAttributes($fFadeRatio)

        For $j = 0 To $g_aStudentLossIcons[$i][2] - 1
            Local $iOldIndex = 0
            If $g_aStudentLossIcons[$i][1] = $STUDENT_LOSS_ICON_TYPE_HP Then
                $iOldIndex = ($iOldHp - $g_aStudentLossIcons[$i][2]) + $j
            Else
                $iOldIndex = $iOldHp + (($iOldBoredom - $g_aStudentLossIcons[$i][2]) + $j)
            EndIf

            Local $iStartX = $iValuesStartX + ($iOldIndex * $iOldStepWidth)
            Local $iDrawX = $iStartX
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $g_aStudentLossIcons[$i][6], 0, $iSrcWidth, $iSrcHeight, $iDrawX, $iDrawY, $iDrawSpriteWidth, $iDrawSpriteHeight, $hAttributes)
        Next

        If $hAttributes <> 0 Then
            _GDIPlus_ImageAttributesDispose($hAttributes)
        EndIf
    Next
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
        Teacher_SetAnimation($JAMES_ANIM_IDLE)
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
            $g_tScene[$SCENE_PROF_X] = $STAFF_ROOM_REST_EXIT_X
            $g_tScene[$SCENE_PROF_Y] = $STAFF_ROOM_REST_EXIT_Y
            $g_tScene[$SCENE_PROF_FACING_BACK] = False
            $g_tScene[$SCENE_PROF_FLIP_X] = False
            Scene_AdjustTurnElapsed(1)
        EndIf
    EndIf

    If Engine_IsGameWindowActive() Then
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
            ;ConsoleWrite("James : " & $g_tScene[$SCENE_PROF_X] & ", " & $g_tScene[$SCENE_PROF_Y] & @CRLF)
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

    Local $iNextAnim = $JAMES_ANIM_IDLE
    If $g_tScene[$SCENE_PROF_FACING_BACK] Then
        $iNextAnim = $JAMES_ANIM_STAND_BACK
    EndIf

    If $fMoveX <> 0 Or $fMoveY <> 0 Then
        If $g_tScene[$SCENE_PROF_FACING_BACK] Then
            $iNextAnim = $JAMES_ANIM_WALK_BACK
        Else
            $iNextAnim = $JAMES_ANIM_WALK_FACE
        EndIf
    ElseIf $g_tScene[$SCENE_PROF_RESTING] Then
        $iNextAnim = $JAMES_ANIM_SIT_COUCH
        $g_tScene[$SCENE_PROF_FACING_BACK] = False
        $g_tScene[$SCENE_PROF_FLIP_X] = True
    EndIf

    If _IsPressed("20") Then
        $iNextAnim = $JAMES_ANIM_POINT
    ElseIf _IsPressed("11") Then
        $iNextAnim = $JAMES_ANIM_STOP
    ElseIf _IsPressed("54") Then
        $iNextAnim = $JAMES_ANIM_PHONE
    EndIf

    Teacher_SetAnimation($iNextAnim)
    Teacher_UpdateAnimationFrame()
EndFunc

Func Teacher_HasSpecialAnimation()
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
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = False
    $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_YAWN
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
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
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = False
    $g_tScene[$SCENE_PROF_ANIM] = Teacher_GetDrinkAnimation()
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    Return True
EndFunc

Func Teacher_StartRestAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_PROF_RESTING] = False
    $g_tScene[$SCENE_PROF_REST_TIMER] = 0
    ScenePath_BuildTeacherPathToNode($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_COUCH)
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_REST
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    Return True
EndFunc

Func Teacher_StartCorrectCopiesAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    ScenePath_BuildTeacherPathToNode($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR)
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_CORRECT
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    Return True
EndFunc

Func Teacher_StartShareExperienceAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    ScenePath_BuildTeacherPathToNode($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER)
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    Return True
EndFunc

Func Teacher_StartGoToClassAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_bStaffRoomDoorOpen = False
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    ScenePath_BuildTeacherPathToNode($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS)
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    Return True
EndFunc

Func Scene_HandleStudentItemClick($iStudent)
    If $iStudent < 0 Then
        Return False
    EndIf

    If Hud_IsSwapActionSelected() Then
        Local $iSourceStudent = Student_GetActiveGlowSelectedIndex()
        If $iSourceStudent < 0 Or $iSourceStudent = $iStudent Then
            Return Student_ToggleActiveGlowSelection($iStudent)
        EndIf

        Local $bSwapped = Scene_SwapStudentsTables($iSourceStudent, $iStudent)
        If $bSwapped Then
            Scene_ApplySwapActionCooldown()
            Hud_ClearSelection()
        EndIf
        Return $bSwapped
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
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = ($g_aStudents[$iStudent][$STUDENT_WORLD_X] < $g_tScene[$SCENE_PROF_X])
    $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_THROW
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    Return True
EndFunc

Func Teacher_StopSpecialAnimation()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
    $g_hTeacherSpecialAnimTimer = 0
    $g_iTeacherSpecialTargetStudent = -1
    $g_bTeacherSpecialImpactTriggered = False
    ScenePath_ClearCurrentPath()
    If $g_tScene[$SCENE_PROF_RESTING] Then
        Teacher_SetAnimation($JAMES_ANIM_SIT_COUCH)
        Return
    EndIf
    If $g_tScene[$SCENE_PROF_FACING_BACK] Then
        Teacher_SetAnimation($JAMES_ANIM_STAND_BACK)
    Else
        Teacher_SetAnimation($JAMES_ANIM_IDLE)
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
    If $g_tScene[$SCENE_PROF_FACING_BACK] Then
        $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_WALK_BACK
    Else
        $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_WALK_FACE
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

Func ScenePath_AddLink($iSceneType, $iNodeA, $iNodeB)
    $g_aScenePathLinks[$iSceneType][$iNodeA][$iNodeB] = 1
    $g_aScenePathLinks[$iSceneType][$iNodeB][$iNodeA] = 1
EndFunc

Func ScenePath_SetNode($iSceneType, $iNodeId, $iX, $iY, $iNodeType = $SCENE_PATH_NODE_TYPE_INTEREST)
    $g_aScenePathNodeWorldX[$iSceneType][$iNodeId] = $iX
    $g_aScenePathNodeWorldY[$iSceneType][$iNodeId] = $iY
    $g_aScenePathNodeType[$iSceneType][$iNodeId] = $iNodeType
EndFunc

Func ScenePath_EnsureGraphsInitialized()
    If $g_bScenePathGraphsInitialized Then
        Return
    EndIf

    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 1, $STAFF_ROOM_PROF_X, $STAFF_ROOM_PROF_Y)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 2, $STAFF_ROOM_REST_COUCH_X, $STAFF_ROOM_REST_COUCH_Y)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 3, $STAFF_ROOM_REST_EXIT_X, $STAFF_ROOM_REST_EXIT_Y, $SCENE_PATH_NODE_TYPE_EXIT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 4, $STAFF_ROOM_CORRECT_CHAIR_X, $STAFF_ROOM_CORRECT_CHAIR_Y)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 5, $STAFF_ROOM_CORRECT_EXIT_X, $STAFF_ROOM_CORRECT_EXIT_Y, $SCENE_PATH_NODE_TYPE_EXIT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 6, $STAFF_ROOM_SHARE_EXPERIENCE_X, $STAFF_ROOM_SHARE_EXPERIENCE_Y)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 7, $STAFF_ROOM_SHARE_EXPERIENCE_EXIT_X, $STAFF_ROOM_SHARE_EXPERIENCE_EXIT_Y, $SCENE_PATH_NODE_TYPE_EXIT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 8, $STAFF_ROOM_GO_TO_CLASS_X, $STAFF_ROOM_GO_TO_CLASS_Y)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 9, $STAFF_ROOM_GO_TO_CLASS_EXIT_X, $STAFF_ROOM_GO_TO_CLASS_EXIT_Y, $SCENE_PATH_NODE_TYPE_EXIT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 10, $STAFF_ROOM_COFFEE_X, $STAFF_ROOM_COFFEE_Y)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 11, $STAFF_ROOM_PATH_11_X, $STAFF_ROOM_PATH_11_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 12, $STAFF_ROOM_PATH_12_X, $STAFF_ROOM_PATH_12_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 13, $STAFF_ROOM_PATH_13_X, $STAFF_ROOM_PATH_13_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 14, $STAFF_ROOM_PATH_14_X, $STAFF_ROOM_PATH_14_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 15, $STAFF_ROOM_PATH_15_X, $STAFF_ROOM_PATH_15_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 16, $STAFF_ROOM_PATH_16_X, $STAFF_ROOM_PATH_16_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 17, $STAFF_ROOM_PATH_17_X, $STAFF_ROOM_PATH_17_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 18, $STAFF_ROOM_PATH_18_X, $STAFF_ROOM_PATH_18_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)
    ScenePath_SetNode($SCENE_TYPE_STAFF_ROOM, 19, $STAFF_ROOM_PATH_19_X, $STAFF_ROOM_PATH_19_Y, $SCENE_PATH_NODE_TYPE_WAYPOINT)

    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 6)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 7)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 8)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 10)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 11)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 12)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 18)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 1, 19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 2, 3)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 3, 4)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 3, 5)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 3, 16)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 3, 17)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 3, 18)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 4, 5)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 5, 18)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 6, 7)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 6, 18)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 6, 19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 7, 8)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 7, 11)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 7, 19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 8, 9)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 8, 11)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 8, 19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 10, 8)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 10, 11)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 11, 12)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 11, 19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 12, 13)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 13, 14)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 14, 15)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 15, 16)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 16, 17)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, 18, 19)

    $g_bScenePathGraphsInitialized = True
EndFunc

Func ScenePath_GetClosestNode($iSceneType, $iWorldX, $iWorldY)
    ScenePath_EnsureGraphsInitialized()

    Local $iBestNode = 0
    Local $fBestDistance = 9999999
    For $i = 1 To $SCENE_PATH_MAX_NODES
        Local $iNodeX = $g_aScenePathNodeWorldX[$iSceneType][$i]
        Local $iNodeY = $g_aScenePathNodeWorldY[$iSceneType][$i]
        If $iNodeX = 0 And $iNodeY = 0 Then
            ContinueLoop
        EndIf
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

    If $iTargetNodeId < 1 Or $iTargetNodeId > $SCENE_PATH_MAX_NODES Then
        Return False
    EndIf

    Local $iStartNodeId = ScenePath_GetClosestNode($iSceneType, $g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y])
    If $iStartNodeId = 0 Then
        Return False
    EndIf
    If $iStartNodeId = $iTargetNodeId Then
        ScenePath_AddCurrentPathPoint($g_aScenePathNodeWorldX[$iSceneType][$iTargetNodeId], $g_aScenePathNodeWorldY[$iSceneType][$iTargetNodeId])
        Return True
    EndIf

    Local $aPrev[$SCENE_PATH_MAX_NODES + 1]
    Local $aVisited[$SCENE_PATH_MAX_NODES + 1]
    Local $aDistance[$SCENE_PATH_MAX_NODES + 1]
    For $i = 1 To $SCENE_PATH_MAX_NODES
        $aDistance[$i] = 9999999
    Next
    $aDistance[$iStartNodeId] = 0

    While True
        Local $iCurrentNode = 0
        Local $fCurrentDistance = 9999999
        For $i = 1 To $SCENE_PATH_MAX_NODES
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

        For $i = 1 To $SCENE_PATH_MAX_NODES
            If $g_aScenePathLinks[$iSceneType][$iCurrentNode][$i] = 0 Or $aVisited[$i] Then
                ContinueLoop
            EndIf

            Local $fDeltaX = $g_aScenePathNodeWorldX[$iSceneType][$i] - $g_aScenePathNodeWorldX[$iSceneType][$iCurrentNode]
            Local $fDeltaY = $g_aScenePathNodeWorldY[$iSceneType][$i] - $g_aScenePathNodeWorldY[$iSceneType][$iCurrentNode]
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

    Local $aNodePath[$SCENE_PATH_MAX_NODES + 1]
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
        ScenePath_AddCurrentPathPoint($g_aScenePathNodeWorldX[$iSceneType][$iNodeId], $g_aScenePathNodeWorldY[$iSceneType][$iNodeId])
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
    If Not $g_bScenePathDebugEnabled Then
        Return 0
    EndIf

    ScenePath_EnsureGraphsInitialized()

    Local $iHoverRadius = Render_ScaledSize($SCENE_PATH_DEBUG_HOVER_RADIUS)
    Local $iBestNode = 0
    Local $fBestDistance = 9999999
    For $i = 1 To $SCENE_PATH_MAX_NODES
        Local $iNodeX = $g_aScenePathNodeWorldX[$iSceneType][$i]
        Local $iNodeY = $g_aScenePathNodeWorldY[$iSceneType][$i]
        If $iNodeX = 0 And $iNodeY = 0 Then
            ContinueLoop
        EndIf

        Local $iScreenX = Render_WorldToScreenX($iNodeX)
        Local $iScreenY = Render_WorldToScreenY($iNodeY)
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
        Case $ASSET_CANAPE2_FLIP
            Return "ASSET_CANAPE2_FLIP"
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
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_PROF, $STAFF_ROOM_RENDER_X + 159, $STAFF_ROOM_RENDER_Y + 28, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CANAPE2_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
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

Func Scene_HandleStaffRoomRestCouchClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iCouchWorldX = $STAFF_ROOM_RENDER_X + 39
    Local $iCouchWorldY = $STAFF_ROOM_RENDER_Y + 54
    Local $iScreenX = Render_WorldToScreenX($iCouchWorldX)
    Local $iScreenY = Render_WorldToScreenY($iCouchWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_CANAPE2_FLIP))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_CANAPE2_FLIP))
    If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
        Return False
    EndIf

    Return Teacher_StartRestAction()
EndFunc

Func Scene_HandleStaffRoomCorrectCopiesClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iPaperWorldX = $STAFF_ROOM_RENDER_X + 109
    Local $iPaperWorldY = $STAFF_ROOM_RENDER_Y + 59
    Local $iScreenX = Render_WorldToScreenX($iPaperWorldX)
    Local $iScreenY = Render_WorldToScreenY($iPaperWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_PAPER_1))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_PAPER_1))
    If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
        Return False
    EndIf

    Return Teacher_StartCorrectCopiesAction()
EndFunc

Func Scene_HandleStaffRoomShareExperienceClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iComputerWorldX = $STAFF_ROOM_RENDER_X + 166
    Local $iComputerWorldY = $STAFF_ROOM_RENDER_Y + 18
    Local $iScreenX = Render_WorldToScreenX($iComputerWorldX)
    Local $iScreenY = Render_WorldToScreenY($iComputerWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_ORDI))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_ORDI))
    If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
        Return False
    EndIf

    Return Teacher_StartShareExperienceAction()
EndFunc

Func Scene_HandleStaffRoomGoToClassButtonClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
        Return False
    EndIf
    If $g_aAssets[$ASSET_HUD_ORANGE_BUTTON] = 0 Then
        Return False
    EndIf

    Local $iButtonX = Render_ScaledOffset(2)
    Local $iButtonY = Render_ScaledOffset(2)
    Local $iButtonWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_ORANGE_BUTTON))
    If $iMouseX < $iButtonX Or $iMouseX > ($iButtonX + $iButtonWidth) Or $iMouseY < $iButtonY Or $iMouseY > ($iButtonY + $iButtonHeight) Then
        Return False
    EndIf

    Return Teacher_StartGoToClassAction()
EndFunc

Func Teacher_UpdateSpecialAnimation()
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

            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_YAWN
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame

            If Not $g_bTeacherSpecialImpactTriggered And $iElapsedMs >= (($JAMES_PILL_ANIM_FRAME_MS * 2) + $JAMES_PILL_FRAME_HOLD_MS) Then
                Local $iBurstX = 0
                Local $iBurstY = 0
                If Teacher_GetPillBurstScreenPoint($iBurstX, $iBurstY) Then
                    Particles_SpawnBurst($iBurstX, $iBurstY, $JAMES_GLOW_COLOR_RGB)
                EndIf
                Shockwaves_SpawnPillGroundWave($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y])
                $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = Not $g_tScene[$SCENE_PROF_GLOW_ACTIVE]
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

            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_THROW
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame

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

        Case $TEACHER_SPECIAL_ANIM_CORRECT
            Switch $g_tScene[$SCENE_PROF_ACTION_PHASE]
                Case $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
                    If Teacher_FollowSceneMovePath() Then
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = TimerInit()
                        $g_tScene[$SCENE_PROF_FACING_BACK] = False
                        $g_tScene[$SCENE_PROF_FLIP_X] = False
                        Teacher_SetAnimation($JAMES_ANIM_STAND_FACE)
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_HOLD
                    $g_tScene[$SCENE_PROF_FACING_BACK] = False
                    $g_tScene[$SCENE_PROF_FLIP_X] = False
                    Teacher_SetAnimation($JAMES_ANIM_STAND_FACE)
                    If $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 And TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) >= $TEACHER_CORRECT_HOLD_MS Then
                        If Not $g_bTeacherSpecialImpactTriggered Then
                            Student_ApplyCorrectCopiesGradeBonus()
                            $g_bTeacherSpecialImpactTriggered = True
                        EndIf
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_EXIT
                        ScenePath_BuildTeacherPathToNode($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT)
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_MOVE_TO_EXIT
                    If Teacher_FollowSceneMovePath() Then
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
                        Scene_AdjustTurnElapsed(1)
                        Teacher_StopSpecialAnimation()
                    EndIf
                    Return True
            EndSwitch

        Case $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE
            Switch $g_tScene[$SCENE_PROF_ACTION_PHASE]
                Case $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
                    If Teacher_FollowSceneMovePath() Then
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = TimerInit()
                        $g_tScene[$SCENE_PROF_FACING_BACK] = False
                        $g_tScene[$SCENE_PROF_FLIP_X] = False
                        Teacher_SetAnimation($JAMES_ANIM_COMPUTER)
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_HOLD
                    $g_tScene[$SCENE_PROF_FACING_BACK] = False
                    $g_tScene[$SCENE_PROF_FLIP_X] = False
                    Teacher_SetAnimation($JAMES_ANIM_COMPUTER)
                    Teacher_UpdateAnimationFrame()
                    If $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 And TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) >= $TEACHER_SHARE_EXPERIENCE_HOLD_MS Then
                        If Not $g_bTeacherSpecialImpactTriggered Then
                            Teacher_AddExperience($TEACHER_SHARE_EXPERIENCE_GAIN)
                            $g_bTeacherSpecialImpactTriggered = True
                        EndIf
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_EXIT
                        ScenePath_BuildTeacherPathToNode($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SHARE_EXIT)
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_MOVE_TO_EXIT
                    If Teacher_FollowSceneMovePath() Then
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
                        Scene_AdjustTurnElapsed(1)
                        Teacher_StopSpecialAnimation()
                    EndIf
                    Return True
            EndSwitch

        Case $TEACHER_SPECIAL_ANIM_GO_TO_CLASS
            Switch $g_tScene[$SCENE_PROF_ACTION_PHASE]
                Case $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
                    If Teacher_FollowSceneMovePath() Then
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = TimerInit()
                        $g_tScene[$SCENE_PROF_FACING_BACK] = False
                        $g_tScene[$SCENE_PROF_FLIP_X] = False
                        Teacher_SetAnimation($JAMES_ANIM_THROW)
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_HOLD
                    Local $iElapsedMs = 0
                    If $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 Then
                        $iElapsedMs = Int(TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]))
                    EndIf
                    Local $iFrameCount = Teacher_GetAnimationFrameCount($JAMES_ANIM_THROW)
                    If $iFrameCount < 1 Then
                        $iFrameCount = 1
                    EndIf
                    Local $iLastFrameIndex = $iFrameCount - 1
                    Local $iLastFrameStartMs = $iLastFrameIndex * $JAMES_SPONGE_THROW_FRAME_MS
                    Local $iFrame = 0
                    If $iElapsedMs >= $iLastFrameStartMs Then
                        $iFrame = $iLastFrameIndex
                    Else
                        $iFrame = Int($iElapsedMs / $JAMES_SPONGE_THROW_FRAME_MS)
                    EndIf

                    $g_tScene[$SCENE_PROF_FACING_BACK] = False
                    $g_tScene[$SCENE_PROF_FLIP_X] = False
                    $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_THROW
                    $g_tScene[$SCENE_PROF_FRAME] = $iFrame

                    If $iElapsedMs >= ($iLastFrameStartMs + $JAMES_GO_TO_CLASS_THROW_LAST_FRAME_MS) Then
                        $g_bStaffRoomDoorOpen = True
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_EXIT
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
                        ScenePath_BuildTeacherPathToNode($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT)
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_MOVE_TO_EXIT
                    If Teacher_FollowSceneMovePath() Then
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_FADE_OUT
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = TimerInit()
                        $g_tScene[$SCENE_PROF_FACING_BACK] = True
                        $g_tScene[$SCENE_PROF_FLIP_X] = False
                        Teacher_SetAnimation($JAMES_ANIM_STAND_BACK)
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_FADE_OUT
                    $g_tScene[$SCENE_PROF_FACING_BACK] = True
                    $g_tScene[$SCENE_PROF_FLIP_X] = False
                    Teacher_SetAnimation($JAMES_ANIM_STAND_BACK)
                    If $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 And TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) >= $TEACHER_GO_TO_CLASS_FADE_OUT_MS Then
                        $g_bStaffRoomDoorOpen = False
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_POST_EXIT_WAIT
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = TimerInit()
                    EndIf
                    Return True

                Case $TEACHER_ACTION_PHASE_POST_EXIT_WAIT
                    If $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 And TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) >= $TEACHER_GO_TO_CLASS_DOOR_CLOSE_WAIT_MS Then
                        $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
                        $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
                        Teacher_StopSpecialAnimation()
                        Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
                    EndIf
                    Return True
            EndSwitch

        Case $TEACHER_SPECIAL_ANIM_REST
            If Teacher_FollowSceneMovePath() Then
                Scene_AdjustProfHp($TEACHER_REST_HEAL_AMOUNT)
                $g_tScene[$SCENE_PROF_RESTING] = True
                $g_tScene[$SCENE_PROF_REST_TIMER] = TimerInit()
                $g_tScene[$SCENE_PROF_FACING_BACK] = False
                $g_tScene[$SCENE_PROF_FLIP_X] = True
                Teacher_StopSpecialAnimation()
                Teacher_SetAnimation($JAMES_ANIM_SIT_COUCH)
            EndIf
            Return True
    EndSwitch

    Return False
EndFunc

Func Teacher_GetDrinkHealAmount($iAnim)
    Switch $iAnim
        Case $JAMES_ANIM_DRINK_GLASS
            Return 15

        Case $JAMES_ANIM_DRINK_BOTTLE
            Return 22

        Case $JAMES_ANIM_DRINK_JERRICAN
            Return 30
    EndSwitch

    Return 15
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
    Local $iFrameCount = Teacher_GetAnimationFrameCount($g_tScene[$SCENE_PROF_ANIM])
    If $iFrameCount <= 1 Then
        $g_tScene[$SCENE_PROF_FRAME] = 0
        Return
    EndIf

    Local $iFrameMs = 120
    If $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_IDLE Then
        $iFrameMs = 160
    ElseIf $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_PHONE Then
        $iFrameMs = 250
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
    Local $iMaxCameraX = $g_tCamera[$CAMERA_WORLD_WIDTH] - Int($g_tEngine[$ENGINE_LOGICAL_WIDTH] / $WORLD_RENDER_SCALE)
    Local $iMaxCameraY = $g_tCamera[$CAMERA_WORLD_HEIGHT] - $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    If $iMaxCameraX < 0 Then
        $iMaxCameraX = 0
    EndIf
    If $iMaxCameraY < 0 Then
        $iMaxCameraY = 0
    EndIf

    Local $iIntroMs = TimerDiff($g_tCamera[$CAMERA_INTRO_TIMER])
    If $iIntroMs < 0 Then
        $iBaseTargetX = $g_tScene[$SCENE_PROF_X] - 70
        $iBaseTargetY = $g_tScene[$SCENE_PROF_Y] - 65
    Else
        $iBaseTargetX = $g_tScene[$SCENE_ROOM_CENTER_X] - Int(($g_tEngine[$ENGINE_LOGICAL_WIDTH] / $WORLD_RENDER_SCALE) / 2) + 12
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
    _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_LOGICAL_GFX], $BG_COLOR)
    Render_DrawScene()
    Render_DrawHud()
    Render_DrawOverlays()
    Render_DrawFpsWatchdog()
    Render_Present()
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
    If($g_tEngine[$ENGINE_LAST_FPS] <> $lastFps) Then
        $lastFps = $g_tEngine[$ENGINE_LAST_FPS]
        WinSetTitle($g_tEngine[$ENGINE_GUI], "", $GAME_TITLE & " " & $g_tEngine[$ENGINE_LAST_FPS] & "fps")
    EndIf
EndFunc

Func Render_DrawScenePathDebug($hGraphics)
    If Not $g_bScenePathDebugEnabled Or $hGraphics = 0 Then
        Return
    EndIf

    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    ScenePath_EnsureGraphsInitialized()

    Local $iHoveredNode = ScenePath_GetHoveredNode($iSceneType)
    Local $hLinkPen = _GDIPlus_PenCreate($SCENE_PATH_DEBUG_LINK_COLOR, 1)
    If $hLinkPen <> 0 And $iHoveredNode > 0 Then
        Local $iHoveredScreenX = Render_WorldToScreenX($g_aScenePathNodeWorldX[$iSceneType][$iHoveredNode])
        Local $iHoveredScreenY = Render_WorldToScreenY($g_aScenePathNodeWorldY[$iSceneType][$iHoveredNode])
        For $i = 1 To $SCENE_PATH_MAX_NODES
            If $g_aScenePathLinks[$iSceneType][$iHoveredNode][$i] = 0 Then
                ContinueLoop
            EndIf
            Local $iLinkedScreenX = Render_WorldToScreenX($g_aScenePathNodeWorldX[$iSceneType][$i])
            Local $iLinkedScreenY = Render_WorldToScreenY($g_aScenePathNodeWorldY[$iSceneType][$i])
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

    For $i = 1 To $SCENE_PATH_MAX_NODES
        Local $iNodeX = $g_aScenePathNodeWorldX[$iSceneType][$i]
        Local $iNodeY = $g_aScenePathNodeWorldY[$iSceneType][$i]
        If $iNodeX = 0 And $iNodeY = 0 Then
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

        Local $iScreenX = Render_WorldToScreenX($iNodeX)
        Local $iScreenY = Render_WorldToScreenY($iNodeY)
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
    Render_DrawStaticScene()
    Render_DrawShockwaves()

    If Scene_IsSchool() Then
        Render_DrawDepthSortedClassroom()
        Render_DrawParticles()
        Render_DrawTeacherHpChanges()
        Render_DrawStudentLossIcons()
        Render_DrawGridSelection()
        Render_DrawScenePathDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
        Return
    EndIf

    Render_DrawStaffRoomInteractiveGlows($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawTeacher()
    Render_DrawStaffRoomMeetingLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], True)
    Render_DrawStaffRoomFrontLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawMeetingDepthDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawParticles()
    Render_DrawTeacherHpChanges()
    Render_DrawStaffRoomChrono()
    Render_DrawScenePathDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawSceneZoneDebug($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawStaffRoomChrono()
    If Not Scene_IsStaffRoom() Then
        Return
    EndIf
    If $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] Then
        Return
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
        Return
    EndIf
    If $g_aAssets[$ASSET_HUD_CHRONO] = 0 Or $g_aAssets[$ASSET_HUD_ORANGE_BUTTON] = 0 Then
        Return
    EndIf
    Local $iX = -2
    Local $iMainSize = 30
    Local $iSmallSize = 20
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_CHRONO))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_CHRONO))
    Local $iButtonWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonX = Render_ScaledOffset(2)
    Local $iButtonY = Render_ScaledOffset(2)
    Local $iY = $iButtonY + $iButtonHeight
    Local $sTime = StaffRoom_FormatRemainingTime()
    Local $sButtonText = "Aller en cours"
    Local $iButtonTextSize = 2
    Local $aButtonTextMeasure = Render_MeasureSmallText($g_tEngine[$ENGINE_LOGICAL_GFX], $sButtonText, $iButtonTextSize)
    Local $iButtonTextWidth = 0
    Local $iButtonTextHeight = 0
    Local $fHudAlpha = 1.0
    Local $iHudOffsetY = 0
    If IsArray($aButtonTextMeasure) Then
        $iButtonTextWidth = $aButtonTextMeasure[0]
        $iButtonTextHeight = $aButtonTextMeasure[1]
    EndIf

    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS And $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET Then
        Local $fHudExitRatio = TimerDiff($g_hTeacherSpecialAnimTimer) / $TEACHER_GO_TO_CLASS_HUD_EXIT_MS
        If $fHudExitRatio < 0 Then
            $fHudExitRatio = 0
        ElseIf $fHudExitRatio > 1 Then
            $fHudExitRatio = 1
        EndIf
        $iHudOffsetY = -Int(Render_ScaledOffset($TEACHER_GO_TO_CLASS_HUD_EXIT_Y) * $fHudExitRatio)
        $fHudAlpha = 1 - $fHudExitRatio
    EndIf

    $iButtonY += $iHudOffsetY
    $iY += $iHudOffsetY
    Local $bButtonHovered = ($g_tEngine[$ENGINE_MOUSE_X] >= $iButtonX And $g_tEngine[$ENGINE_MOUSE_X] <= ($iButtonX + $iButtonWidth) And _
            $g_tEngine[$ENGINE_MOUSE_Y] >= $iButtonY And $g_tEngine[$ENGINE_MOUSE_Y] <= ($iButtonY + $iButtonHeight))
    Local $iAlphaByte = Int(255 * $fHudAlpha)
    If $iAlphaByte < 0 Then
        $iAlphaByte = 0
    ElseIf $iAlphaByte > 255 Then
        $iAlphaByte = 255
    EndIf

    If $bButtonHovered And $fHudAlpha > 0.01 Then
        Render_DrawScreenGlowBitmapToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], Render_GetHudOrangeButtonGlowAsset(), $iButtonX, $iButtonY, $iButtonWidth, $iButtonHeight)
    EndIf
    Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$ASSET_HUD_ORANGE_BUTTON], $iButtonX, $iButtonY, $iButtonWidth, $iButtonHeight, $fHudAlpha)
    If $iButtonTextWidth > 0 And $iButtonTextHeight > 0 Then
        Local $iButtonTextX = $iButtonX + Int(($iButtonWidth - $iButtonTextWidth) / 2)
        Local $iButtonTextY = $iButtonY + Int(($iButtonHeight - $iButtonTextHeight) / 2) - Render_ScaledOffset(1)
        Render_DrawSmallTextOnGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sButtonText, $iButtonTextX, $iButtonTextY, $iButtonTextSize, BitOR(BitShift($iAlphaByte, -24), 0x00FFFFFF), $iButtonTextWidth, $iButtonTextHeight)
    EndIf
    Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$ASSET_HUD_CHRONO], $iX, $iY, $iWidth, $iHeight, $fHudAlpha)
    Render_EnsureStaffRoomChronoTextCache($sTime, $iWidth, $iHeight, $iMainSize, $iSmallSize)
    Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hStaffRoomChronoTextBitmap, $iX, $iY, $iWidth, $iHeight, $fHudAlpha)
EndFunc

Func Render_DrawTeacherHpChanges()
    If UBound($g_aTeacherHpChanges) = 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aTeacherHpChanges) - 1
        Local $fLife = $g_aTeacherHpChanges[$i][3]
        Local $fLifeMax = $g_aTeacherHpChanges[$i][4]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fElapsed = $fLifeMax - $fLife
        Local $fDashMs = $TEACHER_HP_CHANGE_DASH_MS / 1000
        Local $fDashRatio = 1.0
        If $fDashMs > 0 Then
            $fDashRatio = $fElapsed / $fDashMs
            If $fDashRatio < 0 Then
                $fDashRatio = 0
            ElseIf $fDashRatio > 1 Then
                $fDashRatio = 1
            EndIf
        EndIf

        Local $fFadeElapsed = $fElapsed - $fDashMs
        If $fFadeElapsed < 0 Then
            $fFadeElapsed = 0
        EndIf
        Local $fFadeMs = $TEACHER_HP_CHANGE_FADE_MS / 1000
        Local $fFadeRatio = 0
        If $fFadeMs > 0 Then
            $fFadeRatio = $fFadeElapsed / $fFadeMs
            If $fFadeRatio < 0 Then
                $fFadeRatio = 0
            ElseIf $fFadeRatio > 1 Then
                $fFadeRatio = 1
            EndIf
        EndIf

        Local $fX = $g_aTeacherHpChanges[$i][0] + (($g_aTeacherHpChanges[$i][6] - $g_aTeacherHpChanges[$i][0]) * $fDashRatio)
        Local $fY = $g_aTeacherHpChanges[$i][1]
        If $fElapsed > $fDashMs Then
            $fY = $g_aTeacherHpChanges[$i][1] + (($g_aTeacherHpChanges[$i][7] - $g_aTeacherHpChanges[$i][1]) * (1 - ((1 - $fFadeRatio) * (1 - $fFadeRatio))))
        EndIf

        Local $iAlpha = 255
        If $fElapsed > $fDashMs Then
            $iAlpha = Int(255 * (1 - $fFadeRatio))
        EndIf
        If $iAlpha < 0 Then
            $iAlpha = 0
        ElseIf $iAlpha > 255 Then
            $iAlpha = 255
        EndIf

        Local $sText = String($g_aTeacherHpChanges[$i][8])
        Local $iRgb = $g_aTeacherHpChanges[$i][9]
        If $sText = "" Then
            $sText = "-" & $g_aTeacherHpChanges[$i][2]
            $iRgb = 0xFF5C5C
            If $g_aTeacherHpChanges[$i][5] = $TEACHER_HP_CHANGE_TYPE_GAIN Then
                $sText = "+" & $g_aTeacherHpChanges[$i][2]
                $iRgb = 0xFF8080
            EndIf
        EndIf
        Local $iColor = BitOR(BitShift($iAlpha, -24), $iRgb)
        Local $iOutlineRgb = Render_DarkenRgb($iRgb, 0.55)
        Local $iOutlineColor = BitOR(BitShift($iAlpha, -24), $iOutlineRgb)

        Local $iOutlineOffset = 1
        Local $iDrawY = Int($fY)
        Local $iSmallFontSize = 2
        Local $aSmallTextMeasure = Render_MeasureSmallText($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iSmallFontSize)
        Local $iTextWidth = Render_NormalizeFontSize($iSmallFontSize)
        If IsArray($aSmallTextMeasure) Then
            $iTextWidth = $aSmallTextMeasure[0]
        EndIf
        Local $iDrawX = Int($fX - Int($iTextWidth / 2))
        Render_DrawSmallOutlinedTextOnGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iDrawX, $iDrawY, $iSmallFontSize, BitOR(0xFF000000, $iRgb), BitOR(0xFF000000, $iOutlineRgb), $iAlpha / 255, $iOutlineOffset)
    Next
EndFunc

Func Render_DrawDepthSortedClassroom()
    Scene_EnsureTableLayoutCache()

    Local $bTeacherDrawn = False
    Local $iTeacherDepthY = Render_GetTeacherDepthY()
    Local $iTableAsset = Render_GetClassroomTableAsset()
    For $i = 0 To UBound($g_aTableOrder) - 1
        Local $iTableIndex = $g_aTableOrder[$i]
        If Not $bTeacherDrawn And Render_CompareDepth($iTeacherDepthY, $g_tScene[$SCENE_PROF_X], Render_GetTableGroupDepthY($iTableIndex), Scene_GetTableWorldX($iTableIndex)) <= 0 Then
            Render_DrawTeacher()
            $bTeacherDrawn = True
        EndIf

        Render_DrawTableGroup($iTableIndex, $iTableAsset)
    Next

    If Not $bTeacherDrawn Then
        Render_DrawTeacher()
    EndIf
EndFunc

Func Render_CompareDepth($iDepthYA, $iWorldXA, $iDepthYB, $iWorldXB)
    If $iDepthYA < $iDepthYB Then
        Return -1
    ElseIf $iDepthYA > $iDepthYB Then
        Return 1
    EndIf

    If $iWorldXA < $iWorldXB Then
        Return -1
    ElseIf $iWorldXA > $iWorldXB Then
        Return 1
    EndIf

    Return 0
EndFunc

Func Render_GetTeacherDepthY()
    Return $g_tScene[$SCENE_PROF_Y] + 4
EndFunc

Func Render_GetClassroomTableAsset()
    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            Return $ASSET_TABLE_2
        Case 2
            Return $ASSET_TABLE_3
        Case Else
            Return $ASSET_TABLE_1
    EndSwitch
EndFunc

Func Render_GetTableGroupDepthY($iTableIndex)
    Scene_EnsureTableLayoutCache()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableDepthY) Then
        Return 0
    EndIf
    Return $g_aTableDepthY[$iTableIndex]
EndFunc

Func Render_DrawTableGroup($iTableIndex, $iTableAsset)
    Local $iX = Scene_GetTableWorldX($iTableIndex)
    Local $iY = Scene_GetTableWorldY($iTableIndex)
    Local $iStudentIndex = $g_aTables[$iTableIndex][$TABLE_OCCUPANT]

    Render_DrawAssetWorldToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $ASSET_CHAIR_FLIP, $iX + 11, $iY - 7)
    If $iStudentIndex >= 0 Then
        Render_DrawStudentLower($iStudentIndex)
    EndIf

    Render_DrawAssetWorldToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iTableAsset, $iX, $iY - 1)
    If $iStudentIndex >= 0 Then
        Render_DrawStudentBagToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX + 17, $iY + 9, $iStudentIndex)
        Render_DrawStudentUpper($iStudentIndex)
    EndIf
EndFunc

Func Render_RebuildStaticScene()
    If $g_tEngine[$ENGINE_STATIC_GFX] = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_STATIC_GFX], $BG_COLOR)
    Render_DrawWorldBackdropToGraphics($g_tEngine[$ENGINE_STATIC_GFX])
    If Scene_IsStaffRoom() Then
        Render_DrawStaffRoomToGraphics($g_tEngine[$ENGINE_STATIC_GFX])
    Else
        Render_DrawRoomsToGraphics($g_tEngine[$ENGINE_STATIC_GFX], False)
    EndIf
    $g_tEngine[$ENGINE_STATIC_CAMERA_X] = Render_GetSnappedCameraX()
    $g_tEngine[$ENGINE_STATIC_CAMERA_Y] = Render_GetSnappedCameraY()
    $g_tEngine[$ENGINE_STATIC_PROF_X] = Int($g_tScene[$SCENE_PROF_X])
    $g_tEngine[$ENGINE_STATIC_PROF_Y] = Int($g_tScene[$SCENE_PROF_Y])
EndFunc

Func Render_DrawStaticScene()
    If $g_tEngine[$ENGINE_STATIC_CAMERA_X] <> Render_GetSnappedCameraX() Or _
            $g_tEngine[$ENGINE_STATIC_CAMERA_Y] <> Render_GetSnappedCameraY() Or _
            $g_tEngine[$ENGINE_STATIC_PROF_X] <> Int($g_tScene[$SCENE_PROF_X]) Or _
            $g_tEngine[$ENGINE_STATIC_PROF_Y] <> Int($g_tScene[$SCENE_PROF_Y]) Then
        Render_RebuildStaticScene()
    EndIf

    If $g_tEngine[$ENGINE_STATIC_BITMAP] <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tEngine[$ENGINE_STATIC_BITMAP], 0, 0)
        Return
    EndIf

    Render_DrawWorldBackdrop()
    If Scene_IsStaffRoom() Then
        Render_DrawStaffRoomToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    Else
        Render_DrawRooms()
    EndIf
EndFunc

Func Render_DrawWorldBackdrop()
    Render_DrawWorldBackdropToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawWorldBackdropToGraphics($hGraphics)
    Local $iBackdropColor = $BG_COLOR
    If Scene_IsStaffRoom() Then
        $iBackdropColor = 0xFF7C7264
    EndIf

    Local $hBrush = Render_CreateSolidBrush($iBackdropColor)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT], $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawStaffRoomToGraphics($hGraphics)
    Local $hBG = Render_CreateSolidBrush(0xFF353973)

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBG)

    ; Stable placements for the new staff room scene. Future interaction US can reuse these anchors.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EARTH, $STAFF_ROOM_RENDER_X + 0, $STAFF_ROOM_RENDER_Y - 6)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HORLOGE, $STAFF_ROOM_RENDER_X + 215, $STAFF_ROOM_RENDER_Y + 90)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y)
    Render_DrawStaffRoomDoorToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CORBEILLE, $STAFF_ROOM_RENDER_X + 151, $STAFF_ROOM_RENDER_Y + 23)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL, $STAFF_ROOM_RENDER_X + 158, $STAFF_ROOM_RENDER_Y + 9)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $STAFF_ROOM_RENDER_X + 161, $STAFF_ROOM_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DISTRIBUTEUR, $STAFF_ROOM_RENDER_X + 212, $STAFF_ROOM_RENDER_Y + 37)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MACHINE_CAFE, $STAFF_ROOM_RENDER_X + 226, $STAFF_ROOM_RENDER_Y + 45)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $STAFF_ROOM_RENDER_X + 132, $STAFF_ROOM_RENDER_Y + 17)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 118, $STAFF_ROOM_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 108, $STAFF_ROOM_RENDER_Y + 22)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLEAU_LIEGE, $STAFF_ROOM_RENDER_X + 84, $STAFF_ROOM_RENDER_Y + 30)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 70, $STAFF_ROOM_RENDER_Y + 43)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 22, $STAFF_ROOM_RENDER_Y + 76)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 6, $STAFF_ROOM_RENDER_Y + 74)
    Render_DrawStaffRoomMeetingLayerToGraphics($hGraphics, False)

    _GDIPlus_BrushDispose($hBG)
EndFunc

Func Render_DrawStaffRoomMeetingLayerToGraphics($hGraphics, $bFrontLayer)
    If $hGraphics = 0 Then
        Return
    EndIf

    Local $iStaffRoomGlowPulseMs = 80
    Local $bMeetingBlockInFront = Not Render_IsTeacherInFrontOfMeetingBlock()

    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_CORRECT Then
        If Not $bFrontLayer Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 93, $STAFF_ROOM_RENDER_Y + 65)
            Return
        EndIf
    Else
        If $bFrontLayer <> $bMeetingBlockInFront Then
            Return
        EndIf
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 93, $STAFF_ROOM_RENDER_Y + 65)
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_REU, $STAFF_ROOM_RENDER_X + 76, $STAFF_ROOM_RENDER_Y + 65)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BN, $STAFF_ROOM_RENDER_X + 125, $STAFF_ROOM_RENDER_Y + 56)
    If Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1) Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59, $iStaffRoomGlowPulseMs)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 134, $STAFF_ROOM_RENDER_Y + 89)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 106, $STAFF_ROOM_RENDER_Y + 103)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL, $STAFF_ROOM_RENDER_X + 77, $STAFF_ROOM_RENDER_Y + 103)
EndFunc

Func Render_GetTeacherGroundSegment(ByRef $iLeftX, ByRef $iLeftY, ByRef $iRightX, ByRef $iRightY)
    $iLeftX = -5
    $iLeftY = 2
    $iRightX = 7
    $iRightY = 2
    Return True
EndFunc

Func Render_PosToIsoSortPos($iWorldX, $iWorldY, ByRef $iIsoX, ByRef $iIsoY)
    Local $fAddXX = 2
    Local $fAddXY = 1
    Local $fAddYX = -2
    Local $fAddYY = 1
    Local $fDet = ($fAddYY * $fAddXX) - ($fAddXY * $fAddYX)
    If $fDet = 0 Then
        $iIsoX = 0
        $iIsoY = 0
        Return
    EndIf

    Local $fIsoY = (($iWorldY * $fAddXX) - ($fAddXY * $iWorldX)) / $fDet
    Local $fIsoX = ($iWorldX - ($fAddYX * $fIsoY)) / $fAddXX
    $iIsoX = $fIsoX
    $iIsoY = $fIsoY
EndFunc

Func Render_EnsureMeetingBlockSortCache()
    If $g_bMeetingBlockSortCacheReady Then
        Return
    EndIf

    $g_iMeetingBlockSortCache[0] = $STAFF_ROOM_RENDER_X + 76 + 0
    $g_iMeetingBlockSortCache[1] = $STAFF_ROOM_RENDER_Y + 65 + 29
    $g_iMeetingBlockSortCache[2] = $STAFF_ROOM_RENDER_X + 76 + 72
    $g_iMeetingBlockSortCache[3] = $STAFF_ROOM_RENDER_Y + 65 + 22
    $g_bMeetingBlockSortCacheReady = True
EndFunc

Func Render_EnsureTeacherSortCache()
    Local $iTeacherWorldX = Int($g_tScene[$SCENE_PROF_X])
    Local $iTeacherWorldY = Int($g_tScene[$SCENE_PROF_Y])
    If $g_iTeacherSortCacheWorldX = $iTeacherWorldX And $g_iTeacherSortCacheWorldY = $iTeacherWorldY Then
        Return
    EndIf

    Local $iTeacherLeftX = 0
    Local $iTeacherLeftY = 0
    Local $iTeacherRightX = 0
    Local $iTeacherRightY = 0
    Render_GetTeacherGroundSegment($iTeacherLeftX, $iTeacherLeftY, $iTeacherRightX, $iTeacherRightY)
    $g_iTeacherSortCacheWorldX = $iTeacherWorldX
    $g_iTeacherSortCacheWorldY = $iTeacherWorldY
    $g_iTeacherSortCacheSegment[0] = $iTeacherLeftX + $iTeacherWorldX
    $g_iTeacherSortCacheSegment[1] = $iTeacherLeftY + $iTeacherWorldY
    $g_iTeacherSortCacheSegment[2] = $iTeacherRightX + $iTeacherWorldX
    $g_iTeacherSortCacheSegment[3] = $iTeacherRightY + $iTeacherWorldY
EndFunc

Func Render_CompareGroundSegments($iLeft1X, $iLeft1Y, $iRight1X, $iRight1Y, $iLeft2X, $iLeft2Y, $iRight2X, $iRight2Y)
    Local $iIso11X = 0
    Local $iIso11Y = 0
    Local $iIso12X = 0
    Local $iIso12Y = 0
    Local $iIso21X = 0
    Local $iIso21Y = 0
    Local $iIso22X = 0
    Local $iIso22Y = 0
    Render_PosToIsoSortPos($iLeft1X, $iLeft1Y, $iIso11X, $iIso11Y)
    Render_PosToIsoSortPos($iRight1X, $iRight1Y, $iIso12X, $iIso12Y)
    Render_PosToIsoSortPos($iLeft2X, $iLeft2Y, $iIso21X, $iIso21Y)
    Render_PosToIsoSortPos($iRight2X, $iRight2Y, $iIso22X, $iIso22Y)

    If (($iIso11X >= $iIso22X And $iIso11Y >= $iIso22Y) Or _
            ($iIso12X >= $iIso21X And $iIso12Y >= $iIso21Y)) Then
        Return 1
    EndIf
    If (($iIso11X < $iIso22X And $iIso11Y < $iIso22Y) Or _
            ($iIso12X < $iIso21X And $iIso12Y < $iIso21Y)) Then
        Return -1
    EndIf
    If (($iIso11X > $iIso22X And $iIso11Y < $iIso22Y) Or _
            ($iIso12X < $iIso21X And $iIso12Y > $iIso21Y)) Then
        Return 0
    EndIf

    Local $fMid1X = ($iIso11X + $iIso12X) / 2
    Local $fMid1Y = ($iIso11Y + $iIso12Y) / 2
    Local $fMid2X = ($iIso21X + $iIso22X) / 2
    Local $fMid2Y = ($iIso21Y + $iIso22Y) / 2
    Local $fDiffX = $fMid1X - $fMid2X
    Local $fDiffY = $fMid1Y - $fMid2Y
    If Abs($fDiffX) >= Abs($fDiffY) Then
        Return (($fDiffX >= 0) ? 1 : -1)
    EndIf
    Return (($fDiffY >= 0) ? 1 : -1)
EndFunc

Func Render_DrawIsoGroundSegmentDebug($hGraphics, $iLeftX, $iLeftY, $iRightX, $iRightY, $iColor)
    If $hGraphics = 0 Then
        Return
    EndIf

    Local $iTopX = 0
    Local $iTopY = 0
    Local $iBottomX = 0
    Local $iBottomY = 0
    SceneZoneDebug_GetDiamondVertices($iLeftX, $iLeftY, $iRightX, $iRightY, $iTopX, $iTopY, $iBottomX, $iBottomY)

    Local $iLeftScreenX = Render_WorldToScreenX($iLeftX)
    Local $iLeftScreenY = Render_WorldToScreenY($iLeftY)
    Local $iTopScreenX = Render_WorldToScreenX($iTopX)
    Local $iTopScreenY = Render_WorldToScreenY($iTopY)
    Local $iRightScreenX = Render_WorldToScreenX($iRightX)
    Local $iRightScreenY = Render_WorldToScreenY($iRightY)
    Local $iBottomScreenX = Render_WorldToScreenX($iBottomX)
    Local $iBottomScreenY = Render_WorldToScreenY($iBottomY)

    Local $hPen = _GDIPlus_PenCreate($iColor, 1)
    If $hPen = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawLine($hGraphics, $iLeftScreenX, $iLeftScreenY, $iTopScreenX, $iTopScreenY, $hPen)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iTopScreenX, $iTopScreenY, $iRightScreenX, $iRightScreenY, $hPen)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iRightScreenX, $iRightScreenY, $iBottomScreenX, $iBottomScreenY, $hPen)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iBottomScreenX, $iBottomScreenY, $iLeftScreenX, $iLeftScreenY, $hPen)
    _GDIPlus_PenDispose($hPen)

    Local $hPointBrush = Render_CreateSolidBrush(0xFFFFFFFF)
    If $hPointBrush <> 0 Then
        _GDIPlus_GraphicsFillEllipse($hGraphics, $iLeftScreenX - 2, $iLeftScreenY - 2, 4, 4, $hPointBrush)
        _GDIPlus_GraphicsFillEllipse($hGraphics, $iRightScreenX - 2, $iRightScreenY - 2, 4, 4, $hPointBrush)
        _GDIPlus_BrushDispose($hPointBrush)
    EndIf
EndFunc

Func Render_DrawMeetingDepthDebug($hGraphics)
    If $hGraphics = 0 Or Not $g_bSceneZoneDebugEnabled Or Not Scene_IsStaffRoom() Then
        Return
    EndIf

    Render_EnsureTeacherSortCache()
    Render_EnsureMeetingBlockSortCache()

    Local $bTeacherInFront = Render_IsTeacherInFrontOfMeetingBlock()
    Local $iTeacherColor = 0xFFFF0000
    Local $iTableColor = 0xFF00FF00
    If $bTeacherInFront Then
        $iTeacherColor = 0xFF00FF00
        $iTableColor = 0xFFFF0000
    EndIf

    Render_DrawIsoGroundSegmentDebug($hGraphics, $g_iMeetingBlockSortCache[0], $g_iMeetingBlockSortCache[1], $g_iMeetingBlockSortCache[2], $g_iMeetingBlockSortCache[3], $iTableColor)
    Render_DrawIsoGroundSegmentDebug($hGraphics, $g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], $iTeacherColor)
EndFunc

Func Render_IsTeacherInFrontOfMeetingBlock()
    Render_EnsureTeacherSortCache()
    Render_EnsureMeetingBlockSortCache()
    Return (Render_CompareGroundSegments($g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], _
            $g_iMeetingBlockSortCache[0], $g_iMeetingBlockSortCache[1], $g_iMeetingBlockSortCache[2], $g_iMeetingBlockSortCache[3]) >= 0)
EndFunc

Func Render_DrawStaffRoomFrontLayerToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2_FLIP, $STAFF_ROOM_RENDER_X + 187, $STAFF_ROOM_RENDER_Y + 74)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 189, $STAFF_ROOM_RENDER_Y + 64)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MUR_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y + 49)
EndFunc

Func Render_DisposeRoomPlanOutsideCache()
    If $g_hRoomPlanOutsideCacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanOutsideCacheGraphics)
        $g_hRoomPlanOutsideCacheGraphics = 0
    EndIf
    If $g_hRoomPlanOutsideCacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanOutsideCacheBitmap)
        $g_hRoomPlanOutsideCacheBitmap = 0
    EndIf

    $g_iRoomPlanOutsideCacheCameraX = -100000
    $g_iRoomPlanOutsideCacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanRoom4Cache()
    If $g_hRoomPlanRoom4CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom4CacheGraphics)
        $g_hRoomPlanRoom4CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom4CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom4CacheBitmap)
        $g_hRoomPlanRoom4CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom4CacheCameraX = -100000
    $g_iRoomPlanRoom4CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanRoom3Cache()
    If $g_hRoomPlanRoom3CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom3CacheGraphics)
        $g_hRoomPlanRoom3CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom3CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom3CacheBitmap)
        $g_hRoomPlanRoom3CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom3CacheCameraX = -100000
    $g_iRoomPlanRoom3CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanRoom2Cache()
    If $g_hRoomPlanRoom2CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom2CacheGraphics)
        $g_hRoomPlanRoom2CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom2CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom2CacheBitmap)
        $g_hRoomPlanRoom2CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom2CacheCameraX = -100000
    $g_iRoomPlanRoom2CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanOtherCorridor2Cache()
    If $g_hRoomPlanOtherCorridor2CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanOtherCorridor2CacheGraphics)
        $g_hRoomPlanOtherCorridor2CacheGraphics = 0
    EndIf
    If $g_hRoomPlanOtherCorridor2CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanOtherCorridor2CacheBitmap)
        $g_hRoomPlanOtherCorridor2CacheBitmap = 0
    EndIf

    $g_iRoomPlanOtherCorridor2CacheCameraX = -100000
    $g_iRoomPlanOtherCorridor2CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanRoom1Cache()
    If $g_hRoomPlanRoom1CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom1CacheGraphics)
        $g_hRoomPlanRoom1CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom1CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom1CacheBitmap)
        $g_hRoomPlanRoom1CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom1CacheCameraX = -100000
    $g_iRoomPlanRoom1CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanOtherCorridor1Cache()
    If $g_hRoomPlanOtherCorridor1CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanOtherCorridor1CacheGraphics)
        $g_hRoomPlanOtherCorridor1CacheGraphics = 0
    EndIf
    If $g_hRoomPlanOtherCorridor1CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanOtherCorridor1CacheBitmap)
        $g_hRoomPlanOtherCorridor1CacheBitmap = 0
    EndIf

    $g_iRoomPlanOtherCorridor1CacheCameraX = -100000
    $g_iRoomPlanOtherCorridor1CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanOtherBackCache()
    If $g_hRoomPlanOtherBackCacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanOtherBackCacheGraphics)
        $g_hRoomPlanOtherBackCacheGraphics = 0
    EndIf
    If $g_hRoomPlanOtherBackCacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanOtherBackCacheBitmap)
        $g_hRoomPlanOtherBackCacheBitmap = 0
    EndIf

    $g_iRoomPlanOtherBackCacheCameraX = -100000
    $g_iRoomPlanOtherBackCacheCameraY = -100000
EndFunc

Func Render_EnsureRoomPlanOutsideCache($iRoom1X, $iRoom1Y, $iRoom2X, $iRoom2Y, $iRoom3X, $iRoom3Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanOutsideCacheBitmap <> 0 And $g_hRoomPlanOutsideCacheGraphics <> 0 And _
            $g_iRoomPlanOutsideCacheCameraX = $iCameraX And $g_iRoomPlanOutsideCacheCameraY = $iCameraY Then
        Return $g_hRoomPlanOutsideCacheBitmap
    EndIf

    Render_DisposeRoomPlanOutsideCache()

    $g_hRoomPlanOutsideCacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanOutsideCacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanOutsideCacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanOutsideCacheBitmap)
    If $g_hRoomPlanOutsideCacheGraphics = 0 Then
        Render_DisposeRoomPlanOutsideCache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanOutsideCacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanOutsideCacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanOutsideCacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanOutsideCacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanOutsideCacheGraphics, 0x00000000)
    Render_DrawRoomPlanOutsideFixedToGraphics($g_hRoomPlanOutsideCacheGraphics, $iRoom1X, $iRoom1Y, $iRoom2X, $iRoom2Y, $iRoom3X, $iRoom3Y)
    $g_iRoomPlanOutsideCacheCameraX = $iCameraX
    $g_iRoomPlanOutsideCacheCameraY = $iCameraY

    Return $g_hRoomPlanOutsideCacheBitmap
EndFunc

Func Render_EnsureRoomPlanOtherCorridor1Cache(ByRef $aCorridorWallAssets, ByRef $aCorridorWallAssets2)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanOtherCorridor1CacheBitmap <> 0 And $g_hRoomPlanOtherCorridor1CacheGraphics <> 0 And _
            $g_iRoomPlanOtherCorridor1CacheCameraX = $iCameraX And $g_iRoomPlanOtherCorridor1CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanOtherCorridor1CacheBitmap
    EndIf

    Render_DisposeRoomPlanOtherCorridor1Cache()

    $g_hRoomPlanOtherCorridor1CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanOtherCorridor1CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanOtherCorridor1CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanOtherCorridor1CacheBitmap)
    If $g_hRoomPlanOtherCorridor1CacheGraphics = 0 Then
        Render_DisposeRoomPlanOtherCorridor1Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanOtherCorridor1CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanOtherCorridor1CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanOtherCorridor1CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanOtherCorridor1CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanOtherCorridor1CacheGraphics, 0x00000000)
    Render_DrawRoomPlanOtherCorridor1FixedToGraphics($g_hRoomPlanOtherCorridor1CacheGraphics, $aCorridorWallAssets, $aCorridorWallAssets2)
    $g_iRoomPlanOtherCorridor1CacheCameraX = $iCameraX
    $g_iRoomPlanOtherCorridor1CacheCameraY = $iCameraY

    Return $g_hRoomPlanOtherCorridor1CacheBitmap
EndFunc

Func Render_EnsureRoomPlanOtherBackCache()
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanOtherBackCacheBitmap <> 0 And $g_hRoomPlanOtherBackCacheGraphics <> 0 And _
            $g_iRoomPlanOtherBackCacheCameraX = $iCameraX And $g_iRoomPlanOtherBackCacheCameraY = $iCameraY Then
        Return $g_hRoomPlanOtherBackCacheBitmap
    EndIf

    Render_DisposeRoomPlanOtherBackCache()

    $g_hRoomPlanOtherBackCacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanOtherBackCacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanOtherBackCacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanOtherBackCacheBitmap)
    If $g_hRoomPlanOtherBackCacheGraphics = 0 Then
        Render_DisposeRoomPlanOtherBackCache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanOtherBackCacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanOtherBackCacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanOtherBackCacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanOtherBackCacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanOtherBackCacheGraphics, 0x00000000)
    Render_DrawRoomPlanOtherBackFixedToGraphics($g_hRoomPlanOtherBackCacheGraphics)
    $g_iRoomPlanOtherBackCacheCameraX = $iCameraX
    $g_iRoomPlanOtherBackCacheCameraY = $iCameraY

    Return $g_hRoomPlanOtherBackCacheBitmap
EndFunc

Func Render_EnsureRoomPlanOtherCorridor2Cache($iRoom1X, $iRoom1Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanOtherCorridor2CacheBitmap <> 0 And $g_hRoomPlanOtherCorridor2CacheGraphics <> 0 And _
            $g_iRoomPlanOtherCorridor2CacheCameraX = $iCameraX And $g_iRoomPlanOtherCorridor2CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanOtherCorridor2CacheBitmap
    EndIf

    Render_DisposeRoomPlanOtherCorridor2Cache()

    $g_hRoomPlanOtherCorridor2CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanOtherCorridor2CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanOtherCorridor2CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanOtherCorridor2CacheBitmap)
    If $g_hRoomPlanOtherCorridor2CacheGraphics = 0 Then
        Render_DisposeRoomPlanOtherCorridor2Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanOtherCorridor2CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanOtherCorridor2CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanOtherCorridor2CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanOtherCorridor2CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanOtherCorridor2CacheGraphics, 0x00000000)
    Render_DrawRoomPlanOtherCorridor2FixedToGraphics($g_hRoomPlanOtherCorridor2CacheGraphics, $iRoom1X, $iRoom1Y)
    $g_iRoomPlanOtherCorridor2CacheCameraX = $iCameraX
    $g_iRoomPlanOtherCorridor2CacheCameraY = $iCameraY

    Return $g_hRoomPlanOtherCorridor2CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom1Cache($iRoom1X, $iRoom1Y, ByRef $aLeftWallAssets)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanRoom1CacheBitmap <> 0 And $g_hRoomPlanRoom1CacheGraphics <> 0 And _
            $g_iRoomPlanRoom1CacheCameraX = $iCameraX And $g_iRoomPlanRoom1CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanRoom1CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom1Cache()

    $g_hRoomPlanRoom1CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom1CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom1CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom1CacheBitmap)
    If $g_hRoomPlanRoom1CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom1Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom1CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom1CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom1CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom1CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom1CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom1FixedToGraphics($g_hRoomPlanRoom1CacheGraphics, $iRoom1X, $iRoom1Y, $aLeftWallAssets)
    $g_iRoomPlanRoom1CacheCameraX = $iCameraX
    $g_iRoomPlanRoom1CacheCameraY = $iCameraY

    Return $g_hRoomPlanRoom1CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom2Cache($iRoom2X, $iRoom2Y, ByRef $aLeftWallAssets)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanRoom2CacheBitmap <> 0 And $g_hRoomPlanRoom2CacheGraphics <> 0 And _
            $g_iRoomPlanRoom2CacheCameraX = $iCameraX And $g_iRoomPlanRoom2CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanRoom2CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom2Cache()

    $g_hRoomPlanRoom2CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom2CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom2CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom2CacheBitmap)
    If $g_hRoomPlanRoom2CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom2Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom2CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom2CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom2CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom2CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom2CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom2FixedToGraphics($g_hRoomPlanRoom2CacheGraphics, $iRoom2X, $iRoom2Y, $aLeftWallAssets)
    $g_iRoomPlanRoom2CacheCameraX = $iCameraX
    $g_iRoomPlanRoom2CacheCameraY = $iCameraY

    Return $g_hRoomPlanRoom2CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom3Cache($iRoom3X, $iRoom3Y, ByRef $aLeftWallAssets2)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanRoom3CacheBitmap <> 0 And $g_hRoomPlanRoom3CacheGraphics <> 0 And _
            $g_iRoomPlanRoom3CacheCameraX = $iCameraX And $g_iRoomPlanRoom3CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanRoom3CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom3Cache()

    $g_hRoomPlanRoom3CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom3CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom3CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom3CacheBitmap)
    If $g_hRoomPlanRoom3CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom3Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom3CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom3CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom3CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom3CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom3CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom3FixedToGraphics($g_hRoomPlanRoom3CacheGraphics, $iRoom3X, $iRoom3Y, $aLeftWallAssets2)
    $g_iRoomPlanRoom3CacheCameraX = $iCameraX
    $g_iRoomPlanRoom3CacheCameraY = $iCameraY

    Return $g_hRoomPlanRoom3CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom4Cache($iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanRoom4CacheBitmap <> 0 And $g_hRoomPlanRoom4CacheGraphics <> 0 And _
            $g_iRoomPlanRoom4CacheCameraX = $iCameraX And $g_iRoomPlanRoom4CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanRoom4CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom4Cache()

    $g_hRoomPlanRoom4CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom4CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom4CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom4CacheBitmap)
    If $g_hRoomPlanRoom4CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom4Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom4CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom4CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom4CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom4CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom4CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom4FixedToGraphics($g_hRoomPlanRoom4CacheGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    $g_iRoomPlanRoom4CacheCameraX = $iCameraX
    $g_iRoomPlanRoom4CacheCameraY = $iCameraY

    Return $g_hRoomPlanRoom4CacheBitmap
EndFunc

Func Render_DisposeActiveRoomMaskedWallCache()
    If $g_hActiveRoomMaskedWallBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hActiveRoomMaskedWallBitmap)
        $g_hActiveRoomMaskedWallBitmap = 0
    EndIf
    $g_iActiveRoomMaskedWallClassroom = -1
    $g_iActiveRoomMaskedWallTeacherCenterX = -100000
    $g_iActiveRoomMaskedWallTeacherCenterY = -100000
    $g_iActiveRoomMaskedWallCameraX = -100000
    $g_iActiveRoomMaskedWallCameraY = -100000
EndFunc

Func Render_BitmapCreateBitmapWithAlpha($hBitmap, $hAlpha, $iChannel = 0)
    Local $hGraphics = 0
    Local $hBmp[2]
    Local $tData[2] = [$GDIP_ILMWRITE, $GDIP_ILMREAD]
    Local $aSizeBitmap = _GDIPlus_ImageGetDimension($hBitmap)
    Local $aSizeAlpha = _GDIPlus_ImageGetDimension($hAlpha)

    If @error Then
        Return 0
    EndIf

    $hBmp[0] = _GDIPlus_BitmapCloneArea($hBitmap, 0, 0, $aSizeBitmap[0], $aSizeBitmap[1], $GDIP_PXF32ARGB)
    If $hBmp[0] = 0 Then
        Return 0
    EndIf

    If $aSizeBitmap[0] = $aSizeAlpha[0] And $aSizeBitmap[1] = $aSizeAlpha[1] Then
        $hBmp[1] = $hAlpha
    Else
        $hBmp[1] = _GDIPlus_BitmapCreateFromScan0($aSizeBitmap[0], $aSizeBitmap[1], $GDIP_PXF32ARGB)
        If $hBmp[1] = 0 Then
            _GDIPlus_BitmapDispose($hBmp[0])
            Return 0
        EndIf
        $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBmp[1])
        If $hGraphics = 0 Then
            _GDIPlus_BitmapDispose($hBmp[1])
            _GDIPlus_BitmapDispose($hBmp[0])
            Return 0
        EndIf
        _GDIPlus_GraphicsClear($hGraphics, 0)
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hAlpha, 0, 0, $aSizeBitmap[0], $aSizeBitmap[1])
        _GDIPlus_GraphicsDispose($hGraphics)
    EndIf

    If $iChannel < 0 Or $iChannel > 3 Then
        $iChannel = 0
    EndIf

    For $i = 0 To 1
        $tData[$i] = _GDIPlus_BitmapLockBits($hBmp[$i], 0, 0, $aSizeBitmap[0], $aSizeBitmap[1], $tData[$i], $GDIP_PXF32ARGB)
        If @error Then
            If $i = 1 Then
                _GDIPlus_BitmapUnlockBits($hBmp[0], $tData[0])
            EndIf
            If $hBmp[1] <> $hAlpha And $hBmp[1] <> 0 Then
                _GDIPlus_BitmapDispose($hBmp[1])
            EndIf
            _GDIPlus_BitmapDispose($hBmp[0])
            Return 0
        EndIf
    Next

    DllCallAddress("uint", $g_aRoomMaskAlphaProc[0], "ptr", $tData[0].Scan0, "ptr", $tData[1].Scan0, "uint", $aSizeBitmap[0] * $aSizeBitmap[1], "uint", $iChannel)

    For $i = 0 To 1
        _GDIPlus_BitmapUnlockBits($hBmp[$i], $tData[$i])
    Next

    If $hBmp[1] <> $hAlpha Then
        _GDIPlus_BitmapDispose($hBmp[1])
    EndIf

    Return $hBmp[0]
EndFunc

Func Render_GetAlphaProc()
    Local $bProc
    If @AutoItX64 Then
        $bProc = Binary("0x48894C240848895424104C894424184C894C24205541574831C0505050504883EC2848837C24600074054831C0EB0748C7C0010000004821C00F858100000048837C24680074054831C0EB0748C7C0010000004821C07555837C24700074054831C0EB0748C7C0010000004821C0752A4C637C24784D21FF7C0D4C637C24784983FF037F02EB0948C7C001000000EB034831C04821C07502EB0948C7C001000000EB034831C04821C07502EB0948C7C001000000EB034831C04821C07502EB0948C7C001000000EB034831C04821C0740B4831C04863C0E9950000004C8B7C24604983C7034C897C24284C8B7C246848634424784929C74983C7034C897C243048C7442438000000004C637C247049FFCF4C3B7C24387C4A488B6C24284C0FB67D00488B6C2430480FB645004C0FAFF84C89F848C7C1FF000000489948F7F94989C74C89F850488B6C24305888450048834424280448834424300448FF44243871A748C7C0010000004863C0EB034831C04883C448415F5DC3")
    Else
        $bProc = Binary("0x555331C0505050837C241800740431C0EB05B80100000021C07568837C241C00740431C0EB05B80100000021C07545837C242000740431C0EB05B80100000021C075228B5C242421DB7C0B8B5C242483FB037F02EB07B801000000EB0231C021C07502EB07B801000000EB0231C021C07502EB07B801000000EB0231C021C07502EB07B801000000EB0231C021C0740431C0EB6B8B5C241883C303891C248B5C241C2B5C242483C303895C2404C7442408000000008B5C24204B3B5C24087C368B2C240FB65D008B6C24040FB645000FAFD889D8B9FF00000099F7F989C3538B6C240458884500830424048344240404FF44240871BFB801000000EB0231C083C40C5B5DC21000")
    EndIf

    Local $iLength = BinaryLen($bProc)
    Local $aProc = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLength, "dword", 0x1000, "dword", 0x0040)
    Local $tProc = DllStructCreate("byte[" & $iLength & "]", $aProc[0])
    DllStructSetData($tProc, 1, $bProc)

    Return $aProc
EndFunc

Func Render_ReleaseAlphaProc()
    If IsArray($g_aRoomMaskAlphaProc) And UBound($g_aRoomMaskAlphaProc) > 0 And $g_aRoomMaskAlphaProc[0] <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_aRoomMaskAlphaProc[0], "ulong_ptr", 0, "dword", 0x4000)
        $g_aRoomMaskAlphaProc = 0
    EndIf
EndFunc

Func Render_EnsureAlphaProc()
    If IsArray($g_aRoomMaskAlphaProc) And UBound($g_aRoomMaskAlphaProc) > 0 And $g_aRoomMaskAlphaProc[0] <> 0 Then
        Return True
    EndIf
    $g_aRoomMaskAlphaProc = Render_GetAlphaProc()
    Return (IsArray($g_aRoomMaskAlphaProc) And UBound($g_aRoomMaskAlphaProc) > 0 And $g_aRoomMaskAlphaProc[0] <> 0)
EndFunc

Func Render_GetTeacherSpriteCenterScreen(ByRef $iCenterX, ByRef $iCenterY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    Local $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)
    Local $iDstWidth = Render_ScaledSize($JAMES_FRAME_WIDTH)
    Local $iDstHeight = Render_ScaledSize($JAMES_FRAME_HEIGHT)

    $iCenterX = $iDstX + Int($iDstWidth / 2)
    $iCenterY = $iDstY + Int($iDstHeight / 2)
EndFunc

Func Render_GetActiveRoomMaskedWallDefinition($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y, ByRef $iAsset, ByRef $iWallWorldX, ByRef $iWallWorldY)
    $iAsset = 0
    $iWallWorldX = 0
    $iWallWorldY = 0

    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 0
            $iAsset = $ASSET_WALL_FRONT
            $iWallWorldX = $iRoom1X + 6
            $iWallWorldY = $iRoom1Y + 86
        Case 1
            $iAsset = $ASSET_WALL_BOTTOM_3
            $iWallWorldX = $iRoom3X
            $iWallWorldY = $iRoom3Y
        Case 2
            $iAsset = $ASSET_WALL_FRONT
            $iWallWorldX = $iRoom3X + 6
            $iWallWorldY = $iRoom3Y + 86
    EndSwitch
EndFunc

Func Render_EnsureActiveRoomMaskedWall($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    If $g_hRoomMaskImage = 0 Or Not Render_EnsureAlphaProc() Then
        Return 0
    EndIf

    Local $iAsset = 0
    Local $iWallWorldX = 0
    Local $iWallWorldY = 0
    Render_GetActiveRoomMaskedWallDefinition($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y, $iAsset, $iWallWorldX, $iWallWorldY)
    If $iAsset = 0 Or $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    Local $iTeacherCenterX = 0
    Local $iTeacherCenterY = 0
    Render_GetTeacherSpriteCenterScreen($iTeacherCenterX, $iTeacherCenterY)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hActiveRoomMaskedWallBitmap <> 0 And _
            $g_iActiveRoomMaskedWallClassroom = $g_tScene[$SCENE_ACTIVE_CLASSROOM] And _
            $g_iActiveRoomMaskedWallTeacherCenterX = $iTeacherCenterX And _
            $g_iActiveRoomMaskedWallTeacherCenterY = $iTeacherCenterY And _
            $g_iActiveRoomMaskedWallCameraX = $iCameraX And _
            $g_iActiveRoomMaskedWallCameraY = $iCameraY Then
        Return $g_hActiveRoomMaskedWallBitmap
    EndIf

    Render_DisposeActiveRoomMaskedWallCache()

    Local $iWallWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iWallHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
    If $iWallWidth < 1 Or $iWallHeight < 1 Then
        Return 0
    EndIf

    Local $hWallBitmap = _GDIPlus_BitmapCreateFromScan0($iWallWidth, $iWallHeight, $GDIP_PXF32ARGB)
    If $hWallBitmap = 0 Then
        Return 0
    EndIf
    Local $hWallGraphics = _GDIPlus_ImageGetGraphicsContext($hWallBitmap)
    If $hWallGraphics = 0 Then
        _GDIPlus_BitmapDispose($hWallBitmap)
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hWallGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hWallGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hWallGraphics, 0)
    _GDIPlus_GraphicsClear($hWallGraphics, 0x00000000)
    Render_DrawAssetScreenToGraphics($hWallGraphics, $iAsset, 0, 0, $WORLD_RENDER_SCALE)
    _GDIPlus_GraphicsDispose($hWallGraphics)

    Local $hMaskBitmap = _GDIPlus_BitmapCreateFromScan0($iWallWidth, $iWallHeight, $GDIP_PXF32ARGB)
    If $hMaskBitmap = 0 Then
        _GDIPlus_BitmapDispose($hWallBitmap)
        Return 0
    EndIf
    Local $hMaskGraphics = _GDIPlus_ImageGetGraphicsContext($hMaskBitmap)
    If $hMaskGraphics = 0 Then
        _GDIPlus_BitmapDispose($hMaskBitmap)
        _GDIPlus_BitmapDispose($hWallBitmap)
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hMaskGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hMaskGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hMaskGraphics, 0)
    _GDIPlus_GraphicsClear($hMaskGraphics, 0xFF00FF00)

    Local $iMaskWidth = Render_ScaledSize(_GDIPlus_ImageGetWidth($g_hRoomMaskImage))
    Local $iMaskHeight = Render_ScaledSize(_GDIPlus_ImageGetHeight($g_hRoomMaskImage))
    Local $iWallScreenX = Render_WorldToScreenX($iWallWorldX)
    Local $iWallScreenY = Render_WorldToScreenY($iWallWorldY)
    Local $iMaskX = ($iTeacherCenterX - $iWallScreenX) - Int($iMaskWidth / 2)
    Local $iMaskY = ($iTeacherCenterY - $iWallScreenY) - Int($iMaskHeight / 2)
    _GDIPlus_GraphicsDrawImageRect($hMaskGraphics, $g_hRoomMaskImage, $iMaskX, $iMaskY, $iMaskWidth, $iMaskHeight)
    _GDIPlus_GraphicsDispose($hMaskGraphics)

    $g_hActiveRoomMaskedWallBitmap = Render_BitmapCreateBitmapWithAlpha($hWallBitmap, $hMaskBitmap, 2)
    _GDIPlus_BitmapDispose($hMaskBitmap)
    _GDIPlus_BitmapDispose($hWallBitmap)

    If $g_hActiveRoomMaskedWallBitmap = 0 Then
        Return 0
    EndIf

    $g_iActiveRoomMaskedWallClassroom = $g_tScene[$SCENE_ACTIVE_CLASSROOM]
    $g_iActiveRoomMaskedWallTeacherCenterX = $iTeacherCenterX
    $g_iActiveRoomMaskedWallTeacherCenterY = $iTeacherCenterY
    $g_iActiveRoomMaskedWallCameraX = $iCameraX
    $g_iActiveRoomMaskedWallCameraY = $iCameraY
    Return $g_hActiveRoomMaskedWallBitmap
EndFunc

Func Render_DrawClassroomFrontWallToGraphics($hGraphics, $iClassroom, $iAsset, $iWorldX, $iWorldY, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    If $g_tScene[$SCENE_ACTIVE_CLASSROOM] <> $iClassroom Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Local $hMaskedBitmap = Render_EnsureActiveRoomMaskedWall($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    If $hMaskedBitmap = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    _GDIPlus_GraphicsDrawImage($hGraphics, $hMaskedBitmap, $iScreenX, $iScreenY)
EndFunc

Func Render_DrawRoomPlanOutsideFixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y, $iRoom2X, $iRoom2Y, $iRoom3X, $iRoom3Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_STREET_1, $iRoom1X + 48, $iRoom1Y + 32)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_STREET_2, $iRoom2X + 48, $iRoom2Y + 32)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_STREET_3, $iRoom3X + 48, $iRoom3Y + 32)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_STREET_3, $iRoom1X + 135, $iRoom1Y + 30)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_STREET_4, $iRoom2X + 15, $iRoom2Y + 22)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_STREET_1, $iRoom3X + 81, $iRoom3Y + 41)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_AGENT, $iRoom1X + 371, $iRoom1Y + 76)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ABRI, $iRoom3X + 324, $iRoom3Y + 70)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_FEU_ROUGE, $iRoom3X + 310, $iRoom3Y + 105)
EndFunc

Func Render_DrawRoomPlanOtherCorridor2FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DISTRIBUTEUR, $iRoom1X + 9, $iRoom1Y + 95)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, $iRoom1X + 29, $iRoom1Y + 106)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, $iRoom1X + 29, $iRoom1Y + 106)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, $iRoom1X + 41, $iRoom1Y + 112)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, $iRoom1X + 41, $iRoom1Y + 112)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, $iRoom1X + 51, $iRoom1Y + 117)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, $iRoom1X + 51, $iRoom1Y + 117)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BAG_BLUE_FLIP, $iRoom1X + 45, $iRoom1Y + 133)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SECRETARIAT, $iRoom1X + 33, $iRoom1Y + 129)
EndFunc

Func Render_DrawRoomPlanOtherCorridor1FixedToGraphics($hGraphics, ByRef $aCorridorWallAssets, ByRef $aCorridorWallAssets2)
    Render_DrawWallStripToGraphics($hGraphics, $aCorridorWallAssets, 59, 318, True)
    Render_DrawWallStripToGraphics($hGraphics, $aCorridorWallAssets2, 49, 318, True, True)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, 15, 309)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, 15, 309)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, 22, 311)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, 22, 311)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EXTINCTEUR, 35, 327)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_GROUND_REFLECTION, 507, 102)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW, 507, 102)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_GROUND_REFLECTION, 497, 107)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW, 497, 107)
EndFunc

Func Render_DrawRoomPlanOtherBackFixedToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_1, 278, -67)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_RECRE, 530, -34)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_3, 114, 37)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_3, 98, 29)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, 387, 97)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EXTINCTEUR, 415, 116)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_2, -66, 129)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_4, -84, 120)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_4, -120, 138)
EndFunc

Func Render_DrawRoomPlanRoom1FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y, ByRef $aLeftWallAssets)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_1, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ESTRADE_1, $iRoom1X + 51, $iRoom1Y + 97)
    Render_DrawWallStripToGraphics($hGraphics, $aLeftWallAssets, $iRoom1X + 3, $iRoom1Y + 81)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_1, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_COUCOU, $iRoom1X + 210, $iRoom1Y + 24)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PLANISPHERE, $iRoom1X + 233, $iRoom1Y + 33)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DRAWINGS, $iRoom1X + 295, $iRoom1Y + 67)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_DOUBLE_FLIP, $iRoom1X + 317, $iRoom1Y + 78)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_COFFRE_FORT, $iRoom1X + 114, $iRoom1Y + 29)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_SIMPLE, $iRoom1X + 86, $iRoom1Y + 46)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI_FLIP, $iRoom1X + 28, $iRoom1Y + 78)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK, $iRoom1X + 106, $iRoom1Y + 103)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF, $iRoom1X + 110, $iRoom1Y + 101)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CORBEILLE, $iRoom1X + 128, $iRoom1Y + 117)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_GLOBE_TABLE, $iRoom1X + 174, $iRoom1Y + 149)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_GLOBE, $iRoom1X + 182, $iRoom1Y + 141)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_PAPER_SHEET, $iRoom1X + 175, $iRoom1Y + 150)
EndFunc

Func Render_DrawRoomPlanRoom2FixedToGraphics($hGraphics, $iRoom2X, $iRoom2Y, ByRef $aLeftWallAssets)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_2, $iRoom2X, $iRoom2Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ESTRADE_2, $iRoom2X + 51, $iRoom2Y + 97)
    Render_DrawWallStripToGraphics($hGraphics, $aLeftWallAssets, $iRoom2X + 3, $iRoom2Y + 81)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_2, $iRoom2X, $iRoom2Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom2X + 189, $iRoom2Y + 22)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HAMSTER, $iRoom2X + 189, $iRoom2Y + 23)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DRAWINGS, $iRoom2X + 239, $iRoom2Y + 39)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_AQUARIUM_FLASK, $iRoom2X + 254, $iRoom2Y + 62)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_AQUARIUM, $iRoom2X + 261, $iRoom2Y + 48)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_SIMPLE_FLIP, $iRoom2X + 295, $iRoom2Y + 65)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_PROF_MUR, $iRoom2X + 112, $iRoom2Y + 43)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_DOUBLE, $iRoom2X + 86, $iRoom2Y + 43)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_SIMPLE, $iRoom2X + 72, $iRoom2Y + 53)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MATH_CARDE_1_FLIP, $iRoom2X + 28, $iRoom2Y + 80)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MATH_CARDE_2_FLIP, $iRoom2X + 37, $iRoom2Y + 72)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $iRoom2X + 94, $iRoom2Y + 93)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK, $iRoom2X + 106, $iRoom2Y + 103)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF, $iRoom2X + 110, $iRoom2Y + 101)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CORBEILLE, $iRoom2X + 128, $iRoom2Y + 117)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $iRoom2X + 164, $iRoom2Y + 136)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR, $iRoom2X + 174, $iRoom2Y + 132)
EndFunc

Func Render_DrawRoomPlanRoom3FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, ByRef $aLeftWallAssets2)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_3, $iRoom3X, $iRoom3Y)
    Render_DrawWallStripToGraphics($hGraphics, $aLeftWallAssets2, $iRoom3X + 3, $iRoom3Y + 81)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ESTRADE_3, $iRoom3X + 51, $iRoom3Y + 97)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE_FLIP, $iRoom3X + 179, $iRoom3Y + 11)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE_FLIP, $iRoom3X + 193, $iRoom3Y + 17)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DRAWINGS, $iRoom3X + 211, $iRoom3Y + 25)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ORDI, $iRoom3X + 203, $iRoom3Y + 35)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, $iRoom3X + 281, $iRoom3Y + 64)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EXTINCTEUR, $iRoom3X + 309, $iRoom3Y + 83)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE_FLIP, $iRoom3X + 319, $iRoom3Y + 81)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE, $iRoom3X + 86, $iRoom3Y + 44)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_DOUBLE, $iRoom3X + 30, $iRoom3Y + 71)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR, $iRoom3X + 76, $iRoom3Y + 94)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK, $iRoom3X + 106, $iRoom3Y + 103)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF, $iRoom3X + 110, $iRoom3Y + 101)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CORBEILLE, $iRoom3X + 128, $iRoom3Y + 117)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_3, $iRoom3X + 136, $iRoom3Y + 121)
EndFunc

Func Render_DrawRoomPlanRoom4FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_4, $iRoom4X + 0, $iRoom4Y + 1)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BECANE, $iRoom4X + 154, $iRoom4Y + 11)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BECANE_MUR, $iRoom4X + 130, $iRoom4Y + 19)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLEAU_LIEGE_FLIP, $iRoom4X + 301, $iRoom4Y + 67)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 235, $iRoom4Y + 48)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 252, $iRoom4Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 275, $iRoom4Y + 75)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 243, $iRoom4Y + 89)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 219, $iRoom4Y + 80)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 223, $iRoom4Y + 54)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 240, $iRoom4Y + 62)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 264, $iRoom4Y + 80)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 229, $iRoom4Y + 95)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 208, $iRoom4Y + 85)
EndFunc

Func Render_DrawRooms()
    Render_DrawRoomsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], True)
EndFunc

Func Render_DrawRoomsToGraphics($hGraphics, $bIncludeDynamicTables = True)
    Local $iRoom1X = $g_tScene[$SCENE_ROOM_1_X]
    Local $iRoom1Y = $g_tScene[$SCENE_ROOM_1_Y]
    Local $iRoom2X = $g_tScene[$SCENE_ROOM_2_X]
    Local $iRoom2Y = $g_tScene[$SCENE_ROOM_2_Y]
    Local $iRoom3X = $g_tScene[$SCENE_ROOM_3_X]
    Local $iRoom3Y = $g_tScene[$SCENE_ROOM_3_Y]
    Local $iRoom4X = $iRoom3X - 168
    Local $iRoom4Y = $iRoom3Y + 83

        ; Static decor behind the tactical entities.
    Local $aLeftWallAssets = [$ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, $ASSET_WALLPART_4, $ASSET_WALLPART_5, _
                            $ASSET_WALLPART_0, $ASSET_WALLPART_2, $ASSET_WALLPART_0, $ASSET_WALLPART_2, $ASSET_WALLPART_0, $ASSET_WALLPART_5, _
                            $ASSET_WALLPART_0]
    Local $aLeftWallAssets2 = [$ASSET_WALLPART_2_0, $ASSET_WALLPART_2_0, $ASSET_WALLPART_2_0, $ASSET_WALLPART_2_1, $ASSET_WALLPART_2_4, $ASSET_WALLPART_2_0, _
                            $ASSET_WALLPART_2_0, $ASSET_WALLPART_2_2, $ASSET_WALLPART_2_0, $ASSET_WALLPART_2_2, $ASSET_WALLPART_2_0, $ASSET_WALLPART_2_0, _
                            $ASSET_WALLPART_2_0]
    Local $aCorridorWallAssets = [$ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, $ASSET_WALLPART_4, $ASSET_WALLPART_0, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, _
                                $ASSET_WALLPART_4, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, $ASSET_WALLPART_0, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_6]
    Local $aCorridorWallAssets2 = [$ASSET_WALLPART_7, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0]

    ; Other back
    Local $hOtherBackCache = Render_EnsureRoomPlanOtherBackCache()
    If $hOtherBackCache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hOtherBackCache, 0, 0)
    Else
        Render_DrawRoomPlanOtherBackFixedToGraphics($hGraphics)
    EndIf


    ; Other couloir 1
    Local $hOtherCorridor1Cache = Render_EnsureRoomPlanOtherCorridor1Cache($aCorridorWallAssets, $aCorridorWallAssets2)
    If $hOtherCorridor1Cache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hOtherCorridor1Cache, 0, 0)
    Else
        Render_DrawRoomPlanOtherCorridor1FixedToGraphics($hGraphics, $aCorridorWallAssets, $aCorridorWallAssets2)
    EndIf

    ; Room1
    Local $hRoom1Cache = Render_EnsureRoomPlanRoom1Cache($iRoom1X, $iRoom1Y, $aLeftWallAssets)
    If $hRoom1Cache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom1Cache, 0, 0)
    Else
        Render_DrawRoomPlanRoom1FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y, $aLeftWallAssets)
    EndIf
    Render_DrawBonaparteToGraphics($hGraphics, $iRoom1X + $BONAPARTE_ROOM_OFFSET_X, $iRoom1Y + $BONAPARTE_ROOM_OFFSET_Y)

    ; Other couloir 2
    Render_DrawClassroomFrontWallToGraphics($hGraphics, 0, $ASSET_WALL_FRONT, $iRoom1X + 6, $iRoom1Y + 86, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    Local $hOtherCorridor2Cache = Render_EnsureRoomPlanOtherCorridor2Cache($iRoom1X, $iRoom1Y)
    If $hOtherCorridor2Cache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hOtherCorridor2Cache, 0, 0)
    Else
        Render_DrawRoomPlanOtherCorridor2FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
    EndIf
    Render_DrawWallStreetWindowSuns($hGraphics, 0, $iRoom1X + 48, $iRoom1Y + 32, $ASSET_SOLEIL_1)

    ; Room 2
    Local $hRoom2Cache = Render_EnsureRoomPlanRoom2Cache($iRoom2X, $iRoom2Y, $aLeftWallAssets)
    If $hRoom2Cache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom2Cache, 0, 0)
    Else
        Render_DrawRoomPlanRoom2FixedToGraphics($hGraphics, $iRoom2X, $iRoom2Y, $aLeftWallAssets)
    EndIf
    If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON] Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom2X + 130, $iRoom2Y + 124)
    EndIf
    Render_DrawWallStreetWindowSuns($hGraphics, 1, $iRoom2X + 48, $iRoom2Y + 31, $ASSET_SOLEIL_1)

    ; Room 3
    Render_DrawClassroomFrontWallToGraphics($hGraphics, 1, $ASSET_WALL_BOTTOM_3, $iRoom3X, $iRoom3Y, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    Local $hRoom3Cache = Render_EnsureRoomPlanRoom3Cache($iRoom3X, $iRoom3Y, $aLeftWallAssets2)
    If $hRoom3Cache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom3Cache, 0, 0)
    Else
        Render_DrawRoomPlanRoom3FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, $aLeftWallAssets2)
    EndIf
    If $g_tScene[$SCENE_ACTIVE_CLASSROOM] = 2 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, $iRoom3X + 241, $iRoom3Y + 44)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKULLY_SHADOW, $iRoom3X + 72, $iRoom3Y + 58)
    Render_DrawSkullyToGraphics($hGraphics, $iRoom3X + 72, $iRoom3Y + 58)
    If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2] Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom3X + 32, $iRoom3Y + 86)
    EndIf
    Render_DrawWallStreetWindowSuns($hGraphics, 2, $iRoom3X + 48, $iRoom3Y + 32, $ASSET_SOLEIL_3)

    ; Room 4
    Render_DrawClassroomFrontWallToGraphics($hGraphics, 2, $ASSET_WALL_FRONT, $iRoom3X + 6, $iRoom3Y + 86, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    Local $hRoom4Cache = Render_EnsureRoomPlanRoom4Cache($iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    If $hRoom4Cache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom4Cache, 0, 0)
    Else
        Render_DrawRoomPlanRoom4FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    EndIf

    ; Outside
    Local $hOutsideCache = Render_EnsureRoomPlanOutsideCache($iRoom1X, $iRoom1Y, $iRoom2X, $iRoom2Y, $iRoom3X, $iRoom3Y)
    If $hOutsideCache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hOutsideCache, 0, 0)
    Else
        Render_DrawRoomPlanOutsideFixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y, $iRoom2X, $iRoom2Y, $iRoom3X, $iRoom3Y)
    EndIf

    ; Active classroom
    If $bIncludeDynamicTables Then
        Render_DrawChairs()
        Render_DrawTablesTop()
    EndIf
EndFunc

Func Render_DrawBonaparteToGraphics($hGraphics, $iWorldX, $iWorldY)
    Local $iBodyAsset = $ASSET_BONAPARTE_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    Local $iHatAsset = $ASSET_BONAPARTE_HAT
    Local $iBodyX = Render_WorldToScreenX($iWorldX)
    Local $iBodyY = Render_WorldToScreenY($iWorldY)

    If $g_tScene[$SCENE_BONAPARTE_ALT_HEAD] Then
        $iHeadAsset = $ASSET_SKULLY_HEAD_2
    EndIf

    Local $iHeadX = $iBodyX + Render_ScaledOffset(4)
    Local $iHeadY = $iBodyY - Render_ScaledOffset(0)
    Local $iHatX = $iHeadX - Render_ScaledOffset(5)
    Local $iHatY = $iHeadY - Render_ScaledOffset(7)

    Render_DrawAssetScreenToGraphics($hGraphics, $iBodyAsset, $iBodyX, $iBodyY, $WORLD_RENDER_SCALE)
    Render_DrawAssetScreenToGraphics($hGraphics, $iHeadAsset, $iHeadX, $iHeadY, $WORLD_RENDER_SCALE)
    Render_DrawAssetScreenToGraphics($hGraphics, $iHatAsset, $iHatX, $iHatY, $WORLD_RENDER_SCALE)
EndFunc

Func Render_DrawSkullyToGraphics($hGraphics, $iWorldX, $iWorldY)
    Local $iBodyAsset = $ASSET_SKULLY_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    Local $iBodyX = Render_WorldToScreenX($iWorldX)
    Local $iBodyY = Render_WorldToScreenY($iWorldY)
    Local $iHeadOffsetX = 4
    Local $iBodyOffsetX = 0

    If $g_tScene[$SCENE_SKULLY_FLIP] Then
        $iBodyAsset = $ASSET_SKULLY_BODY_FLIP
        $iHeadAsset = $ASSET_SKULLY_HEAD_1_FLIP
        $iHeadOffsetX = Render_GetAssetWidth($ASSET_SKULLY_BODY) - Render_GetAssetWidth($ASSET_SKULLY_HEAD_1) - $iHeadOffsetX
        $iBodyOffsetX = 3
    EndIf

    $iBodyX += Render_ScaledOffset($iBodyOffsetX)

    Local $iHeadX = $iBodyX + Render_ScaledOffset($iHeadOffsetX)
    Local $iHeadY = $iBodyY - Render_ScaledOffset(0)



    Render_DrawAssetScreenToGraphics($hGraphics, $iBodyAsset, $iBodyX, $iBodyY, $WORLD_RENDER_SCALE)
    Render_DrawAssetScreenToGraphics($hGraphics, $iHeadAsset, $iHeadX, $iHeadY, $WORLD_RENDER_SCALE)
EndFunc

Func Render_DrawWallStripToGraphics($hGraphics, ByRef $aWallAssets, $iBaseWorldX, $iBaseWorldY, $bDrawReflection = False, $bReverse = False)
    Local $iStepX = 14
    If $bReverse Then
        $iStepX = -14
    EndIf

    For $i = UBound($aWallAssets, 1) - 1 To 0 Step -1
        Local $iAsset = $aWallAssets[$i]
        Local $iWorldX = $iBaseWorldX + ($i * $iStepX)
        Local $iWorldY = $iBaseWorldY - ($i * 7)

        If $bDrawReflection Then
            Render_DrawWallReflectionWorldToGraphics($hGraphics, $iAsset, $iWorldX + 0, $iWorldY + 31, $bReverse)
        EndIf

        If $bReverse Then
            Render_DrawWallFlipWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Else
            Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        EndIf
    Next
EndFunc

Func Render_DrawWallReflectionWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY, $bReverse = False)
    Local $hReflection = $g_aWallReflectionAssets[$iAsset]
    If $bReverse Then
        $hReflection = $g_aWallReflectionFlipAssets[$iAsset]
    EndIf
    If $hReflection = 0 Then
        Return
    EndIf

    Local $iBaseScreenX = Render_WorldToScreenX($iWorldX)
    Local $iBaseScreenY = Render_WorldToScreenY($iWorldY)
    Local $iBaseWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iBaseHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
    Local $iReflectionWidth = Render_ScaledSize($g_aWallReflectionWidths[$iAsset])
    Local $iReflectionHeight = Render_ScaledSize($g_aWallReflectionHeights[$iAsset])
    Local $iReflectionX = $iBaseScreenX + ($iBaseWidth - $iReflectionWidth)
    Local $iReflectionY = $iBaseScreenY + $iBaseHeight - $iReflectionHeight - Int($iReflectionWidth / 2)

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hReflection, $iReflectionX, $iReflectionY, $iReflectionWidth, $iReflectionHeight)
EndFunc

Func Render_DrawWallFlipWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf

    Local $hFlip = $g_aWallFlipAssets[$iAsset]
    If $hFlip = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hFlip, $iScreenX, $iScreenY, $iWidth, $iHeight)
EndFunc

Func Render_DrawGroundReflectionWorldToGraphics($hGraphics, $iReflectionAsset, $iWorldX, $iWorldY)
    If $g_aAssets[$iReflectionAsset] = 0 Then
        Return
    EndIf

    Local $iOffsetY = Int(Render_GetAssetHeight($iReflectionAsset) - (Render_GetAssetWidth($iReflectionAsset) / 2) + 2)
    Render_DrawAssetWorldToGraphics($hGraphics, $iReflectionAsset, $iWorldX, $iWorldY + $iOffsetY)
EndFunc

Func Render_DrawWallStreetWindowSuns($hGraphics, $iWallIndex, $iWallWorldX, $iWallWorldY, $iAsset)
    Local $iBaseScreenX = Render_WorldToScreenX($iWallWorldX)
    Local $iBaseScreenY = Render_WorldToScreenY($iWallWorldY)
    Local $iSunWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iSunHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))

    For $i = 0 To 3
        If $g_aWallStreetWindowSun[$iWallIndex][$i] = 0 Then
            ContinueLoop
        EndIf
        Local $iSunX = $iBaseScreenX + Render_ScaledSize($g_aWallStreetWindowX[$i] + 36) - $iSunWidth
        Local $iSunY = $iBaseScreenY + Render_ScaledSize($g_aWallStreetWindowY[$i] + 10) - $iSunHeight + 1
        Render_DrawAssetScreenToGraphics($hGraphics, $iAsset, $iSunX, $iSunY, $WORLD_RENDER_SCALE)
    Next
EndFunc

Func Render_GetBonaparteScreenBounds(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Local $iBodyAsset = $ASSET_BONAPARTE_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    Local $iHatAsset = $ASSET_BONAPARTE_HAT
    Local $iBodyX = Render_WorldToScreenX($g_tScene[$SCENE_ROOM_1_X] + $BONAPARTE_ROOM_OFFSET_X)
    Local $iBodyY = Render_WorldToScreenY($g_tScene[$SCENE_ROOM_1_Y] + $BONAPARTE_ROOM_OFFSET_Y)
    Local $iBodyWidth = Render_ScaledSize(Render_GetAssetWidth($iBodyAsset))
    Local $iBodyHeight = Render_ScaledSize(Render_GetAssetHeight($iBodyAsset))

    If $g_tScene[$SCENE_BONAPARTE_ALT_HEAD] Then
        $iHeadAsset = $ASSET_SKULLY_HEAD_2
    EndIf

    Local $iHeadWidth = Render_ScaledSize(Render_GetAssetWidth($iHeadAsset))
    Local $iHeadHeight = Render_ScaledSize(Render_GetAssetHeight($iHeadAsset))
    Local $iHatWidth = Render_ScaledSize(Render_GetAssetWidth($iHatAsset))
    Local $iHatHeight = Render_ScaledSize(Render_GetAssetHeight($iHatAsset))
    Local $iHeadX = $iBodyX + Int(($iBodyWidth - $iHeadWidth) / 2)
    Local $iHeadY = $iBodyY - Int($iHeadHeight * 0.45)
    Local $iHatX = $iHeadX + Int(($iHeadWidth - $iHatWidth) / 2)
    Local $iHatY = $iHeadY - Int($iHatHeight * 0.5)

    $iLeft = $iBodyX
    If $iHeadX < $iLeft Then
        $iLeft = $iHeadX
    EndIf
    If $iHatX < $iLeft Then
        $iLeft = $iHatX
    EndIf

    $iTop = $iBodyY
    If $iHeadY < $iTop Then
        $iTop = $iHeadY
    EndIf
    If $iHatY < $iTop Then
        $iTop = $iHatY
    EndIf

    $iRight = $iBodyX + $iBodyWidth
    If $iHeadX + $iHeadWidth > $iRight Then
        $iRight = $iHeadX + $iHeadWidth
    EndIf
    If $iHatX + $iHatWidth > $iRight Then
        $iRight = $iHatX + $iHatWidth
    EndIf

    $iBottom = $iBodyY + $iBodyHeight
    If $iHeadY + $iHeadHeight > $iBottom Then
        $iBottom = $iHeadY + $iHeadHeight
    EndIf
    If $iHatY + $iHatHeight > $iBottom Then
        $iBottom = $iHatY + $iHatHeight
    EndIf
EndFunc

Func Render_GetSkullyScreenBounds(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Local $iBodyAsset = $ASSET_SKULLY_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    Local $iBodyX = Render_WorldToScreenX($g_tScene[$SCENE_ROOM_3_X] + 72)
    Local $iBodyY = Render_WorldToScreenY($g_tScene[$SCENE_ROOM_3_Y] + 58)
    Local $iBodyWidth = Render_ScaledSize(Render_GetAssetWidth($iBodyAsset))
    Local $iBodyHeight = Render_ScaledSize(Render_GetAssetHeight($iBodyAsset))
    Local $iHeadOffsetX = 4

    If $g_tScene[$SCENE_SKULLY_FLIP] Then
        $iBodyAsset = $ASSET_SKULLY_BODY_FLIP
        $iHeadAsset = $ASSET_SKULLY_HEAD_1_FLIP
        $iBodyWidth = Render_ScaledSize(Render_GetAssetWidth($iBodyAsset))
        $iBodyHeight = Render_ScaledSize(Render_GetAssetHeight($iBodyAsset))
        $iHeadOffsetX = Render_GetAssetWidth($ASSET_SKULLY_BODY) - Render_GetAssetWidth($ASSET_SKULLY_HEAD_1) - $iHeadOffsetX
    EndIf

    Local $iHeadWidth = Render_ScaledSize(Render_GetAssetWidth($iHeadAsset))
    Local $iHeadHeight = Render_ScaledSize(Render_GetAssetHeight($iHeadAsset))
    Local $iHeadX = $iBodyX + Render_ScaledOffset($iHeadOffsetX)
    Local $iHeadY = $iBodyY - Render_ScaledOffset(0)

    $iLeft = $iBodyX
    If $iHeadX < $iLeft Then
        $iLeft = $iHeadX
    EndIf

    $iTop = $iBodyY
    If $iHeadY < $iTop Then
        $iTop = $iHeadY
    EndIf

    $iRight = $iBodyX + $iBodyWidth
    If $iHeadX + $iHeadWidth > $iRight Then
        $iRight = $iHeadX + $iHeadWidth
    EndIf

    $iBottom = $iBodyY + $iBodyHeight
    If $iHeadY + $iHeadHeight > $iBottom Then
        $iBottom = $iHeadY + $iHeadHeight
    EndIf
EndFunc

Func Render_GetVideoprojecteurScreenBoundsAt($iWorldX, $iWorldY, ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_DECO_VIDEOPROJECTEUR))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_DECO_VIDEOPROJECTEUR))

    $iLeft = $iScreenX
    $iTop = $iScreenY
    $iRight = $iScreenX + $iWidth
    $iBottom = $iScreenY + $iHeight
EndFunc

Func Render_DrawChairs()
    Render_DrawChairsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawChairsToGraphics($hGraphics)
    For $i = 0 To UBound($g_aTables) - 1
        Local $iX = Scene_GetTableWorldX($i)
        Local $iY = Scene_GetTableWorldY($i)

        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iX + 11, $iY - 7)
    Next
EndFunc

Func Render_DrawTablesTop()
    Render_DrawTablesTopToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawTablesTopToGraphics($hGraphics)
    Local $iTableAsset = Render_GetClassroomTableAsset()

    For $i = 0 To UBound($g_aTables) - 1
        Local $iX = Scene_GetTableWorldX($i)
        Local $iY = Scene_GetTableWorldY($i)

        Render_DrawAssetWorldToGraphics($hGraphics, $iTableAsset, $iX, $iY - 1)
        If $g_aTables[$i][$TABLE_OCCUPANT] >= 0 Then
            Render_DrawStudentBagToGraphics($hGraphics, $iX + 15, $iY + 11, $g_aTables[$i][$TABLE_OCCUPANT])
        EndIf
    Next
EndFunc

Func Render_DrawBagMarker($iWorldX, $iWorldY)
    Render_DrawBagMarkerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iWorldX, $iWorldY)
EndFunc

Func Render_DrawBagMarkerToGraphics($hGraphics, $iWorldX, $iWorldY)
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $hBrush = Render_CreateSolidBrush(0xFF8248D2)
    _GDIPlus_GraphicsFillEllipse($hGraphics, $iScreenX, $iScreenY, Render_ScaledSize(6), Render_ScaledSize(4), $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawStudentBagToGraphics($hGraphics, $iWorldX, $iWorldY, $iStudentIndex)
    Local $aBagAssets[4] = [$ASSET_BAG_BLUE, $ASSET_BAG_MAUVE, $ASSET_BAG_RED, $ASSET_BAG_GREEN]
    Local $iAsset = $aBagAssets[Mod($iStudentIndex, 4)]

    Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
EndFunc

Func Render_DrawTeacher()
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $fAlpha = 1.0
    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS Then
        If $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_FADE_OUT And $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 Then
            $fAlpha = 1 - (TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) / $TEACHER_GO_TO_CLASS_FADE_OUT_MS)
            If $fAlpha < 0 Then
                $fAlpha = 0
            ElseIf $fAlpha > 1 Then
                $fAlpha = 1
            EndIf
        ElseIf $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_POST_EXIT_WAIT Then
            $fAlpha = 0
        EndIf
    EndIf
    Render_DrawTeacherSprite($iScreenX, $iScreenY, $g_tScene[$SCENE_PROF_ANIM], $g_tScene[$SCENE_PROF_FRAME], $g_tScene[$SCENE_PROF_FLIP_X], $fAlpha)
EndFunc

Func Render_DrawTeacherSprite($iScreenX, $iScreenY, $iAnim, $iFrame, $bFlipX = False, $fAlpha = 1.0)
    If $g_aAssets[$ASSET_PROF_BODY] = 0 Then
        Return
    EndIf

    Local $iFrameCount = Teacher_GetAnimationFrameCount($iAnim)
    If $iFrameCount < 1 Then
        $iFrameCount = 1
    EndIf
    If $iFrame < 0 Or $iFrame >= $iFrameCount Then
        $iFrame = 0
    EndIf

    Local $iSrcX = $iFrame * $JAMES_FRAME_WIDTH
    Local $iSrcY = $iAnim * $JAMES_FRAME_HEIGHT
    Local $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    Local $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)
    Local $iDstWidth = Render_ScaledSize($JAMES_FRAME_WIDTH)
    Local $iDstHeight = Render_ScaledSize($JAMES_FRAME_HEIGHT)
    Local $hTeacherImage = $g_aAssets[$ASSET_PROF_BODY]

    If $bFlipX And $g_hJamesFlip <> 0 Then
        $hTeacherImage = $g_hJamesFlip
    EndIf

    If $g_tScene[$SCENE_PROF_GLOW_ACTIVE] Then
        Local $hGlowBitmap = Render_GetTeacherGlowBitmap($iAnim, $iFrame, $bFlipX)
        If $hGlowBitmap <> 0 Then
            Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
            Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
            Local $iGlowDstX = $iDstX - Render_ScaledOffset($JAMES_GLOW_PADDING)
            Local $iGlowDstY = $iDstY - Render_ScaledOffset($JAMES_GLOW_PADDING)
            Local $iGlowDstWidth = Render_ScaledSize($iGlowWidth)
            Local $iGlowDstHeight = Render_ScaledSize($iGlowHeight)
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hGlowBitmap, $iGlowDstX, $iGlowDstY, $iGlowDstWidth, $iGlowDstHeight)
        EndIf
    EndIf

    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hTeacherImage, $iSrcX, $iSrcY, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT, $iDstX, $iDstY, $iDstWidth, $iDstHeight)
    Else
        Local $hAttributes = Render_CreateFadeImageAttributes($fAlpha)
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hTeacherImage, $iSrcX, $iSrcY, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT, $iDstX, $iDstY, $iDstWidth, $iDstHeight, $hAttributes)
            _GDIPlus_ImageAttributesDispose($hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hTeacherImage, $iSrcX, $iSrcY, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT, $iDstX, $iDstY, $iDstWidth, $iDstHeight)
        EndIf
    EndIf
    Render_DrawTeacherSpecialAnimationToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX, $iDstY, $iDstWidth, $iDstHeight, $bFlipX)
EndFunc

Func Render_DrawTeacherSpecialAnimationToGraphics($hGraphics, $iDstX, $iDstY, $iDstWidth, $iDstHeight, $bFlipX)
    Switch $g_iTeacherSpecialAnim
        Case $TEACHER_SPECIAL_ANIM_PILL
            If $g_tScene[$SCENE_PROF_ANIM] <> $JAMES_ANIM_YAWN Or $g_tScene[$SCENE_PROF_FRAME] <> 2 Then
                Return
            EndIf
            If $g_aAssets[$ASSET_ANIM_PILL] = 0 Then
                Return
            EndIf

            Local $fProgress = Teacher_GetPillAnimationProgress()
            If $fProgress < 0 Or $fProgress > 1 Then
                Return
            EndIf

            Local $iFrameWidth = 5
            Local $iFrameHeight = 5
            Local $iFrameIndex = Mod(Int($fProgress * 12), 4)
            Local $fStartX = $JAMES_PILL_START_OFFSET_X
            Local $fStartY = $JAMES_PILL_START_OFFSET_Y
            Local $fEndX = $JAMES_PILL_END_OFFSET_X
            Local $fEndY = $JAMES_PILL_END_OFFSET_Y
            If $bFlipX Then
                $fStartX = $JAMES_FRAME_WIDTH - $JAMES_PILL_START_OFFSET_X - $iFrameWidth
                $fEndX = $JAMES_FRAME_WIDTH - $JAMES_PILL_END_OFFSET_X - $iFrameWidth
            EndIf

            Local $fLocalX = $fStartX + (($fEndX - $fStartX) * $fProgress)
            Local $fLocalY = $fStartY + (($fEndY - $fStartY) * $fProgress) - ((4 * $JAMES_PILL_ARC_HEIGHT) * $fProgress * (1 - $fProgress))
            Local $iDrawX = $iDstX + Render_ScaledOffset($fLocalX)
            Local $iDrawY = $iDstY + Render_ScaledOffset($fLocalY)
            Local $iDrawWidth = Render_ScaledSize($iFrameWidth)
            Local $iDrawHeight = Render_ScaledSize($iFrameHeight)

            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ANIM_PILL], $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, $iDrawX, $iDrawY, $iDrawWidth, $iDrawHeight)

        Case $TEACHER_SPECIAL_ANIM_SPONGE
            If $g_tScene[$SCENE_PROF_ANIM] <> $JAMES_ANIM_THROW Or $g_tScene[$SCENE_PROF_FRAME] <> 3 Then
                Return
            EndIf
            If $g_aAssets[$ASSET_ANIM_SPONGE] = 0 Then
                Return
            EndIf

            Local $iPhaseElapsedMs = Teacher_GetSpongeAnimationProgress()
            If $iPhaseElapsedMs < 0 Then
                Return
            EndIf

            Local $iTargetX = 0
            Local $iTargetY = 0
            If Not Student_GetHeadScreenPoint($g_iTeacherSpecialTargetStudent, $iTargetX, $iTargetY) Then
                Return
            EndIf
            $iTargetX += Render_ScaledOffset($JAMES_SPONGE_IMPACT_OFFSET_X)
            $iTargetY += Render_ScaledOffset($JAMES_SPONGE_IMPACT_OFFSET_Y)

            Local $iSheetWidth = Render_GetAssetWidth($ASSET_ANIM_SPONGE)
            Local $iSheetHeight = Render_GetAssetHeight($ASSET_ANIM_SPONGE)
            Local $iFrameWidth = 9
            Local $iFrameHeight = 9
            If $iFrameWidth <= 0 Or $iFrameHeight <= 0 Then
                Return
            EndIf
            If $iSheetWidth < ($iFrameWidth * 7) Or $iSheetHeight < $iFrameHeight Then
                Return
            EndIf

            Local $iTotalTravelMs = $JAMES_SPONGE_TO_TARGET_MS + $JAMES_SPONGE_RETURN_MS
            If $iPhaseElapsedMs > $iTotalTravelMs Then
                $iPhaseElapsedMs = $iTotalTravelMs
            EndIf
            Local $fAnimProgress = $iPhaseElapsedMs / $iTotalTravelMs
            Local $iFrameIndex = Mod(Int($fAnimProgress * 21), 7)
            Local $fStartX = $iDstX + Render_ScaledOffset(15)
            Local $fStartY = $iDstY + Render_ScaledOffset(18)
            If $bFlipX Then
                $fStartX = $iDstX + Render_ScaledOffset(6)
            EndIf

            Local $fDrawX = 0
            Local $fDrawY = 0
            If $iPhaseElapsedMs < $JAMES_SPONGE_TO_TARGET_MS Then
                Local $fPhase = $iPhaseElapsedMs / $JAMES_SPONGE_TO_TARGET_MS
                $fDrawX = $fStartX + (($iTargetX - $fStartX) * $fPhase)
                $fDrawY = $fStartY + (($iTargetY - $fStartY) * $fPhase)
            Else
                Local $fPhase = ($iPhaseElapsedMs - $JAMES_SPONGE_TO_TARGET_MS) / $JAMES_SPONGE_RETURN_MS
                If $fPhase > 1 Then
                    $fPhase = 1
                EndIf
                Local $fEndX = $iTargetX + Render_ScaledOffset($JAMES_SPONGE_END_OFFSET_X)
                Local $fEndY = $iTargetY + Render_ScaledOffset($JAMES_SPONGE_END_OFFSET_Y)
                $fDrawX = $iTargetX + (($fEndX - $iTargetX) * $fPhase)
                $fDrawY = $iTargetY + (($fEndY - $iTargetY) * $fPhase) - ((4 * Render_ScaledOffset($JAMES_SPONGE_RETURN_ARC_HEIGHT)) * $fPhase * (1 - $fPhase))
            EndIf

            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ANIM_SPONGE], $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, Int($fDrawX), Int($fDrawY), Render_ScaledSize($iFrameWidth), Render_ScaledSize($iFrameHeight))
    EndSwitch
EndFunc

Func Teacher_GetPillAnimationProgress()
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_PILL Then
        Return -1
    EndIf

    Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
    Local $iStartMs = $JAMES_PILL_ANIM_FRAME_MS * 2
    If $iElapsedMs < $iStartMs Then
        Return -1
    EndIf

    Local $fProgress = ($iElapsedMs - $iStartMs) / $JAMES_PILL_FRAME_HOLD_MS
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf
    Return $fProgress
EndFunc

Func Teacher_GetPillBurstScreenPoint(ByRef $iX, ByRef $iY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    Local $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)
    Local $iFrameWidth = 5
    Local $iFrameHeight = 5
    Local $fEndX = $JAMES_PILL_END_OFFSET_X

    If $g_tScene[$SCENE_PROF_FLIP_X] Then
        $fEndX = $JAMES_FRAME_WIDTH - $JAMES_PILL_END_OFFSET_X - $iFrameWidth
    EndIf

    $iX = $iDstX + Render_ScaledOffset($fEndX + ($iFrameWidth / 2))
    $iY = $iDstY + Render_ScaledOffset($JAMES_PILL_END_OFFSET_Y + ($iFrameHeight / 2))
    Return True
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

Func Student_GetHeadScreenPoint($iStudent, ByRef $iX, ByRef $iY)
    $iX = 0
    $iY = 0
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    $iX = $iBaseX + Render_ScaledOffset(7)
    $iY = $iBaseY + Render_ScaledOffset(1)
    Return True
EndFunc

Func Student_ApplySpongeEffect($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Student_ApplyBoredomDelta($iStudent, -2)
    Student_ClearNegativeAndCriticalEffects($iStudent)
EndFunc

Func Render_DrawStudent($iIndex)
    Render_DrawStudentLower($iIndex)
    Render_DrawStudentUpper($iIndex)
EndFunc

Func Render_DrawStudentGlow($iIndex, $iX, $iY)
    Local $bActiveGlow = ($iIndex >= 0 And $iIndex < UBound($g_aStudentGlowActive) And $g_aStudentGlowActive[$iIndex])
    Local $bStrongGlow = Student_ShouldGlow($iIndex)
    Local $bSelectableGlow = Student_ShouldShowSelectableGlow($iIndex)
    If Not $bActiveGlow And Not $bStrongGlow And Not $bSelectableGlow Then
        Return
    EndIf
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowBitmap) Then
        Return
    EndIf

    Local $hGlowBitmap = 0
    If $bActiveGlow Then
        If $iIndex >= UBound($g_aStudentActiveGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentActiveGlowBitmap[$iIndex]
    ElseIf $bStrongGlow Then
        $hGlowBitmap = $g_aStudentGlowBitmap[$iIndex]
    Else
        If $iIndex >= UBound($g_aStudentSelectableGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentSelectableGlowBitmap[$iIndex]
    EndIf

    If $hGlowBitmap = 0 Then
        Return
    EndIf

    Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
    Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
    If $iGlowWidth < 1 Or $iGlowHeight < 1 Then
        Return
    EndIf

    Local $iCompositeDstX = $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
    Local $iCompositeDstY = $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Local $iCompositeDstWidth = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
    Local $iCompositeDstHeight = Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT)
    Local $iGlowDstWidth = Render_ScaledSize($iGlowWidth)
    Local $iGlowDstHeight = Render_ScaledSize($iGlowHeight)
    Local $iGlowDstX = $iCompositeDstX - Int(($iGlowDstWidth - $iCompositeDstWidth) / 2)
    Local $iGlowDstY = $iCompositeDstY - Int(($iGlowDstHeight - $iCompositeDstHeight) / 2)
    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hGlowBitmap, _
            $iGlowDstX, $iGlowDstY, _
            $iGlowDstWidth, $iGlowDstHeight)
EndFunc

Func Render_DrawStudentLower($iIndex)
    Local $iX = Render_WorldToScreenX($g_aStudents[$iIndex][$STUDENT_WORLD_X])
    Local $iY = Render_WorldToScreenY($g_aStudents[$iIndex][$STUDENT_WORLD_Y])

    Render_DrawStudentGlow($iIndex, $iX, $iY)

    If $g_aStudentCompositeLower[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeLower[$iIndex], _
                $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), _
                $g_aStudentCompositeLowerWidth[$iIndex], $g_aStudentCompositeLowerHeight[$iIndex])
    Else
        Student_DrawCompositeLowerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iIndex, $iX, $iY)
    EndIf
EndFunc

Func Render_DrawStudentUpper($iIndex)
    Local $iX = Render_WorldToScreenX($g_aStudents[$iIndex][$STUDENT_WORLD_X])
    Local $iY = Render_WorldToScreenY($g_aStudents[$iIndex][$STUDENT_WORLD_Y])

    If $g_aStudentCompositeUpper[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeUpper[$iIndex], _
                $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), _
                $g_aStudentCompositeUpperWidth[$iIndex], $g_aStudentCompositeUpperHeight[$iIndex])
    Else
        Student_DrawCompositeUpperToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iIndex, $iX, $iY)
    EndIf

    Render_DrawStudentBars($iIndex, $iX + Render_ScaledSize(6), $iY - Render_ScaledSize(5))
EndFunc

Func Render_DrawStudentLayerToGraphics($hGraphics, $iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, Render_ScaledSize($iSrcW), Render_ScaledSize($iSrcH))
EndFunc

Func Render_DrawStudentLayer($iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
    Render_DrawStudentLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBitmapLayerToGraphics($hGraphics, $hBitmap, $iDstX, $iDstY)
    If $hBitmap = 0 Then
        Return
    EndIf

    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hBitmap, _GDIPlus_ImageGetWidth($hBitmap), _GDIPlus_ImageGetHeight($hBitmap), $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hBitmap, $iWidth, $iHeight, $iDstX, $iDstY)
    If $hBitmap = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBitmap, $iDstX, $iDstY, Render_ScaledSize($iWidth), Render_ScaledSize($iHeight))
EndFunc

Func Render_DrawStudentBitmapLayer($hBitmap, $iDstX, $iDstY)
    Render_DrawStudentBitmapLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $hBitmap, $iDstX, $iDstY)
EndFunc

Func Student_GetSpriteRect($iSpriteId, ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    Local $aX[8] = [287, 300, 313, 326, 339, 352, 365, 378]

    $iSpriteId = Mod($iSpriteId, 8)
    $iX = $aX[$iSpriteId]
    $iY = 371
    $iW = 12
    $iH = 20
EndFunc

Func Render_DrawStudentBars($iIndex, $iX, $iY)
    Student_EnsureBarsBitmap($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentBarsBitmap) Then
        Return
    EndIf
    If $g_aStudentBarsBitmap[$iIndex] = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentBarsBitmap[$iIndex], $iX - $g_aStudentBarsOffsetX[$iIndex], $iY, $g_aStudentBarsWidth[$iIndex], $g_aStudentBarsHeight[$iIndex])
EndFunc

Func Student_EnsureBarsBitmap($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
    Local $iHp = $g_aStudents[$iIndex][$STUDENT_HP]
    Local $iBoredom = $g_aStudents[$iIndex][$STUDENT_BOREDOM]
    Local $iStateMask = Student_EffectTypeMask(String($g_aStudents[$iIndex][$STUDENT_EFFECTS]))
    If $iIndex < UBound($g_aStudentBarsBitmap) And $g_aStudentBarsBitmap[$iIndex] <> 0 And _
            $g_aStudentBarsHp[$iIndex] = $iHp And $g_aStudentBarsBoredom[$iIndex] = $iBoredom And $g_aStudentBarsState[$iIndex] = $iStateMask Then
        Return
    EndIf

    Local $iTotal = $iHp + $iBoredom
    Local $iAsset = $ASSET_LIFE_ENNUI
    Local $bHasPositiveState = BitAND($iStateMask, 1) <> 0
    Local $bHasNegativeState = BitAND($iStateMask, 2) <> 0
    Local $iStateCount = 0
    If $bHasNegativeState Then
        $iStateCount += 1
    EndIf
    If $bHasPositiveState Then
        $iStateCount += 1
    EndIf
    Local $iStateWidth = 0
    Local $iPadLeft = 0
    Local $iPadRight = 0

    If $iIndex < UBound($g_aStudentBarsBitmap) And $g_aStudentBarsBitmap[$iIndex] <> 0 Then
        _GDIPlus_BitmapDispose($g_aStudentBarsBitmap[$iIndex])
        $g_aStudentBarsBitmap[$iIndex] = 0
    EndIf

    If $iTotal > 8 Then
        $iAsset = $ASSET_LIFE_ENNUI_SMALL1
    EndIf

    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($iAsset)
    Local $iSheetHeight = Render_GetAssetHeight($iAsset)
    Local $iSpriteWidth = Int($iSheetWidth / 2)
    Local $iSpriteHeight = Render_ScaledSize($iSheetHeight) * $multi
    Local $iDrawSpriteWidth = Render_ScaledSize($iSpriteWidth) * $multi
    Local $iDrawSpriteHeight = Render_ScaledSize($iSpriteHeight) * $multi
    Local $iStepWidth = Render_ScaledSize($iSpriteWidth - 1) * $multi
    $iPadRight = $iDrawSpriteWidth - $iStepWidth
    If $iPadRight < 0 Then
        $iPadRight = 0
    EndIf
    If $iIndex < UBound($g_aStudentBarsStateAreaWidth) Then
        $iStateWidth = $g_aStudentBarsStateAreaWidth[$iIndex]
        If $iStateWidth > 0 Then
            $iPadLeft = Render_ScaledSize(2) * $multi
        EndIf
    EndIf

    Local $iTotalWidth = ($iTotal * $iStepWidth) + $iStateWidth
    Local $iBitmapWidth = $iTotalWidth + $iPadLeft + $iPadRight
    Local $iBitmapHeight = $iDrawSpriteHeight
    If $iStateCount > 0 And $g_aAssets[$ASSET_ETATS] <> 0 Then
        Local $iStateHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_ETATS)) * $multi
        If $iStateHeight > $iBitmapHeight Then
            $iBitmapHeight = $iStateHeight
        EndIf
    EndIf
    If $iBitmapWidth < 1 Or $iBitmapHeight < 1 Then
        Return
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iBitmapWidth, $iBitmapHeight)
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

    Local $iDrawX = $iPadLeft
    If $iStateCount > 0 And $iStateWidth > 0 Then
        Local $iStateSpriteWidth = Int(Render_GetAssetWidth($ASSET_ETATS) / 2)
        Local $iStateDrawWidth = Render_ScaledSize($iStateSpriteWidth) * $multi
        Local $iStateDrawX = $iDrawX
        If $bHasNegativeState Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ETATS], $iStateSpriteWidth, 0, $iStateSpriteWidth, Render_GetAssetHeight($ASSET_ETATS), $iStateDrawX, 0, $iStateDrawWidth, Render_ScaledSize(Render_GetAssetHeight($ASSET_ETATS)) * $multi)
            $iStateDrawX += $iStateDrawWidth
        EndIf
        If $bHasPositiveState Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ETATS], 0, 0, $iStateSpriteWidth, Render_GetAssetHeight($ASSET_ETATS), $iStateDrawX, 0, $iStateDrawWidth, Render_ScaledSize(Render_GetAssetHeight($ASSET_ETATS)) * $multi)
        EndIf
    EndIf

    $iDrawX = $iPadLeft + $iStateWidth

    For $i = 1 To $iHp
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iSpriteWidth, $iSpriteHeight, $iDrawX, 0, $iDrawSpriteWidth, $iDrawSpriteHeight)
        $iDrawX += $iStepWidth
    Next

    For $i = 1 To $iBoredom
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], $iSpriteWidth, 0, $iSpriteWidth, $iSpriteHeight, $iDrawX, 0, $iDrawSpriteWidth, $iDrawSpriteHeight)
        $iDrawX += $iStepWidth
    Next

    _GDIPlus_GraphicsDispose($hGraphics)
    $g_aStudentBarsBitmap[$iIndex] = $hBitmap
    $g_aStudentBarsWidth[$iIndex] = $iBitmapWidth
    $g_aStudentBarsHeight[$iIndex] = $iBitmapHeight
    If $iIndex < UBound($g_aStudentBarsValuesStartOffsetX) Then
        $g_aStudentBarsOffsetX[$iIndex] = $g_aStudentBarsValuesStartOffsetX[$iIndex] + $iPadLeft + $iStateWidth
    Else
        $g_aStudentBarsOffsetX[$iIndex] = Int($iTotalWidth / 2) + $iPadLeft
    EndIf
    $g_aStudentBarsHp[$iIndex] = $iHp
    $g_aStudentBarsBoredom[$iIndex] = $iBoredom
    $g_aStudentBarsState[$iIndex] = $iStateMask
EndFunc

Func Render_DrawStateArrow($iX, $iY, $bPositive)
    If $g_aAssets[$ASSET_ETATS] = 0 Then
        Return
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($ASSET_ETATS)
    Local $iSheetHeight = Render_GetAssetHeight($ASSET_ETATS)
    Local $iSpriteWidth = Int($iSheetWidth / 2)
    Local $iSrcX = $iSpriteWidth

    If $bPositive Then
        $iSrcX = 0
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

Func Render_DrawHud()
    Local $iHudY = $g_tEngine[$ENGINE_HUD_TOP]
    Render_EnsureHudCache()
    If $g_hHudBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hHudBitmap, 0, $iHudY)
    EndIf
EndFunc

Func Render_EnsureHudCache()
    If $g_hHudGraphics = 0 Or $g_hHudBitmap = 0 Then
        Render_CreateHudCache()
    EndIf
    If $g_hHudGraphics = 0 Or $g_hHudBitmap = 0 Then
        Return
    EndIf

    Local $sHudKey = Render_BuildHudCacheKey()
    If $sHudKey = $g_sHudCacheKey Then
        Return
    EndIf

    Render_RebuildHudCache($sHudKey)
EndFunc

Func Render_BuildHudCacheKey()
    Local $sKey = ""
    $sKey &= Int($g_tScene[$SCENE_PROF_HP]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_HP_MAX]) & "|"
    $sKey &= Int($g_tScene[$SCENE_TURN_ELAPSED]) & "|"
    $sKey &= Int($g_tScene[$SCENE_TURN_MAX]) & "|"
    $sKey &= Int($g_fHudDisplayedHp * 100) & "|"
    $sKey &= Int($g_fHudDisplayedTurnElapsed * 100) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_SKILL_COUNT]) & "|"
    $sKey &= Save_JoinIntList($g_aProfTurnSkills) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_DRINK_COUNT]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_SPONGE_COUNT]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_PILL_COUNT]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_SWAP_COOLDOWN]) & "|"
    $sKey &= Save_JoinIntList($g_aProfItemUsedThisTurn) & "|"
    $sKey &= $g_iHudHoverType & ":" & $g_iHudHoverIndex & "|"
    $sKey &= $g_iHudSelectedType & ":" & $g_iHudSelectedIndex & "|"
    $sKey &= Int(Hud_AreInteractionsLocked()) & "|"
    $sKey &= $g_iTeacherSpecialAnim
    Return $sKey
EndFunc

Func Render_RebuildHudCache($sHudKey)
    Local $iHudHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_tEngine[$ENGINE_HUD_TOP]
    _GDIPlus_GraphicsClear($g_hHudGraphics, 0x00000000)

    Render_DrawAssetScreenToGraphics($g_hHudGraphics, $ASSET_HUD, 0, 0, $HUD_LOGICAL_SCALE)
    Render_DrawHudLifeToGraphics($g_hHudGraphics, 0)
    Render_DrawHudTimeToGraphics($g_hHudGraphics, 0)
    Render_DrawHudIconsToGraphics($g_hHudGraphics, 0)
    Render_DrawAssetScreenToGraphics($g_hHudGraphics, $ASSET_HUD_OVER, 0, 0, $HUD_LOGICAL_SCALE)
    Render_DrawHudCountersToGraphics($g_hHudGraphics, 0)

    $g_sHudCacheKey = $sHudKey
EndFunc

Func Render_DrawHudLife($iHudY)
    Render_DrawHudLifeToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
EndFunc

Func Render_DrawHudLifeToGraphics($hGraphics, $iHudY)
    If $g_aAssets[$ASSET_HUD_LIFE] = 0 Then
        Return
    EndIf

    Local $iHpMax = $g_tScene[$SCENE_PROF_HP_MAX]
    If $iHpMax <= 0 Then
        Return
    EndIf

    Local $fDisplayedHp = $g_fHudDisplayedHp
    If $fDisplayedHp < 0 Then
        $fDisplayedHp = 0
    ElseIf $fDisplayedHp > $iHpMax Then
        $fDisplayedHp = $iHpMax
    EndIf

    Local $fRatio = $fDisplayedHp / $iHpMax
    If $fRatio <= 0 Then
        Return
    EndIf

    ; Keep a small visible fill at low HP and avoid filling the sprite to 100%.
    $fRatio = 0.043 + (($fRatio) * (0.98 - 0.043))

    Local $iSrcWidth = $g_aAssetWidths[$ASSET_HUD_LIFE]
    Local $iSrcHeight = $g_aAssetHeights[$ASSET_HUD_LIFE]
    If $iSrcWidth <= 0 Or $iSrcHeight <= 0 Then
        $iSrcWidth = _GDIPlus_ImageGetWidth($g_aAssets[$ASSET_HUD_LIFE])
        $iSrcHeight = _GDIPlus_ImageGetHeight($g_aAssets[$ASSET_HUD_LIFE])
        $g_aAssetWidths[$ASSET_HUD_LIFE] = $iSrcWidth
        $g_aAssetHeights[$ASSET_HUD_LIFE] = $iSrcHeight
    EndIf
    If $iSrcWidth <= 0 Or $iSrcHeight <= 0 Then
        Return
    EndIf

    Local $iVisibleHeight = Int($iSrcHeight * $fRatio)
    If $iVisibleHeight < 1 Then
        $iVisibleHeight = 1
    EndIf

    Local $iSrcY = $iSrcHeight - $iVisibleHeight
    Local $iDestX = Render_HudScaled(6)
    Local $iDestY = $iHudY + Render_HudScaledOffset($iSrcY + 30)
    Local $iDestHeight = Render_HudScaled($iVisibleHeight)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_HUD_LIFE], 0, $iSrcY, $iSrcWidth, $iVisibleHeight, $iDestX, $iDestY, Render_HudScaled($iSrcWidth), $iDestHeight)
EndFunc

Func Render_DrawHudTime($iHudY)
    Render_DrawHudTimeToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
EndFunc

Func Render_DrawHudTimeToGraphics($hGraphics, $iHudY)
    Local $iTurnMax = $g_tScene[$SCENE_TURN_MAX]
    If $iTurnMax <= 0 Then
        Return
    EndIf

    Local $fDisplayedTurnElapsed = $g_fHudDisplayedTurnElapsed
    If $fDisplayedTurnElapsed < 0 Then
        $fDisplayedTurnElapsed = 0
    ElseIf $fDisplayedTurnElapsed > $iTurnMax Then
        $fDisplayedTurnElapsed = $iTurnMax
    EndIf

    Local $fProgress = $fDisplayedTurnElapsed / $iTurnMax
    Local $fTopRatio = 1 - $fProgress
    Local $fBottomRatio = $fProgress
    Local $iTimeX = Render_HudScaled(284)
    Local $iTopY = $iHudY + Render_HudScaled(29)
    Local $iBottomY = $iHudY + Render_HudScaled(51)

    Render_DrawHudTimePartToGraphics($hGraphics, $ASSET_HUD_TIME_TOP, $iTimeX, $iTopY, $fTopRatio, True, True)
    Render_DrawHudTimePartToGraphics($hGraphics, $ASSET_HUD_TIME_BOTTOM, $iTimeX, $iBottomY, $fBottomRatio, False, True)
EndFunc

Func Render_DrawHudTimePart($iAsset, $iDestX, $iDestY, $fVisibleRatio, $bCutFromTop, $bAnchorBottom = False)
    Render_DrawHudTimePartToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iAsset, $iDestX, $iDestY, $fVisibleRatio, $bCutFromTop, $bAnchorBottom)
EndFunc

Func Render_DrawHudTimePartToGraphics($hGraphics, $iAsset, $iDestX, $iDestY, $fVisibleRatio, $bCutFromTop, $bAnchorBottom = False)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    If $fVisibleRatio <= 0 Then
        Return
    EndIf
    If $fVisibleRatio > 1 Then
        $fVisibleRatio = 1
    EndIf

    Local $iSrcWidth = $g_aAssetWidths[$iAsset]
    Local $iSrcHeight = $g_aAssetHeights[$iAsset]
    If $iSrcWidth <= 0 Or $iSrcHeight <= 0 Then
        $iSrcWidth = _GDIPlus_ImageGetWidth($g_aAssets[$iAsset])
        $iSrcHeight = _GDIPlus_ImageGetHeight($g_aAssets[$iAsset])
        $g_aAssetWidths[$iAsset] = $iSrcWidth
        $g_aAssetHeights[$iAsset] = $iSrcHeight
    EndIf
    If $iSrcWidth <= 0 Or $iSrcHeight <= 0 Then
        Return
    EndIf

    Local $iVisibleHeight = Int($iSrcHeight * $fVisibleRatio)
    If $iVisibleHeight < 1 Then
        $iVisibleHeight = 1
    EndIf

    Local $iSrcY = 0
    Local $iDrawY = $iDestY
    If $bCutFromTop Then
        $iSrcY = $iSrcHeight - $iVisibleHeight
    EndIf
    If $bAnchorBottom Then
        $iDrawY += Render_HudScaledOffset($iSrcHeight - $iVisibleHeight)
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, $iSrcY, $iSrcWidth, $iVisibleHeight, $iDestX, $iDrawY, Render_HudScaled($iSrcWidth), Render_HudScaled($iVisibleHeight))
EndFunc

Func Render_DrawHudIcons($iHudY)
    Render_DrawHudIconsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
EndFunc

Func Render_DrawHudIconsToGraphics($hGraphics, $iHudY)
    Local $iTopRowY = 31.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iSkillCount = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()
    Local $iAddSlotCount = 0

    If Not Scene_IsStaffRoom() And $g_aAssets[$ASSET_SKILL_ADD] <> 0 Then
        $iAddSlotCount = 1
    EndIf

    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iSkillCount += 1
        EndIf
    Next

    If $iSkillCount > 0 Then
        Local $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
        Local $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
        Local $iDrawIndex = 0

        For $i = 0 To $iProfSkillCount - 1
            Local $iAsset = Hud_GetSlotAsset($HUD_SLOT_SKILL, $i)
            If $iAsset >= 0 Then
                If Not Hud_IsSlotSelected($HUD_SLOT_SKILL, $i) Then
                    Render_DrawHudSkillSlotToGraphics($hGraphics, $iHudY, $i, $iDrawIndex)
                EndIf
                $iDrawIndex += 1
            EndIf
        Next

        If $iAddSlotCount > 0 Then
            Local $iAddX = Render_HudScaled($iTopRowX + ($iDrawIndex * ($iSlotSize + $iSlotGap)))
            Local $iAddY = $iHudY + Render_HudScaled($iTopRowY)
            Local $bDrawGrayscale = Hud_ShouldDrawInteractiveSlotGrayscale($HUD_SLOT_SKILL_ADD, 0)
            Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_SKILL_ADD, 0, $iHudY)
            If $bDrawGrayscale Then
                Local $hGrayBitmap = Render_GetHudGrayscaleAsset($ASSET_SKILL_ADD)
                If $hGrayBitmap <> 0 Then
                    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iAddX + 1, $iAddY, Render_HudScaled($iSlotSize), Render_HudScaled($iSlotSize))
                EndIf
            Else
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_SKILL_ADD], $iAddX + 1, $iAddY, Render_HudScaled($iSlotSize), Render_HudScaled($iSlotSize))
            EndIf
        EndIf
    EndIf

    Render_DrawHudBottomIconsToGraphics($hGraphics, $iHudY)
    Render_DrawHudSelectedSlotToGraphics($hGraphics, $iHudY)
EndFunc

Func Render_DrawHudBottomIcons($iHudY)
    Render_DrawHudBottomIconsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
EndFunc

Func Render_DrawHudBottomIconsToGraphics($hGraphics, $iHudY)
    Local $iBottomRowX = 119.5
    Local $iBottomRowY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5

    For $i = 0 To 2
        If Not Hud_IsSlotSelected($HUD_SLOT_ITEM, $i) Then
            Render_DrawHudBottomItemToGraphics($hGraphics, $iHudY, $iBottomRowX + ($i * ($iSlotSize + $iSlotGap)), $iBottomRowY, Hud_GetSlotAsset($HUD_SLOT_ITEM, $i), Scene_GetProfItemCount($i))
        EndIf
    Next

    For $i = 0 To 1
        If Not Hud_IsSlotSelected($HUD_SLOT_ACTION, $i) Then
            Render_DrawHudBottomActionToGraphics($hGraphics, $iHudY, $iBottomRowX + (($i + 3) * ($iSlotSize + $iSlotGap)), $iBottomRowY, Hud_GetSlotAsset($HUD_SLOT_ACTION, $i))
        EndIf
    Next
EndFunc

Func Render_DrawHudBottomItem($iHudY, $iSlotX, $iSlotY, $iIconAsset, $iCount)
    Render_DrawHudBottomItemToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY, $iSlotX, $iSlotY, $iIconAsset, $iCount)
EndFunc

Func Render_DrawHudBottomItemToGraphics($hGraphics, $iHudY, $iSlotX, $iSlotY, $iIconAsset, $iCount, $iLiftPx = 0)
    Local $iX = Render_HudScaled($iSlotX)
    Local $iY = $iHudY + Render_HudScaled($iSlotY) - Render_HudScaledOffset($iLiftPx)
    Local $iItemIndex = Hud_GetBottomItemIndex($iSlotX, $iSlotY)
    Local $bOutOfStock = ($iCount <= 0)
    Local $bDrawGrayscale = Hud_ShouldDrawItemGrayscale($iItemIndex)

    If Scene_IsStaffRoom() And $iItemIndex > 0 Then
        $bOutOfStock = False
    EndIf

    Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_ITEM, $iItemIndex, $iHudY, $iLiftPx)
    If $g_aAssets[$ASSET_HUD_ITEM_BG] <> 0 Then
        If $bDrawGrayscale Then
            Local $hGrayBackground = Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_BG)
            If $hGrayBackground <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBackground, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
            EndIf
        Else
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_ITEM_BG], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    EndIf
    If $bDrawGrayscale Then
        Local $hGrayBitmap = Render_GetHudGrayscaleAsset($iIconAsset)
        If $hGrayBitmap <> 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    ElseIf $g_aAssets[$iIconAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iIconAsset], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
    EndIf

    If $bOutOfStock Then
        If $g_aAssets[$ASSET_HUD_ITEM_ACHAT] <> 0 Then
            Local $iBuyWidth = Render_GetAssetWidth($ASSET_HUD_ITEM_ACHAT)
            Local $iBuyHeight = Render_GetAssetHeight($ASSET_HUD_ITEM_ACHAT)
            Local $iBuyX = $iX + Render_HudScaled(20) - $iBuyWidth - 1
            Local $iBuyY = $iY + Render_HudScaled(20) - $iBuyHeight - 1
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_ITEM_ACHAT], $iBuyX, $iBuyY, $iBuyWidth, $iBuyHeight)
        EndIf
    ElseIf $g_aAssets[$ASSET_HUD_BULLET] <> 0 Then
        Local $iBulletX = $iX + Render_HudScaled(12) + 1
        Local $iBulletY = $iY + Render_HudScaled(13) + 2
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_BULLET], $iBulletX, $iBulletY, 13, 13)
        Render_DrawHudCounterDigitsToGraphics($hGraphics, String($iCount), $iBulletX + Render_HudScaled(3.5), $iBulletY + Render_HudScaled(4), False, 1)
    EndIf
EndFunc

Func Render_DrawHudBottomAction($iHudY, $iSlotX, $iSlotY, $iIconAsset)
    Render_DrawHudBottomActionToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY, $iSlotX, $iSlotY, $iIconAsset)
EndFunc

Func Render_DrawHudBottomActionToGraphics($hGraphics, $iHudY, $iSlotX, $iSlotY, $iIconAsset, $iLiftPx = 0)
    Local $iX = Render_HudScaled($iSlotX)
    Local $iY = $iHudY + Render_HudScaled($iSlotY) - Render_HudScaledOffset($iLiftPx)
    Local $iActionIndex = Hud_GetBottomActionIndex($iSlotX, $iSlotY)
    Local $bDrawGrayscale = Hud_ShouldDrawInteractiveSlotGrayscale($HUD_SLOT_ACTION, $iActionIndex)

    If $g_aAssets[$ASSET_HUD_ITEM_BG] <> 0 Then
        If $bDrawGrayscale Then
            Local $hGrayBackground = Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_BG)
            If $hGrayBackground <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBackground, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
            EndIf
        Else
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_ITEM_BG], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    EndIf
    Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_ACTION, $iActionIndex, $iHudY, $iLiftPx)
    If $iIconAsset < 0 Then
        Return
    EndIf
    If $bDrawGrayscale Then
        Local $hGrayBitmap = Render_GetHudGrayscaleAsset($iIconAsset)
        If $hGrayBitmap <> 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    ElseIf $g_aAssets[$iIconAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iIconAsset], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
    EndIf

    If Scene_IsSchool() And $iActionIndex = 0 And $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] > 0 Then
        Render_DrawHudCounterDigitsToGraphics($hGraphics, String($g_tScene[$SCENE_PROF_SWAP_COOLDOWN]), $iX + Render_HudScaled(10), $iY + Render_HudScaled(10), True)
    EndIf
EndFunc

Func Render_DrawHudSkillSlotToGraphics($hGraphics, $iHudY, $iSlotIndex, $iDrawIndex, $iLiftPx = 0)
    Local $iAsset = Hud_GetSlotAsset($HUD_SLOT_SKILL, $iSlotIndex)
    If $iAsset < 0 Then
        Return
    EndIf

    Local $iTopRowY = 31.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iSkillCount = Hud_GetVisibleSkillCount()
    Local $iAddSlotCount = 0
    Local $bDrawGrayscale = Hud_ShouldDrawInteractiveSlotGrayscale($HUD_SLOT_SKILL, $iSlotIndex)
    If Not Scene_IsStaffRoom() And $g_aAssets[$ASSET_SKILL_ADD] <> 0 Then
        $iAddSlotCount = 1
    EndIf

    Local $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
    Local $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
    Local $iX = Render_HudScaled($iTopRowX + ($iDrawIndex * ($iSlotSize + $iSlotGap)))
    Local $iY = $iHudY + Render_HudScaled($iTopRowY) - Render_HudScaledOffset($iLiftPx)
    Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_SKILL, $iSlotIndex, $iHudY, $iLiftPx)
    If $bDrawGrayscale Then
        Local $hGrayBitmap = Render_GetHudGrayscaleAsset($iAsset)
        If $hGrayBitmap <> 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iX + 1, $iY, Render_HudScaled($iSlotSize), Render_HudScaled($iSlotSize))
        EndIf
    Else
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX + 1, $iY, Render_HudScaled($iSlotSize), Render_HudScaled($iSlotSize))
    EndIf
EndFunc

Func Render_DrawHudSelectedSlotToGraphics($hGraphics, $iHudY)
    If Hud_AreInteractionsLocked() Then
        Return
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_NONE Or $g_iHudSelectedIndex < 0 Then
        Return
    EndIf

    Local $iLiftPx = 2
    Switch $g_iHudSelectedType
        Case $HUD_SLOT_SKILL
            Render_DrawHudSkillSlotToGraphics($hGraphics, $iHudY, $g_iHudSelectedIndex, Hud_GetSkillDrawOrder($g_iHudSelectedIndex), $iLiftPx)

        Case $HUD_SLOT_ITEM
            Local $iBottomRowX = 119.5
            Local $iBottomRowY = 54.5
            Local $iSlotSize = 20
            Local $iSlotGap = 0.5
            Local $iIconAsset = Hud_GetSlotAsset($HUD_SLOT_ITEM, $g_iHudSelectedIndex)
            If $iIconAsset >= 0 Then
                Render_DrawHudBottomItemToGraphics($hGraphics, $iHudY, $iBottomRowX + ($g_iHudSelectedIndex * ($iSlotSize + $iSlotGap)), $iBottomRowY, $iIconAsset, Scene_GetProfItemCount($g_iHudSelectedIndex), $iLiftPx)
            EndIf

        Case $HUD_SLOT_ACTION
            Local $iBottomRowX = 119.5
            Local $iBottomRowY = 54.5
            Local $iSlotSize = 20
            Local $iSlotGap = 0.5
            Local $iIconAsset = Hud_GetSlotAsset($HUD_SLOT_ACTION, $g_iHudSelectedIndex)
            If $iIconAsset >= 0 Then
                Render_DrawHudBottomActionToGraphics($hGraphics, $iHudY, $iBottomRowX + (($g_iHudSelectedIndex + 3) * ($iSlotSize + $iSlotGap)), $iBottomRowY, $iIconAsset, $iLiftPx)
            EndIf
    EndSwitch
EndFunc

Func Hud_UpdateHover($iMouseX, $iMouseY)
    If Hud_AreInteractionsLocked() Then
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
    If Scene_IsStaffRoom() And $iType = $HUD_SLOT_SKILL And $iIndex = 0 Then
        Return Teacher_StartRestAction()
    EndIf
    If Scene_IsStaffRoom() And $iType = $HUD_SLOT_SKILL And $iIndex = 1 Then
        Return Teacher_StartCorrectCopiesAction()
    EndIf
    If Scene_IsStaffRoom() And $iType = $HUD_SLOT_SKILL And $iIndex = 2 Then
        Return Teacher_StartShareExperienceAction()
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
            ($g_tScene[$SCENE_PROF_ACTION_PHASE] <> $TEACHER_ACTION_PHASE_NONE))
EndFunc

Func Hud_IsSlotSelected($iType, $iIndex)
    Return ($g_iHudSelectedType = $iType And $g_iHudSelectedIndex = $iIndex)
EndFunc

Func Hud_IsSwapActionSelected()
    If Scene_IsStaffRoom() Then
        Return False
    EndIf
    Return ($g_iHudSelectedType = $HUD_SLOT_ACTION And $g_iHudSelectedIndex = 0)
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

Func Hud_FindSlotAt($iMouseX, $iMouseY, ByRef $iType, ByRef $iIndex)
    Local $iX = 0
    Local $iY = 0
    Local $iWidth = 0
    Local $iHeight = 0

    Local $iProfSkillCount = Hud_GetSkillSlotCount()

    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) < 0 Then
            ContinueLoop
        EndIf
        Hud_GetSlotRect($HUD_SLOT_SKILL, $i, $iX, $iY, $iWidth, $iHeight)
        If $iMouseX >= $iX And $iMouseX <= $iX + $iWidth And $iMouseY >= $iY And $iMouseY <= $iY + $iHeight Then
            $iType = $HUD_SLOT_SKILL
            $iIndex = $i
            Return True
        EndIf
    Next

    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        Hud_GetSlotRect($HUD_SLOT_SKILL_ADD, 0, $iX, $iY, $iWidth, $iHeight)
        If $iMouseX >= $iX And $iMouseX <= $iX + $iWidth And $iMouseY >= $iY And $iMouseY <= $iY + $iHeight Then
            $iType = $HUD_SLOT_SKILL_ADD
            $iIndex = 0
            Return True
        EndIf
    EndIf

    For $i = 0 To 2
        Hud_GetSlotRect($HUD_SLOT_ITEM, $i, $iX, $iY, $iWidth, $iHeight)
        If $iMouseX >= $iX And $iMouseX <= $iX + $iWidth And $iMouseY >= $iY And $iMouseY <= $iY + $iHeight Then
            $iType = $HUD_SLOT_ITEM
            $iIndex = $i
            Return True
        EndIf
    Next

    For $i = 0 To 1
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
    Local $iBottomRowX = 119.5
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
            If Not Scene_IsStaffRoom() And $g_aAssets[$ASSET_SKILL_ADD] <> 0 Then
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
            If Scene_IsStaffRoom() Then
                Return StaffRoom_GetSkillAsset($iIndex)
            EndIf
            If $iIndex < 0 Or $iIndex >= UBound($g_aProfTurnSkills) Then
                Return -1
            EndIf
            Local $iSkillIndex = $g_aProfTurnSkills[$iIndex]
            If $iSkillIndex < 0 Or $iSkillIndex > 6 Then
                Return -1
            EndIf
            Return $ASSET_SKILL_0 + $iSkillIndex

        Case $HUD_SLOT_ITEM
            Local $aItemIcons[3] = [Teacher_GetDrinkHudAsset(), $ASSET_HUD_ITEM_EPONGE, $ASSET_HUD_ITEM_TWINOIDE]
            If $iIndex < 0 Or $iIndex >= UBound($aItemIcons) Then
                Return -1
            EndIf
            Return $aItemIcons[$iIndex]

        Case $HUD_SLOT_ACTION
            If Scene_IsStaffRoom() Then
                Return StaffRoom_GetAssistantAsset($iIndex)
            EndIf
            Local $aActionIcons[2] = [$ASSET_HUD_ACTION_SWAP, $ASSET_HUD_ACTION_CHOOSE_PET]
            If $iIndex < 0 Or $iIndex >= UBound($aActionIcons) Then
                Return -1
            EndIf
            Return $aActionIcons[$iIndex]

        Case $HUD_SLOT_SKILL_ADD
            If Scene_IsStaffRoom() Or $iIndex <> 0 Or $g_aAssets[$ASSET_SKILL_ADD] = 0 Then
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
        Case $HUD_SLOT_ITEM
            If $iIndex < 0 Or $iIndex >= 3 Then
                Return False
            EndIf
            If Scene_IsStaffRoom() And $iIndex > 0 Then
                Return False
            EndIf
            If $g_aProfItemUsedThisTurn[$iIndex] <> 0 Then
                Return False
            EndIf
        Case $HUD_SLOT_ACTION
            If Scene_IsStaffRoom() Then
                Return True
            EndIf
            If $iIndex = 0 And $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] > 0 Then
                Return False
            EndIf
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
    If Scene_IsStaffRoom() And $iIndex > 0 Then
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
    If $iType = $HUD_SLOT_ACTION Then
        If Scene_IsStaffRoom() Then
            Return False
        EndIf
        If $iIndex = 0 And $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] > 0 Then
            Return True
        EndIf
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
    Local $iBaseX = 119.5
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

Func Hud_GetBottomActionIndex($iSlotX, $iSlotY)
    Local $iBaseX = 119.5
    Local $iBaseY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    For $i = 0 To 1
        If Abs($iSlotX - ($iBaseX + (($i + 3) * ($iSlotSize + $iSlotGap)))) < 0.01 And Abs($iSlotY - $iBaseY) < 0.01 Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Render_GetHudGrayscaleAsset($iAsset)
    If $iAsset < 0 Or $iAsset >= UBound($g_aHudGrayAssets) Then
        Return 0
    EndIf
    If $g_aHudGrayAssets[$iAsset] = 0 Then
        $g_aHudGrayAssets[$iAsset] = Render_CreateHudGrayscaleBitmap($iAsset)
    EndIf
    Return $g_aHudGrayAssets[$iAsset]
EndFunc

Func Render_PrewarmHudEffectCaches()
    Render_GetHudGlowAsset(False)
    Render_GetHudGlowAsset(True)
    Render_GetHudSkillAddGlowAsset(False)
    Render_GetHudSkillAddGlowAsset(True)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_BG)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_HEAL)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_HEAL_1)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_HEAL_2)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_EPONGE)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_TWINOIDE)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_ADD)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_REPOS)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_CORRECT)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_REDIGER_COURS_2)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_MALADIE)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_DWAYNE)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_EDDY)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_MUZOT)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_NUKE)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_PEGGY)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_SHERLOCK)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_TIPPEX)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_TIZOC)
EndFunc

Func Render_GetHudGlowAsset($bSelected)
    If $bSelected Then
        If $g_hHudGlowStrongBitmap = 0 Then
            $g_hHudGlowStrongBitmap = Render_CreateHudGlowBitmap(True)
        EndIf
        Return $g_hHudGlowStrongBitmap
    EndIf

    If $g_hHudGlowSoftBitmap = 0 Then
        $g_hHudGlowSoftBitmap = Render_CreateHudGlowBitmap(False)
    EndIf
    Return $g_hHudGlowSoftBitmap
EndFunc

Func Render_GetHudSkillAddGlowAsset($bSelected)
    Local $iGlowSourceWidth = Render_HudScaled(20)
    Local $iGlowSourceHeight = Render_HudScaled(20)

    If $bSelected Then
        If $g_hHudSkillAddGlowStrongBitmap = 0 Then
            $g_hHudSkillAddGlowStrongBitmap = Render_CreateHudGlowBitmapForAsset($ASSET_SKILL_ADD, True, $iGlowSourceWidth, $iGlowSourceHeight)
        EndIf
        Return $g_hHudSkillAddGlowStrongBitmap
    EndIf

    If $g_hHudSkillAddGlowSoftBitmap = 0 Then
        $g_hHudSkillAddGlowSoftBitmap = Render_CreateHudGlowBitmapForAsset($ASSET_SKILL_ADD, False, $iGlowSourceWidth, $iGlowSourceHeight)
    EndIf
    Return $g_hHudSkillAddGlowSoftBitmap
EndFunc

Func Render_DrawHudSlotGlowToGraphics($hGraphics, $iType, $iIndex, $iHudY, $iLiftPx = 0)
    If Not Hud_CanDrawSlotGlow($iType, $iIndex) Then
        Return
    EndIf

    Local $bSelected = ($g_iHudSelectedType = $iType And $g_iHudSelectedIndex = $iIndex)
    Local $bHovered = ($g_iHudHoverType = $iType And $g_iHudHoverIndex = $iIndex)
    If Not $bSelected And Not $bHovered Then
        Return
    EndIf

    Local $hGlowBitmap = 0
    If $iType = $HUD_SLOT_SKILL_ADD Then
        $hGlowBitmap = Render_GetHudSkillAddGlowAsset($bSelected)
    Else
        $hGlowBitmap = Render_GetHudGlowAsset($bSelected)
    EndIf
    If $hGlowBitmap = 0 Then
        Return
    EndIf

    Local $iX = 0
    Local $iY = 0
    Local $iWidth = 0
    Local $iHeight = 0
    Hud_GetSlotRect($iType, $iIndex, $iX, $iY, $iWidth, $iHeight)
    ; Hud_GetSlotRect() returns screen-space coordinates. When drawing into the HUD cache,
    ; the cache origin starts at the top of the HUD, not at the top of the screen.
    $iY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)
    $iY -= Render_HudScaledOffset($iLiftPx)

    Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
    Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
    Local $iGlowX = $iX - Int(($iGlowWidth - $iWidth) / 2)
    Local $iGlowY = $iY - Int(($iGlowHeight - $iHeight) / 2)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGlowBitmap, $iGlowX, $iGlowY, $iGlowWidth, $iGlowHeight)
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

Func Render_DrawImageWithAlphaToGraphics($hGraphics, $hImage, $iX, $iY, $iWidth, $iHeight, $fAlpha = 1.0)
    If $hGraphics = 0 Or $hImage = 0 Then
        Return
    EndIf
    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hImage, $iX, $iY, $iWidth, $iHeight)
        Return
    EndIf

    Local $iSrcWidth = _GDIPlus_ImageGetWidth($hImage)
    Local $iSrcHeight = _GDIPlus_ImageGetHeight($hImage)
    If $iSrcWidth < 1 Or $iSrcHeight < 1 Then
        Return
    EndIf

    Local $hAttributes = Render_CreateFadeImageAttributes($fAlpha)
    If $hAttributes = 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hImage, $iX, $iY, $iWidth, $iHeight)
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, 0, 0, $iSrcWidth, $iSrcHeight, $iX, $iY, $iWidth, $iHeight, $hAttributes)
    _GDIPlus_ImageAttributesDispose($hAttributes)
EndFunc

Func Render_DrawHudCounters($iHudY)
    Render_DrawHudCountersToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
EndFunc

Func Render_DrawHudCountersToGraphics($hGraphics, $iHudY)
    Local $sLeft = String($g_tScene[$SCENE_PROF_HP])
    Local $iTurnsRemaining = $g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]
    If $iTurnsRemaining < 0 Then
        $iTurnsRemaining = 0
    EndIf
    Local $sRight = String($iTurnsRemaining)

    Render_DrawHudCounterDigitsToGraphics($hGraphics, $sLeft, Render_HudScaled(30), $iHudY + Render_HudScaled(53.5), True)
    Render_DrawHudCounterDigitsToGraphics($hGraphics, $sRight, Render_HudScaled(302.5), $iHudY + Render_HudScaled(53), True)
EndFunc

Func Render_DrawHudCounterDigits($sText, $iX, $iY, $bDrawOutline = True, $iScale = 1)
    Render_DrawHudCounterDigitsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iX, $iY, $bDrawOutline, $iScale)
EndFunc

Func Render_DrawHudCounterDigitsToGraphics($hGraphics, $sText, $iX, $iY, $bDrawOutline = True, $iScale = 1)
    $iScale = $iScale * $HUD_LOGICAL_SCALE / 2
    Local $iAdvance = 6 * $iScale
    Local $iTextWidth = (StringLen($sText) * (6 * $iScale)) + ((StringLen($sText) - 1) * $iScale)
    Local $iTextHeight = 10 * $iScale
    Local $iOutlinePadding = 0

    If $bDrawOutline Then
        $iOutlinePadding = $iScale
    EndIf

    Local $iBaseX = Int($iX - (($iTextWidth + ($iOutlinePadding * 2)) / 2)) + $iOutlinePadding
    Local $iBaseY = Int($iY - (($iTextHeight + ($iOutlinePadding * 2)) / 2)) + $iOutlinePadding

    For $i = 1 To StringLen($sText)
        Local $sDigit = StringMid($sText, $i, 1)
        Local $iDigitX = $iBaseX + (($i - 1) * $iAdvance)

        If $bDrawOutline Then
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX - $iOutlinePadding, $iBaseY, $iScale, 0xFF000000)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX + $iOutlinePadding, $iBaseY, $iScale, 0xFF000000)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX, $iBaseY - $iOutlinePadding, $iScale, 0xFF000000)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX, $iBaseY + $iOutlinePadding, $iScale, 0xFF000000)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX - $iOutlinePadding, $iBaseY - $iOutlinePadding, $iScale, 0xFF000000)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX + $iOutlinePadding, $iBaseY - $iOutlinePadding, $iScale, 0xFF000000)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX - $iOutlinePadding, $iBaseY + $iOutlinePadding, $iScale, 0xFF000000)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX + $iOutlinePadding, $iBaseY + $iOutlinePadding, $iScale, 0xFF000000)
        EndIf

        Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX, $iBaseY, $iScale, 0xFFFFFFFF)
    Next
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
EndFunc

Func Render_BuildDetailOverlayCacheKey($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf

    Local $sKey = ""
    $sKey &= Int($iStudent) & "|"
    $sKey &= $g_aStudents[$iStudent][$STUDENT_NAME] & "|"
    $sKey &= Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|"
    $sKey &= $g_aStudents[$iStudent][$STUDENT_CHARACTER] & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|"
    $sKey &= Int(Render_GetSnappedCameraX()) & "|"
    $sKey &= Int(Render_GetSnappedCameraY())
    Return $sKey
EndFunc

Func Render_BuildHoverCardCacheKey($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf

    Local $sKey = ""
    $sKey &= Int($iStudent) & "|"
    $sKey &= Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|"
    $sKey &= Int(Render_GetSnappedCameraX()) & "|"
    $sKey &= Int(Render_GetSnappedCameraY())
    Return $sKey
EndFunc

Func Render_EnsureHoverCardCache($iStudent)
    If $g_hHoverCardGraphics = 0 Or $g_hHoverCardBitmap = 0 Then
        Render_CreateHoverCardCache()
    EndIf
    If $g_hHoverCardGraphics = 0 Or $g_hHoverCardBitmap = 0 Then
        Return
    EndIf

    Local $sHoverKey = Render_BuildHoverCardCacheKey($iStudent)
    If $sHoverKey = $g_sHoverCardCacheKey Then
        Return
    EndIf

    Render_RebuildHoverCardCache($iStudent, $sHoverKey)
EndFunc

Func Render_RebuildHoverCardCache($iStudent, $sHoverKey)
    _GDIPlus_GraphicsClear($g_hHoverCardGraphics, 0x00000000)
    Render_DrawHoverCardToGraphics($g_hHoverCardGraphics, $iStudent, False)
    $g_sHoverCardCacheKey = $sHoverKey
EndFunc

Func Render_EnsureDetailOverlayCache($iStudent)
    If $g_hDetailOverlayGraphics = 0 Or $g_hDetailOverlayBitmap = 0 Then
        Render_CreateDetailOverlayCache()
    EndIf
    If $g_hDetailOverlayGraphics = 0 Or $g_hDetailOverlayBitmap = 0 Then
        Return
    EndIf

    Local $sDetailKey = Render_BuildDetailOverlayCacheKey($iStudent)
    If $sDetailKey = $g_sDetailOverlayCacheKey Then
        Return
    EndIf

    Render_RebuildDetailOverlayCache($iStudent, $sDetailKey)
EndFunc

Func Render_RebuildDetailOverlayCache($iStudent, $sDetailKey)
    _GDIPlus_GraphicsClear($g_hDetailOverlayGraphics, 0x00000000)
    Render_DrawDetailOverlayToGraphics($g_hDetailOverlayGraphics, $iStudent)
    $g_sDetailOverlayCacheKey = $sDetailKey
EndFunc

Func Render_DrawHoverCard($iStudent)
    Render_EnsureHoverCardCache($iStudent)
    If $g_hHoverCardBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hHoverCardBitmap, 0, 0)
        Render_DrawMouseHintToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], 20, 55, True)
        Return
    EndIf

    Render_DrawHoverCardToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent, True)
EndFunc

Func Render_DrawHoverCardToGraphics($hGraphics, $iStudent, $bDrawMouseHint = True)
    Local $hBrushPanel = Render_CreateSolidBrush(0x55000000)
    Local $hBrushBottomBand = Render_CreateSolidBrush(0x66301812)
    Local $sFirstName = Render_GetStudentFirstName($iStudent)
    Local $sAverage = Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "/20"
    Local $sCharacter = $g_aStudents[$iStudent][$STUDENT_CHARACTER]
    Local $iCardX = 14
    Local $iCardY = 6
    Local $iCardWidth = 216
    Local $iCardHeight = 66
    Local $iAverageX = $iCardX + $iCardWidth - 2 - Render_MeasureTextWidth($hGraphics, $sAverage, 9)
    Local $iCharacterX = $iCardX + $iCardWidth - 2 - Render_MeasureTextWidth($hGraphics, $sCharacter, 7)
    Local $iMouseY = $iCardY + $iCardHeight - 17
    Local $iHintY = $iCardY + $iCardHeight - 12

    Render_DrawBlurredBackdrop($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2)
    Render_FillRoundedRect($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2, $hBrushPanel)
    Render_FillRoundedRectBottomBand($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2, 12, $hBrushBottomBand)
    Render_DrawStudentOverlaySpriteToGraphics($hGraphics, $iStudent, $iCardX + 3, $iCardY + 6)
    Render_DrawTextOnGraphics($hGraphics, $sFirstName, $iCardX + 38, $iCardY + 5, 10, 0xFFF4F2DD)
    Local $iGaugeNextX = Render_DrawHoverGaugeToGraphics($hGraphics, $iCardX + 38, $iCardY + 24, $g_aStudents[$iStudent][$STUDENT_HP], $g_aStudents[$iStudent][$STUDENT_HP_MAX], 0, 0xFFE53C61)
    Render_DrawHoverGaugeToGraphics($hGraphics, $iGaugeNextX, $iCardY + 24, $g_aStudents[$iStudent][$STUDENT_BOREDOM], $g_aStudents[$iStudent][$STUDENT_BOREDOM_MAX], 1, 0xFFF7F7F7)
    Render_DrawTextOnGraphics($hGraphics, $sAverage, $iAverageX, $iCardY + 5, 9, 0xFFF3F3F3)

    If $bDrawMouseHint Then
        Render_DrawMouseHintToGraphics($hGraphics, $iCardX + 6, $iMouseY, True)
    EndIf
    Render_DrawTextOnGraphics($hGraphics, "Clic-droit : plus d'infos", $iCardX + 22, $iHintY, 7, 0xFFD2C7AC)
    Render_DrawTextOnGraphics($hGraphics, $sCharacter, $iCharacterX, $iHintY, 7, 0xFFFFC000)

    _GDIPlus_BrushDispose($hBrushBottomBand)
    _GDIPlus_BrushDispose($hBrushPanel)
EndFunc

Func Render_FillRoundedRect($hGraphics, $iX, $iY, $iWidth, $iHeight, $iRadius, $hBrush)
    Local $hPath = Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $hPath = 0 Then
        _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY, $iWidth, $iHeight, $hBrush)
        Return
    EndIf

    _GDIPlus_GraphicsFillPath($hGraphics, $hPath, $hBrush)
    _GDIPlus_PathDispose($hPath)
EndFunc

Func Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $iWidth <= 0 Or $iHeight <= 0 Then
        Return 0
    EndIf
    If $iRadius < 1 Then
        $iRadius = 0
    EndIf

    Local $iDiameter = $iRadius * 2
    If $iDiameter > $iWidth Then
        $iDiameter = $iWidth
    EndIf
    If $iDiameter > $iHeight Then
        $iDiameter = $iHeight
    EndIf

    Local $hPath = _GDIPlus_PathCreate()
    If $hPath = 0 Then
        Return 0
    EndIf

    If $iDiameter < 1 Then
        _GDIPlus_PathAddLine($hPath, $iX, $iY, $iX + $iWidth, $iY)
        _GDIPlus_PathAddLine($hPath, $iX + $iWidth, $iY, $iX + $iWidth, $iY + $iHeight)
        _GDIPlus_PathAddLine($hPath, $iX + $iWidth, $iY + $iHeight, $iX, $iY + $iHeight)
        _GDIPlus_PathCloseFigure($hPath)
        Return $hPath
    EndIf

    _GDIPlus_PathAddArc($hPath, $iX, $iY, $iDiameter, $iDiameter, 180, 90)
    _GDIPlus_PathAddArc($hPath, $iX + $iWidth - $iDiameter, $iY, $iDiameter, $iDiameter, 270, 90)
    _GDIPlus_PathAddArc($hPath, $iX + $iWidth - $iDiameter, $iY + $iHeight - $iDiameter, $iDiameter, $iDiameter, 0, 90)
    _GDIPlus_PathAddArc($hPath, $iX, $iY + $iHeight - $iDiameter, $iDiameter, $iDiameter, 90, 90)
    _GDIPlus_PathCloseFigure($hPath)
    Return $hPath
EndFunc

Func Render_DrawBlurredBackdrop($hGraphics, $iX, $iY, $iWidth, $iHeight, $iRadius)
    If $g_tEngine[$ENGINE_LOGICAL_BITMAP] = 0 Then
        Return
    EndIf

    Local $hSourceBitmap = _GDIPlus_BitmapCreateFromHBITMAP($g_tEngine[$ENGINE_LOGICAL_BITMAP])
    If $hSourceBitmap = 0 Then
        Return
    EndIf

    Local $hBlurBitmap = _GDIPlus_BitmapCloneArea($hSourceBitmap, $iX, $iY, $iWidth, $iHeight, $GDIP_PXF32ARGB)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    If $hBlurBitmap = 0 Then
        Return
    EndIf

    Local $hEffect = _GDIPlus_EffectCreateBlur(15.0, False)
    If $hEffect <> 0 Then
        _GDIPlus_BitmapApplyEffectEx($hBlurBitmap, $hEffect)
        _GDIPlus_EffectDispose($hEffect)
    EndIf

    Local $hPath = Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $hPath <> 0 Then
        _GDIPlus_GraphicsSetClipPath($hGraphics, $hPath)
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBlurBitmap, $iX, $iY, $iWidth, $iHeight)
        _GDIPlus_GraphicsResetClip($hGraphics)
        _GDIPlus_PathDispose($hPath)
    Else
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBlurBitmap, $iX, $iY, $iWidth, $iHeight)
    EndIf

    _GDIPlus_BitmapDispose($hBlurBitmap)
EndFunc

Func Render_FillRoundedRectBottomBand($hGraphics, $iX, $iY, $iWidth, $iHeight, $iRadius, $iBandHeight, $hBrush)
    If $iBandHeight <= 0 Then
        Return
    EndIf
    If $iBandHeight > $iHeight Then
        $iBandHeight = $iHeight
    EndIf

    Local $hPath = Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $hPath = 0 Then
        _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY + $iHeight - $iBandHeight, $iWidth, $iBandHeight, $hBrush)
        Return
    EndIf

    _GDIPlus_GraphicsSetClipPath($hGraphics, $hPath)
    _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY + $iHeight - $iBandHeight, $iWidth, $iBandHeight, $hBrush)
    _GDIPlus_GraphicsResetClip($hGraphics)
    _GDIPlus_PathDispose($hPath)
EndFunc

Func Render_MeasureTextWidth($hGraphics, $sText, $iSize)
    If $g_hFontFamily = 0 Or $g_hStringFormat = 0 Then
        Return 0
    EndIf

    Local $hFont = Render_GetFont($iSize)
    If $hFont = 0 Then
        Return 0
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf

    Return Int(DllStructGetData($aInfo[0], "Width") + 0.5)
EndFunc

Func Render_DrawDetailOverlay($iStudent)
    Render_EnsureDetailOverlayCache($iStudent)
    If $g_hDetailOverlayBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hDetailOverlayBitmap, 0, 0)
        Return
    EndIf

    Render_DrawDetailOverlayToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent)
EndFunc

Func Render_DrawDetailOverlayToGraphics($hGraphics, $iStudent)
    Local $hBrushShade = Render_CreateSolidBrush(0xB0000000)
    Local $hBrushPanel = Render_CreateSolidBrush(0xE0101014)
    Local $hBrushLine = Render_CreateSolidBrush(0x884B4E57)
    Local $iPanelX = 0
    Local $iPanelY = 8
    Local $iPanelWidth = 324
    Local $iPanelHeight = 176
    Local $iTextLeft = 16
    Local $iNameColor = 0xFF9DCCFF
    Local $iMetaColor = 0xFF53414E
    Local $iValueColor = 0xFFFF585B
    Local $iGaugeIconX = 0
    Local $iGaugeValueX = 0
    Local $iGaugeY = 0
    Local $sBoredomValue = "--"
    Local $sLifeValue = "--"
    Local $iSkillAsset = Data_GetSkillAsset($g_aStudents[$iStudent][$STUDENT_SKILL])

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBrushShade)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrushPanel)

    If $g_aStudents[$iStudent][$STUDENT_HP] > 0 Then
        $sLifeValue = String($g_aStudents[$iStudent][$STUDENT_HP])
    EndIf
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] > 0 Then
        $sBoredomValue = String($g_aStudents[$iStudent][$STUDENT_BOREDOM])
    EndIf

    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_NAME], $iTextLeft, 16, 18, $iNameColor)
    Render_DrawTextOnGraphics($hGraphics, "Note : " & Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "/20", $iTextLeft, 40, 10, $iNameColor)
    Render_DrawTextOnGraphics($hGraphics, "Caractère :", $iTextLeft, 62, 10, 0xFFF7F7F7)
    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_CHARACTER], 82, 62, 10, 0xFFB66DBA)
    Render_DrawTextOnGraphics($hGraphics, "Bêtise :", $iTextLeft, 76, 10, 0xFFF7F7F7)
    $iGaugeValueX = 64
    $iGaugeY = 76
    Render_DrawTextOnGraphics($hGraphics, $sLifeValue, $iGaugeValueX, $iGaugeY, 10, $iValueColor)
    If $sLifeValue > 0 And $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iGaugeIconX = $iGaugeValueX + Render_MeasureTextWidth($hGraphics, $sLifeValue, 10) + 4
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], 0, 0, 14, 11, _
                $iGaugeIconX, $iGaugeY + 3, 14, 11)
    EndIf

    Render_DrawTextOnGraphics($hGraphics, "Ennui :", $iTextLeft, 90, 10, 0xFFF7F7F7)
    $iGaugeValueX = 59
    $iGaugeY = 90
    Render_DrawTextOnGraphics($hGraphics, $sBoredomValue, $iGaugeValueX, $iGaugeY, 10, 0xFFF7F7F7)
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] > 0 And $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iGaugeIconX = $iGaugeValueX + Render_MeasureTextWidth($hGraphics, $sBoredomValue, 10) + 4
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], 14, 0, 12, 11, _
                $iGaugeIconX, $iGaugeY + 3, 12, 11)
    EndIf

    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX + 20, 110, $iPanelWidth - 40, 1, $hBrushLine)

    If $iSkillAsset >= 0 And $g_aAssets[$iSkillAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iSkillAsset], 16, 125, 20, 20)
    EndIf
    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_SKILL], 44, 125, 18, 0xFFF19B2C)
    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_SKILL_DESC], 16, 149, 9, 0xFFDD9150, $iPanelWidth - 26, 40)

    _GDIPlus_BrushDispose($hBrushLine)
    _GDIPlus_BrushDispose($hBrushPanel)
    _GDIPlus_BrushDispose($hBrushShade)
EndFunc

Func Render_DrawTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hFontFamily = 0 Or $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)

    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawBitmapFontText($sText, $iX, $iY, $iScale = 1, $iLetterSpacing = -1, $iColor = 0xFFFFFFFF)
    Render_DrawBitmapFontTextToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iX, $iY, $iScale, $iLetterSpacing, $iColor)
EndFunc

Func Render_DrawBitmapFontTextToGraphics($hGraphics, $sText, $iX, $iY, $iScale = 1, $iLetterSpacing = -1, $iColor = 0xFFFFFFFF)
    If $hGraphics = 0 Or $g_hBitmapFontImage = 0 Or StringLen($sText) = 0 Then
        Return
    EndIf
    If $iScale < 1 Then
        $iScale = 1
    EndIf
    If $iLetterSpacing < 0 Then
        $iLetterSpacing = $g_iBitmapFontLetterSpacing
    EndIf

    Local $iPenX = $iX
    Local $iPenY = $iY
    Local $iLineAdvance = $g_iBitmapFontLineHeight * $iScale
    Local $hBitmapFontImage = Render_GetBitmapFontImageForColor($iColor)
    If $iLineAdvance < 1 Then
        $iLineAdvance = 1
    EndIf

    For $i = 1 To StringLen($sText)
        Local $sChar = StringMid($sText, $i, 1)
        If $sChar = @CR Then
            ContinueLoop
        EndIf
        If $sChar = @LF Then
            $iPenX = $iX
            $iPenY += $iLineAdvance
            ContinueLoop
        EndIf

        Local $iGlyph = Render_FindBitmapFontGlyphIndex($sChar)
        If $iGlyph < 0 Then
            $iPenX += (3 + $iLetterSpacing) * $iScale
            ContinueLoop
        EndIf

        Local $iSrcX = $g_aBitmapFontGlyphs[$iGlyph][0]
        Local $iSrcY = $g_aBitmapFontGlyphs[$iGlyph][1]
        Local $iSrcW = $g_aBitmapFontGlyphs[$iGlyph][2]
        Local $iSrcH = $g_aBitmapFontGlyphs[$iGlyph][3]
        Local $iAdvance = $g_aBitmapFontGlyphs[$iGlyph][4]
        Local $iOffsetX = $g_aBitmapFontGlyphs[$iGlyph][5]
        Local $iOffsetY = $g_aBitmapFontGlyphs[$iGlyph][6]

        If $iSrcW > 0 And $iSrcH > 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmapFontImage, _
                    $iSrcX, $iSrcY, $iSrcW, $iSrcH, _
                    $iPenX + ($iOffsetX * $iScale), $iPenY + ($iOffsetY * $iScale), _
                    $iSrcW * $iScale, $iSrcH * $iScale)
        EndIf

        $iPenX += (($iAdvance - 1) + $iLetterSpacing) * $iScale
    Next
EndFunc

Func Render_MeasureBitmapFontTextWidth($sText, $iScale = 1, $iLetterSpacing = -1)
    If $iScale < 1 Then
        $iScale = 1
    EndIf
    If $iLetterSpacing < 0 Then
        $iLetterSpacing = $g_iBitmapFontLetterSpacing
    EndIf

    Local $iWidth = 0
    Local $iLineWidth = 0

    For $i = 1 To StringLen($sText)
        Local $sChar = StringMid($sText, $i, 1)
        If $sChar = @CR Then
            ContinueLoop
        EndIf
        If $sChar = @LF Then
            If $iLineWidth > $iWidth Then
                $iWidth = $iLineWidth
            EndIf
            $iLineWidth = 0
            ContinueLoop
        EndIf

        Local $iGlyph = Render_FindBitmapFontGlyphIndex($sChar)
        If $iGlyph < 0 Then
            $iLineWidth += (3 + $iLetterSpacing) * $iScale
        Else
            $iLineWidth += (($g_aBitmapFontGlyphs[$iGlyph][4] - 1) + $iLetterSpacing) * $iScale
        EndIf
    Next

    If $iLineWidth > $iWidth Then
        $iWidth = $iLineWidth
    EndIf
    Return $iWidth
EndFunc

Func Render_GetStudentFirstName($iStudent)
    Local $aParts = StringSplit(StringStripWS($g_aStudents[$iStudent][$STUDENT_NAME], 3), " ", 2)
    If UBound($aParts) > 0 Then
        Return $aParts[0]
    EndIf
    Return $g_aStudents[$iStudent][$STUDENT_NAME]
EndFunc

Func Render_DrawStudentOverlaySprite($iStudent, $iX, $iY)
    Render_DrawStudentOverlaySpriteToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent, $iX, $iY)
EndFunc

Func Render_DrawStudentOverlaySpriteToGraphics($hGraphics, $iStudent, $iX, $iY)
    Local $iDrawX = $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
    Local $iDrawY = $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Local $iCompositeWidth = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
    Local $iMirrorTranslateX = ($iDrawX * 2) + $iCompositeWidth

    _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_LEGS, 0, 0, 8, 5, $iX + Render_ScaledSize(2), $iY + Render_ScaledSize(15))
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_TORSO, 0, 0, 10, 5, $iX + Render_ScaledSize(1), $iY + Render_ScaledSize(10))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iStudent][1], $g_aStudentTintWidths[$iStudent][1], $g_aStudentTintHeights[$iStudent][1], $iX + Render_ScaledOffset(0), $iY + Render_ScaledOffset(9))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iStudent][0], $g_aStudentTintWidths[$iStudent][0], $g_aStudentTintHeights[$iStudent][0], $iX + Render_ScaledSize(1), $iY + Render_ScaledSize(15))

    Student_DrawCompositeUpperToGraphics($hGraphics, $iStudent, $iX, $iY, 4)
    _GDIPlus_GraphicsResetTransform($hGraphics)
EndFunc

Func Render_DrawHoverGauge($iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
    Return Render_DrawHoverGaugeToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
EndFunc

Func Render_DrawHoverGaugeToGraphics($hGraphics, $iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
    Local $aIconWidths[3] = [14, 12, 14]
    Local $iSrcX = 0
    Local $iIconWidth = 0
    Local $iIconHeight = 0

    If $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iIconHeight = Render_GetAssetHeight($ASSET_LIFE_ENNUI_BIG)
        If $iIconFrame < 0 Or $iIconFrame >= UBound($aIconWidths) Then
            $iIconFrame = 0
        EndIf
        For $i = 0 To $iIconFrame - 1
            $iSrcX += $aIconWidths[$i]
        Next
        $iIconWidth = $aIconWidths[$iIconFrame]
    Else
        Return $iX
    EndIf
    If $iValue < 0 Then
        $iValue = 0
    EndIf

    For $i = 0 To $iValue - 1
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], _
                $iSrcX, 0, $iIconWidth, $iIconHeight, _
                $iX + ($i * $iIconWidth), $iY, $iIconWidth, $iIconHeight)
    Next

    Return $iX + ($iValue * $iIconWidth)
EndFunc

Func Render_DrawMouseHint($iX, $iY, $bRightClick)
    Render_DrawMouseHintToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX, $iY, $bRightClick)
EndFunc

Func Render_DrawMouseHintToGraphics($hGraphics, $iX, $iY, $bRightClick)
    If $g_aAssets[$ASSET_MOUSE] = 0 Then
        Return
    EndIf

    Static $hMouseAnimTimer = 0
    Local $aFrames[4]
    If $hMouseAnimTimer = 0 Then
        $hMouseAnimTimer = TimerInit()
    EndIf

    If $bRightClick Then
        $aFrames[0] = 0
        $aFrames[1] = 1
        $aFrames[2] = 2
        $aFrames[3] = 1
    Else
        $aFrames[0] = 0
        $aFrames[1] = 3
        $aFrames[2] = 4
        $aFrames[3] = 3
    EndIf

    Local $iFrameWidth = Int(Render_GetAssetWidth($ASSET_MOUSE) / 5)
    Local $iFrameHeight = Render_GetAssetHeight($ASSET_MOUSE)
    Local $iFrameIndex = $aFrames[Mod(Int(TimerDiff($hMouseAnimTimer) / 120), 4)]

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_MOUSE], _
            $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, _
            $iX, $iY, $iFrameWidth, $iFrameHeight)
EndFunc

Func Render_DrawStudentFallbackPresent($iIndex, $iDstX, $iDstY)
    Local $aAccent[8] = [0xFF5E9CF5, 0xFFF28C42, 0xFFE95C89, 0xFF7DDB7A, 0xFFC968F4, 0xFFF0D14A, 0xFF55D0D6, 0xFFE06A5F]
    Local $hBrushBody = Render_CreateSolidBrush(0xFF8D5A3A)
    Local $hBrushHead = Render_CreateSolidBrush(0xFFD9A57D)
    Local $hBrushAccent = Render_CreateSolidBrush($aAccent[Mod($g_aStudents[$iIndex][$STUDENT_SPRITE_ID], 8)])

    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 3, $iDstY + 8, 6, 10, $hBrushBody)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 4, $iDstY + 18, 1, 4, $hBrushBody)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 7, $iDstY + 18, 1, 4, $hBrushBody)
    _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 2, $iDstY + 1, 8, 8, $hBrushHead)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 2, $iDstY + 10, 8, 2, $hBrushAccent)

    _GDIPlus_BrushDispose($hBrushAccent)
    _GDIPlus_BrushDispose($hBrushHead)
    _GDIPlus_BrushDispose($hBrushBody)
EndFunc

Func Render_DrawAssetWorld($iAsset, $iWorldX, $iWorldY)
    Render_DrawAssetWorldToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iAsset, $iWorldX, $iWorldY)
EndFunc

Func Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY, $iMargin = 8)
    If $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iAssetWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iAssetHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
    Local $iLeft = -Render_ScaledSize($iMargin)
    Local $iTop = -Render_ScaledSize($iMargin)
    Local $iRight = $g_tEngine[$ENGINE_LOGICAL_WIDTH] + Render_ScaledSize($iMargin)
    Local $iBottom = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] + Render_ScaledSize($iMargin)

    If $iScreenX + $iAssetWidth < $iLeft Then
        Return False
    EndIf
    If $iScreenY + $iAssetHeight < $iTop Then
        Return False
    EndIf
    If $iScreenX > $iRight Then
        Return False
    EndIf
    If $iScreenY > $iBottom Then
        Return False
    EndIf

    Return True
EndFunc

Func Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Render_DrawAssetScreenToGraphics($hGraphics, $iAsset, $iScreenX, $iScreenY, $WORLD_RENDER_SCALE)
EndFunc

Func Render_DrawAssetScreen($iAsset, $iX, $iY, $nZoom = 1)
    Render_DrawAssetScreenToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iAsset, $iX, $iY, $nZoom)
EndFunc

Func Render_DrawAssetScreenToGraphics($hGraphics, $iAsset, $iX, $iY, $nZoom = 1)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iWidth = Render_GetAssetWidth($iAsset)
    Local $iHeight = Render_GetAssetHeight($iAsset)
    Local $iDrawWidth = Int($iWidth * $nZoom)
    Local $iDrawHeight = Int($iHeight * $nZoom)

    If $iDrawWidth < 1 Then
        $iDrawWidth = 1
    EndIf
    If $iDrawHeight < 1 Then
        $iDrawHeight = 1
    EndIf

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX, $iY, $iDrawWidth, $iDrawHeight)
EndFunc

Func Render_GetAssetWidth($iAsset)
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    If $g_aAssetWidths[$iAsset] <= 0 Then
        $g_aAssetWidths[$iAsset] = _GDIPlus_ImageGetWidth($g_aAssets[$iAsset])
    EndIf

    Return $g_aAssetWidths[$iAsset]
EndFunc

Func Render_GetAssetHeight($iAsset)
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    If $g_aAssetHeights[$iAsset] <= 0 Then
        $g_aAssetHeights[$iAsset] = _GDIPlus_ImageGetHeight($g_aAssets[$iAsset])
    EndIf

    Return $g_aAssetHeights[$iAsset]
EndFunc

Func Render_CreateSolidBrush($iColor)
    Return _GDIPlus_BrushCreateSolid($iColor)
EndFunc

Func Render_DarkenRgb($iRgb, $fFactor)
    If $fFactor < 0 Then
        $fFactor = 0
    ElseIf $fFactor > 1 Then
        $fFactor = 1
    EndIf

    Local $iR = BitAND(BitShift($iRgb, 16), 0xFF)
    Local $iG = BitAND(BitShift($iRgb, 8), 0xFF)
    Local $iB = BitAND($iRgb, 0xFF)

    $iR = Int($iR * $fFactor)
    $iG = Int($iG * $fFactor)
    $iB = Int($iB * $fFactor)

    Return BitOR(BitShift($iR, -16), BitShift($iG, -8), $iB)
EndFunc

Func Game_ProjectPath($sRelativePath)
    Return @ScriptDir & "\..\\" & StringReplace($sRelativePath, "/", "\")
EndFunc

Func Render_WorldToScreenX($iWorldX)
    Return ($iWorldX - Render_GetSnappedCameraX()) * $WORLD_RENDER_SCALE
EndFunc

Func Render_WorldToScreenY($iWorldY)
    Return ($iWorldY - Render_GetSnappedCameraY()) * $WORLD_RENDER_SCALE
EndFunc

Func Render_ScreenToWorldX($iScreenX)
    Return Int(($iScreenX / $WORLD_RENDER_SCALE) + Render_GetSnappedCameraX() + 0.5)
EndFunc

Func Render_ScreenToWorldY($iScreenY)
    Return Int(($iScreenY / $WORLD_RENDER_SCALE) + Render_GetSnappedCameraY() + 0.5)
EndFunc

Func Render_GetSnappedCameraX()
    Return Int($g_tCamera[$CAMERA_X] + 0.5)
EndFunc

Func Render_GetSnappedCameraY()
    Return Int($g_tCamera[$CAMERA_Y] + 0.5)
EndFunc

Func Render_ScaledSize($iValue)
    Local $iScaled = Int($iValue * $WORLD_RENDER_SCALE)
    If $iScaled < 1 Then
        Return 1
    EndIf
    Return $iScaled
EndFunc

Func Render_ScaledOffset($iValue)
    Return Int($iValue * $WORLD_RENDER_SCALE)
EndFunc

Func Render_HudScaledOffset($iValue)
    Return Int($iValue * $HUD_LOGICAL_SCALE)
EndFunc

Func Render_HudScaled($iValue)
    Local $iScaled = Int($iValue * $HUD_LOGICAL_SCALE)
    If $iScaled < 1 Then
        Return 1
    EndIf
    Return $iScaled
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

Func Game_SyncFrame($hFrameTimer)
    Local $iElapsed = TimerDiff($hFrameTimer)
    Local $iSleep = Floor($GAME_FRAME_MS - $iElapsed)

    If $iSleep > 0 Then
        _HighPrecisionSleep($iSleep*1000, $hDll)
    EndIf
EndFunc

Func Save_Init()
    Local $iStartup = _SQLite_Startup("", False, 1)
    If $iStartup <> $SQLITE_OK Then
        Return
    EndIf

	$g_hSaveDb = _SQLite_Open($SAVE_DB_PATH)
    If @error Then
        $g_hSaveDb = 0
        _SQLite_Shutdown()
        Return
    EndIf

    Save_EnsureSchema()
EndFunc

Func Save_Shutdown()
    If $g_hSaveDb <> 0 Then
        _SQLite_Close($g_hSaveDb)
        $g_hSaveDb = 0
    EndIf
    _SQLite_Shutdown()
EndFunc

Func Save_EnsureSchema()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS teacher (" & _
            "slot INTEGER PRIMARY KEY, " & _
            "level INTEGER NOT NULL, " & _
            "skill_count INTEGER NOT NULL, " & _
            "hp INTEGER NOT NULL, " & _
            "hp_max INTEGER NOT NULL, " & _
            "drink_type INTEGER NOT NULL DEFAULT 0, " & _
            "prof_glow_active INTEGER NOT NULL DEFAULT 0, " & _
            "pill_count INTEGER NOT NULL DEFAULT 0, " & _
            "swap_action_cooldown INTEGER NOT NULL DEFAULT 0, " & _
            "turn_elapsed INTEGER NOT NULL, " & _
            "turn_max INTEGER NOT NULL, " & _
            "prof_x REAL NOT NULL, " & _
            "prof_y REAL NOT NULL, " & _
            "item_heal INTEGER NOT NULL, " & _
            "item_eponge INTEGER NOT NULL, " & _
            "item_twinoide INTEGER NOT NULL, " & _
            "skill_unlocks TEXT NOT NULL, " & _
            "skill_hand TEXT NOT NULL DEFAULT '-1,-1,-1', " & _
            "collectibles TEXT NOT NULL, " & _
            "staff_room_deadline TEXT NOT NULL DEFAULT '')")
    Save_EnsureTeacherPillCountColumn()
    Save_EnsureTeacherSwapCooldownColumn()
    Save_EnsureTeacherDrinkTypeColumn()
    Save_EnsureTeacherStaffRoomDeadlineColumn()

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS classroom_tables (" & _
            "save_index INTEGER PRIMARY KEY, " & _
            "row_idx INTEGER NOT NULL, " & _
            "col_idx INTEGER NOT NULL, " & _
            "occupant INTEGER NOT NULL)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS classroom_students (" & _
            "save_index INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "character TEXT NOT NULL, " & _
            "skill TEXT NOT NULL, " & _
            "skill_desc TEXT NOT NULL, " & _
            "grade INTEGER NOT NULL DEFAULT 10, " & _
            "hp INTEGER NOT NULL, " & _
            "hp_max INTEGER NOT NULL, " & _
            "boredom INTEGER NOT NULL, " & _
            "boredom_max INTEGER NOT NULL, " & _
            "effects TEXT NOT NULL DEFAULT '', " & _
            "row_idx INTEGER NOT NULL, " & _
            "col_idx INTEGER NOT NULL, " & _
            "seated INTEGER NOT NULL, " & _
            "sprite_id INTEGER NOT NULL, " & _
            "sex INTEGER NOT NULL, " & _
            "head_id INTEGER NOT NULL, " & _
            "bottom_id INTEGER NOT NULL, " & _
            "hair_id INTEGER NOT NULL, " & _
            "top_id INTEGER NOT NULL, " & _
            "mouth_idle_id INTEGER NOT NULL, " & _
            "eyes_id INTEGER NOT NULL, " & _
            "bottom_tint INTEGER NOT NULL, " & _
            "hair_tint INTEGER NOT NULL, " & _
            "top_tint INTEGER NOT NULL)")
    Save_EnsureClassroomStudentEffectsColumn()
EndFunc

Func Save_EnsureTeacherStaffRoomDeadlineColumn()
    Local $hQuery = 0
    Local $aRow
    Local $bHasColumn = False

    If $g_hSaveDb = 0 Then
        Return
    EndIf

    If _SQLite_Query($g_hSaveDb, "PRAGMA table_info(teacher)", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        If UBound($aRow) > 1 And StringLower(String($aRow[1])) = "staff_room_deadline" Then
            $bHasColumn = True
            ExitLoop
        EndIf
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If Not $bHasColumn Then
        _SQLite_Exec($g_hSaveDb, "ALTER TABLE teacher ADD COLUMN staff_room_deadline TEXT NOT NULL DEFAULT ''")
    EndIf
EndFunc

Func Save_EnsureTeacherDrinkTypeColumn()
    Local $hQuery = 0
    Local $aRow
    Local $bHasColumn = False

    If $g_hSaveDb = 0 Then
        Return
    EndIf

    If _SQLite_Query($g_hSaveDb, "PRAGMA table_info(teacher)", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        If UBound($aRow) > 1 And StringLower(String($aRow[1])) = "drink_type" Then
            $bHasColumn = True
            ExitLoop
        EndIf
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If Not $bHasColumn Then
        _SQLite_Exec($g_hSaveDb, "ALTER TABLE teacher ADD COLUMN drink_type INTEGER NOT NULL DEFAULT 0")
    EndIf
EndFunc

Func Save_EnsureTeacherPillCountColumn()
    Local $hQuery = 0
    Local $aRow
    Local $bHasColumn = False

    If $g_hSaveDb = 0 Then
        Return
    EndIf

    If _SQLite_Query($g_hSaveDb, "PRAGMA table_info(teacher)", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        If UBound($aRow) > 1 And StringLower(String($aRow[1])) = "pill_count" Then
            $bHasColumn = True
            ExitLoop
        EndIf
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If Not $bHasColumn Then
        _SQLite_Exec($g_hSaveDb, "ALTER TABLE teacher ADD COLUMN pill_count INTEGER NOT NULL DEFAULT 0")
    EndIf
EndFunc

Func Save_EnsureTeacherSwapCooldownColumn()
    Local $hQuery = 0
    Local $aRow
    Local $bHasColumn = False

    If $g_hSaveDb = 0 Then
        Return
    EndIf

    If _SQLite_Query($g_hSaveDb, "PRAGMA table_info(teacher)", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        If UBound($aRow) > 1 And StringLower(String($aRow[1])) = "swap_action_cooldown" Then
            $bHasColumn = True
            ExitLoop
        EndIf
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If Not $bHasColumn Then
        _SQLite_Exec($g_hSaveDb, "ALTER TABLE teacher ADD COLUMN swap_action_cooldown INTEGER NOT NULL DEFAULT 0")
    EndIf
EndFunc

Func Save_EnsureClassroomStudentEffectsColumn()
    Local $hQuery = 0
    Local $aRow
    Local $bHasColumn = False

    If $g_hSaveDb = 0 Then
        Return
    EndIf

    If _SQLite_Query($g_hSaveDb, "PRAGMA table_info(classroom_students)", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        If UBound($aRow) > 1 And StringLower(String($aRow[1])) = "effects" Then
            $bHasColumn = True
            ExitLoop
        EndIf
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If Not $bHasColumn Then
        _SQLite_Exec($g_hSaveDb, "ALTER TABLE classroom_students ADD COLUMN effects TEXT NOT NULL DEFAULT ''")
    EndIf
EndFunc

Func Save_LoadGame()
    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $bHasTeacher = Save_LoadTeacherState()
    Local $bHasClassroom = Save_LoadClassroomState()

    If $bHasClassroom Then
        Student_BuildTintLayers()
    EndIf

    Return ($bHasTeacher And $bHasClassroom)
EndFunc

Func Save_LoadTeacherState()
    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT level, skill_count, hp, hp_max, drink_type, prof_glow_active, pill_count, swap_action_cooldown, turn_elapsed, turn_max, prof_x, prof_y, item_heal, item_eponge, item_twinoide, skill_unlocks, skill_hand, collectibles, staff_room_deadline FROM teacher WHERE slot = 1", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_LEVEL] = Number($aRow[0])
    $g_tScene[$SCENE_PROF_SKILL_COUNT] = Number($aRow[1])
    $g_tScene[$SCENE_PROF_HP] = Number($aRow[2])
    $g_tScene[$SCENE_PROF_HP_MAX] = Number($aRow[3])
    $g_tScene[$SCENE_PROF_DRINK_TYPE] = Int(Number($aRow[4]))
    $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = (Number($aRow[5]) <> 0)
    $g_tScene[$SCENE_PROF_PILL_COUNT] = Number($aRow[6])
    $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] = Number($aRow[7])
    $g_tScene[$SCENE_TURN_ELAPSED] = Number($aRow[8])
    $g_tScene[$SCENE_TURN_MAX] = Number($aRow[9])
    If $g_tScene[$SCENE_TURN_ELAPSED] < 0 Then
        $g_tScene[$SCENE_TURN_ELAPSED] = 0
    ElseIf $g_tScene[$SCENE_TURN_ELAPSED] > $g_tScene[$SCENE_TURN_MAX] Then
        $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
    EndIf
    $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_iSchoolTurnMaxBeforeStaffRoom = $g_tScene[$SCENE_TURN_MAX]
    $g_tScene[$SCENE_PROF_X] = Number($aRow[10])
    $g_tScene[$SCENE_PROF_Y] = Number($aRow[11])
    $g_tScene[$SCENE_PROF_DRINK_COUNT] = Number($aRow[12])
    $g_tScene[$SCENE_PROF_SPONGE_COUNT] = Number($aRow[13])
    $g_tScene[$SCENE_PROF_PILL_COUNT] = Number($aRow[14])
    Save_ParseIntList($aRow[15], $g_aProfSkillUnlocked, 7, 0)
    Save_ParseIntList($aRow[16], $g_aProfTurnSkills, 3, -1)
    Save_ParseIntList($aRow[17], $g_aProfCollectibles, 8, 0)
    $g_sStaffRoomDeadline = String($aRow[18])
    $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
    If $g_aProfSkillUnlocked[0] = 0 And $g_aProfSkillUnlocked[1] = 0 And $g_aProfSkillUnlocked[2] = 0 And $g_aProfSkillUnlocked[3] = 0 And $g_aProfSkillUnlocked[4] = 0 And $g_aProfSkillUnlocked[5] = 0 And $g_aProfSkillUnlocked[6] = 0 Then
        Skills_ResetUnlockedDefaults()
    EndIf
    If $g_aProfTurnSkills[0] < 0 And $g_aProfTurnSkills[1] < 0 And $g_aProfTurnSkills[2] < 0 Then
        Skills_RollTurnHand()
    EndIf

    Return True
EndFunc

Func Save_LoadClassroomState()
    Local $hQuery = 0
    Local $aRow
    Local $iFetch = 0
    Local $iCount = 0

    Scene_InvalidateTableLayoutCache()

    If _SQLite_Query($g_hSaveDb, "SELECT row_idx, col_idx, occupant FROM classroom_tables ORDER BY save_index", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    ReDim $g_aTables[0][$TABLE_MAX]
    While True
        $iFetch = _SQLite_FetchData($hQuery, $aRow)
        If $iFetch <> $SQLITE_OK Then
            ExitLoop
        EndIf

        ReDim $g_aTables[$iCount + 1][$TABLE_MAX]
        $g_aTables[$iCount][$TABLE_ROW] = Number($aRow[$TABLE_ROW])
        $g_aTables[$iCount][$TABLE_COL] = Number($aRow[$TABLE_COL])
        $g_aTables[$iCount][$TABLE_OCCUPANT] = Number($aRow[$TABLE_OCCUPANT])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If $iCount = 0 Then
        ReDim $g_aTables[0][$TABLE_MAX]
        Return False
    EndIf

    If _SQLite_Query($g_hSaveDb, "SELECT name, character, skill, skill_desc, grade, hp, hp_max, boredom, boredom_max, effects, row_idx, col_idx, seated, sprite_id, sex, head_id, bottom_id, hair_id, top_id, mouth_idle_id, eyes_id, bottom_tint, hair_tint, top_tint FROM classroom_students ORDER BY save_index", $hQuery) <> $SQLITE_OK Then
        ReDim $g_aStudents[0][$STUDENT_MAX]
        Return False
    EndIf

    ReDim $g_aStudents[0][$STUDENT_MAX]
    $iCount = 0
    While True
        $iFetch = _SQLite_FetchData($hQuery, $aRow)
        If $iFetch <> $SQLITE_OK Then
            ExitLoop
        EndIf

        ReDim $g_aStudents[$iCount + 1][$STUDENT_MAX]
        $g_aStudents[$iCount][$STUDENT_NAME] = $aRow[$STUDENT_NAME]
        $g_aStudents[$iCount][$STUDENT_CHARACTER] = $aRow[$STUDENT_CHARACTER]
        $g_aStudents[$iCount][$STUDENT_SKILL] = $aRow[$STUDENT_SKILL]
        $g_aStudents[$iCount][$STUDENT_SKILL_DESC] = $aRow[$STUDENT_SKILL_DESC]
        $g_aStudents[$iCount][$STUDENT_GRADE] = Number($aRow[$STUDENT_GRADE])
        $g_aStudents[$iCount][$STUDENT_HP] = Number($aRow[$STUDENT_HP])
        $g_aStudents[$iCount][$STUDENT_HP_MAX] = Number($aRow[$STUDENT_HP_MAX])
        $g_aStudents[$iCount][$STUDENT_BOREDOM] = Number($aRow[$STUDENT_BOREDOM])
        $g_aStudents[$iCount][$STUDENT_BOREDOM_MAX] = Number($aRow[$STUDENT_BOREDOM_MAX])
        $g_aStudents[$iCount][$STUDENT_EFFECTS] = String($aRow[$STUDENT_EFFECTS])
        $g_aStudents[$iCount][$STUDENT_ROW] = Number($aRow[$STUDENT_ROW])
        $g_aStudents[$iCount][$STUDENT_COL] = Number($aRow[$STUDENT_COL])
        $g_aStudents[$iCount][$STUDENT_SEATED] = Number($aRow[$STUDENT_SEATED])
        $g_aStudents[$iCount][$STUDENT_SPRITE_ID] = Number($aRow[$STUDENT_SPRITE_ID])
        $g_aStudents[$iCount][$STUDENT_SEX] = Number($aRow[$STUDENT_SEX])
        $g_aStudents[$iCount][$STUDENT_HEAD_ID] = Number($aRow[$STUDENT_HEAD_ID])
        $g_aStudents[$iCount][$STUDENT_BOTTOM_ID] = Number($aRow[$STUDENT_BOTTOM_ID])
        $g_aStudents[$iCount][$STUDENT_HAIR_ID] = Number($aRow[$STUDENT_HAIR_ID])
        $g_aStudents[$iCount][$STUDENT_TOP_ID] = Number($aRow[$STUDENT_TOP_ID])
        $g_aStudents[$iCount][$STUDENT_MOUTH_IDLE_ID] = Number($aRow[$STUDENT_MOUTH_IDLE_ID])
        $g_aStudents[$iCount][$STUDENT_EYES_ID] = Number($aRow[$STUDENT_EYES_ID])
        $g_aStudents[$iCount][$STUDENT_BOTTOM_TINT] = Number($aRow[$STUDENT_BOTTOM_TINT])
        $g_aStudents[$iCount][$STUDENT_HAIR_TINT] = Number($aRow[$STUDENT_HAIR_TINT])
        $g_aStudents[$iCount][$STUDENT_TOP_TINT] = Number($aRow[$STUDENT_TOP_TINT])
        Scene_ApplyStudentSeatWorldPosition($iCount)
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    Return ($iCount > 0)
EndFunc

Func Save_SaveGame()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Save_SaveTeacherState()
    Save_SaveClassroomState()
EndFunc

Func Save_SaveTeacherState()
    Local $sSkillUnlocks = Save_JoinIntList($g_aProfSkillUnlocked)
    Local $sSkillHand = Save_JoinIntList($g_aProfTurnSkills)
    Local $sCollectibles = Save_JoinIntList($g_aProfCollectibles)
    Local $iTurnElapsedToSave = $g_tScene[$SCENE_TURN_ELAPSED]
    Local $iTurnMaxToSave = $g_tScene[$SCENE_TURN_MAX]
    If Scene_IsStaffRoom() Then
        If $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
            $iTurnElapsedToSave = $g_iSchoolTurnElapsedBeforeStaffRoom
        EndIf
        If $g_iSchoolTurnMaxBeforeStaffRoom > 0 Then
            $iTurnMaxToSave = $g_iSchoolTurnMaxBeforeStaffRoom
        EndIf
    EndIf
    Local $sSQL = "REPLACE INTO teacher (slot, level, skill_count, hp, hp_max, drink_type, prof_glow_active, pill_count, swap_action_cooldown, turn_elapsed, turn_max, prof_x, prof_y, item_heal, item_eponge, item_twinoide, skill_unlocks, skill_hand, collectibles, staff_room_deadline) VALUES (" & _
            "1, " & Int($g_tScene[$SCENE_PROF_LEVEL]) & ", " & Int($g_tScene[$SCENE_PROF_SKILL_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_HP]) & ", " & Int($g_tScene[$SCENE_PROF_HP_MAX]) & ", " & Int(Teacher_GetDrinkType()) & ", " & Int($g_tScene[$SCENE_PROF_GLOW_ACTIVE] <> 0) & ", " & Int($g_tScene[$SCENE_PROF_PILL_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_SWAP_COOLDOWN]) & ", " & _
            Int($iTurnElapsedToSave) & ", " & Int($iTurnMaxToSave) & ", " & $g_tScene[$SCENE_PROF_X] & ", " & $g_tScene[$SCENE_PROF_Y] & ", " & _
            Int($g_tScene[$SCENE_PROF_DRINK_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_SPONGE_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_PILL_COUNT]) & ", " & Save_Quote($sSkillUnlocks) & ", " & Save_Quote($sSkillHand) & ", " & Save_Quote($sCollectibles) & ", " & Save_Quote($g_sStaffRoomDeadline) & ")"
    _SQLite_Exec($g_hSaveDb, $sSQL)
EndFunc

Func Save_SaveClassroomState()
    _SQLite_Exec($g_hSaveDb, "DELETE FROM classroom_tables")
    _SQLite_Exec($g_hSaveDb, "DELETE FROM classroom_students")

    For $i = 0 To UBound($g_aTables) - 1
        _SQLite_Exec($g_hSaveDb, "INSERT INTO classroom_tables (save_index, row_idx, col_idx, occupant) VALUES (" & _
                $i & ", " & Int($g_aTables[$i][$TABLE_ROW]) & ", " & Int($g_aTables[$i][$TABLE_COL]) & ", " & Int($g_aTables[$i][$TABLE_OCCUPANT]) & ")")
    Next

    For $i = 0 To UBound($g_aStudents) - 1
        _SQLite_Exec($g_hSaveDb, "INSERT INTO classroom_students (save_index, name, character, skill, skill_desc, grade, hp, hp_max, boredom, boredom_max, effects, row_idx, col_idx, seated, sprite_id, sex, head_id, bottom_id, hair_id, top_id, mouth_idle_id, eyes_id, bottom_tint, hair_tint, top_tint) VALUES (" & _
                $i & ", " & Save_Quote($g_aStudents[$i][$STUDENT_NAME]) & ", " & Save_Quote($g_aStudents[$i][$STUDENT_CHARACTER]) & ", " & Save_Quote($g_aStudents[$i][$STUDENT_SKILL]) & ", " & Save_Quote($g_aStudents[$i][$STUDENT_SKILL_DESC]) & ", " & _
                Number($g_aStudents[$i][$STUDENT_GRADE]) & ", " & Int($g_aStudents[$i][$STUDENT_HP]) & ", " & Int($g_aStudents[$i][$STUDENT_HP_MAX]) & ", " & Int($g_aStudents[$i][$STUDENT_BOREDOM]) & ", " & Int($g_aStudents[$i][$STUDENT_BOREDOM_MAX]) & ", " & _
                Save_Quote($g_aStudents[$i][$STUDENT_EFFECTS]) & ", " & Int($g_aStudents[$i][$STUDENT_ROW]) & ", " & Int($g_aStudents[$i][$STUDENT_COL]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_SEATED]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_SPRITE_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_SEX]) & ", " & Int($g_aStudents[$i][$STUDENT_HEAD_ID]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_BOTTOM_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_HAIR_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_TOP_ID]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_MOUTH_IDLE_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_EYES_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_BOTTOM_TINT]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_HAIR_TINT]) & ", " & Int($g_aStudents[$i][$STUDENT_TOP_TINT]) & ")")
    Next
EndFunc

Func Save_Quote($vValue)
    Return "'" & StringReplace(String($vValue), "'", "''") & "'"
EndFunc

Func Save_JoinIntList(ByRef $aValues)
    Local $sValue = ""
    For $i = 0 To UBound($aValues) - 1
        If $i > 0 Then
            $sValue &= ","
        EndIf
        $sValue &= Int($aValues[$i])
    Next
    Return $sValue
EndFunc

Func Save_ParseIntList($sValue, ByRef $aTarget, $iExpectedCount, $iDefaultValue = 0)
    ReDim $aTarget[$iExpectedCount]
    For $i = 0 To $iExpectedCount - 1
        $aTarget[$i] = $iDefaultValue
    Next

    Local $aParts = StringSplit($sValue, ",", 2)
    For $i = 0 To UBound($aParts) - 1
        If $i >= UBound($aTarget) Then
            ExitLoop
        EndIf
        $aTarget[$i] = Number($aParts[$i])
    Next
EndFunc

Func Game_Shutdown()
    Save_SaveGame()
    Save_Shutdown()
    Student_DisposeTintLayers()
    Student_DisposeCompositeCache()
    Student_DisposeBarsCache()
    Render_DisposeHudCache()
    Render_DisposeHoverCardCache()
    Render_DisposeDetailOverlayCache()
    Render_DisposeHudEffectCaches()
    Render_DisposeTeacherGlowCache()
    Render_DisposeRoomPlanOtherCorridor1Cache()
    Render_DisposeRoomPlanOtherBackCache()
    Render_DisposeRoomPlanOtherCorridor2Cache()
    Render_DisposeRoomPlanRoom1Cache()
    Render_DisposeRoomPlanRoom2Cache()
    Render_DisposeRoomPlanRoom3Cache()
    Render_DisposeRoomPlanRoom4Cache()
    Render_DisposeRoomPlanOutsideCache()
    Render_DisposeActiveRoomMaskedWallCache()
    Render_DisposeStaffRoomChronoTextCache()
    Render_ReleaseAlphaProc()
    Render_ReleaseGlowApplyProc()
    Render_ReleaseMemsetProc()
    Render_ReleaseBitmapTintProc()
    Render_ReleaseBitmapGrayscaleProc()
    Render_DisposeBitmapFont()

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

Func _HighPrecisionSleep($iMicroSeconds,$hDll=False)
    Local $hStruct, $bLoaded
    If Not $hDll Then
        $hDll=DllOpen("ntdll.dll")
        $bLoaded=True
    EndIf
    $hStruct=DllStructCreate("int64 time;")
    DllStructSetData($hStruct,"time",-1*($iMicroSeconds*10))
    DllCall($hDll,"dword","ZwDelayExecution","int",0,"ptr",DllStructGetPtr($hStruct))
    If $bLoaded Then DllClose($hDll)
EndFunc

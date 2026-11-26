; Runner UNIQUE de tous les tests automatises (issue #515).
; Lance toute la suite sans demarrer le jeu :
;   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tests\run_all.au3
; (ou double-clic, ou tests\run_tests.bat).
; Resultats : console + tests\last_results.txt. Code de sortie : 0 si tout passe,
; sinon le nombre d'echecs. Pour ajouter une suite : creer tests\test_xxx.au3
; avec une Func Test_Xxx(), l'#include ici, et l'appeler ci-dessous.
; Les suites adossees a la base de sauvegarde partagent une base temporaire
; seedee une seule fois (cf. tests\_db.au3).

#include "_assert.au3"
#include "_db.au3"
#include "test_game_paths.au3"
#include "test_version.au3"
#include "test_log.au3"
#include "test_launcher.au3"
#include "test_launcher_texts.au3"
#include "test_bug_report.au3"
#include "test_localization.au3"
#include "test_l10n_usage.au3"
#include "test_languages.au3"
#include "test_save_serialize.au3"
#include "test_hittest.au3"
#include "test_skill_hop_curve.au3"
#include "test_skill_score_units.au3"
#include "test_skill_score_registry.au3"
#include "test_corner_spot.au3"
#include "test_nav_grid.au3"
#include "test_nav_mover.au3"
#include "test_nav_class.au3"
#include "test_scene_move_rules.au3"
#include "test_livreur_rules.au3"
#include "test_walk_cadence.au3"
#include "test_walk_fx_rules.au3"
#include "test_helper_rules.au3"
#include "test_helper_offer_rules.au3"
#include "test_budget_rules.au3"
#include "test_street_rules.au3"
#include "test_tap_scatter.au3"
#include "test_bubble_rules.au3"
#include "test_window_layout_rules.au3"
#include "test_student_info_rules.au3"
#include "test_bubble_style_rules.au3"
#include "test_super_text_wrap_rules.au3"
#include "test_token_text_rules.au3"
#include "test_text_fit_rules.au3"
#include "test_game_tip_rules.au3"
#include "test_zlib_inflate.au3"
#include "test_james_clips.au3"
#include "test_sfx_variants.au3"
#include "test_offclass_scenes.au3"
#include "test_sfx_schedule.au3"
#include "test_game_mouse.au3"
#include "test_skill_anim_registry.au3"
#include "test_student_anim_timeline.au3"
#include "test_student_attack_registry.au3"
#include "test_game_feedback.au3"
#include "test_hourglass.au3"
#include "test_bonus_student.au3"
#include "test_tutorial_rules.au3"
#include "test_tutorial_replay.au3"
#include "test_student_look.au3"
#include "test_scene_score.au3"
#include "test_home_medic.au3"
#include "test_rest_chrono.au3"
#include "test_decor_anims.au3"
#include "test_off_class_ambience.au3"
#include "test_quality_rules.au3"
#include "test_teacher_speech.au3"
#include "test_teacher_tired.au3"
#include "test_light_rules.au3"
#include "test_scene_fade_rules.au3"
#include "test_orb_confine.au3"
#include "test_state_fx_timing.au3"
#include "test_street_actors.au3"
#include "test_boredom_share.au3"
#include "test_state_clean_rules.au3"
#include "test_course_assistant_rules.au3"
#include "test_student_attack_rules.au3"
#include "test_collection_item_weights.au3"
#include "test_xmas_gift_rules.au3"
#include "test_xmas_boost_rules.au3"
#include "test_xmas_hats.au3"
#include "test_home_custom_rules.au3"
#include "test_ranking_rules.au3"
#include "test_xp_bar_fx_rules.au3"
#include "test_celebration_rules.au3"
#include "test_career_stats.au3"
#include "test_forum_rules.au3"
#include "test_screen_nav_rules.au3"
#include "test_gamepad_rules.au3"
#include "test_controls_help_rules.au3"
#include "test_photo_mode_rules.au3"
#include "test_music_rules.au3"
#include "test_bestiary_rules.au3"
#include "test_hit_rules.au3"
#include "test_arrival_rules.au3"
#include "test_camera_rules.au3"
#include "test_pet_skill_rules.au3"
#include "test_neighborhood.au3"
#include "test_student_turn_rules.au3"
#include "test_student_visibility_rules.au3"
#include "test_student_cry_rules.au3"
#include "test_paper_plane_rules.au3"
#include "test_hand_draw_rules.au3"
#include "test_question_answer_rules.au3"
#include "test_question_answer_rules.au3"
#include "test_state_decay_rules.au3"
#include "test_state_links.au3"
#include "test_sequenced_queue.au3"
#include "test_sequenced_effect_rows.au3"
#include "test_etat_index.au3"
#include "test_walk_index.au3"
#include "test_student_glow_gate.au3"
#include "test_student_glow_stale.au3"
#include "test_student_seated_box.au3"
#include "test_static_scene_clear.au3"
#include "test_alpha_bake.au3"
#include "test_perf_profiler.au3"
#include "test_popup_anim.au3"
#include "test_wav_header.au3"
#include "test_sfx_voices.au3"
#include "test_gfx_dark_layer.au3"
#include "test_gfx_composite_rules.au3"
#include "test_mission_xp.au3"
#include "test_mission_courses.au3"
#include "test_life_bar_rules.au3"
#include "test_band_selection_rules.au3"
#include "test_passive_toggle_rules.au3"
#include "test_collection_list_rules.au3"
#include "test_collection_craft_rules.au3"
#include "test_chez_soi_icon_tip_rules.au3"
#include "test_seed_db.au3"
#include "test_save_databases.au3"
#include "test_save_migrations.au3"
#include "test_save_integrity.au3"
#include "test_items_packs.au3"
#include "test_progression_state.au3"
#include "test_valeurs_hats.au3"
#include "test_home_valeur_rules.au3"
#include "test_debug_attack_picker.au3"

; SQLite demarre une fois (les tests DB ouvrent une base temporaire partagee).
_SQLite_Startup(_Test_SqliteDllPath(), False, 1)

; Suites sans base de donnees.
Test_GamePaths()
Test_Version()
Test_Log()
Test_Launcher()
Test_LauncherTexts()
Test_BugReport()
Test_Localization()
Test_L10nUsage()
Test_Languages()
Test_SaveSerialize()
Test_HitTest()
Test_SkillHopCurve()
Test_SkillScoreUnits()
Test_CornerSpot()
Test_NavGrid()
Test_NavMover()
Test_NavClass()
Test_SceneMoveRules()
Test_LivreurRules()
Test_WalkCadence()
Test_WalkFxRules()
Test_HelperRules()
Test_HelperOfferRules()
Test_BudgetRules()
Test_StreetRules()
Test_TapScatter()
Test_BubbleRules()
Test_StudentInfoRules()
Test_BubbleStyleRules()
Test_SuperTextWrapRules()
Test_TokenTextRules()
Test_TextFitRules()
Test_WindowLayoutRules()
Test_GameTipRules()
Test_ZlibInflate()
Test_JamesClips()
Test_SfxVariants()
Test_OffClassScenes()
Test_SfxSchedule()
Test_GameMouse()
Test_SkillAnimRegistry()
Test_SkillScoreRegistry()
Test_StudentAnimTimeline()
Test_StudentAttackRegistry()
Test_GameFeedback()
Test_Hourglass()
Test_BonusStudent()
Test_TutorialRules()
Test_StudentLook()
Test_SceneScore()
Test_HomeMedic()
Test_RestChrono()
Test_DecorAnims()
Test_OffClassAmbience()
Test_QualityRules()
Test_TeacherSpeech()
Test_TeacherTired()
Test_LightRules()
Test_SceneFadeRules()
Test_OrbConfine()
Test_StateFxTiming()
Test_StreetActors()
Test_SpeedScale()
Test_BoredomShare()
Test_StateCleanRules()
Test_CourseAssistantRules()
Test_StudentAttackRules()
Test_CollectionItemWeights()
Test_HitRules()
Test_ArrivalRules()
Test_CameraRules()
Test_PetSkillRules()
Test_Neighborhood()
Test_StudentTurnRules()
Test_StudentVisibilityRules()
Test_StudentCryRules()
Test_PaperPlaneRules()
Test_HandDrawRules()
Test_QuestionAnswerRules()
Test_StateDecayRules()
Test_StateLinks()
Test_SequencedQueue()
Test_SequencedEffectRows()
Test_EtatIndex()
Test_WalkIndex()
Test_StudentGlowGate()
Test_StudentGlowStale()
Test_StudentSeatedBox()
Test_StaticSceneClear()
Test_AlphaBake()
Test_PerfProfiler()
Test_PopupAnim()
Test_WavHeader()
Test_SfxVoices()
Test_GfxDarkLayer()
Test_GfxCompositeRules()
Test_MissionXp()
Test_MissionCourses()
Test_LifeBarRules()
Test_BandSelectionRules()
Test_PassiveToggleRules()
Test_CollectionListRules()
Test_CollectionCraftRules()
Test_ChezSoiIconTipRules()
Test_PhotoModeRules()

; Suites adossees a la base seedee.
Test_SeedDb()
Test_SaveDatabases()
Test_ReferenceTranslations()
Test_SaveMigrations()
Test_SaveIntegrity()
Test_TutorialReplay()
Test_ItemsPacks()
Test_ProgressionState()
Test_ValeursHats()
Test_HomeValeurRules()
Test_DebugAttackPicker()
Test_XmasGiftRules()
Test_XmasBoostRules()
Test_XmasHats()
Test_HomeCustomRules()
Test_RankingRules()
Test_XpBarFxRules()
Test_CelebrationRules()
Test_CareerStats()
Test_ForumRules()
Test_ScreenNavRules()
Test_GamepadRules()
Test_ControlsHelpRules()
Test_MusicRules()
Test_BestiaryRules()

_Test_CloseSharedSeededDb()
_SQLite_Shutdown()

Local $sOut = _Test_Report()
FileDelete(@ScriptDir & "\last_results.txt")
FileWrite(@ScriptDir & "\last_results.txt", $sOut)
ConsoleWrite($sOut)
Exit ($g_iTestFail > 0 ? 1 : 0)

extends Node3D

## 《青溪寒刃》M0 实机原型场景 — 青溪渡 HD-2D 武侠 CRPG 完整底座
## 集成：
## 1. Blender Alpha 透明国画叶卡 + 风吹 Shader 全新垂柳/翠竹/迎客古松
## 2. 3 人第一幕小队（沈倦、苏半夏、陆青霜）+ Tab 拆队潜行 + 1/2/3 切人 + Alt 交互物显影
## 3. 右侧宣纸卷轴 CRPG 对话栏 + 左下高清工笔立绘 + 数值阈值全队代检
## 4. 原地回合制 AP 战术战斗（零黑屏切图、架势破防、拱桥击退坠水、碎酒坛燃火海、见招反撩）
## 5. M 键交互式《沧州九渡》水墨大地图（15 箱庭、驿道高亮、点击赶路流转昼夜）

const CRPGUnitScript = preload("res://scripts/crpg/crpg_unit.gd")
const CRPGSurfaceGridScript = preload("res://scripts/crpg/crpg_surface_grid.gd")
const CRPGDialogueUIScript = preload("res://scripts/crpg/crpg_dialogue_ui.gd")
const CRPGWorldMapUIScript = preload("res://scripts/crpg/crpg_world_map_ui.gd")
const WuxiaMaterialBatcherScript = preload("res://scripts/crpg/wuxia_material_batcher.gd")
const WuxiaCutawaySystemScript = preload("res://scripts/crpg/wuxia_cutaway_system.gd")
const WuxiaChunkManagerScript = preload("res://scripts/crpg/wuxia_chunk_manager.gd")
const WuxiaQingxiBlueprintScript = preload("res://scripts/crpg/wuxia_qingxi_blueprint.gd")
const WuxiaQingxiChunkBuilderScript = preload("res://scripts/crpg/wuxia_qingxi_chunk_builder.gd")
const WuxiaYanyuBlueprintScript = preload("res://scripts/crpg/wuxia_yanyu_blueprint.gd")
const WuxiaYanyuChunkBuilderScript = preload("res://scripts/crpg/wuxia_yanyu_chunk_builder.gd")
const WuxiaCombatVfxScript = preload("res://scripts/crpg/wuxia_combat_vfx.gd")
const WuxiaDos2TacticsScript = preload("res://scripts/crpg/wuxia_dos2_tactics.gd")
const WuxiaSfxScript = preload("res://scripts/crpg/wuxia_sfx.gd")
const WuxiaNpcLifeScript = preload("res://scripts/crpg/wuxia_npc_life.gd")
const WuxiaEnemyAIScript = preload("res://scripts/crpg/wuxia_enemy_ai.gd")
const WuxiaCrpgItemsScript = preload("res://scripts/crpg/wuxia_crpg_items.gd")
const WuxiaStealthThieveryScript = preload("res://scripts/crpg/wuxia_stealth_thievery.gd")
const WuxiaCrpgMenusUIScript = preload("res://scripts/crpg/wuxia_crpg_menus_ui.gd")
const WuxiaGateRunnerScript = preload("res://scripts/crpg/wuxia_gate_runner.gd")
const WuxiaQuestLogScript = preload("res://scripts/crpg/wuxia_quest_log.gd")
const WuxiaFactionSystemScript = preload("res://scripts/crpg/wuxia_faction_system.gd")
const WuxiaSaveSystemScript = preload("res://scripts/crpg/wuxia_save_system.gd")
const WuxiaAudioDirectorScript = preload("res://scripts/crpg/wuxia_audio_director.gd")
const WuxiaActionRunnerScript = preload("res://scripts/crpg/wuxia_action_runner.gd")

const KEY_FALLBACK_NPC_IDS: Array[String] = [
	"boss_cao", "qian_suanpan", "innkeeper_sun", "apothecary_chen",
	"master_zhou", "huasanye", "boatman_wu", "waiter_xiaoer", "cellar_overseer",
	"yinjiuniang_npc", "liu_ruyan", "hu_banxian",
	"liqi_assassin_npc", "liqi_assassin", "yan_tieyi_npc", "yan_tieyi",
]

const DIALOGUE_OWNER_NPC: Dictionary = {
	"bridge_confront": "boss_cao",
	"boatman_wu_talk": "boatman_wu",
	"innkeeper_sun_talk": "innkeeper_sun",
	"waiter_xiaoer_talk": "waiter_xiaoer",
	"huasanye_talk": "huasanye",
	"qian_suanpan_talk": "qian_suanpan",
	"master_zhou_talk": "master_zhou",
	"apothecary_chen_talk": "apothecary_chen",
	"cellar_overseer_talk": "cellar_overseer",
	"smithy_iron_talk": "blacksmith_zhao",
	"teahouse_rumor_talk": "storyteller_tea",
	"street_waiter_talk": "street_waiter",
	"yinjiuniang_talk": "yinjiuniang_npc",
	"liu_ruyan_talk": "liu_ruyan",
	"hu_banxian_talk": "hu_banxian",
	"liqi_assassin_talk": "liqi_assassin_npc",
	"yan_tieyi_talk": "yan_tieyi_npc",
}

const HOSTILE_CONFRONT_DIALOGUES: Array[String] = [
	"bridge_confront",
	"qian_suanpan_talk",
	"cellar_overseer_talk",
	"liqi_assassin_talk",
	"yan_tieyi_talk",
]

const UNIVERSAL_TACTICAL_MOVES: Array[String] = ["tactical_wine_flask", "tactical_heal_salve", "tactical_guard_qi", "parry_wait"]
# Polish hotbar: 8 slots per row, paged rows (CRPG-style), so the bar keeps room as the move list grows.
const HOTBAR_COLS := 8
const HOTBAR_MIN_ROWS := 1
const HOTBAR_KEY_LABELS: Array[String] = ["1", "2", "3", "4", "5", "6", "7", "8"]
const HOTBAR_KEYCODES: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]
var _hotbar_row: int = 0
var _hotbar_row_count: int = HOTBAR_MIN_ROWS
var _hotbar_slot_moves: Array[String] = []
var _hotbar_row_lbl: Label = null
var _hotbar_pager: Control = null
var _combat_log_collapsed: bool = true
var _combat_log_latest: Label = null
var _combat_log_hd: Label = null

const TACTICAL_RING_SHADER_PATH: String = "res://shaders/wuxia_tactical_ring.gdshader"
const LEADER_WALK_SPEED: float = 3.25
const LEADER_RUN_SPEED: float = 5.45

var _batcher: WuxiaMaterialBatcherScript
var _chunk_mgr: WuxiaChunkManagerScript
var _cutaway_states: Dictionary = {}
var _active_cutaway_id: String = ""
var _active_cutaway_title: String = ""
var _active_cutaway_floor: int = 1
var _forced_cutaway_id: String = ""
var _forced_cutaway_floor: int = 0
var _chunk_build_meta: Dictionary = {}
var _max_screen_fade_seen: float = 0.0

var _orb_lit_tex: Texture2D
var _orb_dim_tex: Texture2D
var _orb_preview_tex: Texture2D
var _unit_bar_widgets: Dictionary = {}
var _offscreen_pointers: Dictionary = {}
var _bark_pills: Array[Dictionary] = []
var _any_unit_bars_shown: bool = false
var _any_bark_pills_shown: bool = false
var _bottom_hotkey_pill: PanelContainer

var _data: Dictionary = {}
var _flags: Dictionary = {}
var _font_brush: Font
var _font_body: Font
var _foliage_wind_shader: Shader

# Environment & three-state camera
var _cam_pivot: Node3D
var _cam: Camera3D
var _yaw_deg: float = -24.0
var _pitch_deg: float = -36.0
var _target_pitch_deg: float = -36.0
var _dist: float = 25.0
var _target_dist: float = 25.0
var _focus: Vector3 = Vector3(-15.2, 1.35, 1.8)
var _focus_goal: Vector3 = Vector3(-15.2, 1.35, 1.8)
var _focus_gliding: bool = false
var _cam_shake_amp: float = 0.0
var _hitstop_end_msec: int = 0
var _dragging_rmb: bool = false
var _dragging_mmb: bool = false
var _last_mouse: Vector2 = Vector2.ZERO

var _tilt_mat: ShaderMaterial
var _cam_attrs: CameraAttributesPractical = null
# 2026-12-04 收口：室内/夜战/地窖曝光下限（ta_lock 双向曝光：室外/夜景 mean_luma>=0.16、室内>=0.24）。
# 通过相机 exposure_multiplier 叠加在各光照情绪的 tonemap_exposure 之上，不改动原有情绪参数。
const CTX_EXPOSURE_INTERIOR_DAY := 1.35
const CTX_EXPOSURE_INTERIOR_DUSK := 2.2
const CTX_EXPOSURE_CELLAR := 1.4
const CTX_EXPOSURE_BATTLE := {"cellar": 1.4, "inn_2f": 1.7, "yanyu_watergate": 1.45, "yanyu_boat_ambush": 3.4}
# 个别室内（深色木作 + 大面积暗红地毯/深色石墙）需要更高的下限，昼夜都生效（取与默认值的较大者）
const CTX_EXPOSURE_CUTAWAY := {"yanyu_flower_boat": 1.8, "yanyu_watergate_hall": 1.45}
var _ctx_exposure_mult: float = 1.0
var _dusk_mode: bool = false
var _cellar_lighting_active: bool = false
var _base_sun_energy: float = 2.00
var _base_fill_energy: float = 0.50
var _last_indoor_light_blend: float = -1.0
var _capture_mode: bool = false
var _capture_m4: bool = false
var _capture_m4b: bool = false
var _capture_m5: bool = false
var _capture_m55: bool = false
var _capture_m6: bool = false
var _capture_ch1: bool = false
var _capture_stage2_compare: bool = false
var _capture_rain_confirm: bool = false
var _capture_ground_compare: bool = false
# 2026-12-04 美术质感轮：--capture-art 出同机位对比图；--polish-off 关掉本轮全部美术改动（出 A/B 用）
var _capture_art: bool = false
var _art_polish: bool = true
var _yanyu_rain_active: bool = false
var _legacy_trees: bool = false
var _xray_frame_counter: int = 0
var _last_enemy_ai_results: Array[Dictionary] = []
var _items_db: WuxiaCrpgItems
var _quest_log: WuxiaQuestLog
var _faction_sys: WuxiaFactionSystem
var _active_world_node: String = "qingxi_town"
var _ch1_data: Dictionary = {}
var _ch1_mounted: bool = false
var _last_chunk_title: String = ""
var _last_quest_bag_rev: int = -1
var _stealth_sys: WuxiaStealthThievery
var _crpg_menus: WuxiaCrpgMenusUI
var _stealth_spot_accum: float = 0.0
var _stealth_cooldown_sec: float = 0.0
var _stealth_cones_accepts_space: int = -1
var _last_crpg_log: String = ""
var _defeat_triggered: bool = false
var _rmb_press_pos: Vector2 = Vector2.ZERO
var _explore_click_container: Dictionary = {}
var _pending_pickpocket_target = null
var _pending_ambush_target = null
var _stealth_hud_btn: Button
var _inv_hud_btn: Button
var _quest_hud_btn: Button
var _roster_hud_btn: Button
var _save_hud_btn: Button
var _left_latch_row: HBoxContainer
var _battle_inv_btn: Button
var _battle_stealth_btn: Button
var _explore_hotkey_lbl: Label
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _bounce: DirectionalLight3D
var _lantern_lights: Array[Light3D] = []
var _godrays: Array[MeshInstance3D] = []
var _t: float = 0.0
var _fps_samples: Array[float] = []
var _frame_ms_samples: Array[float] = []

# CRPG Entities, Breadcrumb Trail Follow & Seamless Exploration State
var _units_root: Node3D
var _surface_grid: Node3D
var _party: Array = []
var _reserve_party: Array = []
var _companion_defs: Dictionary = {}
var _camp_building_cb: Dictionary = {}
var _camp_slots: Dictionary = {}
var _active_camp_talk_uid: String = ""
var _enemies: Array = []
var _active_battle_enemies: Array = []
var _active_encounter_id: String = ""
var _last_defeat_encounter_id: String = ""
var _active_provoked_participants: Array = []
var _last_defeat_provoked_participants: Array = []
var _dynamic_encounter_units: Array = []
var _battle_locked_cutaway: bool = false
var _audio_dir: WuxiaAudioDirector
var _save_base_dir: String = "user://"
var _provoked_npcs: Array = []
var _enemy_initial_states: Dictionary = {}
var _battle_anchor: Vector3 = Vector3(-8.8, 0.15, 0.0)
var _town_npcs: Array = []
var _hidden_bystander_npcs: Array = []
var _hidden_enc_boss_shells: Dictionary = {}
var _explore_log_panel: PanelContainer
var _explore_log_lbl: Label
var _explore_log_timer: float = 0.0
var _active_party_idx: int = 0
var _split_party: bool = false
var _alt_highlight_on: bool = false
var _alt_items: Array[Dictionary] = []
var _alt_pills: Array[PanelContainer] = []
var _quick_panel: PanelContainer

var _leader_trail: Array[Vector3] = []
var _leader_smooth_vel: Vector3 = Vector3.ZERO
var _ally_smooth_vel: Dictionary = {}
var _ally_moving_state: Dictionary = {}

# Seamless Exploration POIs (ZERO black-screen door portals!)
var _pois: Array[Dictionary] = []
var _dynamic_triggers: Dictionary = {}
var _npc_runtime_overrides: Dictionary = {}
var _removed_data_npcs: Dictionary = {}
var _action_defs: Dictionary = {}
var _on_item_acquired: Dictionary = {}
var _on_npc_dead: Dictionary = {}
var _encounter_round_events: Dictionary = {}
var _encounter_victory_dialogue: Dictionary = {}
var _encounter_victory_actions: Dictionary = {}
var _fired_battle_round_events: Dictionary = {}
var _pending_battle_turn_after_dialogue: bool = false
var _unknown_action_warnings: Array[String] = []
var _running_item_hooks: bool = false
var _running_npc_dead_hooks: bool = false
var _active_interact: Dictionary = {}
var _current_location_id: String = "exterior"
var _cg_cycle_idx: int = 0

# In-Place Turn-Based AP Combat State (M4-A DOS2 Tactical Engine)
var _in_battle: bool = false
var _battle_round: int = 1
var _turn_order: Array = []
var _turn_idx: int = 0
var _selected_move_id: String = ""
var _battle_busy: bool = false
var _preview_ap_spend: int = 0
var _hovered_unit = null
var _last_hover_path: Dictionary = {}
var _last_hover_pred: Dictionary = {}
var _hover_update_accum: float = 0.0
var _last_hover_mouse: Vector2 = Vector2(-999.0, -999.0)
var _combat_log_lines: Array[String] = []
var _last_offscreen_clamped_count: int = 0
var _range_ring: MeshInstance3D
var _range_ring_mat: ShaderMaterial
var _combat_vfx: Node3D
var _dos2_tactics: Node3D
var _sfx: Node
var _npc_life: Node3D
var _active_turn_light: OmniLight3D
var _water_canal_mat: ShaderMaterial
var _preview_lbl: Label3D
var _hide_all_hud_for_base: bool = false
var _explore_click_active: bool = false
var _explore_click_target: Vector3 = Vector3.ZERO
var _explore_click_poi: Dictionary = {}
var _pending_skill_approach: Dictionary = {}
var _turn_banner: PanelContainer
var _turn_banner_lbl: Label
var _turn_banner_t: float = 0.0
var _quest_plaque: PanelContainer
var _quest_title_lbl: Label
var _quest_badge_lbl: Label
var _quest_sub_lbl: Label
var _party_chain_links: Array[ColorRect] = []
var _left_split_latch: Button
var _battle_passive_lbl: Label
var _battle_ap_num_lbl: Label

# UI Nodes
var _ui_layer: CanvasLayer
var _left_hud_col: VBoxContainer
var _top_title_lbl: Label
var _party_box: VBoxContainer
var _party_cards: Array[Dictionary] = []
var _split_btn: Button
var _prompt_box: PanelContainer
var _prompt_lbl: Label
var _battle_top_bar: PanelContainer
var _turn_order_box: HBoxContainer
var _battle_bottom_bar: PanelContainer
var _battle_portrait: TextureRect
var _battle_hero_lbl: Label
var _ap_beads: Array[TextureRect] = []
var _qi_bar: ProgressBar
var _skill_buttons_box: HBoxContainer
var _battle_log_lbl: Label
var _examine_plate: PanelContainer
var _examine_name_lbl: Label
var _examine_status_badge: PanelContainer
var _examine_status_lbl: Label
var _examine_hp_fg: ColorRect
var _examine_poise_fg: ColorRect
var _examine_nums_lbl: Label
var _examine_hint_lbl: Label
var _examined_unit = null
var _cursor_pill: PanelContainer
var _cursor_pill_lbl: Label
var _cursor_pill_style: StyleBoxFlat
var _cursor_pill_is_warn: bool = false
var _cursor_pill_last_col: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _combat_log_panel: PanelContainer
var _combat_log_body: Label
var _dialogue_ui: Control
var _world_map_ui: Control
var _defeat_overlay: PanelContainer


func _ready() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.use_taa = false

	var args := OS.get_cmdline_user_args()
	_legacy_trees = "--legacy-trees" in args
	_capture_m4 = "--capture-m4" in args
	_capture_m4b = "--capture-m4b" in args
	_capture_m5 = "--capture-m5" in args
	_capture_m55 = "--capture-m55" in args
	_capture_m6 = "--capture-m6" in args
	_capture_ch1 = "--capture-ch1" in args
	_capture_stage2_compare = "--capture-stage2-compare" in args
	_capture_rain_confirm = "--capture-rain-confirm" in args
	_capture_ground_compare = "--capture-ground-compare" in args
	_capture_art = "--capture-art" in args
	_art_polish = not ("--polish-off" in args)
	WuxiaChineseBuildingKit.ART_POLISH = _art_polish
	_capture_mode = ("--capture-m0" in args) or ("--capture-m2" in args) or ("--capture-m3" in args) or _capture_m4 or _capture_m4b or _capture_m5 or _capture_m55 or _capture_m6 or _capture_ch1 or _capture_stage2_compare or _capture_rain_confirm or _capture_ground_compare or _capture_art

	_orb_lit_tex = CRPGWuxiaTheme.load_b2_ap_orb("lit")
	_orb_dim_tex = CRPGWuxiaTheme.load_b2_ap_orb("empty")
	_orb_preview_tex = CRPGWuxiaTheme.load_b2_ap_orb("preview")

	_sfx = WuxiaSfxScript.new()
	_sfx.name = "WuxiaSfx"
	add_child(_sfx)
	_sfx.setup(DisplayServer.get_name() == "headless" or _capture_mode)

	_load_fonts_and_data()
	_build_environment_and_lights()
	_init_streaming_world()
	_build_atmosphere_effects()

	_surface_grid = CRPGSurfaceGridScript.new()
	_surface_grid.name = "CRPGSurfaceGrid"
	add_child(_surface_grid)
	_surface_grid.spawn_wine_jars(_data.get("wine_jars", []))
	_surface_grid.reaction_triggered.connect(_on_surface_reaction)

	_spawn_units_and_case_props()
	_build_combat_visual_helpers()
	_register_pois()
	_build_camera_and_crpg_ui()

	# M4-B Living 32-NPC Purposeful-Activity Ecosystem
	_npc_life = WuxiaNpcLifeScript.new()
	_npc_life.name = "WuxiaNpcLife"
	add_child(_npc_life)
	_npc_life.spawn_living_npcs(self, CRPGUnitScript, _font_body, _town_npcs, _cam)

	# M5 + M6 + M7 Full Wuxia CRPG Depth Systems: Items/Equip + Dynamic Quest Log + Seven Factions + 5-Hero/Reserve Roster + Stealth/Thievery + B2 Modals
	_items_db = WuxiaCrpgItemsScript.new()
	if _data.has("item_defs") and (_data["item_defs"] is Dictionary):
		_items_db.register_extra_items(_data["item_defs"] as Dictionary)
	_items_db.bind_party(_party, true)
	_quest_log = WuxiaQuestLogScript.new()
	_faction_sys = WuxiaFactionSystemScript.new()
	_faction_sys.sync_from_flags(_flags, true)
	_init_camp_anchors()
	if _world_map_ui != null:
		if _world_map_ui.has_method("set_unlocked_nodes"):
			_world_map_ui.set_unlocked_nodes(["qingxi_town", "yanyu_boat"])
		if _world_map_ui.has_method("set_current_node"):
			_world_map_ui.set_current_node(_active_world_node)
		if _world_map_ui.has_method("set_faction_summary"):
			_world_map_ui.set_faction_summary(_faction_sys.get_all_factions())
	if _dialogue_ui != null:
		_dialogue_ui.set_party_units(_party)
		if _dialogue_ui.has_method("set_items_db"):
			_dialogue_ui.set_items_db(_items_db)

	_stealth_sys = WuxiaStealthThieveryScript.new()
	_stealth_sys.name = "WuxiaStealthThievery"
	add_child(_stealth_sys)
	_stealth_sys.spawn_world_containers(self, _batcher, _items_db)

	_crpg_menus = WuxiaCrpgMenusUIScript.new()
	_crpg_menus.name = "WuxiaCrpgMenusUI"
	_crpg_menus.setup(_font_brush, _font_body, _font_body, _party)
	_ui_layer.add_child(_crpg_menus)
	_crpg_menus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _crpg_menus._backdrop != null:
		_crpg_menus._backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _crpg_menus._modal_center != null:
		_crpg_menus._modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crpg_menus.context_action_chosen.connect(_on_context_action_chosen)
	_crpg_menus.inventory_use_in_battle.connect(_on_inventory_use_in_battle)
	_crpg_menus.steal_caught_resolved.connect(_on_steal_caught_resolved)
	_crpg_menus.ui_state_changed.connect(_on_crpg_menus_state_changed)
	_crpg_menus.log_message.connect(_on_crpg_log_message)
	_crpg_menus.out_of_battle_stealth_granted.connect(_on_out_of_battle_stealth_granted)
	_crpg_menus.quest_track_requested.connect(_on_quest_track_requested)
	_crpg_menus.party_roster_action.connect(_on_party_roster_action)
	_crpg_menus.save_load_action.connect(_on_save_load_action)
	_crpg_menus.audio_setting_changed.connect(_on_audio_setting_changed)

	# M6-6 Jiangnan Silk-and-Bamboo BGM + Spatial Canal/Market/Inn/Cellar Ambience Director
	_audio_dir = WuxiaAudioDirectorScript.new()
	_audio_dir.name = "WuxiaAudioDirector"
	add_child(_audio_dir)
	_audio_dir.setup(DisplayServer.get_name() == "headless" or _capture_mode)

	_apply_lighting_mood(false)
	_reset_leader_trail()
	_sync_all_sprite_facings()
	_sync_quests_and_hud(true)
	_refresh_party_ui()

	var leader = _party[_active_party_idx]
	WuxiaCutawaySystemScript.update_all(
		_chunk_mgr.all_cutaway_buildings, _cutaway_states,
		leader.position, _cam.global_position, 0.016, true
	)
	var init_canopy_pts: Array = []
	for pu_ic in _party:
		if pu_ic != null and is_instance_valid(pu_ic) and bool(pu_ic.alive):
			init_canopy_pts.append(pu_ic.position)
	WuxiaCutawaySystemScript.update_canopy_roofs(
		_chunk_mgr.all_canopy_roofs, init_canopy_pts, _cam.global_position, 0.016, true
	)
	_sync_cutaway_containers()
	if _audio_dir != null:
		_audio_dir.update_mix(0.016, leader.position, false, _dusk_mode, _active_cutaway_id, _active_cutaway_floor, true)

	if _capture_mode:
		call_deferred("_dispatch_capture_gate")


func _init_streaming_world() -> void:
	_batcher = WuxiaMaterialBatcherScript.new()
	_chunk_mgr = WuxiaChunkManagerScript.new()
	_chunk_mgr.name = "WuxiaChunkManager"
	_chunk_mgr.configure_region("jiangnan_qingxi", "江南泽国 · 青溪渡与烟雨画舫渡")
	add_child(_chunk_mgr)

	var qingxi_build_fn := func(holder: Node3D, coord: Vector2i) -> Dictionary:
		var conn: Array = _chunk_mgr.get_connected_edges(coord)
		var res: Dictionary = WuxiaQingxiChunkBuilderScript.build_qingxi_chunk(
			holder, coord, _batcher, CRPGUnitScript, _font_body, conn
		)
		_chunk_build_meta = res
		return res

	var yanyu_build_fn := func(holder: Node3D, coord: Vector2i) -> Dictionary:
		var conn_y: Array = _chunk_mgr.get_connected_edges(coord)
		return WuxiaYanyuChunkBuilderScript.build_yanyu_chunk(
			holder, coord, _batcher, CRPGUnitScript, _font_body, conn_y
		)

	_chunk_mgr.register_chunk(
		Vector2i(0, 0),
		"青溪渡大区",
		qingxi_build_fn,
		WuxiaQingxiBlueprintScript.get_edge_connectors()
	)
	_chunk_mgr.register_chunk(
		WuxiaYanyuBlueprintScript.CHUNK_COORD,
		"烟雨画舫渡 · 运河水街",
		yanyu_build_fn,
		WuxiaYanyuBlueprintScript.get_edge_connectors()
	)
	_chunk_mgr.chunk_mounted.connect(_on_chunk_mounted)
	_chunk_mgr.update_streaming(WuxiaQingxiBlueprintScript.PLAYER_SPAWN)

	for u in _chunk_mgr.all_units:
		if not (u in _town_npcs):
			_town_npcs.append(u)
	for al: Dictionary in _chunk_mgr.all_alt_labels:
		_alt_items.append(al)
	for lt: Light3D in _chunk_mgr.all_lantern_lights:
		if not (lt in _lantern_lights):
			_lantern_lights.append(lt)


func _on_chunk_mounted(coord: Vector2i, chunk_data: Dictionary) -> void:
	if coord != WuxiaYanyuBlueprintScript.CHUNK_COORD or _ch1_mounted:
		return
	_ch1_mounted = true

	# 1. Merge living water-street NPCs, alt labels, lantern lights & built-in POIs (e.g. watergate_mechanism_talk)
	for u in chunk_data.get("units", []):
		if u != null and is_instance_valid(u) and not (u in _town_npcs):
			_town_npcs.append(u)
	for al in chunk_data.get("alt_labels", []):
		if al is Dictionary:
			_alt_items.append(al as Dictionary)
	for lt in chunk_data.get("lantern_lights", []):
		if lt is Light3D and not (lt in _lantern_lights):
			_lantern_lights.append(lt as Light3D)
	var existing_poi_dids: Dictionary = {}
	for ep_v in _pois:
		if ep_v is Dictionary:
			var edid := String((ep_v as Dictionary).get("dialogue_id", ""))
			if not edid.is_empty():
				existing_poi_dids[edid] = true
	for cp in chunk_data.get("pois", []):
		if cp is Dictionary:
			var cpd: Dictionary = cp as Dictionary
			var cdid := String(cpd.get("dialogue_id", ""))
			if cdid.is_empty() or not existing_poi_dids.has(cdid):
				_pois.append(cpd)
				if not cdid.is_empty():
					existing_poi_dids[cdid] = true

	# 2. Register Yanyu Grand Canal water zones & wine jars on CRPGSurfaceGrid
	if _surface_grid != null:
		if _surface_grid.has_method("register_canal_zone"):
			for wz_v in chunk_data.get("water_zones", []):
				if wz_v is Dictionary:
					var wz: Dictionary = wz_v as Dictionary
					_surface_grid.register_canal_zone(
						String(wz.get("id", "yanyu_canal")),
						float(wz.get("x_min", 208.5)),
						float(wz.get("x_max", 231.5)),
						float(wz.get("z_min", -110.0)),
						float(wz.get("z_max", 110.0)),
						wz.get("safe_rects", []) as Array
					)
		if _surface_grid.has_method("add_wine_jars"):
			var ch1_jars: Array = []
			for jv in _ch1_data.get("wine_jars", []):
				if jv is Dictionary:
					ch1_jars.append(jv)
			for jv2 in chunk_data.get("wine_jars", []):
				if jv2 is Dictionary:
					ch1_jars.append(jv2)
			if not ch1_jars.is_empty():
				_surface_grid.add_wine_jars(ch1_jars)

	# 3. Dynamically append Chapter 1 interactive containers (deduped by id & synced to cutaway/save states!)
	if _stealth_sys != null and _stealth_sys.has_method("append_world_containers"):
		var ch1_cnts: Array = []
		for cv in _ch1_data.get("containers", []):
			if cv is Dictionary:
				ch1_cnts.append(cv)
		for cv2 in chunk_data.get("containers", []):
			if cv2 is Dictionary:
				ch1_cnts.append(cv2)
		if not ch1_cnts.is_empty():
			_stealth_sys.append_world_containers(ch1_cnts, self, _batcher, _items_db)

	# 4. Spawn Chapter 1 key story NPCs from crpg_ch1_yanyu.json (ZERO twin clone if yinjiuniang already recruited!)
	var yin_already_joined: bool = (
		bool(_flags.get("yinjiuniang_recruited", false))
		or _find_unit_by_id(_party, "yinjiuniang") != null
		or _find_unit_by_id(_reserve_party, "yinjiuniang") != null
	)
	for nd_v in _ch1_data.get("town_npcs", []):
		if not (nd_v is Dictionary):
			continue
		var nd: Dictionary = nd_v as Dictionary
		var n_uid := String(nd.get("id", ""))
		if n_uid.is_empty():
			continue
		if n_uid == "yinjiuniang_npc" and yin_already_joined:
			continue
		if _find_unit_by_id(_town_npcs, n_uid) != null or _find_unit_by_id(_enemies, n_uid) != null:
			continue
		var u_ch1 = CRPGUnitScript.new()
		u_ch1.setup_from_dict(nd, false, _font_body, true)
		if _units_root != null:
			_units_root.add_child(u_ch1)
		else:
			add_child(u_ch1)
		_town_npcs.append(u_ch1)
		_enemy_initial_states[n_uid] = {"pos": u_ch1.position, "facing": u_ch1._facing_world}
		var n_bid := String(nd.get("building_id", ""))
		var n_fl := int(nd.get("floor_idx", 1))
		if not n_bid.is_empty():
			_register_unit_in_building_floor(u_ch1, n_bid, n_fl)
		var n_did := String(nd.get("dialogue_id", ""))
		var sp_arr: Array = nd.get("spawn", [u_ch1.position.x, u_ch1.position.y, u_ch1.position.z]) as Array
		var sp_v := Vector3(float(sp_arr[0]), float(sp_arr[1]), float(sp_arr[2])) if sp_arr.size() >= 3 else (u_ch1.position as Vector3)
		if not n_did.is_empty() and not existing_poi_dids.has(n_did):
			_pois.append({
				"pos": sp_v,
				"hint": String(nd.get("hint", "[E] 交谈")),
				"dialogue_id": n_did,
				"radius": 3.5,
			})
			existing_poi_dids[n_did] = true
		_register_alt_label(sp_v + Vector3(0.0, 2.35, 0.0), "【%s】按 E 交谈" % String(nd.get("name", n_uid)), n_uid)

	# 4b. Hook newly streamed Yanyu living water-street NPCs into WuxiaNpcLife (occupation idle/patrol & ambient barks)
	if _npc_life != null and _npc_life.has_method("register_external_living_npcs"):
		_npc_life.register_external_living_npcs(chunk_data.get("units", []) as Array)

	# 5. Sync ALL water materials, dusk/night lantern energy, NPC night_blend & rims, cutaway containers & 8-dir facings
	_apply_lighting_mood(_dusk_mode)
	_sync_cutaway_containers()
	_sync_all_sprite_facings()


func _load_fonts_and_data() -> void:
	if ResourceLoader.exists("res://assets/fonts/LXGWWenKaiGB-Medium.ttf"):
		_font_body = load("res://assets/fonts/LXGWWenKaiGB-Medium.ttf")
	if ResourceLoader.exists("res://assets/fonts/MaShanZheng-Regular.ttf"):
		var raw_brush: Font = load("res://assets/fonts/MaShanZheng-Regular.ttf") as Font
		if raw_brush != null and _font_body != null:
			var fv := FontVariation.new()
			fv.base_font = raw_brush
			fv.fallbacks = [_font_body]
			fv.spacing_top = 2
			fv.spacing_bottom = 6
			_font_brush = fv
		else:
			_font_brush = raw_brush
	if ResourceLoader.exists("res://shaders/wuxia_foliage_wind.gdshader"):
		_foliage_wind_shader = load("res://shaders/wuxia_foliage_wind.gdshader")
	var f := FileAccess.open("res://data/crpg_m0_prototype.json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_data = parsed
		f.close()
	# Merge Chapter 1 (Yanyu Boat Crossing) definitions cleanly without altering cold-start Qingxi spawns!
	_ch1_data = {}
	var f1 := FileAccess.open("res://data/crpg_ch1_yanyu.json", FileAccess.READ)
	if f1:
		var parsed1 = JSON.parse_string(f1.get_as_text())
		if parsed1 is Dictionary:
			_ch1_data = parsed1 as Dictionary
			# Merge companions (dedup by id)
			var base_comps: Array = _data.get("companions", []) as Array
			var seen_cids: Dictionary = {}
			for bc in base_comps:
				if bc is Dictionary:
					seen_cids[String((bc as Dictionary).get("id", ""))] = true
			for c1 in _ch1_data.get("companions", []):
				if c1 is Dictionary:
					var c1id := String((c1 as Dictionary).get("id", ""))
					if not c1id.is_empty() and not seen_cids.has(c1id):
						base_comps.append((c1 as Dictionary).duplicate(true))
						seen_cids[c1id] = true
			_data["companions"] = base_comps
			# Merge moves, encounter_enemies, story_cgs, dialogues, action_defs & data hooks
			for dict_key in ["moves", "encounter_enemies", "story_cgs", "dialogues", "action_defs", "encounter_round_events", "on_item_acquired", "on_npc_dead", "encounter_victory_dialogue", "encounter_victory_actions", "item_defs"]:
				var dst_d: Dictionary = _data.get(dict_key, {}) as Dictionary
				var src_d: Dictionary = _ch1_data.get(dict_key, {}) as Dictionary
				for k_m in src_d.keys():
					dst_d[k_m] = src_d[k_m]
				_data[dict_key] = dst_d
		f1.close()
	_action_defs = (_data.get("action_defs", {}) as Dictionary).duplicate(true)
	if not _action_defs.is_empty():
		var val_boot: Dictionary = WuxiaActionRunnerScript.validate_action_defs(_action_defs)
		if not bool(val_boot.get("ok", true)):
			push_warning("[WuxiaCRPG] action_defs 校验告警: %s" % str(val_boot.get("errors", [])))
			for hn_drop in WuxiaActionRunnerScript.HARDCODED_ACTION_NAMES:
				if _action_defs.has(hn_drop):
					_action_defs.erase(hn_drop)
	_encounter_round_events = (_data.get("encounter_round_events", {}) as Dictionary).duplicate(true)
	_on_item_acquired = (_data.get("on_item_acquired", {}) as Dictionary).duplicate(true)
	_on_npc_dead = (_data.get("on_npc_dead", {}) as Dictionary).duplicate(true)
	_encounter_victory_dialogue = (_data.get("encounter_victory_dialogue", {}) as Dictionary).duplicate(true)
	_encounter_victory_actions = (_data.get("encounter_victory_actions", {}) as Dictionary).duplicate(true)
	_companion_defs.clear()
	for cp_v in _data.get("companions", []):
		if cp_v is Dictionary:
			var cp: Dictionary = cp_v as Dictionary
			_companion_defs[String(cp.get("id", ""))] = cp


func _build_environment_and_lights() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = _sky_mat
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.50
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.96
	_env.tonemap_white = 2.6
	_env.ssao_enabled = true
	_env.ssao_radius = 0.82
	_env.ssao_intensity = 1.35
	_env.ssao_power = 1.25
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 1, 34.0, 72.0)
	if _art_polish:
		# Darker corners and joints (wall bases, under eaves, between crates). AO only scales ambient, not torch/sun light.
		_env.ssao_radius = 1.15
		_env.ssao_intensity = 2.1
		_env.ssao_power = 1.6
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 34.0, 72.0)
	_env.glow_enabled = true
	_env.glow_intensity = 0.28
	_env.glow_bloom = 0.07
	_env.glow_hdr_threshold = 1.15
	if _art_polish:
		# 美术质感轮：灯笼、火把、火盆的光晕更明显；阈值仍 >1.0，白墙白衣不会发糊
		_env.glow_intensity = 0.38
		_env.glow_bloom = 0.05
		_env.glow_hdr_threshold = 1.04
	_env.set_glow_level(5, 0.0)
	_env.set_glow_level(6, 0.0)
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 115.0
	_env.fog_depth_end = 340.0
	_env.fog_density = 0.22
	_env.fog_height = 5.0
	_env.fog_height_density = 0.010
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 72.0
	_sun.shadow_bias = 0.045
	_sun.shadow_normal_bias = 1.5
	add_child(_sun)

	_fill = DirectionalLight3D.new()
	_fill.shadow_enabled = false
	add_child(_fill)

	_bounce = DirectionalLight3D.new()
	_bounce.shadow_enabled = false
	add_child(_bounce)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _find_all_water_canal_mats() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var root_search: Node = _chunk_mgr if _chunk_mgr != null else self
	for wname: String in ["QingxiEmeraldCanal", "YanyuEmeraldCanal", "WatergateAnimatedSluiceWater"]:
		var canal := root_search.find_child(wname, true, false) as MeshInstance3D
		if canal != null and canal.material_override is ShaderMaterial:
			var sm := canal.material_override as ShaderMaterial
			if not (sm in out):
				out.append(sm)
	if not out.is_empty():
		_water_canal_mat = out[0]
	return out


func _find_water_canal_mat() -> ShaderMaterial:
	var mats := _find_all_water_canal_mats()
	return mats[0] if not mats.is_empty() else _water_canal_mat


# 第六轮后（冲 8 分）：水面倒影 + 夜里灯笼暖色光条 + 雨点涟漪。只在 _art_polish 下打开。
var _refl_water_mats: Array[ShaderMaterial] = []
var _refl_lantern_frame: int = 0


func _sync_water_reflections(refind: bool = true) -> void:
	if refind or _refl_water_mats.is_empty():
		_refl_water_mats = _find_all_water_canal_mats()
	var focus: Vector3 = _cam.global_position if _cam != null else Vector3.ZERO
	if _cam != null:
		# 以镜头看向地面的那一点为中心挑灯，镜头背后的灯不占名额。
		var fwd3: Vector3 = -_cam.global_transform.basis.z
		if fwd3.y < -0.05:
			focus = focus + fwd3 * (focus.y / -fwd3.y)
	var picked: Array = []
	if _art_polish and _dusk_mode and _active_cutaway_floor != -1:
		var cands: Array = []
		for lt in _lantern_lights:
			if is_instance_valid(lt) and lt.visible and lt.is_inside_tree() and lt.light_energy > 0.2:
				var d2: float = Vector2(lt.global_position.x - focus.x, lt.global_position.z - focus.z).length_squared()
				if d2 < 2500.0:
					cands.append([d2, lt.global_position])
		if is_inside_tree():
			for mk in get_tree().get_nodes_in_group("wuxia_lantern_glow"):
				# 镜头切换那一帧整块街区可能暂时隐藏，所以这里只看距离，不看可见性。
				if mk is Node3D and (mk as Node3D).is_inside_tree():
					var mp: Vector3 = (mk as Node3D).global_position
					var d2m: float = Vector2(mp.x - focus.x, mp.z - focus.z).length_squared()
					if d2m < 2500.0:
						cands.append([d2m, mp])
		cands.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for ci in range(mini(16, cands.size())):
			var gp: Vector3 = cands[ci][1]
			picked.append(Vector4(gp.x, gp.y, gp.z, 1.0))
	while picked.size() < 16:
		picked.append(Vector4(0.0, -100.0, 0.0, 0.0))
	var n_l: int = 0
	for pv in picked:
		if float((pv as Vector4).w) > 0.0:
			n_l += 1
	_sync_unit_rim_by_lanterns(picked, n_l)
	# 雨地：湿石更深、积水更平更亮、积水里有雨点涟漪和溅水，夜里积水映灯笼暖光条。
	var rain_pol: bool = _art_polish and _yanyu_rain_active
	if _batcher != null:
		for mat_v in _batcher._mat_cache.values():
			if mat_v is ShaderMaterial:
				var gm := mat_v as ShaderMaterial
				gm.set_shader_parameter("rain_polish", 1.0 if rain_pol else 0.0)
				gm.set_shader_parameter("rain_dusk", 1.0 if _dusk_mode else 0.0)
				gm.set_shader_parameter("lantern_refl_count", n_l if rain_pol else 0)
				if rain_pol:
					gm.set_shader_parameter("lantern_refl_pos", picked)
	for wm in _refl_water_mats:
		if wm == null:
			continue
		var fb_v: Variant = wm.get_shader_parameter("flower_boat_refl")
		var is_boat: bool = (fb_v != null) and float(fb_v) > 0.5
		# 第七轮后：白天倒影映的是亮房子，雨天运河 0.232→0.264 偏亮；白天倒影减到约一半。
		var ssr_v: float = (0.75 if is_boat else 0.80) if _dusk_mode else (0.50 if is_boat else 0.60)
		wm.set_shader_parameter("ssr_amount", ssr_v if _art_polish else 0.0)
		wm.set_shader_parameter("lantern_refl_amount", 2.2 if _art_polish else 0.0)
		wm.set_shader_parameter("lantern_refl_count", n_l)
		wm.set_shader_parameter("lantern_refl_pos", picked)
		wm.set_shader_parameter("rain_ripple", 1.0 if (_art_polish and _yanyu_rain_active) else 0.0)


# 第七轮后：灯笼旁 3 米内关掉环境轮廓光（显卡上灯边人物被冷色描边拉低了暖色），3–6 米渐变。
func _sync_unit_rim_by_lanterns(picked: Array, n_l: int) -> void:
	if not _art_polish:
		return
	for u in (_party + _reserve_party + _enemies + _town_npcs):
		if not is_instance_valid(u) or not u.has_method("set_env_rim_amt"):
			continue
		var k: float = 1.0
		var near: float = 0.0
		if _dusk_mode and n_l > 0:
			var up: Vector3 = (u as Node3D).global_position
			var dmin: float = 999.0
			for i in range(n_l):
				var lq: Vector4 = picked[i]
				dmin = minf(dmin, Vector2(lq.x - up.x, lq.z - up.z).length())
			k = smoothstep(3.0, 6.0, dmin)
			near = 1.0 - smoothstep(3.0, 7.5, dmin)
		u.set_env_rim_amt(u.ENV_RIM_AMT * k)
		if u.has_method("set_lantern_near"):
			u.set_lantern_near(near)


func _sync_unit_env_rims(dusk: bool, in_cellar: bool = false) -> void:
	var rim_cool := Color(0.64, 0.84, 1.0, 1.0)
	var rim_warm := Color(1.0, 0.72, 0.42, 1.0)
	var rim_torch := Color(1.0, 0.64, 0.28, 1.0)
	var rim_cellar_foe := Color(0.95, 0.56, 0.30, 1.0)
	var rim_day := Color(1.0, 0.94, 0.82, 1.0)
	for u in (_party + _reserve_party):
		if is_instance_valid(u):
			u.set_env_rim_color(rim_torch if in_cellar else (rim_warm if (dusk or _in_battle) else rim_day))
	for e in _enemies:
		if is_instance_valid(e):
			e.set_env_rim_color(rim_cellar_foe if in_cellar else (rim_cool if (dusk or _in_battle) else rim_day))
	for n in _town_npcs:
		if is_instance_valid(n):
			n.set_env_rim_color(rim_torch if in_cellar else (rim_cool if dusk else rim_day))


func _apply_lighting_mood(dusk: bool) -> void:
	_dusk_mode = dusk
	var in_cellar: bool = (_active_cutaway_floor == -1)
	_cellar_lighting_active = in_cellar
	_set_cellar_fill_lights(in_cellar)
	if in_cellar:
		# Underground Salt Cellar balanced torchlit vault: crisp cold-stone perimeter readability + warm central firelight (ZERO crushed black floor!)
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Color(0.018, 0.022, 0.030)
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.38, 0.37, 0.40)
		# 2026-12-04 收口：环境/主/辅光保持原值（加大会把精灵洗成米黄），
		# 地窖亮度改由只照场景（cull_mask=1，精灵在第 2 层）的火把点光源补足，见 _set_cellar_fill_lights()
		_env.ambient_light_energy = 0.62
		_env.tonemap_exposure = 1.08
		_env.fog_enabled = false
		_sun.shadow_enabled = false
		_sun.light_color = Color(1.0, 0.80, 0.56)
		_sun.light_energy = 0.54
		_sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
		_fill.light_color = Color(0.46, 0.60, 0.78)
		_fill.light_energy = 0.32
		_fill.rotation_degrees = Vector3(-28.0, 145.0, 0.0)
		_bounce.visible = false
		_bounce.light_energy = 0.0
		if _art_polish:
			# 美术质感轮：地窖不再像晒太阳的院子——"太阳"减弱、环境光偏冷，
			# 亮度交给看得见的火把/火盆和只照场景的补光，墙角自然暗下去
			_env.ambient_light_color = Color(0.35, 0.36, 0.42)
			_sun.light_energy = 0.42
			_fill.light_energy = 0.30
		for gr in _godrays:
			gr.visible = false
		if _tilt_mat:
			_tilt_mat.set_shader_parameter("indoor_blend", 0.18)
			_tilt_mat.set_shader_parameter("tilt_shift_enabled", 0.12 if _in_battle else 0.18)
			_tilt_mat.set_shader_parameter("vignette_outdoor", 0.055)
		for u_all_c in (_party + _reserve_party + _enemies + _town_npcs):
			if is_instance_valid(u_all_c):
				if u_all_c.has_method("set_night_blend"):
					u_all_c.set_night_blend(0.24)
				if u_all_c.has_method("set_cellar_contact_boost"):
					u_all_c.set_cellar_contact_boost(true)
		_set_rain_weather_params(false, false)
		for wmat_c in _find_all_water_canal_mats():
			wmat_c.set_shader_parameter("u_dusk_blend", 1.0 if dusk else 0.0)
		_sync_unit_env_rims(true, true)
		_refresh_top_location_label()
		return

	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.fog_enabled = true
	_sun.shadow_enabled = true
	if _tilt_mat:
		_tilt_mat.set_shader_parameter("indoor_blend", 0.0)
		_tilt_mat.set_shader_parameter("tilt_shift_enabled", 0.68 if _in_battle else 0.58)
		_tilt_mat.set_shader_parameter("vignette_outdoor", 0.115 if _in_battle else 0.075)
	if dusk:
		# Luminous Wuxia Moonlit Night: clear silhouette separation across the entire stone bridge, ZERO pitch-black crush!
		_sky_mat.sky_top_color = Color(0.08, 0.13, 0.23)
		_sky_mat.sky_horizon_color = Color(0.28, 0.26, 0.34)
		_sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.13)
		_sky_mat.ground_horizon_color = Color(0.22, 0.21, 0.26)
		_env.fog_light_color = Color(0.18, 0.23, 0.33)
		_env.fog_depth_begin = 68.0
		_env.fog_depth_end = 225.0
		_env.ambient_light_energy = 0.56
		_env.tonemap_exposure = 1.06
		_sun.light_color = Color(0.58, 0.76, 1.0)
		_sun.light_energy = 1.18
		_base_sun_energy = 1.18
		_sun.rotation_degrees = Vector3(-38.0, -130.0, 0.0)
		_fill.light_color = Color(0.42, 0.60, 0.88)
		_fill.light_energy = 0.32
		_base_fill_energy = 0.32
		_fill.rotation_degrees = Vector3(-24.0, 48.0, 0.0)
		_bounce.visible = false
		_bounce.light_energy = 0.0
		if _art_polish:
			# GPU check showed the night plaza going flat and dark (0.210 -> 0.172): AO on a moonlit scene
			# only eats the ambient that is all there is. Keep night AO near the old strength, nudge exposure.
			_env.ssao_intensity = 1.45
			_env.ssao_radius = 0.95
			_env.tonemap_exposure = 1.11
			# GPU check 6007958: plaza 0.195, just under 0.20. Lift the moon on stone and roofs, not the river.
			_sun.light_energy = 1.32
			_base_sun_energy = 1.32
		for pl in _lantern_lights:
			pl.light_energy = 3.9 if _art_polish else 2.55
			if pl is OmniLight3D:
				var opl := pl as OmniLight3D
				# Polish: warm pools around the lanterns. GPU checks: range 12 / atten 1.25 shrank them,
				# range 13.5 / atten 0.85 washed whole walls; 11 / 1.0 sits between.
				opl.omni_range = 11.0 if _art_polish else 12.0
				if _art_polish:
					opl.omni_attenuation = 1.0
				opl.distance_fade_enabled = true
				opl.distance_fade_begin = 28.0
				opl.distance_fade_length = 6.0
		for gr in _godrays:
			gr.visible = false
	else:
		_sky_mat.sky_top_color = Color(0.28, 0.45, 0.60)
		_sky_mat.sky_horizon_color = Color(0.78, 0.79, 0.73)
		_sky_mat.ground_bottom_color = Color(0.14, 0.18, 0.16)
		_sky_mat.ground_horizon_color = Color(0.66, 0.68, 0.64)
		_env.fog_light_color = Color(0.73, 0.78, 0.75)
		_env.fog_depth_begin = 115.0
		_env.fog_depth_end = 340.0
		_env.ambient_light_energy = 0.52
		_env.tonemap_exposure = 0.95
		if _art_polish:
			_env.ssao_intensity = 2.1
			_env.ssao_radius = 1.15
		_sun.light_color = Color(1.0, 0.85, 0.62)
		_sun.light_energy = 2.00
		_base_sun_energy = 2.00
		_sun.rotation_degrees = Vector3(-34.0, 38.0, 0.0)
		_fill.light_color = Color(0.44, 0.62, 0.86)
		_fill.light_energy = 0.50
		_base_fill_energy = 0.50
		_fill.rotation_degrees = Vector3(-26.0, -142.0, 0.0)
		_bounce.visible = false
		_bounce.light_energy = 0.0
		for pl in _lantern_lights:
			pl.light_energy = 0.72
			if pl is OmniLight3D:
				var opl2 := pl as OmniLight3D
				opl2.omni_range = 6.8
				if _art_polish:
					opl2.omni_attenuation = 1.0
				opl2.distance_fade_enabled = true
				opl2.distance_fade_begin = 18.0
				opl2.distance_fade_length = 5.0
		for gr in _godrays:
			gr.visible = true

	_last_indoor_light_blend = -1.0
	if not _active_cutaway_id.is_empty() and _active_cutaway_floor >= 1:
		_apply_indoor_sun_blend(1.0)
	for wmat in _find_all_water_canal_mats():
		wmat.set_shader_parameter("u_dusk_blend", 1.0 if dusk else 0.0)
	var night_val := (0.34 if (not _active_cutaway_id.is_empty() and _active_cutaway_floor >= 1) else 1.0) if dusk else 0.0
	for u_all in (_party + _reserve_party + _enemies + _town_npcs):
		if is_instance_valid(u_all):
			if u_all.has_method("set_night_blend"):
				u_all.set_night_blend(night_val)
			if u_all.has_method("set_cellar_contact_boost"):
				u_all.set_cellar_contact_boost(false)
	_sync_unit_env_rims(dusk, false)
	_apply_yanyu_default_rain_weather()


func _set_rain_weather_params(active: bool, dusk: bool, fixed_rain_t: float = 0.0) -> void:
	_yanyu_rain_active = active
	var rain_i := 0.72 if active else 0.0
	var mist_i := 0.40 if active else 0.0
	var halo_i := 0.75 if active else 0.0
	var wet_i := 0.82 if active else 0.0
	if _batcher != null:
		for mat_v in _batcher._mat_cache.values():
			if mat_v is ShaderMaterial:
				(mat_v as ShaderMaterial).set_shader_parameter("rain_wetness", wet_i)
	if _tilt_mat != null:
		_tilt_mat.set_shader_parameter("rain_intensity", rain_i)
		_tilt_mat.set_shader_parameter("mist_intensity", mist_i)
		_tilt_mat.set_shader_parameter("lantern_halo", halo_i)
		_tilt_mat.set_shader_parameter("rain_dusk", 1.0 if dusk else 0.0)
		_tilt_mat.set_shader_parameter("rain_time", fixed_rain_t)
	_sync_water_reflections()


func _apply_yanyu_default_rain_weather(fixed_rain_t: float = 0.0) -> void:
	# Yanyu Boat Crossing defaults to Misty Rain Option A outdoors; Qingxi keeps original dry morning/sunny/night states!
	var in_yanyu_outdoors: bool = (_active_world_node == "yanyu_boat") and _active_cutaway_id.is_empty() and (_active_cutaway_floor != -1)
	if not in_yanyu_outdoors:
		if _sun != null:
			_sun.shadow_opacity = 1.0
			_sun.shadow_blur = 1.0
		_set_rain_weather_params(false, _dusk_mode, 0.0)
		return
	if _env != null and _sun != null and _fill != null:
		# 第八轮后：雨天云层厚，影子淡而软（不透明度约 0.55、边缘模糊加大）。
		if WuxiaChineseBuildingKit.ART_POLISH:
			_sun.shadow_opacity = 0.55 if not _dusk_mode else 0.65
			_sun.shadow_blur = 3.0
		_env.fog_enabled = true
		if _dusk_mode:
			_env.fog_light_color = Color(0.24, 0.33, 0.44)
			_env.fog_depth_begin = 24.0
			_env.fog_depth_end = 132.0
			_env.ambient_light_energy = 0.78
			_env.tonemap_exposure = 1.24
			_sun.light_energy = 1.36
			_base_sun_energy = 1.36
			_fill.light_energy = 0.48
			_base_fill_energy = 0.48
			for pl in _lantern_lights:
				pl.light_energy = 3.20
			for u_rn in (_party + _reserve_party + _enemies + _town_npcs):
				if is_instance_valid(u_rn) and u_rn.has_method("set_night_blend"):
					u_rn.set_night_blend(0.58)
		else:
			_sky_mat.sky_top_color = Color(0.32, 0.44, 0.52)
			_sky_mat.sky_horizon_color = Color(0.64, 0.71, 0.74)
			_env.fog_light_color = Color(0.60, 0.68, 0.71)
			_env.fog_depth_begin = 26.0
			_env.fog_depth_end = 138.0
			_env.ambient_light_energy = 0.62
			_env.tonemap_exposure = 0.96
			_sun.light_color = Color(0.82, 0.88, 0.94)
			_sun.light_energy = 1.28
			_base_sun_energy = 1.28
			for pl2 in _lantern_lights:
				pl2.light_energy = 2.05
	_set_rain_weather_params(true, _dusk_mode, fixed_rain_t)


var _cellar_road_overlay: Node3D = null
var _vig_extra_now: float = 0.0
var _scene_grade_key: int = -1
var _cellar_fill_root: Node3D = null
# 药铺地下盐窖（X[-44..-20], Z[17..35], 地面 Y≈-3.4）火把补光点位
const CELLAR_FILL_POINTS := [Vector3(-40.0, -1.3, 21.0), Vector3(-32.0, -1.3, 21.0), Vector3(-24.0, -1.3, 21.0),
	Vector3(-40.0, -1.3, 30.5), Vector3(-32.0, -1.3, 30.5), Vector3(-24.0, -1.3, 30.5)]
const CELLAR_FILL_ENERGY := 12.0
const CELLAR_FILL_RANGE := 11.0


func _set_cellar_fill_lights(on: bool) -> void:
	if _cellar_fill_root == null or not is_instance_valid(_cellar_fill_root):
		if not on:
			return
		_cellar_fill_root = Node3D.new()
		_cellar_fill_root.name = "CellarTorchFillLights"
		add_child(_cellar_fill_root)
		for i in range(CELLAR_FILL_POINTS.size()):
			var ol := OmniLight3D.new()
			ol.position = CELLAR_FILL_POINTS[i]
			ol.light_color = Color(1.0, 0.74, 0.46)
			ol.light_energy = CELLAR_FILL_ENERGY
			ol.omni_range = CELLAR_FILL_RANGE
			ol.omni_attenuation = 0.9
			if _art_polish:
				# 光池更集中：火把下亮、两灯之间和墙角暗
				ol.light_energy = CELLAR_FILL_ENERGY * 2.2
				ol.omni_attenuation = 1.55
			ol.shadow_enabled = false
			ol.light_specular = 0.25
			# 只照第 1 层（石墙、地面、道具），不照第 2 层的角色精灵，避免把人物洗成米黄
			ol.light_cull_mask = 1
			_cellar_fill_root.add_child(ol)
	_cellar_fill_root.visible = on


func _sync_cellar_road_overlay() -> void:
	if _cellar_road_overlay == null or not is_instance_valid(_cellar_road_overlay):
		if (Engine.get_process_frames() % 30) != 0:
			return
		_cellar_road_overlay = find_child("CellarRoadOverlay", true, false) as Node3D
		if _cellar_road_overlay == null:
			return
	var want_vis: bool = _active_cutaway_floor != -1
	if _cellar_road_overlay.visible != want_vis:
		_cellar_road_overlay.visible = want_vis


func _context_exposure_target() -> float:
	var tgt: float = 1.0
	# 具名遭遇战按战斗表定值（优先于所在室内的取值，避免叠加过亮）
	# 美术质感轮：地窖光池更集中、四角加了暗角后，整体曝光补到 ×1.44，保住 ta_lock 0.24 亮度下限
	var cellar_k: float = 1.46 if _art_polish else 1.0
	if _in_battle and CTX_EXPOSURE_BATTLE.has(_active_encounter_id):
		var bk: float = float(CTX_EXPOSURE_BATTLE[_active_encounter_id])
		return bk * (cellar_k if _active_encounter_id == "cellar" else 1.0)
	if _active_cutaway_floor == -1 or _cellar_lighting_active:
		tgt = maxf(tgt, CTX_EXPOSURE_CELLAR * cellar_k)
	elif not _active_cutaway_id.is_empty():
		var ib: float = clampf(_last_indoor_light_blend, 0.0, 1.0)
		var k_in: float = CTX_EXPOSURE_INTERIOR_DUSK if _dusk_mode else CTX_EXPOSURE_INTERIOR_DAY
		k_in = maxf(k_in, float(CTX_EXPOSURE_CUTAWAY.get(_active_cutaway_id, 1.0)))
		# 第十轮后：花船二楼剖面在显卡上 0.239，差一点低于 0.240 下限：二楼单独补约 7%（第十一轮显卡 0.241 只多 0.001，再加 3%）
		if _art_polish and _active_cutaway_id == "yanyu_flower_boat" and _active_cutaway_floor == 2:
			k_in *= 1.07
		tgt = maxf(tgt, lerpf(1.0, k_in, ib))
	elif _art_polish and _yanyu_rain_active and not _dusk_mode:
		# 第十轮后：雨天水洼压暗约两成后街面整体掉了约 1.5%，室外雨天整体曝光补 4%（第十一轮去掉米白反光边后再补 1.5%；显卡要求街道 ≥0.287）
		tgt = 1.04
	return tgt


func _update_context_exposure(_delta: float) -> void:
	if _cam_attrs == null:
		return
	# 与灯光切换同帧生效（进出地窖/开战时灯光是一帧切换的，插值会造成整屏闪白/闪黑）；
	# 剖切室内的过渡本身已由 indoor blend 平滑。游玩与 capture 走同一条路径。
	_ctx_exposure_mult = _context_exposure_target()
	if absf(_cam_attrs.exposure_multiplier - _ctx_exposure_mult) > 0.002:
		_cam_attrs.exposure_multiplier = _ctx_exposure_mult
	if _art_polish and _tilt_mat != null:
		# Cellar: extra vignette so the room corners sink into dark while torch pools stay readable.
		var vb: float = 0.46 if (_cellar_lighting_active or (_in_battle and _active_encounter_id == "cellar")) else 0.0
		if absf(_vig_extra_now - vb) > 0.001:
			_vig_extra_now = vb
			_tilt_mat.set_shader_parameter("vignette_extra", vb)
			# Cellar: softer highlight shoulder so the yellow paper and salt-sack tops on the tables do not clip
			# to white under the stronger torch pools (GPU check: near-white 0.49% -> 0.91%).
			_tilt_mat.set_shader_parameter("hl_knee", 0.78 if vb > 0.0 else 0.88)
		# 第七轮后：分场景调色——白天偏暖、夜里偏冷（亮部保留灯笼暖色）、雨天灰绿（去饱和），地窖不动。
		var g_key: int = 0
		var g_col := Vector4(1.0, 1.0, 1.0, 0.0)
		var g_hi: float = 0.0
		if vb > 0.0:
			# 第九轮后：地窖冷暖分开——暗处石墙偏冷青灰，火把照亮处保留暖橙（亮度不变）。
			# 第十轮后：显卡上暗部红/蓝仍 2.07（几乎没冷下来）：暗部明显压成冷青蓝，亮度 0.45 以上的火光处整片保留暖橙（0.20–0.45 之间渐变）。
			g_key = 5
			g_col = Vector4(0.72, 0.97, 1.40, 0.14)
			g_hi = 1.0
		elif _yanyu_rain_active:
			g_key = 3 if _dusk_mode else 2
			# 第九轮后：雨夜暗部更冷、灯笼暖光留得更多，冷暖对比更明显。
			g_col = Vector4(0.91, 0.99, 1.08, 0.14) if _dusk_mode else Vector4(0.97, 1.01, 0.96, 0.14)
			g_hi = 0.85 if _dusk_mode else 0.0
		elif _dusk_mode:
			g_key = 4
			g_col = Vector4(0.94, 0.985, 1.06, 0.04)
			g_hi = 0.85
		else:
			g_key = 1
			g_col = Vector4(1.04, 1.005, 0.945, 0.0)
		if g_key != _scene_grade_key:
			_scene_grade_key = g_key
			_tilt_mat.set_shader_parameter("scene_grade", g_col)
			_tilt_mat.set_shader_parameter("scene_grade_amt", 0.0 if g_key == 0 else 1.0)
			_tilt_mat.set_shader_parameter("scene_grade_hi_keep", g_hi)
			_tilt_mat.set_shader_parameter("scene_grade_range", Vector2(0.20, 0.45) if g_key == 5 else Vector2(0.22, 0.55))


func _apply_indoor_sun_blend(ib: float) -> void:
	if _cellar_lighting_active or _sun == null or _fill == null:
		return
	var b := clampf(ib, 0.0, 1.0)
	if absf(b - _last_indoor_light_blend) <= 0.004:
		return
	_last_indoor_light_blend = b
	# Smoothly attenuate outdoor sunlight inside roofed cutaway halls while preserving lantern/dusk readability (never black-crush dark cloaks!)
	var sun_min_ratio: float = 0.44 if _dusk_mode else 0.24
	var fill_min_ratio: float = 0.86 if _dusk_mode else 0.52
	_sun.light_energy = lerpf(_base_sun_energy, _base_sun_energy * sun_min_ratio, b)
	_fill.light_energy = lerpf(_base_fill_energy, _base_fill_energy * fill_min_ratio, b)
	if _dusk_mode:
		var nb_in: float = lerpf(1.0, 0.34, b)
		for u_nb in (_party + _reserve_party + _enemies + _town_npcs):
			if is_instance_valid(u_nb) and u_nb.has_method("set_night_blend"):
				u_nb.set_night_blend(nb_in)
	_refresh_top_location_label()


func _refresh_top_location_label() -> void:
	if _top_title_lbl == null:
		return
	var lp_title: Vector3 = _party[_active_party_idx].position if not _party.is_empty() else Vector3.ZERO
	var chunk_txt: String = _chunk_mgr.get_current_chunk_title(lp_title) if (_chunk_mgr != null and not _party.is_empty()) else "青溪渡"
	_last_chunk_title = chunk_txt
	if _in_battle:
		if _active_encounter_id == "inn_2f":
			_top_title_lbl.text = "醉月客栈二楼 - 激战"
		elif _active_encounter_id == "cellar":
			_top_title_lbl.text = "药铺地下盐窖 - 激战"
		elif _active_encounter_id == "yanyu_boat_ambush":
			_top_title_lbl.text = "听月画舫 - 水上激战"
		elif _active_encounter_id == "yanyu_watergate":
			_top_title_lbl.text = "九渡总闸房 - 激战"
		else:
			var near_b: bool = Vector2(_battle_anchor.x - (-2.0), _battle_anchor.z).length() <= 22.0
			if near_b:
				_top_title_lbl.text = "%s - %s" % [chunk_txt, "拱桥夜战" if _dusk_mode else "拱桥激战"]
			else:
				_top_title_lbl.text = "%s - 原地激战" % chunk_txt
	elif not _active_cutaway_title.is_empty():
		_top_title_lbl.text = _active_cutaway_title
	else:
		var is_yanyu: bool = lp_title.x >= 110.0
		var mode_txt := ("烟雨灯影" if is_yanyu else "暮色华灯") if _dusk_mode else ("烟雨水街" if is_yanyu else "晨雾清溪")
		_top_title_lbl.text = "%s - %s" % [chunk_txt, mode_txt]


func _build_atmosphere_effects() -> void:
	var fx := Node3D.new()
	fx.name = "AtmosphereFX"
	add_child(fx)
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = load("res://shaders/r34_wuxia/wuxia_godray_v2.gdshader")
	ray_mat.set_shader_parameter("ray_color", Color(1.0, 0.86, 0.58))
	ray_mat.set_shader_parameter("intensity", 0.088)
	# Place ethereal morning light shafts ONLY over open plazas/river (ZERO shafts intersecting any roof!)
	for pos: Vector3 in [Vector3(-16.0, 11.5, 6.0), Vector3(0.0, 11.8, -4.0), Vector3(16.0, 11.5, 4.0)]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.6
		cm.bottom_radius = 4.6
		cm.height = 18.0
		cm.cap_top = false
		cm.cap_bottom = false
		mi.mesh = cm
		mi.material_override = ray_mat
		mi.position = pos
		mi.rotation_degrees = Vector3(22.0, -24.0, -34.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(mi)
		_godrays.append(mi)

	var gp := GPUParticles3D.new()
	gp.amount = 72
	gp.lifetime = 9.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(72.0, 8.0, 72.0)
	pm.direction = Vector3(0.42, -0.22, 0.18)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 0.95
	pm.gravity = Vector3(0.0, -0.04, 0.0)
	pm.scale_min = 0.06
	pm.scale_max = 0.11
	pm.color = Color(0.86, 0.90, 0.78, 0.46)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.vertex_color_use_as_albedo = true
	var mote_g := GradientTexture2D.new()
	mote_g.fill = GradientTexture2D.FILL_RADIAL
	mote_g.fill_from = Vector2(0.5, 0.5)
	mote_g.fill_to = Vector2(0.5, 0.04)
	var mote_grad := Gradient.new()
	mote_grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.92), Color(1.0, 1.0, 1.0, 0.0)])
	mote_g.gradient = mote_grad
	qmat.albedo_texture = mote_g
	qm.material = qmat
	gp.draw_pass_1 = qm
	gp.position = Vector3(0.0, 6.5, 0.0)
	fx.add_child(gp)


func _spawn_units_and_case_props() -> void:
	_units_root = Node3D.new()
	_units_root.name = "CRPGUnits"
	add_child(_units_root)
	var units_root := _units_root

	for p: Dictionary in _data.get("party", []):
		var u = CRPGUnitScript.new()
		u.setup_from_dict(p, true, _font_body, false)
		units_root.add_child(u)
		_party.append(u)

	for e: Dictionary in _data.get("enemies", []):
		var u = CRPGUnitScript.new()
		u.setup_from_dict(e, false, _font_body, false)
		units_root.add_child(u)
		_enemies.append(u)
		_enemy_initial_states[String(u.unit_id)] = {"pos": u.position, "facing": u._facing_world}

	for n: Dictionary in _data.get("town_npcs", []):
		var u = CRPGUnitScript.new()
		u.setup_from_dict(n, false, _font_body, true)
		units_root.add_child(u)
		_town_npcs.append(u)

	_register_alt_label(Vector3(-8.4, 1.35, 11.2), "【无名浮尸】按 E 剖验")
	_register_alt_label(Vector3(-0.4, 4.45, 0.0), "【黑面曹 · 盐帮头目】按 E 交涉", "boss_cao")
	_register_alt_label(Vector3(-6.4, 2.55, 20.5), "【青溪老船夫】按 E 打听", "boatman_wu")
	_register_alt_label(Vector3(-9.2, 1.35, -0.4), "【花雕酒坛 ×3】碎泼燃火")


func _register_alt_label(pos: Vector3, txt: String, owner_uid: String = "") -> void:
	_alt_items.append({"pos": pos, "text": txt, "owner_uid": owner_uid})


func _build_combat_visual_helpers() -> void:
	# Dedicated Wuxia Combat VFX Controller (pooled knockback arc, palm shockwaves, ink slashes, execute cross, projectiles)
	_combat_vfx = WuxiaCombatVfxScript.new()
	_combat_vfx.name = "WuxiaCombatVfx"
	add_child(_combat_vfx)
	_combat_vfx.setup(self)

	# M4-A DOS2 Tactical Engine (filtered ground raycast, A* path ribbon, AoE decal, pre-cast predictor)
	_dos2_tactics = WuxiaDos2TacticsScript.new()
	_dos2_tactics.name = "WuxiaDos2Tactics"
	add_child(_dos2_tactics)
	_dos2_tactics.setup(self)

	# Calligraphic Bagua Ink Tactical Range Decal (replaces harsh 1px white Torus!)
	_range_ring = MeshInstance3D.new()
	_range_ring.name = "BaguaRangeRing"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	pm.subdivide_width = 56
	pm.subdivide_depth = 56
	_range_ring.mesh = pm
	_range_ring_mat = ShaderMaterial.new()
	_range_ring_mat.shader = load(TACTICAL_RING_SHADER_PATH)
	_range_ring_mat.render_priority = -1
	_range_ring_mat.set_shader_parameter("mode", 1)
	_range_ring_mat.set_shader_parameter("main_color", Color(0.88, 0.78, 0.56, 0.62))
	_range_ring_mat.set_shader_parameter("ink_color", Color(0.05, 0.045, 0.04, 0.76))
	_range_ring_mat.set_shader_parameter("pulse_speed", 1.4)
	_range_ring_mat.set_shader_parameter("intensity", 1.0)
	_range_ring.material_override = _range_ring_mat
	_range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_range_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_range_ring.visible = false
	add_child(_range_ring)

	# Restrained Warm Active-Turn Follow Light (tightly attenuated so ZERO light leaks under the arch bridge onto water!)
	_active_turn_light = OmniLight3D.new()
	_active_turn_light.name = "ActiveTurnKeyLight"
	_active_turn_light.light_color = Color(1.0, 0.86, 0.62)
	_active_turn_light.light_energy = 0.55
	_active_turn_light.omni_range = 3.2
	_active_turn_light.omni_attenuation = 2.4
	_active_turn_light.shadow_enabled = false
	_active_turn_light.visible = false
	add_child(_active_turn_light)

	_preview_lbl = Label3D.new()
	_preview_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_preview_lbl.no_depth_test = true
	_preview_lbl.pixel_size = 0.01
	_preview_lbl.font_size = 26
	_preview_lbl.outline_size = 10
	_preview_lbl.outline_modulate = Color(0.04, 0.02, 0.02, 0.96)
	_preview_lbl.modulate = Color(1.0, 0.76, 0.24)
	if _font_body:
		_preview_lbl.font = _font_body
	_preview_lbl.visible = false
	add_child(_preview_lbl)


func _register_pois() -> void:
	_pois = [
		{"pos": Vector3(-8.4, 0.1, 11.2), "hint": "[E] 查验青溪河畔无名浮尸（支持苏半夏/陆青霜代检）", "dialogue_id": "corpse_case", "radius": 3.5},
		{"pos": Vector3(-5.6, 0.65, 0.0), "hint": "[E] 与桥头盐帮头目「黑面曹」交涉或拔剑开战", "dialogue_id": "bridge_confront", "radius": 3.8},
		{"pos": Vector3(-0.4, 1.65, 0.0), "hint": "[E] 与桥顶盐帮头目「黑面曹」摊牌", "dialogue_id": "bridge_confront", "radius": 3.8},
	]
	for n: Dictionary in _data.get("town_npcs", []):
		var sp: Array = n.get("spawn", [0.0, 0.1, 0.0])
		_pois.append({
			"pos": Vector3(float(sp[0]), float(sp[1]), float(sp[2])),
			"hint": String(n.get("hint", "[E] 交谈")),
			"dialogue_id": String(n.get("dialogue_id", "")),
			"npc_id": String(n.get("id", "")),
			"radius": 3.4,
		})
	for cp: Dictionary in _chunk_mgr.all_pois:
		_pois.append(cp)


func _make_ink_style(bg: Color = Color(0.08, 0.085, 0.08, 0.86), border: Color = Color(0.72, 0.61, 0.40, 0.85), bw: int = 1) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.set_corner_radius_all(5)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	return st


func _build_camera_and_crpg_ui() -> void:
	_cam_pivot = Node3D.new()
	add_child(_cam_pivot)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.near = 0.25
	_cam.far = 380.0
	# True hardware DEPTH_TEXTURE focal-plane DOF (replaces 6-tap screen uv.y blur per TA v2!)
	_cam_attrs = CameraAttributesPractical.new()
	_cam_attrs.dof_blur_far_enabled = true
	_cam_attrs.dof_blur_far_distance = 44.0
	_cam_attrs.dof_blur_far_transition = 28.0
	_cam_attrs.dof_blur_near_enabled = true
	_cam_attrs.dof_blur_near_distance = 7.5
	_cam_attrs.dof_blur_near_transition = 4.5
	_cam_attrs.dof_blur_amount = 0.055
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_MEDIUM if _art_polish else RenderingServer.DOF_BLUR_QUALITY_LOW, true)
	_cam.attributes = _cam_attrs
	_cam_pivot.add_child(_cam)
	_update_camera()

	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)

	# R27 Octopath II Split-Tone Grade & Central 0-Blur Edge-Only Tilt-Shift Post-Processing!
	var post := ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tilt_mat = ShaderMaterial.new()
	_tilt_mat.shader = load("res://shaders/r34_wuxia/wuxia_post_grade_v2.gdshader")
	_tilt_mat.set_shader_parameter("tilt_shift_enabled", 0.72)
	_tilt_mat.set_shader_parameter("grade_enabled", 1.0)
	_tilt_mat.set_shader_parameter("blur_radius_px", 3.6)
	_tilt_mat.set_shader_parameter("vignette_outdoor", 0.075)
	if _art_polish:
		# 美术质感轮：中间调局部对比 + 静态胶片颗粒 + 高光软肩 + 暗部降饱和 + 室内/战斗暗角加深
		_tilt_mat.set_shader_parameter("clarity", 0.22)
		_tilt_mat.set_shader_parameter("grain", 0.012)
		_tilt_mat.set_shader_parameter("hl_knee", 0.88)
		_tilt_mat.set_shader_parameter("shadow_desat", 0.12)
		_tilt_mat.set_shader_parameter("vignette_indoor", 0.17)
		_tilt_mat.set_shader_parameter("vignette_battle", 0.15)
	post.material = _tilt_mat
	_ui_layer.add_child(post)

	# 2D Projected Compact HP (6px) + Separated Poise (4px) Unit Bars + Crisp Anchor Stem (0 glyph dependency!)
	var all_u: Array = _party + _enemies
	for u in all_u:
		var bar_w: float = 92.0 if u.is_boss else 74.0
		var holder := VBoxContainer.new()
		holder.visible = false
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_theme_constant_override("separation", 1)

		var name_bg := PanelContainer.new()
		name_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nb_st := StyleBoxFlat.new()
		nb_st.bg_color = Color(0.032, 0.058, 0.074, 0.90)
		nb_st.border_color = Color(0.42, 0.62, 0.64, 0.82) if u.is_player else Color(0.76, 0.34, 0.28, 0.86)
		nb_st.set_border_width_all(1)
		nb_st.set_corner_radius_all(3)
		nb_st.content_margin_left = 5
		nb_st.content_margin_right = 5
		nb_st.content_margin_top = 0
		nb_st.content_margin_bottom = 0
		name_bg.add_theme_stylebox_override("panel", nb_st)
		holder.add_child(name_bg)

		var name_row := HBoxContainer.new()
		name_row.alignment = BoxContainer.ALIGNMENT_CENTER
		name_row.add_theme_constant_override("separation", 4)
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_bg.add_child(name_row)

		var ulbl := Label.new()
		ulbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if _font_body:
			ulbl.add_theme_font_override("font", _font_body)
		ulbl.add_theme_font_size_override("font_size", 12)
		ulbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86) if u.is_player else Color(1.0, 0.86, 0.78))
		ulbl.add_theme_color_override("font_outline_color", Color(0.03, 0.025, 0.02, 0.98))
		ulbl.add_theme_constant_override("outline_size", 4)
		name_row.add_child(ulbl)

		var break_badge := PanelContainer.new()
		break_badge.visible = false
		break_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bb_st := StyleBoxFlat.new()
		bb_st.bg_color = Color(0.76, 0.16, 0.08, 0.96)
		bb_st.border_color = Color(1.0, 0.86, 0.30, 0.98)
		bb_st.set_border_width_all(1)
		bb_st.set_corner_radius_all(2)
		bb_st.content_margin_left = 4
		bb_st.content_margin_right = 4
		bb_st.content_margin_top = 0
		bb_st.content_margin_bottom = 0
		break_badge.add_theme_stylebox_override("panel", bb_st)
		var bb_lbl := Label.new()
		bb_lbl.text = "破势"
		if _font_body:
			bb_lbl.add_theme_font_override("font", _font_body)
		bb_lbl.add_theme_font_size_override("font_size", 10)
		bb_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
		bb_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.02, 0.95))
		bb_lbl.add_theme_constant_override("outline_size", 2)
		break_badge.add_child(bb_lbl)
		name_row.add_child(break_badge)

		var bar_bg := PanelContainer.new()
		bar_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bar_bg.custom_minimum_size = Vector2(bar_w + 4.0, 15.0)
		var b_st := StyleBoxFlat.new()
		b_st.bg_color = Color(0.05, 0.045, 0.04, 0.92)
		b_st.border_color = Color(0.76, 0.62, 0.36, 0.92) if u.is_boss else Color(0.68, 0.56, 0.34, 0.88)
		b_st.set_border_width_all(1)
		b_st.set_corner_radius_all(2)
		b_st.content_margin_left = 1; b_st.content_margin_right = 1; b_st.content_margin_top = 1; b_st.content_margin_bottom = 1
		bar_bg.add_theme_stylebox_override("panel", b_st)
		holder.add_child(bar_bg)

		var b_vb := VBoxContainer.new()
		b_vb.add_theme_constant_override("separation", 0)
		bar_bg.add_child(b_vb)

		var hp_bg := ColorRect.new(); hp_bg.custom_minimum_size = Vector2(bar_w, 6.0); hp_bg.color = Color(0.16, 0.09, 0.09, 0.95); b_vb.add_child(hp_bg)
		var hp_fg := ColorRect.new(); hp_fg.size = Vector2(bar_w, 6.0); hp_fg.color = Color(0.28, 0.82, 0.50) if u.is_player else Color(0.88, 0.24, 0.18); hp_bg.add_child(hp_fg)
		var hp_hi := ColorRect.new(); hp_hi.size = Vector2(bar_w, 2.0); hp_hi.color = Color(1.0, 1.0, 1.0, 0.22); hp_bg.add_child(hp_hi)

		var sep_ln := ColorRect.new(); sep_ln.custom_minimum_size = Vector2(bar_w, 1.0); sep_ln.color = Color(0.03, 0.025, 0.02, 0.98); b_vb.add_child(sep_ln)

		var ps_bg := ColorRect.new(); ps_bg.custom_minimum_size = Vector2(bar_w, 4.0); ps_bg.color = Color(0.13, 0.13, 0.14, 0.95); b_vb.add_child(ps_bg)
		var ps_fg := ColorRect.new(); ps_fg.size = Vector2(bar_w, 4.0); ps_fg.color = Color(1.0, 0.82, 0.28) if u.is_player else Color(0.92, 0.96, 1.0); ps_bg.add_child(ps_fg)

		var pin_col := Color(0.46, 0.82, 0.76, 0.92) if u.is_player else Color(0.92, 0.42, 0.32, 0.92)
		var pin_box := VBoxContainer.new()
		pin_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pin_box.alignment = BoxContainer.ALIGNMENT_CENTER
		pin_box.add_theme_constant_override("separation", 0)
		pin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pin_top := ColorRect.new(); pin_top.custom_minimum_size = Vector2(6.0, 2.0); pin_top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; pin_top.color = pin_col; pin_top.mouse_filter = Control.MOUSE_FILTER_IGNORE; pin_box.add_child(pin_top)
		var pin_tip := ColorRect.new(); pin_tip.custom_minimum_size = Vector2(2.0, 3.0); pin_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; pin_tip.color = pin_col; pin_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE; pin_box.add_child(pin_tip)
		holder.add_child(pin_box)

		_ui_layer.add_child(holder)
		_unit_bar_widgets[u.unit_id] = {
			"root": holder,
			"label": ulbl,
			"badge": break_badge,
			"hp": hp_fg,
			"hp_hi": hp_hi,
			"poise": ps_fg,
			"ps_bg": ps_bg,
			"bar_w": bar_w,
		}

	# M4-B Zone 1: Permanent B2「玄铁冰裂玉匣」Left Chainable Party Column (ALWAYS visible in Combat & Exploration!)
	_left_hud_col = VBoxContainer.new()
	_left_hud_col.position = Vector2(18, 14)
	_left_hud_col.add_theme_constant_override("separation", 6)
	_ui_layer.add_child(_left_hud_col)

	var title_panel := PanelContainer.new()
	title_panel.custom_minimum_size = Vector2(226, 44)
	title_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 14, 5))
	_left_hud_col.add_child(title_panel)

	_top_title_lbl = Label.new()
	_top_title_lbl.text = "青溪渡 - 晨雾清溪"
	_top_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_brush:
		_top_title_lbl.add_theme_font_override("font", _font_brush)
	_top_title_lbl.add_theme_font_size_override("font_size", 22)
	_top_title_lbl.add_theme_color_override("font_color", Color(0.93, 0.96, 0.96))
	title_panel.add_child(_top_title_lbl)

	_party_box = VBoxContainer.new()
	_party_box.add_theme_constant_override("separation", 0)
	_left_hud_col.add_child(_party_box)
	_rebuild_party_cards_ui()

	# B2 Chain/Unchain Party Toggle + Party Roster ([P]) Side-by-Side Row under left column (hidden during battle!)
	var latch_row := HBoxContainer.new()
	latch_row.add_theme_constant_override("separation", 6)
	_left_hud_col.add_child(latch_row)
	_left_latch_row = latch_row

	_left_split_latch = Button.new()
	_left_split_latch.text = "连阵 [Tab]"
	_left_split_latch.custom_minimum_size = Vector2(108, 28)
	_left_split_latch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CRPGWuxiaTheme.style_button(_left_split_latch, "ink", _font_body, 12)
	_left_split_latch.pressed.connect(_toggle_split_party)
	latch_row.add_child(_left_split_latch)
	_split_btn = _left_split_latch

	_roster_hud_btn = Button.new()
	_roster_hud_btn.text = "编队 %d/4 [P]" % _party.size()
	_roster_hud_btn.custom_minimum_size = Vector2(114, 28)
	_roster_hud_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CRPGWuxiaTheme.style_button(_roster_hud_btn, "gold", _font_body, 12)
	_roster_hud_btn.pressed.connect(_toggle_party_roster_action)
	latch_row.add_child(_roster_hud_btn)

	# M6 Top-Right Dynamic Exploration Quest Objective Plaque (clickable to open [J] Quest Log!)
	_quest_plaque = PanelContainer.new()
	_quest_plaque.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_quest_plaque.offset_left = -352
	_quest_plaque.offset_right = -18
	_quest_plaque.offset_top = 14
	_quest_plaque.offset_bottom = 94
	_quest_plaque.mouse_filter = Control.MOUSE_FILTER_STOP
	_quest_plaque.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 14, 7))
	_quest_plaque.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not _in_battle and not _dialogue_ui.is_open() and not _world_map_ui.visible and not _is_defeat_overlay_open():
				if _sfx != null:
					_sfx.play("ui_click")
				_toggle_quest_log_action()
	)
	_ui_layer.add_child(_quest_plaque)
	var qvb := VBoxContainer.new()
	qvb.add_theme_constant_override("separation", 3)
	qvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_plaque.add_child(qvb)
	var q_hdr := HBoxContainer.new()
	q_hdr.add_theme_constant_override("separation", 6)
	q_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qvb.add_child(q_hdr)
	_quest_title_lbl = Label.new()
	_quest_title_lbl.text = "主线 · 青溪夜尸 · 盐引迷踪"
	_quest_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font_body:
		_quest_title_lbl.add_theme_font_override("font", _font_body)
	_quest_title_lbl.add_theme_font_size_override("font_size", 13)
	_quest_title_lbl.add_theme_color_override("font_color", Color(0.94, 0.84, 0.56))
	q_hdr.add_child(_quest_title_lbl)
	_quest_badge_lbl = Label.new()
	_quest_badge_lbl.text = "[J] 卷宗"
	_quest_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font_body:
		_quest_badge_lbl.add_theme_font_override("font", _font_body)
	_quest_badge_lbl.add_theme_font_size_override("font_size", 11)
	_quest_badge_lbl.add_theme_color_override("font_color", Color(0.46, 0.92, 0.78))
	q_hdr.add_child(_quest_badge_lbl)
	_quest_sub_lbl = Label.new()
	_quest_sub_lbl.text = "查验河畔浮尸，或前往拱桥与黑面曹交涉"
	_quest_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font_body:
		_quest_sub_lbl.add_theme_font_override("font", _font_body)
	_quest_sub_lbl.add_theme_font_size_override("font_size", 12)
	_quest_sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.87))
	qvb.add_child(_quest_sub_lbl)

	# M4-B Centered Calligraphic Turn-Transition Banner (glides smoothly on turn changes!)
	_turn_banner = PanelContainer.new()
	_turn_banner.visible = false
	_turn_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_turn_banner.offset_left = -210
	_turn_banner.offset_right = 210
	_turn_banner.offset_top = 194
	_turn_banner.offset_bottom = 244
	_turn_banner.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("gold", 18, 6))
	_ui_layer.add_child(_turn_banner)
	_turn_banner_lbl = Label.new()
	_turn_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_brush:
		_turn_banner_lbl.add_theme_font_override("font", _font_brush)
	_turn_banner_lbl.add_theme_font_size_override("font_size", 28)
	_turn_banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_turn_banner.add_child(_turn_banner_lbl)

	# Ultra-Slim B2 Bottom-Right Exploration Pill (grows LEFTWARD so right-edge buttons NEVER clip offscreen!)
	_bottom_hotkey_pill = PanelContainer.new()
	_bottom_hotkey_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bottom_hotkey_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bottom_hotkey_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_hotkey_pill.offset_left = -980
	_bottom_hotkey_pill.offset_right = -18
	_bottom_hotkey_pill.offset_top = -54
	_bottom_hotkey_pill.offset_bottom = -14
	_bottom_hotkey_pill.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 14, 6))
	_ui_layer.add_child(_bottom_hotkey_pill)
	_quick_panel = _bottom_hotkey_pill

	var quick_hb := HBoxContainer.new()
	quick_hb.alignment = BoxContainer.ALIGNMENT_END
	quick_hb.add_theme_constant_override("separation", 6)
	_bottom_hotkey_pill.add_child(quick_hb)

	_explore_hotkey_lbl = Label.new()
	_explore_hotkey_lbl.text = "[WASD/点地] 移动 · [1-4] 切人 · [F] 偷袭 · [Alt] 显影 · 屋门直入"
	if _font_body:
		_explore_hotkey_lbl.add_theme_font_override("font", _font_body)
	_explore_hotkey_lbl.add_theme_font_size_override("font_size", 12)
	_explore_hotkey_lbl.add_theme_color_override("font_color", Color(0.86, 0.93, 0.93))
	quick_hb.add_child(_explore_hotkey_lbl)

	_quest_hud_btn = Button.new()
	_quest_hud_btn.text = "卷宗 [J]"
	CRPGWuxiaTheme.style_button(_quest_hud_btn, "jade", _font_body, 12)
	_quest_hud_btn.pressed.connect(_toggle_quest_log_action)
	quick_hb.add_child(_quest_hud_btn)

	_stealth_hud_btn = Button.new()
	_stealth_hud_btn.text = "潜行 [C]"
	CRPGWuxiaTheme.style_button(_stealth_hud_btn, "ink", _font_body, 12)
	_stealth_hud_btn.pressed.connect(_toggle_stealth_action)
	quick_hb.add_child(_stealth_hud_btn)

	_inv_hud_btn = Button.new()
	_inv_hud_btn.text = "行囊 [I]"
	CRPGWuxiaTheme.style_button(_inv_hud_btn, "gold", _font_body, 12)
	_inv_hud_btn.pressed.connect(_toggle_inventory_action)
	quick_hb.add_child(_inv_hud_btn)

	_save_hud_btn = Button.new()
	_save_hud_btn.text = "纪档 [K]"
	CRPGWuxiaTheme.style_button(_save_hud_btn, "ink", _font_body, 12)
	_save_hud_btn.pressed.connect(_toggle_save_load_action)
	quick_hb.add_child(_save_hud_btn)

	var cg_btn := Button.new()
	cg_btn.text = "画卷 [G]"
	CRPGWuxiaTheme.style_button(cg_btn, "ink", _font_body, 12)
	cg_btn.pressed.connect(_cycle_story_cg)
	quick_hb.add_child(cg_btn)

	var map_btn := Button.new()
	map_btn.text = "大地图 [M]"
	CRPGWuxiaTheme.style_button(map_btn, "gold", _font_body, 12)
	map_btn.pressed.connect(func() -> void: _open_world_map_action())
	quick_hb.add_child(map_btn)

	# M5.6 Bottom-Left Exploration Dynamic Log Strip (always clear of bottom-right buttons & center heroes!)
	_explore_log_panel = PanelContainer.new()
	_explore_log_panel.visible = false
	_explore_log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explore_log_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_explore_log_panel.grow_horizontal = Control.GROW_DIRECTION_END
	_explore_log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_explore_log_panel.offset_left = 18
	_explore_log_panel.offset_right = 500
	_explore_log_panel.offset_top = -56
	_explore_log_panel.offset_bottom = -14
	_explore_log_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 14, 6))
	_ui_layer.add_child(_explore_log_panel)
	_explore_log_lbl = Label.new()
	_explore_log_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explore_log_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_explore_log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font_body:
		_explore_log_lbl.add_theme_font_override("font", _font_body)
	_explore_log_lbl.add_theme_font_size_override("font_size", 13)
	_explore_log_lbl.add_theme_color_override("font_color", Color(0.96, 0.91, 0.74))
	_explore_log_panel.add_child(_explore_log_lbl)

	# 2D Screen-space De-Overlapped Ink-Pill Pool for Alt Interactive Highlight
	for item: Dictionary in _alt_items:
		var p := PanelContainer.new()
		p.visible = false
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", _make_ink_style(Color(0.055, 0.052, 0.048, 0.88), Color(0.84, 0.70, 0.40, 0.90), 1))
		var lb := Label.new()
		lb.text = String(item["text"])
		if _font_body:
			lb.add_theme_font_override("font", _font_body)
		lb.add_theme_font_size_override("font_size", 14)
		lb.add_theme_color_override("font_color", Color(0.98, 0.91, 0.68))
		p.add_child(lb)
		_ui_layer.add_child(p)
		_alt_pills.append(p)

	# Bottom interaction hint pill
	_prompt_box = PanelContainer.new()
	_prompt_box.visible = false
	_prompt_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_box.offset_left = -240
	_prompt_box.offset_right = 240
	_prompt_box.offset_top = -94
	_prompt_box.offset_bottom = -52
	_prompt_box.add_theme_stylebox_override("panel", _make_ink_style())
	_ui_layer.add_child(_prompt_box)

	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_body:
		_prompt_lbl.add_theme_font_override("font", _font_body)
	_prompt_lbl.add_theme_font_size_override("font_size", 16)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.98, 0.89, 0.64))
	_prompt_box.add_child(_prompt_lbl)

	# Top-Center Battle Turn Order Bar (B2「玄铁冰裂玉匣」Portrait Ribbon matching design_B2_combat.png)
	_battle_top_bar = PanelContainer.new()
	_battle_top_bar.visible = false
	_battle_top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_battle_top_bar.offset_left = -450
	_battle_top_bar.offset_right = 450
	_battle_top_bar.offset_top = 10
	_battle_top_bar.offset_bottom = 96
	if WuxiaChineseBuildingKit.ART_POLISH:
		# Art polish: ribbon hugs its cards (was a fixed 900px slab with empty ends) and is ~30px shorter.
		_battle_top_bar.offset_left = 0
		_battle_top_bar.offset_right = 0
		_battle_top_bar.offset_bottom = 10
		_battle_top_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_battle_top_bar.grow_vertical = Control.GROW_DIRECTION_END
	_battle_top_bar.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 12, 6))
	_ui_layer.add_child(_battle_top_bar)

	_turn_order_box = HBoxContainer.new()
	_turn_order_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn_order_box.add_theme_constant_override("separation", 6)
	_battle_top_bar.add_child(_turn_order_box)

	# B2 Signature Top-Center Hover Target Examine Plate (appears directly under Turn Order like design_B2_combat.png!)
	_examine_plate = PanelContainer.new()
	_examine_plate.visible = false
	_examine_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_examine_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_examine_plate.offset_left = -245
	_examine_plate.offset_right = 245
	_examine_plate.offset_top = 102
	_examine_plate.offset_bottom = 188
	if WuxiaChineseBuildingKit.ART_POLISH:
		_examine_plate.offset_top = 86
		_examine_plate.offset_bottom = 172
	_examine_plate.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("gold", 14, 8))
	_ui_layer.add_child(_examine_plate)

	var ex_vb := VBoxContainer.new()
	ex_vb.add_theme_constant_override("separation", 4)
	ex_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_examine_plate.add_child(ex_vb)

	var ex_top := HBoxContainer.new()
	ex_top.add_theme_constant_override("separation", 8)
	ex_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ex_vb.add_child(ex_top)
	_examine_name_lbl = Label.new()
	if _font_body:
		_examine_name_lbl.add_theme_font_override("font", _font_body)
	_examine_name_lbl.add_theme_font_size_override("font_size", 15)
	_examine_name_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86))
	ex_top.add_child(_examine_name_lbl)

	_examine_status_badge = PanelContainer.new()
	_examine_status_badge.visible = false
	_examine_status_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_examine_status_badge.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.14, 0.44, 0.56, 0.94), Color(0.52, 0.88, 0.96, 0.96), 1, 3, 6, 1))
	_examine_status_lbl = Label.new()
	if _font_body:
		_examine_status_lbl.add_theme_font_override("font", _font_body)
	_examine_status_lbl.add_theme_font_size_override("font_size", 11)
	_examine_status_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
	_examine_status_badge.add_child(_examine_status_lbl)
	ex_top.add_child(_examine_status_badge)

	var ex_sp := Control.new()
	ex_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ex_top.add_child(ex_sp)

	_examine_nums_lbl = Label.new()
	if _font_body:
		_examine_nums_lbl.add_theme_font_override("font", _font_body)
	_examine_nums_lbl.add_theme_font_size_override("font_size", 12)
	_examine_nums_lbl.add_theme_color_override("font_color", Color(0.78, 0.90, 0.88))
	ex_top.add_child(_examine_nums_lbl)

	var ex_hp_bg := ColorRect.new()
	ex_hp_bg.custom_minimum_size = Vector2(456, 10)
	ex_hp_bg.color = Color(0.14, 0.07, 0.07, 0.96)
	ex_vb.add_child(ex_hp_bg)
	_examine_hp_fg = ColorRect.new()
	_examine_hp_fg.size = Vector2(456, 10)
	_examine_hp_fg.color = Color(0.84, 0.28, 0.24)
	ex_hp_bg.add_child(_examine_hp_fg)

	var ex_ps_bg := ColorRect.new()
	ex_ps_bg.custom_minimum_size = Vector2(456, 6)
	ex_ps_bg.color = Color(0.11, 0.12, 0.13, 0.96)
	ex_vb.add_child(ex_ps_bg)
	_examine_poise_fg = ColorRect.new()
	_examine_poise_fg.size = Vector2(456, 6)
	_examine_poise_fg.color = Color(0.94, 0.78, 0.34)
	ex_ps_bg.add_child(_examine_poise_fg)

	_examine_hint_lbl = Label.new()
	_examine_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_examine_hint_lbl.custom_minimum_size = Vector2(456, 0)
	if _font_body:
		_examine_hint_lbl.add_theme_font_override("font", _font_body)
	_examine_hint_lbl.add_theme_font_size_override("font_size", 12)
	_examine_hint_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.88))
	ex_vb.add_child(_examine_hint_lbl)

	# M4-A DOS2 Floating Cursor Path-AP / Pre-Cast Prediction Pill
	_cursor_pill = PanelContainer.new()
	_cursor_pill.visible = false
	_cursor_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_pill_style = _make_ink_style(Color(0.045, 0.075, 0.088, 0.94), Color(0.46, 0.78, 0.72, 0.94), 2)
	_cursor_pill_is_warn = false
	_cursor_pill.add_theme_stylebox_override("panel", _cursor_pill_style)
	_ui_layer.add_child(_cursor_pill)
	_cursor_pill_lbl = Label.new()
	_cursor_pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font_body:
		_cursor_pill_lbl.add_theme_font_override("font", _font_body)
	_cursor_pill_lbl.add_theme_font_size_override("font_size", 13)
	_cursor_pill_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 0.92))
	_cursor_pill.add_child(_cursor_pill_lbl)

	# M4-A Clickable Screen-Edge Off-Screen Unit Direction Pointers (NEVER clamp off-screen HP bars!)
	for u_off in (_party + _enemies):
		var ptr_btn := Button.new()
		ptr_btn.visible = false
		ptr_btn.custom_minimum_size = Vector2(118, 28)
		CRPGWuxiaTheme.style_button(ptr_btn, "jade" if u_off.is_player else "crimson", _font_body, 12)
		ptr_btn.set_meta("target_unit", u_off)
		ptr_btn.pressed.connect(func() -> void:
			var tu = ptr_btn.get_meta("target_unit", null)
			if tu != null and is_instance_valid(tu) and bool(tu.alive):
				_focus_goal = (tu.position as Vector3) + Vector3(0.0, 1.35, 0.0)
				_focus_gliding = true
		)
		_ui_layer.add_child(ptr_btn)
		_offscreen_pointers[u_off.unit_id] = ptr_btn

	# M4-B 2D Crisp Dark-Ink B2 Speech Bark Pill Pool (zero overlap with HP bars, 100% legible over dark tiles & fire!)
	for _bk_i in range(8):
		var bk_p := PanelContainer.new()
		bk_p.visible = false
		bk_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bk_p.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.035, 0.068, 0.086, 0.92), Color(0.46, 0.72, 0.68, 0.88), 1, 4, 10, 4))
		var bk_l := Label.new()
		bk_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _font_body:
			bk_l.add_theme_font_override("font", _font_body)
		bk_l.add_theme_font_size_override("font_size", 13)
		bk_l.add_theme_color_override("font_color", Color(0.95, 0.97, 0.92))
		bk_p.add_child(bk_l)
		_ui_layer.add_child(bk_p)
		_bark_pills.append({"panel": bk_p, "label": bk_l})

	# M5.5 Widened Bottom-Right Multi-Line Combat Log Drawer (B2「玄铁冰裂玉匣」artifact frame, ZERO ellipsis truncation!)
	_combat_log_panel = PanelContainer.new()
	_combat_log_panel.visible = false
	_combat_log_panel.clip_contents = true
	_combat_log_panel.custom_minimum_size = Vector2(440, 144)
	_combat_log_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 12, 8))
	_ui_layer.add_child(_combat_log_panel)
	_combat_log_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_combat_log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_combat_log_panel.offset_left = -454
	_combat_log_panel.offset_right = -14
	_combat_log_panel.offset_top = -156
	_combat_log_panel.offset_bottom = -12
	var log_vb := VBoxContainer.new()
	log_vb.clip_contents = true
	log_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_vb.add_theme_constant_override("separation", 3)
	_combat_log_panel.add_child(log_vb)
	var log_hd := Label.new()
	log_hd.text = "战局实录"
	if _font_body:
		log_hd.add_theme_font_override("font", _font_body)
	log_hd.add_theme_font_size_override("font_size", 13)
	log_hd.add_theme_color_override("font_color", Color(0.90, 0.80, 0.56))
	log_vb.add_child(log_hd)
	if WuxiaChineseBuildingKit.ART_POLISH:
		# Collapsible log (collapsed by default): header toggles; collapsed shows only the newest line.
		_combat_log_hd = log_hd
		log_hd.mouse_filter = Control.MOUSE_FILTER_STOP
		log_hd.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		log_hd.tooltip_text = "展开/收起战报"
		log_hd.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_combat_log_collapsed = not _combat_log_collapsed
				if _sfx != null:
					_sfx.play("ui_click")
				_apply_combat_log_collapse()
		)
		_combat_log_latest = Label.new()
		_combat_log_latest.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_combat_log_latest.custom_minimum_size = Vector2(414, 0)
		_combat_log_latest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _font_body:
			_combat_log_latest.add_theme_font_override("font", _font_body)
		_combat_log_latest.add_theme_font_size_override("font_size", 12)
		_combat_log_latest.add_theme_color_override("font_color", Color(0.74, 0.78, 0.76))
		log_vb.add_child(_combat_log_latest)
	_combat_log_body = Label.new()
	_combat_log_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combat_log_body.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_combat_log_body.clip_text = false
	_combat_log_body.custom_minimum_size = Vector2(414, 102)
	_combat_log_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_log_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _font_body:
		_combat_log_body.add_theme_font_override("font", _font_body)
	_combat_log_body.add_theme_font_size_override("font_size", 12 if WuxiaChineseBuildingKit.ART_POLISH else 11)
	_combat_log_body.add_theme_color_override("font_color", Color(0.86, 0.92, 0.90))
	log_vb.add_child(_combat_log_body)
	if WuxiaChineseBuildingKit.ART_POLISH:
		_apply_combat_log_collapse()

	# M4-B Zone 4: Compact B2「玄铁冰裂玉匣」8-Slot Icon Command Deck (flush 12px from bottom, clean 22px gap to combat log!)
	_battle_bottom_bar = PanelContainer.new()
	_battle_bottom_bar.visible = false
	_battle_bottom_bar.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 14, 8))
	_ui_layer.add_child(_battle_bottom_bar)
	_battle_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_battle_bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_battle_bottom_bar.offset_left = 28
	_battle_bottom_bar.offset_right = 1444
	_battle_bottom_bar.offset_top = -124
	_battle_bottom_bar.offset_bottom = -12
	if WuxiaChineseBuildingKit.ART_POLISH:
		# Art polish: deck hugs its slots (no dead gap before 行囊/结束回合).
		_battle_bottom_bar.offset_right = 28
		_battle_bottom_bar.grow_horizontal = Control.GROW_DIRECTION_END

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 3)
	_battle_bottom_bar.add_child(bvb)

	# Strictly hidden by default (only displays when hovering/selecting a skill so bottom deck stays razor clean like B2!)
	_battle_log_lbl = Label.new()
	_battle_log_lbl.visible = false
	_battle_log_lbl.text = ""
	_battle_log_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _font_body:
		_battle_log_lbl.add_theme_font_override("font", _font_body)
	_battle_log_lbl.add_theme_font_size_override("font_size", 11)
	_battle_log_lbl.add_theme_color_override("font_color", Color(0.86, 0.79, 0.62))
	bvb.add_child(_battle_log_lbl)

	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 10)
	bvb.add_child(bhb)

	var bp_frame := PanelContainer.new()
	bp_frame.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(Color(0.027, 0.055, 0.071, 0.98), Color(0.83, 0.76, 0.58, 0.96), true))
	bhb.add_child(bp_frame)

	_battle_portrait = TextureRect.new()
	_battle_portrait.custom_minimum_size = Vector2(72, 86)
	_battle_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_battle_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bp_frame.add_child(_battle_portrait)

	var res_vb := VBoxContainer.new()
	res_vb.custom_minimum_size = Vector2(218, 0)
	res_vb.add_theme_constant_override("separation", 5)
	bhb.add_child(res_vb)

	var hero_top := HBoxContainer.new()
	hero_top.add_theme_constant_override("separation", 8)
	res_vb.add_child(hero_top)

	_battle_hero_lbl = Label.new()
	if _font_brush:
		_battle_hero_lbl.add_theme_font_override("font", _font_brush)
	_battle_hero_lbl.add_theme_font_size_override("font_size", 24)
	_battle_hero_lbl.add_theme_color_override("font_color", Color(0.94, 0.97, 0.96))
	hero_top.add_child(_battle_hero_lbl)

	var pass_bg := PanelContainer.new()
	pass_bg.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.08, 0.18, 0.19, 0.94), Color(0.26, 0.81, 0.66, 0.90), 1, 3, 6, 2))
	if WuxiaChineseBuildingKit.ART_POLISH:
		pass_bg.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		pass_bg.size_flags_vertical = Control.SIZE_SHRINK_END
	hero_top.add_child(pass_bg)
	_battle_passive_lbl = Label.new()
	_battle_passive_lbl.text = "天赋 · 验骨拆招"
	if _font_body:
		_battle_passive_lbl.add_theme_font_override("font", _font_body)
	_battle_passive_lbl.add_theme_font_size_override("font_size", 11)
	_battle_passive_lbl.add_theme_color_override("font_color", Color(0.66, 0.97, 0.88))
	if WuxiaChineseBuildingKit.ART_POLISH:
		_battle_passive_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.64))
	pass_bg.add_child(_battle_passive_lbl)

	var ap_row := HBoxContainer.new()
	ap_row.add_theme_constant_override("separation", 4)
	res_vb.add_child(ap_row)
	var ap_cap := Label.new()
	ap_cap.text = "气力"
	if _font_body:
		ap_cap.add_theme_font_override("font", _font_body)
	ap_cap.add_theme_font_size_override("font_size", 12)
	ap_cap.add_theme_color_override("font_color", Color(0.68, 0.78, 0.79))
	ap_row.add_child(ap_cap)
	for _b in range(6):
		var orb := TextureRect.new()
		orb.custom_minimum_size = Vector2(20, 20)
		orb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		orb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		orb.texture = _orb_lit_tex
		ap_row.add_child(orb)
		_ap_beads.append(orb)
	_battle_ap_num_lbl = Label.new()
	_battle_ap_num_lbl.text = "4/6"
	if _font_body:
		_battle_ap_num_lbl.add_theme_font_override("font", _font_body)
	_battle_ap_num_lbl.add_theme_font_size_override("font_size", 12)
	_battle_ap_num_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62))
	ap_row.add_child(_battle_ap_num_lbl)

	var qi_row := HBoxContainer.new()
	qi_row.add_theme_constant_override("separation", 6)
	res_vb.add_child(qi_row)
	var qi_cap := Label.new()
	qi_cap.text = "真气"
	if _font_body:
		qi_cap.add_theme_font_override("font", _font_body)
	qi_cap.add_theme_font_size_override("font_size", 12)
	qi_cap.add_theme_color_override("font_color", Color(0.68, 0.78, 0.79))
	qi_row.add_child(qi_cap)
	_qi_bar = ProgressBar.new()
	_qi_bar.max_value = 100
	_qi_bar.value = 35
	_qi_bar.custom_minimum_size = Vector2(158, 17)
	CRPGWuxiaTheme.style_qi_bar(_qi_bar, _font_body)
	qi_row.add_child(_qi_bar)

	_skill_buttons_box = HBoxContainer.new()
	_skill_buttons_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_buttons_box.add_theme_constant_override("separation", 5)
	bhb.add_child(_skill_buttons_box)

	var battle_crpg_vb := VBoxContainer.new()
	battle_crpg_vb.add_theme_constant_override("separation", 6)
	bhb.add_child(battle_crpg_vb)

	_battle_inv_btn = Button.new()
	_battle_inv_btn.text = "行囊 [I]"
	_battle_inv_btn.custom_minimum_size = Vector2(72, 43)
	CRPGWuxiaTheme.style_button(_battle_inv_btn, "gold", _font_body, 12)
	_battle_inv_btn.pressed.connect(_toggle_inventory_action)
	battle_crpg_vb.add_child(_battle_inv_btn)

	_battle_stealth_btn = Button.new()
	_battle_stealth_btn.text = "潜行 [C]"
	_battle_stealth_btn.custom_minimum_size = Vector2(72, 43)
	CRPGWuxiaTheme.style_button(_battle_stealth_btn, "jade", _font_body, 12)
	_battle_stealth_btn.pressed.connect(_toggle_stealth_action)
	battle_crpg_vb.add_child(_battle_stealth_btn)

	var end_btn := Button.new()
	end_btn.text = "结束回合\n[Space]"
	end_btn.custom_minimum_size = Vector2(88, 92)
	CRPGWuxiaTheme.style_button(end_btn, "crimson", _font_body, 13)
	end_btn.add_theme_stylebox_override("normal", CRPGWuxiaTheme.make_b2_artifact_panel("crimson", 8, 6))
	end_btn.pressed.connect(_end_active_turn)
	bhb.add_child(end_btn)

	if WuxiaChineseBuildingKit.ART_POLISH:
		# Hotbar layout (centred deck, pips over the slots, end turn apart): portrait | name+qi | [AP pips / slots] | bag+stealth | end turn.
		_battle_bottom_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_battle_bottom_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_battle_bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_battle_bottom_bar.offset_left = 0
		_battle_bottom_bar.offset_right = 0
		_battle_bottom_bar.offset_top = -12
		_battle_bottom_bar.offset_bottom = -12
		# Portrait lives in the party cards; the bar keeps name, AP and qi on one line above 12 paged slots.
		bp_frame.visible = false
		res_vb.visible = false
		var hot_vb := VBoxContainer.new()
		hot_vb.add_theme_constant_override("separation", 5)
		hot_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		bhb.add_child(hot_vb)
		bhb.move_child(hot_vb, _skill_buttons_box.get_index())
		var info_row := HBoxContainer.new()
		info_row.add_theme_constant_override("separation", 10)
		hot_vb.add_child(info_row)
		res_vb.remove_child(hero_top)
		_battle_hero_lbl.add_theme_font_size_override("font_size", 18)
		hero_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(hero_top)
		res_vb.remove_child(ap_row)
		ap_cap.visible = false
		info_row.add_child(ap_row)
		var info_sp := Control.new()
		info_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(info_sp)
		res_vb.remove_child(qi_row)
		_qi_bar.custom_minimum_size = Vector2(120, 12)
		qi_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_row.add_child(qi_row)
		var slot_row := HBoxContainer.new()
		slot_row.add_theme_constant_override("separation", 6)
		hot_vb.add_child(slot_row)
		var pager := VBoxContainer.new()
		pager.add_theme_constant_override("separation", 0)
		pager.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_row.add_child(pager)
		_hotbar_pager = pager
		var pg_up := Button.new()
		pg_up.text = "▲"
		pg_up.tooltip_text = "上一排招式"
		pg_up.custom_minimum_size = Vector2(30, 24)
		pg_up.flat = true
		pg_up.add_theme_font_size_override("font_size", 24)
		pg_up.add_theme_color_override("font_color", Color(0.80, 0.84, 0.78))
		pg_up.pressed.connect(func() -> void: _hotbar_shift_row(-1))
		pager.add_child(pg_up)
		_hotbar_row_lbl = Label.new()
		_hotbar_row_lbl.text = "1"
		_hotbar_row_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if _font_body:
			_hotbar_row_lbl.add_theme_font_override("font", _font_body)
		_hotbar_row_lbl.add_theme_font_size_override("font_size", 16)
		_hotbar_row_lbl.add_theme_color_override("font_color", Color(0.80, 0.70, 0.50))
		pager.add_child(_hotbar_row_lbl)
		var pg_dn := Button.new()
		pg_dn.text = "▼"
		pg_dn.tooltip_text = "下一排招式"
		pg_dn.custom_minimum_size = Vector2(30, 24)
		pg_dn.flat = true
		pg_dn.add_theme_font_size_override("font_size", 24)
		pg_dn.add_theme_color_override("font_color", Color(0.80, 0.84, 0.78))
		pg_dn.pressed.connect(func() -> void: _hotbar_shift_row(1))
		pager.add_child(pg_dn)
		bhb.remove_child(_skill_buttons_box)
		_skill_buttons_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_skill_buttons_box.add_theme_constant_override("separation", 4)
		slot_row.add_child(_skill_buttons_box)
		_battle_inv_btn.custom_minimum_size = Vector2(64, 34)
		_battle_stealth_btn.custom_minimum_size = Vector2(64, 34)
		battle_crpg_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		end_btn.custom_minimum_size = Vector2(78, 78)
		end_btn.text = "结束\n回合"
		end_btn.tooltip_text = "结束回合 [Space]"
		end_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var eb_sb := CRPGWuxiaTheme.make_b2_artifact_panel("crimson", 8, 6)
		if eb_sb is StyleBoxFlat:
			(eb_sb as StyleBoxFlat).set_corner_radius_all(39)
		end_btn.add_theme_stylebox_override("normal", eb_sb)
		var eb_h := eb_sb.duplicate()
		if eb_h is StyleBoxFlat:
			(eb_h as StyleBoxFlat).border_color = CRPGWuxiaTheme.FLAT_BRONZE
			(eb_h as StyleBoxFlat).bg_color = (eb_h as StyleBoxFlat).bg_color.lightened(0.10)
		end_btn.add_theme_stylebox_override("hover", eb_h)
		end_btn.add_theme_stylebox_override("pressed", eb_h)
		end_btn.add_theme_stylebox_override("focus", eb_h)

	# CRPG Dialogue & Interactive World Map Overlays
	_dialogue_ui = CRPGDialogueUIScript.new()
	var ch1_extra_portraits := {
		"yinjiuniang": "res://assets/characters/portraits/yinjiuniang_bust.png",
		"liu_ruyan": "res://assets/characters/portraits/liu_ruyan_bust.png",
		"hu_banxian": "res://assets/characters/portraits/hu_banxian_bust.png",
		"liqi_assassin": "res://assets/characters/portraits/liqi_assassin_bust.png",
		"yan_tieyi": "res://assets/characters/portraits/yan_tieyi_bust.png",
	}
	_dialogue_ui.setup(_font_brush, _font_body, _data.get("party", []), ch1_extra_portraits)
	_dialogue_ui.set_party_units(_party)
	if _dialogue_ui.has_method("set_action_defs"):
		_dialogue_ui.set_action_defs(_action_defs)
	_dialogue_ui.dialogue_action.connect(_on_dialogue_action)
	_dialogue_ui.dialogue_closed.connect(_on_dialogue_closed)
	_ui_layer.add_child(_dialogue_ui)

	_world_map_ui = CRPGWorldMapUIScript.new()
	_world_map_ui.setup(_font_brush, _font_body)
	_world_map_ui.travel_completed.connect(_on_world_map_travel)
	_ui_layer.add_child(_world_map_ui)

	# M5.5 Restrained Ink-Wash Party Defeat & Rally Recovery Overlay (prevents soft-lock on party wipe!)
	_defeat_overlay = PanelContainer.new()
	_defeat_overlay.visible = false
	_defeat_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defeat_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_defeat_overlay.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.025, 0.036, 0.044, 0.84), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 0, 0))
	_ui_layer.add_child(_defeat_overlay)

	var def_center := CenterContainer.new()
	def_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defeat_overlay.add_child(def_center)

	var def_card := PanelContainer.new()
	def_card.custom_minimum_size = Vector2(520, 240)
	def_card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.052, 0.072, 0.086, 0.97), Color(0.76, 0.56, 0.36, 0.94), 2, 6, 28, 24))
	def_center.add_child(def_card)

	var def_vb := VBoxContainer.new()
	def_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	def_vb.add_theme_constant_override("separation", 14)
	def_card.add_child(def_vb)

	var def_title := Label.new()
	def_title.text = "力战不敌 · 重整旗鼓"
	def_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_brush:
		def_title.add_theme_font_override("font", _font_brush)
	def_title.add_theme_font_size_override("font_size", 36)
	def_title.add_theme_color_override("font_color", Color(0.92, 0.42, 0.34))
	def_vb.add_child(def_title)

	var def_sep := ColorRect.new()
	def_sep.custom_minimum_size = Vector2(360, 2)
	def_sep.color = Color(0.72, 0.58, 0.36, 0.55)
	def_vb.add_child(def_sep)

	var def_sub := Label.new()
	def_sub.text = "此役受挫，同袍尽皆力竭倒地。\n暂且退回渡口西岸调息回气，整备兵刃丹药后再图破局。"
	def_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	def_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font_body:
		def_sub.add_theme_font_override("font", _font_body)
	def_sub.add_theme_font_size_override("font_size", 16)
	def_sub.add_theme_color_override("font_color", Color(0.88, 0.91, 0.89))
	def_vb.add_child(def_sub)

	var def_btn_row := HBoxContainer.new()
	def_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	def_btn_row.add_theme_constant_override("separation", 12)
	def_vb.add_child(def_btn_row)

	var def_btn := Button.new()
	def_btn.text = "原地重振再战 [Space]"
	def_btn.custom_minimum_size = Vector2(210, 44)
	CRPGWuxiaTheme.style_button(def_btn, "gold", _font_body, 16)
	def_btn.pressed.connect(_recover_from_defeat)
	def_btn_row.add_child(def_btn)

	var def_load_btn := Button.new()
	def_load_btn.text = "读取纪档 [F9]"
	def_load_btn.custom_minimum_size = Vector2(168, 44)
	CRPGWuxiaTheme.style_button(def_load_btn, "jade", _font_body, 16)
	def_load_btn.pressed.connect(func() -> void:
		var lr: Dictionary = quick_load_game()
		if not bool(lr.get("ok", false)):
			_toggle_save_load_action()
	)
	def_btn_row.add_child(def_load_btn)


func _open_story_cg_by_key(key: String) -> void:
	var cgs: Dictionary = _data.get("story_cgs", {})
	if not cgs.has(key):
		return
	var cg: Dictionary = cgs[key]
	var cap_txt: String = String(cg.get("caption", ""))
	if key == "departure":
		var has_hua: bool = bool(_flags.get("huasanye_recruited", false))
		var has_yin: bool = bool(_flags.get("yinjiuniang_recruited", false))
		var extra_crew := ""
		if has_hua and has_yin:
			extra_crew = "花三爷进了舱，殷九娘靠在舱口。"
		elif has_hua:
			extra_crew = "花三爷进了舱。"
		elif has_yin:
			extra_crew = "殷九娘靠在舱口。"
		if bool(_flags.get("npc_dead_boatman_wu", false)):
			cap_txt = "沈倦带着苏半夏、陆青霜上了乌篷船，凭《水路遗册》解缆撑篙。%s雾里离岸，往北，去沧州九渡。" % extra_crew
		else:
			cap_txt = "沈倦带着苏半夏、陆青霜上了乌篷船。%s雾里离岸，往北，去沧州九渡。" % extra_crew
	_dialogue_ui.open_story_cg(String(cg.get("path", "")), String(cg.get("title", "")), cap_txt)


func _cycle_story_cg() -> void:
	if _in_battle or _world_map_ui.visible:
		return
	var keys := ["opening", "flashback", "departure", "ch1_yanyu_arrival"]
	var k: String = keys[_cg_cycle_idx % keys.size()]
	_cg_cycle_idx += 1
	_open_story_cg_by_key(k)


func _open_world_map_action(highlight_node_id: String = "") -> void:
	if _world_map_ui == null:
		return
	if _faction_sys != null and _world_map_ui.has_method("set_faction_summary"):
		_world_map_ui.set_faction_summary(_faction_sys.get_all_factions())
	if _world_map_ui.has_method("set_current_node"):
		_world_map_ui.set_current_node(_active_world_node)
	_world_map_ui.open_map(highlight_node_id)


func _on_world_map_travel(node_id: String, node_name: String, advance_dusk: bool) -> void:
	var norm_id := "qingxi_town" if node_id == "qingxi" else node_id
	var dest_pos := Vector3(-9999.0, 0.0, 0.0)
	var dest_face := Vector3(1.0, 0.0, 0.0)
	if norm_id == "yanyu_boat":
		_active_world_node = "yanyu_boat"
		_flags["ch1_yanyu_arrived"] = true
		dest_pos = WuxiaYanyuBlueprintScript.ENTRY_SPAWN
		dest_face = Vector3(1.0, 0.0, 0.0)
		if _chunk_mgr != null and _chunk_mgr.has_method("ensure_chunk_loaded_at"):
			_chunk_mgr.ensure_chunk_loaded_at(dest_pos)
	elif norm_id == "qingxi_town":
		_active_world_node = "qingxi_town"
		dest_pos = WuxiaQingxiBlueprintScript.PLAYER_SPAWN
		dest_face = Vector3(1.0, 0.0, 0.0)
		if _chunk_mgr != null and _chunk_mgr.has_method("ensure_chunk_loaded_at"):
			_chunk_mgr.ensure_chunk_loaded_at(dest_pos)

	if _world_map_ui != null and _world_map_ui.has_method("set_current_node"):
		_world_map_ui.set_current_node(_active_world_node)

	if dest_pos.x > -9000.0 and not _party.is_empty():
		if _in_battle:
			_exit_battle_clean("")
		_explore_click_active = false
		_explore_click_poi = {}
		_explore_click_container = {}
		_pending_pickpocket_target = null
		_pending_ambush_target = null
		_place_party_formation(dest_pos, dest_face)
		_reset_leader_trail()
		_focus = dest_pos + Vector3(0.0, 1.35, 0.0)
		_focus_goal = _focus
		_focus_gliding = false
		_update_camera()
		if _chunk_mgr != null:
			_chunk_mgr.update_streaming(dest_pos)
			var cut_t: Dictionary = WuxiaCutawaySystemScript.update_all(
				_chunk_mgr.all_cutaway_buildings, _cutaway_states,
				dest_pos, _cam.global_position, 0.016, true
			)
			_active_cutaway_id = str(cut_t.get("active_id", ""))
			_active_cutaway_title = str(cut_t.get("active_title", ""))
			_active_cutaway_floor = int(cut_t.get("active_floor", 1))
			WuxiaCutawaySystemScript.update_canopy_roofs(
				_chunk_mgr.all_canopy_roofs, [dest_pos], _cam.global_position, 0.016, true, _active_cutaway_floor == -1
			)
			_sync_cutaway_containers()
		if _audio_dir != null:
			_audio_dir.update_mix(0.016, dest_pos, false, _dusk_mode, _active_cutaway_id, _active_cutaway_floor, true)
		_sync_all_sprite_facings()

	if advance_dusk:
		_apply_lighting_mood(not _dusk_mode)
	else:
		_apply_lighting_mood(_dusk_mode)
	_refresh_top_location_label()
	_sync_quests_and_hud(true)
	_on_crpg_log_message("车马抵达【%s】，江湖时辰已推进。" % node_name)
	if norm_id == "yanyu_boat" and not _capture_mode and DisplayServer.get_name() != "headless" and not bool(_flags.get("ch1_arrival_cg_shown", false)):
		_flags["ch1_arrival_cg_shown"] = true
		_open_story_cg_by_key("ch1_yanyu_arrival")


func register_action_defs(defs: Dictionary) -> void:
	for k in defs.keys():
		var ks := String(k)
		if ks in WuxiaActionRunnerScript.HARDCODED_ACTION_NAMES:
			push_warning("[WuxiaCRPG] register_action_defs 拒绝覆盖硬编码动作名: '%s'" % ks)
			continue
		_action_defs[ks] = (defs[k] as Array).duplicate(true) if (defs[k] is Array) else defs[k]
	if _dialogue_ui != null and _dialogue_ui.has_method("set_action_defs"):
		_dialogue_ui.set_action_defs(_action_defs)


func register_on_item_acquired(defs: Dictionary) -> void:
	for k in defs.keys():
		var ks := String(k)
		if not ks.is_empty() and defs[k] is Array:
			_on_item_acquired[ks] = (defs[k] as Array).duplicate(true)


func register_on_npc_dead(defs: Dictionary) -> void:
	for k in defs.keys():
		var ks := String(k)
		if not ks.is_empty() and defs[k] is Array:
			_on_npc_dead[ks] = (defs[k] as Array).duplicate(true)


func register_encounter_victory_dialogue(defs: Dictionary) -> void:
	for k in defs.keys():
		var ks := String(k)
		var dv := String(defs[k])
		if not ks.is_empty() and not dv.is_empty():
			_encounter_victory_dialogue[ks] = dv


func register_encounter_victory_actions(defs: Dictionary) -> void:
	for k in defs.keys():
		var ks := String(k)
		var av := String(defs[k])
		if not ks.is_empty() and not av.is_empty():
			_encounter_victory_actions[ks] = av


func register_extra_item_defs(defs: Dictionary) -> void:
	if _items_db != null and _items_db.has_method("register_extra_items"):
		_items_db.register_extra_items(defs)


func _npc_dead_hook_candidates(npc_id: String) -> Array[String]:
	var cands: Array[String] = []
	if npc_id.is_empty():
		return cands
	cands.append(npc_id)
	if npc_id.ends_with("_npc"):
		var base_id := npc_id.substr(0, npc_id.length() - 4)
		if not base_id.is_empty() and not (base_id in cands):
			cands.append(base_id)
	else:
		var alias_id := "%s_npc" % npc_id
		if not (alias_id in cands):
			cands.append(alias_id)
	return cands


func _has_npc_dead_hook(npc_id: String) -> bool:
	for cand in _npc_dead_hook_candidates(npc_id):
		if _on_npc_dead.has(cand):
			return true
	return false


func _trigger_npc_dead_hook(npc_id: String) -> void:
	if _running_npc_dead_hooks or npc_id.is_empty() or _on_npc_dead.is_empty():
		return
	_running_npc_dead_hooks = true
	for cand in _npc_dead_hook_candidates(npc_id):
		if not _on_npc_dead.has(cand):
			continue
		var fired_k := "_npc_dead_hook_fired_%s" % cand
		if bool(_flags.get(fired_k, false)):
			continue
		_flags[fired_k] = true
		var steps_v = _on_npc_dead[cand]
		if steps_v is Array:
			WuxiaActionRunnerScript.execute_steps(self, steps_v as Array)
	_running_npc_dead_hooks = false


func register_battle_round_event(encounter_id: String, ev: Dictionary) -> void:
	if encounter_id.is_empty():
		return
	var arr: Array = _encounter_round_events.get(encounter_id, []) as Array
	arr = arr.duplicate(true)
	arr.append(ev.duplicate(true))
	_encounter_round_events[encounter_id] = arr


func execute_action_steps(steps: Array) -> Dictionary:
	var res: Dictionary = WuxiaActionRunnerScript.execute_steps(self, steps)
	if not bool(res.get("did_travel", false)):
		_sync_quests_and_hud()
	return res


func apply_data_move_npc(npc_id: String, step: Dictionary) -> void:
	if npc_id.is_empty():
		return
	var ov: Dictionary = {
		"npc_id": npc_id,
		"building_id": String(step.get("building_id", "")),
		"floor_idx": int(step.get("floor_idx", 0)),
		"pos": step.get("pos", null),
	}
	if step.has("facing_deg"):
		ov["facing_deg"] = float(step.get("facing_deg", 0.0))
	_npc_runtime_overrides[npc_id] = ov
	var u = _find_unit_by_id(_town_npcs, npc_id)
	if u == null:
		u = _find_unit_by_id(_enemies, npc_id)
	var new_wpos: Variant = null
	var pos_v = step.get("pos", null)
	if pos_v is Array and (pos_v as Array).size() >= 3:
		new_wpos = Vector3(float(pos_v[0]), float(pos_v[1]), float(pos_v[2]))
	if u != null and is_instance_valid(u):
		if new_wpos is Vector3:
			u.position = new_wpos as Vector3
		if step.has("facing_deg"):
			u.set_facing_yaw_deg(float(step.get("facing_deg", 0.0)))
		var bid := String(step.get("building_id", ""))
		if not bid.is_empty():
			_register_unit_in_building_floor(u, bid, int(step.get("floor_idx", 1)))
	# Sync matching static/dynamic POI position so [E] prompt follows moved NPC cleanly
	if new_wpos is Vector3:
		var cands := _npc_dead_hook_candidates(npc_id)
		for p_v in _pois:
			if not (p_v is Dictionary):
				continue
			var pd: Dictionary = p_v as Dictionary
			if bool(pd.get("dynamic", false)):
				continue
			var p_nid := String(pd.get("npc_id", ""))
			var p_did := String(pd.get("dialogue_id", ""))
			var owner_from_did := String(DIALOGUE_OWNER_NPC.get(p_did, ""))
			if (not p_nid.is_empty() and p_nid in cands) or (not owner_from_did.is_empty() and owner_from_did in cands):
				if not pd.has("_orig_pos") and pd.get("pos", null) is Vector3:
					pd["_orig_pos"] = pd["pos"]
				pd["pos"] = new_wpos as Vector3


func apply_data_remove_npc(npc_id: String, mark_dead: bool = false, trigger_hooks: bool = true) -> void:
	if npc_id.is_empty():
		return
	_flags["npc_removed_%s" % npc_id] = true
	if mark_dead:
		_flags["npc_dead_%s" % npc_id] = true
	var u = _find_unit_by_id(_town_npcs, npc_id)
	if u != null and is_instance_valid(u):
		_removed_data_npcs[npc_id] = u
		u.visible = false
		u.set_meta("combat_hidden", true)
		if mark_dead:
			u.alive = false
			u.hp = 0
		_town_npcs.erase(u)
	var ue = _find_unit_by_id(_enemies, npc_id)
	if ue != null and is_instance_valid(ue):
		ue.visible = false
		ue.set_meta("combat_hidden", true)
		if mark_dead:
			ue.alive = false
			ue.hp = 0
	# Only physically remove dynamic POIs; static NPC POIs are gated via _is_dialogue_blocked_by_dead_npc so rollback restores cleanly!
	for pi in range(_pois.size() - 1, -1, -1):
		var p: Dictionary = _pois[pi] as Dictionary
		if bool(p.get("dynamic", false)) and (String(p.get("npc_id", "")) == npc_id or String(p.get("id", "")) == npc_id):
			_pois.remove_at(pi)
	if mark_dead and trigger_hooks:
		_trigger_npc_dead_hook(npc_id)


func apply_data_spawn_trigger(step: Dictionary) -> void:
	var tid := String(step.get("id", step.get("dialogue_id", "")))
	if tid.is_empty():
		return
	var pos_v = step.get("pos", null)
	var wpos := Vector3.ZERO
	if pos_v is Array and (pos_v as Array).size() >= 3:
		wpos = Vector3(float(pos_v[0]), float(pos_v[1]), float(pos_v[2]))
	var trig := {
		"id": tid,
		"dialogue_id": String(step.get("dialogue_id", "")),
		"hint": String(step.get("hint", "[E] 互动")),
		"pos": wpos,
		"radius": float(step.get("radius", 3.0)),
		"building_id": String(step.get("building_id", "")),
		"floor_idx": int(step.get("floor_idx", 0)),
		"dynamic": true,
	}
	_dynamic_triggers[tid] = trig
	for pi in range(_pois.size()):
		if String((_pois[pi] as Dictionary).get("id", "")) == tid:
			_pois[pi] = trig
			return
	_pois.append(trig)


func _on_dialogue_action(action: String, flag: String) -> void:
	if flag != "":
		_flags[flag] = true
		if _items_db != null:
			if flag == "has_sleep_herb" and _items_db.count_item("clue_sleep_herb") <= 0:
				_items_db.add_item("clue_sleep_herb", 1, false)
			elif flag == "upstairs_poisoned" and _items_db.count_item("clue_sleep_herb") > 0:
				_items_db.remove_item("clue_sleep_herb", 1, false)
			elif flag == "has_lockpick" and not bool(_flags.get("_lockpick_gifted", false)):
				_flags["_lockpick_gifted"] = true
				_items_db.add_item("tool_lockpick", 2, false)
			elif flag == "got_salt_permit" and _items_db.count_item("clue_salt_permit") <= 0:
				_items_db.add_item("clue_salt_permit", 1, false)
			elif flag == "ch1_contract_burned" and _items_db.count_item("clue_blood_contract") > 0:
				_items_db.remove_item("clue_blood_contract", 1, false)
	if not action.is_empty() and _action_defs.has(action):
		var steps_v = _action_defs[action]
		if steps_v is Array:
			var act_res: Dictionary = WuxiaActionRunnerScript.execute_steps(self, steps_v as Array)
			if not bool(act_res.get("did_travel", false)):
				_sync_quests_and_hud()
			return
	if action == "start_battle":
		_enter_battle("normal", null, [], Vector3(-9999.0, 0.0, 0.0), "bridge")
	elif action == "start_battle_ambush":
		_enter_battle("ambush", null, [], Vector3(-9999.0, 0.0, 0.0), "bridge")
	elif action == "start_battle_shaken":
		_enter_battle("shaken", null, [], Vector3(-9999.0, 0.0, 0.0), "bridge")
	elif action == "start_inn_2f_battle":
		start_named_encounter("inn_2f", "normal")
	elif action == "start_cellar_battle":
		start_named_encounter("cellar", "normal")
	elif action == "start_cellar_battle_shaken":
		start_named_encounter("cellar", "shaken")
	elif action == "start_yanyu_boat_battle":
		start_named_encounter("yanyu_boat_ambush", "normal")
	elif action == "start_yanyu_boat_battle_shaken":
		start_named_encounter("yanyu_boat_ambush", "shaken")
	elif action == "start_yanyu_watergate_battle":
		start_named_encounter("yanyu_watergate", "normal")
	elif action == "start_yanyu_watergate_battle_shaken":
		start_named_encounter("yanyu_watergate", "shaken")
	elif action == "trigger_watergate_flood":
		_flags["ch1_watergate_flooded"] = true
		if _sfx != null:
			_sfx.play("poise_break")
		if _surface_grid != null:
			# Two contiguous Mohist sluice floodwater pools spanning front & rear combat zones (supports fire->mist & ice->freeze combos!)
			_surface_grid.add_surface("water", Vector3(246.2, 0.14, 40.5), 2.6, 6)
			_surface_grid.add_surface("water", Vector3(250.0, 0.14, 42.2), 3.3, 6)
		_on_crpg_log_message("【墨家水闸泄洪】九渡总闸轰然升起，运河浊浪灌入闸房，北上航道已彻底贯通！")
		_sync_quests_and_hud()
		trigger_autosave("九渡总闸泄洪")
		return
	elif action == "resolve_pawn_deal":
		_flags["ch1_pawn_deal"] = true
		_flags["ch1_pawn_resolved"] = true
		if _items_db != null and not bool(_flags.get("_ch1_pawn_deal_rewarded", false)):
			_flags["_ch1_pawn_deal_rewarded"] = true
			_items_db.silver += 80
			if _items_db.count_item("key_pawnshop_vault") <= 0:
				_items_db.add_item("key_pawnshop_vault", 1, false)
		_sync_quests_and_hud()
		trigger_autosave("程氏黑票私约")
		return
	elif action == "resolve_pawn_exposed":
		_flags["ch1_pawn_exposed"] = true
		_flags["ch1_pawn_resolved"] = true
		if _items_db != null and not bool(_flags.get("_ch1_pawn_exposed_rewarded", false)):
			_flags["_ch1_pawn_exposed_rewarded"] = true
			if _items_db.count_item("key_pawnshop_vault") <= 0:
				_items_db.add_item("key_pawnshop_vault", 1, false)
		_sync_quests_and_hud()
		trigger_autosave("曝光程氏黑票")
		return
	elif action == "show_cg_opening":
		_open_story_cg_by_key("opening")
	elif action == "show_cg_flashback":
		_open_story_cg_by_key("flashback")
	elif action == "show_cg_departure":
		_flags["depart_cg_viewed"] = true
		_open_story_cg_by_key("departure")
	elif action == "show_cg_ch1_arrival":
		_flags["ch1_yanyu_arrived"] = true
		_open_story_cg_by_key("ch1_yanyu_arrival")
	elif action == "travel_to_yanyu":
		_on_world_map_travel("yanyu_boat", "烟雨画舫渡", false)
		return
	elif action == "travel_to_qingxi":
		_on_world_map_travel("qingxi_town", "青溪渡水乡", false)
		return
	elif action == "recruit_huasanye":
		var rr0: Dictionary = recruit_companion("huasanye", 0)
		if bool(rr0.get("ok", false)):
			trigger_autosave("招募花三爷")
	elif action == "recruit_huasanye_paid":
		var rr1: Dictionary = recruit_companion("huasanye", 25)
		if bool(rr1.get("ok", false)):
			trigger_autosave("重金招募花三爷")
	elif action == "recruit_yinjiuniang":
		var ry0: Dictionary = recruit_companion("yinjiuniang", 0)
		if bool(ry0.get("ok", false)):
			trigger_autosave("招募殷九娘")
	elif action == "camp_rejoin_huasanye":
		var r_h: Dictionary = move_companion_to_active("huasanye")
		if not bool(r_h.get("ok", false)):
			_on_crpg_log_message(String(r_h.get("reason", "出战小队已满 4 人，请按 [P] 调换替补。")))
	elif action == "camp_rejoin_yinjiuniang":
		var r_y: Dictionary = move_companion_to_active("yinjiuniang")
		if not bool(r_y.get("ok", false)):
			_on_crpg_log_message(String(r_y.get("reason", "出战小队已满 4 人，请按 [P] 调换替补。")))
	elif action == "camp_rejoin_active":
		var target_uid := _active_camp_talk_uid
		if not target_uid.is_empty():
			var r_a: Dictionary = move_companion_to_active(target_uid)
			if not bool(r_a.get("ok", false)):
				_on_crpg_log_message(String(r_a.get("reason", "出战小队已满 4 人，请按 [P] 调换替补。")))
	elif action == "open_party_roster":
		_toggle_party_roster_action()
	elif not action.is_empty() and action != "close":
		var warn_msg := "[WuxiaCRPG] 未知对话动作未处理: '%s' (flag='%s')" % [action, flag]
		push_warning(warn_msg)
		_unknown_action_warnings.append(warn_msg)
		_on_crpg_log_message("【警告】未定义的剧情动作：%s" % action)
	_sync_quests_and_hud()
	if flag == "got_salt_permit":
		trigger_autosave("取得盐引密契")


# ======================== M6 DYNAMIC QUEST LOG & 4-HERO / RESERVE ROSTER ========================
func _rebuild_party_cards_ui() -> void:
	if _party_box == null:
		return
	for ch in _party_box.get_children():
		_party_box.remove_child(ch)
		ch.queue_free()
	_party_cards.clear()
	_party_chain_links.clear()

	var compact_4 := _party.size() >= 4
	var card_h: float = 64.0 if compact_4 else 70.0
	var av_px: float = 42.0 if compact_4 else 46.0
	var pol_cards: bool = WuxiaChineseBuildingKit.ART_POLISH
	if pol_cards:
		# Compact party column: smaller portrait, thinner bars, so it no longer competes with the hotbar and overhead bars.
		card_h = 54.0
		av_px = 36.0

	for idx in range(_party.size()):
		if idx > 0:
			var link_row := Control.new()
			link_row.custom_minimum_size = Vector2(216, 6 if compact_4 else 7)
			var link_bar := ColorRect.new()
			link_bar.position = Vector2(24, 0)
			link_bar.size = Vector2(4, 6 if compact_4 else 7)
			link_bar.color = Color(0.32, 0.42, 0.44, 0.30) if _split_party else Color(0.83, 0.76, 0.58, 0.94)
			link_row.add_child(link_bar)
			_party_box.add_child(link_row)
			_party_chain_links.append(link_bar)

		var u = _party[idx]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(196 if pol_cards else 228, card_h)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 8 if pol_cards else 10, 5 if pol_cards else (7 if compact_4 else 9)))
		var cap_idx := idx
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if _sfx != null:
					_sfx.play("ui_click")
				_select_party_member(cap_idx)
		)
		_party_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hb)

		var av_frame := PanelContainer.new()
		av_frame.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(Color(0.03, 0.055, 0.07, 0.96), Color(0.56, 0.70, 0.71, 0.90), false))
		av_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(av_frame)

		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(av_px, av_px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ap := _resolve_unit_avatar_path(String(u.unit_id), false)
		if not ap.is_empty() and ResourceLoader.exists(ap):
			tr.texture = load(ap)
		av_frame.add_child(tr)

		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.add_theme_constant_override("separation", 2 if compact_4 else 3)
		ivb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ivb)

		var top_r := HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_child(top_r)

		var nl := Label.new()
		nl.text = "%d. %s" % [idx + 1, u.display_name]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _font_body:
			nl.add_theme_font_override("font", _font_body)
		nl.add_theme_font_size_override("font_size", 13)
		nl.add_theme_color_override("font_color", Color(0.97, 0.99, 0.98))
		nl.add_theme_constant_override("outline_size", 2)
		nl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.95))
		top_r.add_child(nl)

		var sl := Label.new()
		if _font_body:
			sl.add_theme_font_override("font", _font_body)
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", Color(0.76, 0.98, 0.90))
		sl.add_theme_constant_override("outline_size", 2)
		sl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.95))
		top_r.add_child(sl)

		var bar_w_l := 112.0 if pol_cards else 136.0
		if pol_cards:
			nl.add_theme_font_size_override("font_size", 13)
			nl.add_theme_constant_override("outline_size", 0)
			sl.add_theme_font_size_override("font_size", 12)
			sl.add_theme_constant_override("outline_size", 0)
			sl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.82))
			ivb.add_theme_constant_override("separation", 2)
		var hp_bg_l := ColorRect.new(); hp_bg_l.custom_minimum_size = Vector2(bar_w_l, 7); hp_bg_l.color = Color(0.11, 0.07, 0.07, 0.96); ivb.add_child(hp_bg_l)
		var hp_fg_l := ColorRect.new(); hp_fg_l.size = Vector2(bar_w_l, 7); hp_fg_l.color = Color(0.40, 0.74, 0.56) if pol_cards else Color(0.22, 0.76, 0.55); hp_bg_l.add_child(hp_fg_l)
		var ps_bg_l := ColorRect.new(); ps_bg_l.custom_minimum_size = Vector2(bar_w_l, 4 if pol_cards else 5); ps_bg_l.color = Color(0.08, 0.10, 0.11, 0.96); ivb.add_child(ps_bg_l)
		var ps_fg_l := ColorRect.new(); ps_fg_l.size = Vector2(bar_w_l, 4 if pol_cards else 5); ps_fg_l.color = Color(0.80, 0.70, 0.46) if pol_cards else Color(0.94, 0.81, 0.43); ps_bg_l.add_child(ps_fg_l)
		var qi_bg_l := ColorRect.new(); qi_bg_l.custom_minimum_size = Vector2(bar_w_l, 4); qi_bg_l.color = Color(0.05, 0.09, 0.12, 0.96); ivb.add_child(qi_bg_l)
		var qi_fg_l := ColorRect.new(); qi_fg_l.size = Vector2(bar_w_l * 0.4, 4); qi_fg_l.color = Color(0.38, 0.60, 0.70) if pol_cards else Color(0.28, 0.70, 0.85); qi_bg_l.add_child(qi_fg_l)

		_party_cards.append({"panel": card, "av_frame": av_frame, "name": nl, "stat": sl, "hp": hp_fg_l, "poise": ps_fg_l, "qi": qi_fg_l, "bar_w": bar_w_l})

	if _roster_hud_btn != null:
		_roster_hud_btn.text = "编队 %d/4 [P]" % _party.size()


func _init_camp_anchors() -> void:
	_camp_building_cb = {}
	_camp_slots.clear()
	var hua_pos := Vector3(-43.4, 0.44, -4.6)
	if _chunk_mgr != null and _chunk_mgr.all_cutaway_buildings is Array:
		for cb_v in _chunk_mgr.all_cutaway_buildings:
			if not (cb_v is Dictionary):
				continue
			var cb: Dictionary = cb_v as Dictionary
			var title_s := String(cb.get("title_cn", ""))
			var found_hua := false
			var fnpcs: Array = cb.get("floor_npcs", []) as Array
			for fn_v in fnpcs:
				if fn_v is Dictionary:
					var nd = (fn_v as Dictionary).get("node", null)
					if nd != null and is_instance_valid(nd) and ("unit_id" in nd) and String(nd.unit_id) == "huasanye":
						hua_pos = nd.position as Vector3
						found_hua = true
						break
			if found_hua or title_s.find("醉月") >= 0:
				_camp_building_cb = cb
				if found_hua:
					break
	_camp_slots["huasanye"] = hua_pos
	# Seat reserve companions beside real 1F tea tables (SW table (-46.2,-14.4) & north table (-43.6,-20.0)) — clear of screens & lanterns!
	_camp_slots["subanxia"] = hua_pos + Vector3(4.5, 0.0, -5.1)
	_camp_slots["luqingshuang"] = hua_pos + Vector3(3.6, 0.0, -1.2)
	var yin_camp := Vector3(-36.5, 0.14, -15.5)
	if _companion_defs.has("yinjiuniang"):
		var ycp_arr = (_companion_defs["yinjiuniang"] as Dictionary).get("camp_pos", [])
		if ycp_arr is Array and (ycp_arr as Array).size() >= 3:
			yin_camp = Vector3(float(ycp_arr[0]), float(ycp_arr[1]), float(ycp_arr[2]))
	_camp_slots["yinjiuniang"] = yin_camp


func _remove_unit_from_camp_floor_npcs(u) -> void:
	if _camp_building_cb.is_empty() or u == null:
		return
	var fnpcs: Array = _camp_building_cb.get("floor_npcs", []) as Array
	for i in range(fnpcs.size() - 1, -1, -1):
		var fn_v = fnpcs[i]
		if fn_v is Dictionary and (fn_v as Dictionary).get("node", null) == u:
			fnpcs.remove_at(i)


func _register_unit_in_camp_floor_npcs(u) -> void:
	if _camp_building_cb.is_empty() or u == null:
		return
	_remove_unit_from_camp_floor_npcs(u)
	var fnpcs: Array = _camp_building_cb.get("floor_npcs", []) as Array
	fnpcs.append({"node": u, "floor": 1})


func _sync_party_references() -> void:
	if _active_party_idx >= _party.size():
		_active_party_idx = maxi(0, _party.size() - 1)
	if _dialogue_ui != null:
		if _dialogue_ui.has_method("set_party_units"):
			_dialogue_ui.set_party_units(_party)
		if _dialogue_ui.has_method("set_items_db"):
			_dialogue_ui.set_items_db(_items_db)
	if _crpg_menus != null and _crpg_menus.has_method("set_party_ref"):
		_crpg_menus.set_party_ref(_party)
	_rebuild_party_cards_ui()
	_refresh_party_ui()


func _find_unit_by_id(arr: Array, uid: String):
	for u in arr:
		if u != null and is_instance_valid(u) and String(u.unit_id) == uid:
			return u
	return null


func _is_inn_1f_visible_now() -> bool:
	if _camp_building_cb.is_empty():
		return true
	var cid := String(_camp_building_cb.get("id", ""))
	if _active_cutaway_id == cid and _active_cutaway_floor != -1:
		return true
	if _party.is_empty():
		return false
	var lp: Vector3 = _party[_active_party_idx].position as Vector3
	var cw: Vector3 = _camp_building_cb.get("center_world", Vector3.ZERO) as Vector3
	return Vector2(lp.x - cw.x, lp.z - cw.z).length() <= 18.0


func recruit_companion(uid: String, paid_silver: int = 0) -> Dictionary:
	if _in_battle:
		return {"ok": false, "reason": "交战正酣，暂不可招募同伴。"}
	if _find_unit_by_id(_party, uid) != null or _find_unit_by_id(_reserve_party, uid) != null:
		return {"ok": false, "reason": "该侠客已在江湖名册中。"}
	if not _companion_defs.has(uid):
		return {"ok": false, "reason": "未找到同伴档案：%s" % uid}
	var npc_alias_uid := "%s_npc" % uid
	if bool(_flags.get("npc_dead_%s" % uid, false)) or bool(_flags.get("npc_dead_%s" % npc_alias_uid, false)):
		_flags.erase("%s_recruited" % uid)
		return {"ok": false, "reason": "此人已故，无法入队。"}
	if _find_unit_by_id(_provoked_npcs, uid) != null or _find_unit_by_id(_provoked_npcs, npc_alias_uid) != null:
		_flags.erase("%s_recruited" % uid)
		return {"ok": false, "reason": "对方已与你反目成仇，无法招募入队。"}
	if paid_silver > 0 and _items_db != null:
		if int(_items_db.silver) < paid_silver:
			_flags.erase("%s_recruited" % uid)
			return {"ok": false, "reason": "碎银不足（需 %d 两，现存 %d 两）。" % [paid_silver, int(_items_db.silver)]}
		_items_db.silver -= paid_silver

	var spawn_anchor: Vector3 = _party[_active_party_idx].position if not _party.is_empty() else Vector3(-16.0, 0.15, 6.4)
	# Defensively clean ALL existing NPC / provoked / enemy shells (both uid and uid+"_npc") across all 3 pools (ZERO duplicate twin & ZERO net MeshInstance3D growth!)
	var cleaned_shells: Array = []
	for sh_id in [uid, npc_alias_uid]:
		for pool_old in [_town_npcs, _enemies, _provoked_npcs]:
			var sh_old = _find_unit_by_id(pool_old, sh_id)
			while sh_old != null:
				pool_old.erase(sh_old)
				if not (sh_old in cleaned_shells):
					cleaned_shells.append(sh_old)
				sh_old = _find_unit_by_id(pool_old, sh_id)
	for sh_u in cleaned_shells:
		if sh_u != null and is_instance_valid(sh_u):
			spawn_anchor = sh_u.position as Vector3
			if uid == "huasanye":
				_camp_slots[uid] = spawn_anchor
			_remove_unit_from_camp_floor_npcs(sh_u)
			if sh_u.get_parent() != null:
				sh_u.get_parent().remove_child(sh_u)
			sh_u.queue_free()
	_destroy_unit_combat_widgets(uid)
	_destroy_unit_combat_widgets(npc_alias_uid)

	# Remove legacy recruit POI for this companion
	for pi in range(_pois.size() - 1, -1, -1):
		if String((_pois[pi] as Dictionary).get("dialogue_id", "")) == ("%s_talk" % uid):
			_pois.remove_at(pi)

	var cdef: Dictionary = (_companion_defs[uid] as Dictionary).duplicate(true)
	var leader = _party[_active_party_idx] if not _party.is_empty() else null
	var join_pos: Vector3 = spawn_anchor
	if leader != null:
		var fwd: Vector3 = Vector3(leader._facing_world.x, 0.0, leader._facing_world.z)
		if fwd.length_squared() < 0.01:
			fwd = Vector3(0.0, 0.0, 1.0)
		else:
			fwd = fwd.normalized()
		var right_v := Vector3(fwd.z, 0.0, -fwd.x)
		join_pos = _clamp_pos_to_current_location((leader.position as Vector3) - fwd * 1.45 + right_v * 1.05)
		join_pos.y = float(leader.position.y)
	cdef["spawn"] = [join_pos.x, join_pos.y, join_pos.z]

	var comp_u = CRPGUnitScript.new()
	comp_u.setup_from_dict(cdef, true, _font_body, false)
	if _units_root != null:
		_units_root.add_child(comp_u)
	else:
		add_child(comp_u)
	_ensure_unit_combat_widgets(comp_u)
	if _items_db != null:
		_items_db.bind_party([comp_u], true)
		if uid == "huasanye" and not bool(_flags.get("_lockpick_gifted", false)):
			_flags["_lockpick_gifted"] = true
			_flags["has_lockpick"] = true
			_items_db.add_item("tool_lockpick", 2, false)

	_flags["%s_recruited" % uid] = true
	_flags.erase("npc_hostile_%s" % uid)
	_flags.erase("npc_hostile_%s" % npc_alias_uid)
	var joined_active := false
	if _party.size() < 4:
		_party.append(comp_u)
		joined_active = true
		comp_u.visible = true
		comp_u.set_facing_dir(leader._facing_world if leader != null else Vector3(0.0, 0.0, 1.0))
	else:
		_reserve_party.append(comp_u)
		var cpos: Vector3 = _camp_slots.get(uid, Vector3(-36.5, 0.14, -15.5)) as Vector3
		comp_u.position = cpos
		comp_u.set_facing_dir(Vector3(0.86, 0.0, 0.50))
		_register_unit_in_camp_floor_npcs(comp_u)
		comp_u.visible = _is_inn_1f_visible_now()

	_sync_unit_env_rims(_dusk_mode)
	_sync_party_references()
	_reset_leader_trail()
	_sync_all_sprite_facings()
	_sync_quests_and_hud()

	if _sfx != null:
		_sfx.play("heal_chime")
	comp_u.spawn_popup("%s入伙!" % String(comp_u.display_name), Color(1.0, 0.88, 0.42), 1.48)
	var join_bark := "走着沈老弟！撬锁摸袋、暗器拆招全包在三爷身上！" if uid == "huasanye" else "血衣楼的账，从今夜起我陪你一笔笔讨回来。"
	comp_u.show_bark(join_bark, 4.2, Color(0.98, 0.90, 0.62))
	var msg := "【新同伴入队】%s已%s！（巧手 %d / 内察 %d · 按 1-%d 切人，按 [P] 随时调配出战/替补）" % [
		String(comp_u.display_name),
		"加入出战小队" if joined_active else "入驻醉月客栈替补席",
		int(comp_u.skills_crpg.get("qiaoshou", 0)),
		int(comp_u.skills_crpg.get("neicha", 0)),
		_party.size(),
	]
	_on_crpg_log_message(msg)
	return {"ok": true, "unit": comp_u, "joined_active": joined_active, "party_size": _party.size()}


func move_companion_to_reserve(uid: String) -> Dictionary:
	if _in_battle:
		return {"ok": false, "reason": "交战正酣，暂不可更替出战编队！"}
	if uid == "shenjuan":
		return {"ok": false, "reason": "主角沈倦恒定领衔，不可移入替补。"}
	var u = _find_unit_by_id(_party, uid)
	if u == null:
		return {"ok": false, "reason": "该侠客不在当前出战小队中。"}
	if _party.size() <= 1:
		return {"ok": false, "reason": "小队至少须保留 1 名出战成员。"}

	if _stealth_sys != null and _stealth_sys.is_unit_stealthed(u):
		_stealth_sys.set_stealth(u, false)
		_sync_stealth_button_ui()
	u.set_ring_state(false, false)
	u.set_hover_highlight(false)
	u.set_xray_visible(false)
	if _unit_bar_widgets.has(uid):
		var rw: Dictionary = _unit_bar_widgets[uid] as Dictionary
		if rw.has("root") and rw["root"] is Control:
			(rw["root"] as Control).visible = false
	if _offscreen_pointers.has(uid):
		(_offscreen_pointers[uid] as Control).visible = false

	var was_leader: bool = (_party[_active_party_idx] == u)
	_party.erase(u)
	if was_leader or _active_party_idx >= _party.size():
		_active_party_idx = 0

	if not (u in _reserve_party):
		_reserve_party.append(u)
	var camp_p: Vector3 = _camp_slots.get(uid, _camp_slots.get("huasanye", Vector3(-43.4, 0.44, -4.6))) as Vector3
	u.position = camp_p
	u.velocity = Vector3.ZERO
	u.set_facing_dir(Vector3(0.85, 0.0, 0.52))
	_register_unit_in_camp_floor_npcs(u)
	u.visible = _is_inn_1f_visible_now()

	_sync_party_references()
	_reset_leader_trail()
	_sync_all_sprite_facings()
	_sync_quests_and_hud()

	if _sfx != null:
		_sfx.play("ui_click")
	var msg := "【编队调整】%s已暂赴醉月客栈一楼饮茶候命（出战 %d/4 人，装备完整保留）。" % [String(u.display_name), _party.size()]
	_on_crpg_log_message(msg)
	return {"ok": true, "party_size": _party.size(), "reserve_size": _reserve_party.size(), "msg": msg}


func move_companion_to_active(uid: String, swap_out_uid: String = "") -> Dictionary:
	if _in_battle:
		return {"ok": false, "reason": "交战正酣，暂不可更替出战编队！"}
	var u = _find_unit_by_id(_reserve_party, uid)
	if u == null:
		return {"ok": false, "reason": "该侠客不在替补席中。"}
	if _party.size() >= 4:
		if swap_out_uid.is_empty() or swap_out_uid == "shenjuan":
			return {"ok": false, "reason": "出战小队已满 4 人，请先将一名同伴移入替补或直接替换。"}
		var sw_r: Dictionary = move_companion_to_reserve(swap_out_uid)
		if not bool(sw_r.get("ok", false)):
			return sw_r

	_reserve_party.erase(u)
	_remove_unit_from_camp_floor_npcs(u)
	_party.append(u)
	_ensure_unit_combat_widgets(u)
	u.visible = true

	var leader = _party[_active_party_idx]
	var fwd: Vector3 = Vector3(leader._facing_world.x, 0.0, leader._facing_world.z)
	if fwd.length_squared() < 0.01:
		fwd = Vector3(0.0, 0.0, 1.0)
	else:
		fwd = fwd.normalized()
	var right_v := Vector3(fwd.z, 0.0, -fwd.x)
	var slot_idx := maxi(0, _party.size() - 2)
	var back_d := 2.25 if slot_idx >= 2 else 1.25
	var side_d := 0.0 if slot_idx >= 2 else (-1.15 if slot_idx == 0 else 1.15)
	u.position = _clamp_pos_to_current_location((leader.position as Vector3) - fwd * back_d + right_v * side_d)
	u.position.y = float(leader.position.y)
	u.velocity = Vector3.ZERO
	u.set_facing_dir(fwd)

	_sync_unit_env_rims(_dusk_mode)
	_sync_party_references()
	_reset_leader_trail()
	_sync_all_sprite_facings()
	_sync_quests_and_hud()

	if _sfx != null:
		_sfx.play("heal_chime")
	u.spawn_popup("归队出战!", Color(0.46, 0.96, 0.78), 1.32)
	var msg := "【编队调整】%s已归队出战（当前出战 %d/4 人，技艺代检已即时生效）。" % [String(u.display_name), _party.size()]
	_on_crpg_log_message(msg)
	return {"ok": true, "party_size": _party.size(), "reserve_size": _reserve_party.size(), "msg": msg}


func _apply_fallback_item_pickup_effects() -> void:
	if _items_db == null:
		return
	if _items_db.count_item("clue_salt_permit") > 0:
		_flags["got_salt_permit"] = true
	if _items_db.count_item("clue_innkeeper_ledger") > 0:
		_flags["clue_wine_route"] = true
	if _items_db.count_item("clue_chen_notes") > 0:
		_flags["clue_cellar_found"] = true
	if _items_db.count_item("clue_sleep_herb") > 0:
		_flags["has_sleep_herb"] = true
	if _items_db.count_item("clue_hua_notebook") > 0:
		_flags["has_lockpick"] = true
	if _items_db.count_item("clue_zhou_will") > 0:
		_flags["wuguan_will_recovered"] = true
	if _items_db.count_item("clue_boatman_log") > 0:
		_flags["clue_cellar_found"] = true
		_flags["solo_boat_ready"] = true
	if _items_db.count_item("clue_cao_blood_letter") > 0:
		_flags["clue_cellar_found"] = true
	# Chapter 1 (Yanyu Boat Crossing) item flag mirrors for dialogue requires_flag & anti-softlock
	if _items_db.count_item("clue_blood_contract") > 0:
		_flags["has_blood_contract"] = true
	if _items_db.count_item("clue_mohist_sluice_map") > 0:
		_flags["has_mohist_sluice_map"] = true
	if _items_db.count_item("key_watergate_sluice") > 0:
		_flags["has_watergate_key"] = true
	if _items_db.count_item("clue_yan_edict") > 0 or _items_db.count_item("clue_spy_edict") > 0:
		_flags["has_spy_edict"] = true
	if _items_db.count_item("clue_duanmai_rubbing_1") > 0:
		_flags["ch1_duanmai_found"] = true
	if _items_db.count_item("clue_liu_letter") > 0 or _items_db.count_item("clue_liqi_token") > 0:
		_flags["ch1_boat_lead"] = true
	if _items_db.count_item("clue_hu_ledger") > 0:
		_flags["ch1_pawn_lead"] = true
	if not _running_item_hooks and not _on_item_acquired.is_empty():
		_running_item_hooks = true
		for iid_k in _on_item_acquired.keys():
			var iid_s := String(iid_k)
			if iid_s.is_empty() or _items_db.count_item(iid_s) <= 0:
				continue
			var fired_ik := "_item_acq_fired_%s" % iid_s
			if bool(_flags.get(fired_ik, false)):
				continue
			_flags[fired_ik] = true
			var steps_iv = _on_item_acquired[iid_k]
			if steps_iv is Array:
				WuxiaActionRunnerScript.execute_steps(self, steps_iv as Array)
		_running_item_hooks = false


func _sync_factions_and_ui(silent: bool = false) -> void:
	if _faction_sys == null:
		return
	var f_changes: Array[Dictionary] = _faction_sys.sync_from_flags(_flags, silent)
	var all_f: Array = _faction_sys.get_all_factions()
	var f_hist: Array = _faction_sys.get_history_log()
	if _world_map_ui != null and _world_map_ui.has_method("set_faction_summary"):
		_world_map_ui.set_faction_summary(all_f)
	if _crpg_menus != null and _crpg_menus.has_method("set_factions_data"):
		_crpg_menus.set_factions_data(all_f, f_hist)
	if not silent and not f_changes.is_empty():
		var top_fc := String((f_changes[0] as Dictionary).get("msg", ""))
		if not top_fc.is_empty():
			_on_crpg_log_message("【势力消长】" + top_fc)


func _sync_party_active_flags() -> void:
	var active_ids: Dictionary = {}
	for pu in _party:
		if pu != null and is_instance_valid(pu):
			var puid := String(pu.unit_id)
			if not puid.is_empty():
				active_ids[puid] = true
	var to_clear: Array[String] = []
	for fk in _flags.keys():
		var fks := String(fk)
		if fks.begins_with("party_active_"):
			var cid := fks.substr("party_active_".length())
			if not active_ids.has(cid):
				to_clear.append(fks)
	for ck in to_clear:
		_flags.erase(ck)
	for aid in active_ids.keys():
		_flags["party_active_%s" % String(aid)] = true


func _sync_quests_and_hud(silent: bool = false) -> Array[Dictionary]:
	_sync_party_active_flags()
	if _quest_log == null:
		return []
	_apply_fallback_item_pickup_effects()
	_sync_factions_and_ui(silent)
	if _items_db != null:
		_last_quest_bag_rev = int(_items_db.bag_revision)
	var cnts: Array = _stealth_sys.containers if (_stealth_sys != null and _stealth_sys.containers is Array) else []
	var changes: Array[Dictionary] = _quest_log.sync_state(_flags, _items_db, _party, _reserve_party, _enemies, cnts)
	_refresh_quest_plaque()
	if not silent and not changes.is_empty():
		var top_msg := String((changes[0] as Dictionary).get("msg", ""))
		if not top_msg.is_empty():
			_on_crpg_log_message(top_msg)
		if _sfx != null and not _capture_mode:
			_sfx.play("ui_click")
	if _crpg_menus != null and String(_crpg_menus._active_mode) == "quest_log":
		var fac_l: Array = _faction_sys.get_all_factions() if _faction_sys != null else []
		var fac_h: Array = _faction_sys.get_history_log() if _faction_sys != null else []
		_crpg_menus.open_quest_log(_quest_log, _items_db, _flags, fac_l, fac_h)
	return changes


func _refresh_quest_plaque() -> void:
	if _quest_log == null or _quest_title_lbl == null or _quest_sub_lbl == null:
		return
	var s: Dictionary = _quest_log.get_tracked_summary()
	var is_done := bool(s.get("completed", false))
	_quest_title_lbl.text = "%s · %s" % [String(s.get("kind_cn", "主线")), String(s.get("title", "青溪夜尸"))]
	_quest_title_lbl.add_theme_color_override("font_color", Color(0.46, 0.96, 0.78) if is_done else Color(0.94, 0.84, 0.56))
	if _quest_badge_lbl != null:
		_quest_badge_lbl.text = "[J] %d/%d" % [int(s.get("obj_done", 0)), int(s.get("obj_total", 1))]
	_quest_sub_lbl.text = "%s：%s" % [String(s.get("stage_title", "")), String(s.get("hud_hint", ""))]
	if _quest_plaque != null:
		_quest_plaque.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("gold" if is_done else "iron", 14, 7))


func _toggle_quest_log_action() -> void:
	if _crpg_menus == null or _quest_log == null:
		return
	if _in_battle and _battle_busy:
		return
	if _world_map_ui.visible or _dialogue_ui.is_open() or _is_defeat_overlay_open():
		return
	if String(_crpg_menus._active_mode) == "caught":
		return
	_sync_quests_and_hud(true)
	if _sfx != null:
		_sfx.play("ui_click")
	var fac_l: Array = _faction_sys.get_all_factions() if _faction_sys != null else []
	var fac_h: Array = _faction_sys.get_history_log() if _faction_sys != null else []
	_crpg_menus.toggle_quest_log(_quest_log, _items_db, _flags, fac_l, fac_h)


func _toggle_party_roster_action() -> void:
	if _crpg_menus == null:
		return
	if _in_battle and _battle_busy:
		return
	if _world_map_ui.visible or _dialogue_ui.is_open() or _is_defeat_overlay_open():
		return
	if String(_crpg_menus._active_mode) == "caught":
		return
	if _sfx != null:
		_sfx.play("ui_click")
	_crpg_menus.toggle_party_roster(_party, _reserve_party, _items_db, _data.get("moves", {}), _flags, _in_battle, _active_party_idx)


func _on_quest_track_requested(_quest_id: String) -> void:
	_refresh_quest_plaque()
	if _sfx != null:
		_sfx.play("ui_click")


func _on_party_roster_action(action_id: String, unit_id: String, swap_out_id: String) -> void:
	var st_msg := ""
	var st_col := Color(0.42, 0.92, 0.78)
	match action_id:
		"set_leader":
			var u = _find_unit_by_id(_party, unit_id)
			if u != null:
				var idx := _party.find(u)
				if idx >= 0:
					_select_party_member(idx)
					st_msg = "已切换【%s】为当前领队。" % String(u.display_name)
		"open_inv":
			var u = _find_unit_by_id(_party, unit_id)
			var idx := _party.find(u) if u != null else _active_party_idx
			_crpg_menus.open_inventory(_party, idx if idx >= 0 else _active_party_idx, _items_db, _in_battle)
			return
		"to_reserve":
			var r: Dictionary = move_companion_to_reserve(unit_id)
			st_msg = String(r.get("msg", r.get("reason", "")))
			if not bool(r.get("ok", false)):
				st_col = Color(0.98, 0.76, 0.34)
		"to_active":
			var r2: Dictionary = move_companion_to_active(unit_id, "")
			st_msg = String(r2.get("msg", r2.get("reason", "")))
			if not bool(r2.get("ok", false)):
				st_col = Color(0.98, 0.76, 0.34)
		"swap_in":
			var r3: Dictionary = move_companion_to_active(unit_id, swap_out_id)
			st_msg = String(r3.get("msg", r3.get("reason", "")))
			if not bool(r3.get("ok", false)):
				st_col = Color(0.98, 0.76, 0.34)
	_crpg_menus.open_party_roster(_party, _reserve_party, _items_db, _data.get("moves", {}), _flags, _in_battle, _active_party_idx, st_msg, st_col)


func _open_reserve_companion_dialogue(u) -> void:
	if u == null or not is_instance_valid(u) or _dialogue_ui == null:
		return
	var uid := String(u.unit_id)
	_active_camp_talk_uid = uid
	if uid == "huasanye" and _data.get("dialogues", {}).has("huasanye_camp_talk"):
		_open_crpg_dialogue("huasanye_camp_talk")
		return
	if uid == "yinjiuniang" and _data.get("dialogues", {}).has("yinjiuniang_camp_talk"):
		_open_crpg_dialogue("yinjiuniang_camp_talk")
		return
	var tpl: Dictionary = (_data.get("dialogues", {}).get("reserve_companion_talk", {}) as Dictionary).duplicate(true)
	if tpl.is_empty():
		return
	tpl["speaker"] = "%s · 醉月客栈候命中" % String(u.display_name)
	tpl["portrait_id"] = uid
	if uid == "subanxia":
		tpl["body"] = "苏半夏正细研一味干草药，抬眼笑道：「客栈清静正好制些解毒散。前头若遇硬仗，随时唤我归队。」"
	elif uid == "luqingshuang":
		tpl["body"] = "陆青霜抱剑临窗而坐，眉目清冷：「我在楼下替你看着街口风声。何时动身，拔剑便是。」"
	var opts: Array = tpl.get("options", []) as Array
	if not opts.is_empty() and opts[0] is Dictionary:
		var o0: Dictionary = (opts[0] as Dictionary).duplicate(true)
		o0["result_speaker"] = String(u.display_name)
		o0["result_portrait"] = uid
		opts[0] = o0
	tpl["options"] = opts
	if _npc_life != null and not _party.is_empty() and _npc_life.has_method("set_dialogue_clearance"):
		_npc_life.call("set_dialogue_clearance", true, _party[_active_party_idx].position, 5.4, _party)
	if _dialogue_ui.has_method("set_party_units"):
		_dialogue_ui.set_party_units(_party)
	_dialogue_ui.open_dialogue(tpl, _flags)


func _place_party_formation(leader_pos: Vector3, facing_dir: Vector3) -> void:
	var fwd := Vector3(facing_dir.x, 0.0, facing_dir.z)
	if fwd.length_squared() < 0.001:
		fwd = Vector3(0.0, 0.0, 1.0)
	fwd = fwd.normalized()
	var right := Vector3(fwd.z, 0.0, -fwd.x)
	var leader = _party[_active_party_idx]
	leader.position = leader_pos
	leader.velocity = Vector3.ZERO
	leader.set_facing_dir(fwd)
	_leader_smooth_vel = Vector3.ZERO

	var slot := 0
	for i in range(_party.size()):
		if i == _active_party_idx:
			continue
		var ally = _party[i]
		var back_d := 2.35 if slot >= 2 else 1.25
		var side_d := 0.0 if slot >= 2 else (-1.15 if slot == 0 else 1.15)
		ally.position = _clamp_pos_to_current_location(leader_pos - fwd * back_d + right * side_d)
		ally.position.y = leader_pos.y
		ally.velocity = Vector3.ZERO
		ally.set_facing_dir(fwd)
		_ally_smooth_vel[ally.unit_id] = Vector3.ZERO
		_ally_moving_state[ally.unit_id] = false
		slot += 1


func _clamp_pos_to_current_location(p: Vector3) -> Vector3:
	if _chunk_mgr != null:
		var r: Rect2 = _chunk_mgr.active_world_rect
		return Vector3(clampf(p.x, r.position.x, r.end.x), p.y, clampf(p.z, r.position.y, r.end.y))
	return Vector3(clampf(p.x, -106.5, 106.5), p.y, clampf(p.z, -106.5, 106.5))


func _reset_leader_trail() -> void:
	_leader_trail.clear()
	_leader_smooth_vel = Vector3.ZERO
	if _party.is_empty():
		return
	var leader = _party[_active_party_idx]
	var fw: Vector3 = leader._facing_world
	var back_dir: Vector3 = -fw
	if back_dir.length_squared() < 0.01:
		back_dir = Vector3(0.0, 0.0, 1.0)
	back_dir = Vector3(back_dir.x, 0.0, back_dir.z).normalized()
	for k in range(18):
		var lp0: Vector3 = leader.position
		_leader_trail.append(lp0 + back_dir * (float(k) * 0.22))
	for u in _party:
		_ally_smooth_vel[u.unit_id] = Vector3.ZERO
		_ally_moving_state[u.unit_id] = false


func _sample_trail_point(target_dist: float) -> Dictionary:
	if _leader_trail.is_empty():
		var lp: Vector3 = _party[_active_party_idx].position
		return {"pos": lp, "tan": Vector3(0.0, 0.0, -1.0)}
	var acc := 0.0
	for i in range(_leader_trail.size() - 1):
		var a: Vector3 = _leader_trail[i]
		var b: Vector3 = _leader_trail[i + 1]
		var seg := Vector2(b.x - a.x, b.z - a.z).length()
		if acc + seg >= target_dist and seg > 0.0001:
			var t := clampf((target_dist - acc) / seg, 0.0, 1.0)
			var pos := a.lerp(b, t)
			var tang := Vector3(a.x - b.x, 0.0, a.z - b.z)
			tang = tang.normalized() if tang.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
			return {"pos": pos, "tan": tang}
		acc += seg
	var last_p: Vector3 = _leader_trail[_leader_trail.size() - 1]
	return {"pos": last_p, "tan": Vector3(0.0, 0.0, -1.0)}


func _sync_all_sprite_facings() -> void:
	if _cam == null:
		return
	var cam_p := _cam.global_position
	var sync_distant := (_xray_frame_counter % 6) == 0
	for u in _party:
		u.set_camera_pitch_deg(_pitch_deg)
		u.sync_camera_facing(_cam)
	for ru in _reserve_party:
		if is_instance_valid(ru) and ru.visible and ru.is_visible_in_tree():
			ru.set_camera_pitch_deg(_pitch_deg)
			ru.sync_camera_facing(_cam)
	for e in _enemies:
		if is_instance_valid(e) and e.visible and e.is_visible_in_tree():
			if _in_battle or sync_distant or cam_p.distance_squared_to(e.global_position) <= 900.0:
				e.set_camera_pitch_deg(_pitch_deg)
				e.sync_camera_facing(_cam)
	for n in _town_npcs:
		if is_instance_valid(n) and n.visible and n.is_visible_in_tree():
			if sync_distant or cam_p.distance_squared_to(n.global_position) <= 784.0:
				n.set_camera_pitch_deg(_pitch_deg)
				n.sync_camera_facing(_cam)


func _trigger_hit_feedback(shake_amp: float = 0.22, do_hitstop: bool = true) -> void:
	_cam_shake_amp = maxf(_cam_shake_amp, shake_amp)
	if do_hitstop and not _capture_mode:
		Engine.time_scale = 0.08
		_hitstop_end_msec = Time.get_ticks_msec() + 55


func _on_surface_reaction(title: String, wpos: Vector3, kind: String, radius: float, burst_dmg: int, burst_poise: int) -> void:
	if not _in_battle:
		return
	if _dos2_tactics != null:
		_dos2_tactics.clear_turn_cache()
	_push_combat_log("【地形连锁】%s（范围 %.1fm）" % [title, radius])
	# Su Banxia Passive: 百草毒理 — restore +15 Qi & heal whole party +8 on any surface reaction!
	for ally in _party:
		if ally.alive and String(ally.passive_id) == "herb_alchemy":
			ally.qi = mini(ally.max_qi, ally.qi + 15)
			ally.hp = mini(ally.max_hp, ally.hp + 8)
			ally.refresh_status_label()
			ally.spawn_popup("百草毒理 +15气 +8血!", Color(0.42, 0.96, 0.78), 1.12)
			for p_h in _party:
				if p_h.alive and p_h != ally:
					p_h.heal(8)
			_push_combat_log("苏半夏触发【百草毒理】：回真气 +15，全队回血 +8！")
			break
	if _sfx != null:
		if kind == "fire_sea" or kind == "poison_blast":
			_sfx.play("fire_burst")
		elif kind == "ice_freeze":
			_sfx.play("ice_needle")
		else:
			_sfx.play("jar_shatter")
	if _combat_vfx != null and kind in ["fire_sea", "poison_blast", "ice_freeze"]:
		var rcol := Color(1.0, 0.46, 0.10) if kind == "fire_sea" else (Color(0.32, 0.92, 0.34) if kind == "poison_blast" else Color(0.56, 0.94, 1.0))
		_combat_vfx.play_hit_burst(wpos + Vector3(0.0, 0.85, 0.0), rcol, false, true)
		_trigger_hit_feedback(0.30, false)
	var announced := false
	var all_units: Array = _party + _get_battle_enemies()
	for u in all_units:
		if u == null or not is_instance_valid(u) or not u.alive:
			continue
		if absf(float(u.position.y) - wpos.y) > 1.65:
			continue
		if Vector2(u.position.x - wpos.x, u.position.z - wpos.z).length() <= radius + 0.6:
			if burst_dmg > 0 or burst_poise > 0:
				var res: Dictionary = u.apply_damage(burst_dmg, burst_poise)
				u.play_hit_recoil(wpos, true)
				if bool(res["broke"]) and _combat_vfx != null:
					_combat_vfx.play_hit_burst(u.position + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.84, 0.24), true, true)
			if not announced:
				u.spawn_popup(title, Color(1.0, 0.78, 0.24), 1.38)
				announced = true
	_spawn_corpse_loots_for_dead_enemies()


func _push_combat_log(msg: String) -> void:
	if _battle_log_lbl != null:
		_battle_log_lbl.text = msg
	_combat_log_lines.append("· " + msg)
	if _combat_log_lines.size() > 3:
		_combat_log_lines.remove_at(0)
	if _combat_log_body != null:
		_combat_log_body.text = "\n".join(_combat_log_lines)
	if _combat_log_latest != null:
		_combat_log_latest.text = "· " + msg


func _apply_combat_log_collapse() -> void:
	if _combat_log_panel == null or _combat_log_body == null:
		return
	var col := _combat_log_collapsed
	_combat_log_body.visible = not col
	if _combat_log_latest != null:
		_combat_log_latest.visible = col
	if _combat_log_hd != null:
		_combat_log_hd.text = "战局实录  %s" % ("▲ 展开" if col else "▼ 收起")
	_combat_log_body.custom_minimum_size = Vector2(414, 0 if col else 102)
	_combat_log_panel.custom_minimum_size = Vector2(440, 0 if col else 144)
	call_deferred("_pin_combat_log")


func _pin_combat_log() -> void:
	if _combat_log_panel == null or not is_instance_valid(_combat_log_panel):
		return
	var ms: Vector2 = _combat_log_panel.get_combined_minimum_size()
	_combat_log_panel.offset_bottom = -12
	_combat_log_panel.offset_top = -12 - ms.y


func _refresh_ap_orbs(cur_ap: int, preview_spend: int = 0) -> void:
	var spend := clampi(preview_spend, 0, cur_ap)
	var remain := cur_ap - spend
	for i in range(_ap_beads.size()):
		if i < remain:
			_ap_beads[i].texture = _orb_lit_tex
		elif i < cur_ap:
			_ap_beads[i].texture = _orb_preview_tex
		else:
			_ap_beads[i].texture = _orb_dim_tex
	if _battle_ap_num_lbl != null:
		_battle_ap_num_lbl.text = ("%d/6 (-%d)" % [cur_ap, spend]) if spend > 0 else ("%d/6" % cur_ap)
		_battle_ap_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52) if spend > 0 else Color(0.66, 0.97, 0.88))


func _show_turn_banner(txt: String, is_player_turn: bool) -> void:
	if _turn_banner == null or _hide_all_hud_for_base:
		return
	if _examine_plate != null and _examine_plate.visible:
		_turn_banner.visible = false
		_turn_banner_t = 0.0
		return
	_turn_banner_lbl.text = txt
	var bcol := Color(0.26, 0.81, 0.66, 0.96) if is_player_turn else Color(0.84, 0.32, 0.28, 0.96)
	_turn_banner.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.04, 0.072, 0.092, 0.94), bcol, 2, 5, 18, 6))
	_turn_banner.modulate = Color(1, 1, 1, 1)
	_turn_banner.visible = true
	_turn_banner_t = 0.95


func _hide_turn_banner() -> void:
	_turn_banner_t = 0.0
	if _turn_banner != null:
		_turn_banner.visible = false


func _select_party_member(idx: int) -> void:
	if idx < 0 or idx >= _party.size() or not _party[idx].alive:
		return
	if _in_battle:
		_focus_goal = _party[idx].position + Vector3(0.0, 1.35, 0.0)
		_focus_gliding = true
		return
	_active_party_idx = idx
	_explore_click_active = false
	_reset_leader_trail()
	_refresh_party_ui()


func _sync_split_party_ui() -> void:
	if _left_split_latch != null:
		_left_split_latch.text = "拆队 [Tab]" if _split_party else "连阵 [Tab]"
		CRPGWuxiaTheme.style_button(_left_split_latch, "jade" if _split_party else "ink", _font_body, 12)
	for ln in _party_chain_links:
		if is_instance_valid(ln):
			ln.color = Color(0.32, 0.42, 0.44, 0.30) if _split_party else Color(0.83, 0.76, 0.58, 0.94)


func _toggle_split_party() -> void:
	_split_party = not _split_party
	if _sfx != null:
		_sfx.play("ui_click")
	_sync_split_party_ui()


func _refresh_party_ui() -> void:
	if _party_cards.size() != _party.size():
		_rebuild_party_cards_ui()
	var active_turn_u = _turn_order[_turn_idx] if (_in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size()) else null
	for i in range(_party.size()):
		var u = _party[i]
		var c: Dictionary = _party_cards[i]
		var is_hl: bool = (u == active_turn_u) if _in_battle else (i == _active_party_idx)
		var st := CRPGWuxiaTheme.make_b2_artifact_panel("gold" if is_hl else "iron", 8 if WuxiaChineseBuildingKit.ART_POLISH else 10, 5 if WuxiaChineseBuildingKit.ART_POLISH else (7 if _party.size() >= 4 else 9))
		(c["panel"] as PanelContainer).add_theme_stylebox_override("panel", st)
		(c["stat"] as Label).text = "%d/%d" % [u.hp, u.max_hp]
		var bw_l: float = float(c.get("bar_w", 134.0))
		(c["hp"] as ColorRect).size.x = bw_l * clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
		(c["poise"] as ColorRect).size.x = 0.0 if u.broken_turns > 0 else (bw_l * clampf(float(u.poise) / float(maxi(1, u.max_poise)), 0.0, 1.0))
		(c["qi"] as ColorRect).size.x = bw_l * clampf(float(u.qi) / float(maxi(1, u.max_qi)), 0.0, 1.0)
		u.set_ring_state(u == active_turn_u, _in_battle)
		u.set_overhead_visible(_in_battle)
	if _roster_hud_btn != null:
		_roster_hud_btn.text = "编队 %d/4 [P]" % _party.size()
	for e in _enemies:
		e.set_ring_state(e == active_turn_u, _in_battle)
		e.set_overhead_visible(_in_battle)
	if _quick_panel:
		_quick_panel.visible = (not _in_battle) and (not _hide_all_hud_for_base)
	if _quest_plaque:
		_quest_plaque.visible = (not _in_battle) and (not _hide_all_hud_for_base)


func _get_battle_enemies() -> Array:
	if _in_battle and not _active_battle_enemies.is_empty():
		return _active_battle_enemies
	return _enemies


func clear_all_barks() -> void:
	for u in _party + _reserve_party + _enemies + _town_npcs:
		if u != null and is_instance_valid(u):
			if u.has_method("clear_bark"):
				u.clear_bark()
			elif "_bark_timer" in u:
				u._bark_timer = 0.0
				u.bark_text = ""


func _find_cutaway_building(bid: String) -> Dictionary:
	if _chunk_mgr == null or not (_chunk_mgr.all_cutaway_buildings is Array):
		return {}
	for cb_v in _chunk_mgr.all_cutaway_buildings:
		if cb_v is Dictionary and String((cb_v as Dictionary).get("id", "")) == bid:
			return cb_v as Dictionary
	return {}


func _register_unit_in_building_floor(u, bid: String, floor_tag: int) -> void:
	var cb := _find_cutaway_building(bid)
	if cb.is_empty() or u == null:
		return
	var fnpcs: Array = cb.get("floor_npcs", []) as Array
	for fn_v in fnpcs:
		if fn_v is Dictionary and (fn_v as Dictionary).get("node", null) == u:
			return
	fnpcs.append({"node": u, "floor": floor_tag})


func _apply_encounter_enemy_profile(u, edef: Dictionary, preserve_damage: bool = false) -> void:
	if u == null or not is_instance_valid(u):
		return
	var was_applied: bool = u.has_meta("_encounter_profile_applied")
	var old_max_hp: int = maxi(1, int(u.max_hp))
	var old_hp: int = int(u.hp)
	var old_max_poise: int = maxi(1, int(u.max_poise))
	var old_poise: int = int(u.poise)
	u.is_npc = false
	u.is_player = false
	u.display_name = String(edef.get("name", u.display_name))
	u.title = String(edef.get("role", u.title))
	var arch_s := String(edef.get("ai_archetype", ""))
	if not arch_s.is_empty():
		u.set_meta("ai_archetype", arch_s)
	u.is_boss = bool(edef.get("is_boss", u.is_boss))
	var new_max_hp: int = int(edef.get("max_hp", u.max_hp))
	var new_max_poise: int = int(edef.get("max_poise", u.max_poise))
	u.max_hp = new_max_hp
	u.max_poise = new_max_poise
	if bool(u.alive):
		if (not preserve_damage) and (not was_applied) and old_hp >= old_max_hp and old_poise >= old_max_poise:
			# Full-HP & Full-Poise town NPC promoted to Boss/Encounter enemy (e.g. Scarface Hong 100->128 HP) starts at full Boss HP & Poise!
			u.hp = new_max_hp
			u.poise = new_max_poise
		else:
			# Preserve ambush damage / broken poise / prior retreat HP — NEVER heal or reset poise on damaged/ambushed targets!
			u.hp = clampi(old_hp, 1, new_max_hp) if old_hp > 0 else new_max_hp
			u.poise = clampi(old_poise, 0, new_max_poise)
	else:
		u.hp = 0
		u.poise = 0
	u.ap_per_turn = int(edef.get("ap_per_turn", 4))
	u.move_per_ap = float(edef.get("move_per_ap", 3.5))
	u.base_dmg = int(edef.get("dmg", 18))
	u.atk_range = float(edef.get("range", 2.6))
	var mvs: Array = edef.get("moves", []) as Array
	if not mvs.is_empty():
		u.move_ids.clear()
		for m in mvs:
			u.move_ids.append(String(m))
	u.set_meta("_encounter_profile_applied", true)
	if u.has_method("ensure_combat_ready"):
		u.ensure_combat_ready()
	u.refresh_status_label()


func start_named_encounter(encounter_id: String, mode: String = "normal", pre_ambushed_target = null, remove_enemies: Array = []) -> Dictionary:
	if _in_battle:
		return {"ok": false, "reason": "当前已在交战中。"}
	var enc_map: Dictionary = _data.get("encounter_enemies", {}) as Dictionary
	if not enc_map.has(encounter_id):
		return {"ok": false, "reason": "未知遭遇战：%s" % encounter_id}

	# Ensure Chunk(1,0) Yanyu Boat Crossing is mounted before staging Chapter 1 encounters!
	if encounter_id in ["yanyu_boat_ambush", "yanyu_watergate"] and _chunk_mgr != null and _chunk_mgr.has_method("ensure_chunk_loaded_at"):
		var load_pt: Vector3 = WuxiaYanyuBlueprintScript.BOAT_DECK_SPAWN if encounter_id == "yanyu_boat_ambush" else WuxiaYanyuBlueprintScript.WATERGATE_SPAWN
		_chunk_mgr.ensure_chunk_loaded_at(load_pt)

	var defs: Array = enc_map[encounter_id] as Array
	var roster: Array = []
	var bid := ""
	var fl_tag := 1
	match encounter_id:
		"inn_2f":
			bid = "inn_drunken_moon"
			fl_tag = 2
		"cellar":
			bid = "apothecary_cellar"
			fl_tag = -1
		"yanyu_boat_ambush":
			bid = "yanyu_flower_boat"
			fl_tag = 1
		"yanyu_watergate":
			bid = "yanyu_watergate_hall"
			fl_tag = 1

	# Hide parallel story NPC shells for Chapter 1 bosses during active encounter so zero twins appear,
	# AND carry over any pre-battle exploration ambush damage/break/kill from the shell straight onto the live Boss!
	var shell_uid_for_enc := ""
	var boss_uid_for_enc := ""
	if encounter_id == "yanyu_boat_ambush":
		shell_uid_for_enc = "liqi_assassin_npc"
		boss_uid_for_enc = "liqi_assassin"
	elif encounter_id == "yanyu_watergate":
		shell_uid_for_enc = "yan_tieyi_npc"
		boss_uid_for_enc = "yan_tieyi"
	var shell_ambush_state: Dictionary = {}
	if not shell_uid_for_enc.is_empty():
		var shell_npc = _find_unit_by_id(_town_npcs, shell_uid_for_enc)
		if shell_npc == null:
			shell_npc = _find_unit_by_id(_enemies, shell_uid_for_enc)
		if shell_npc != null and is_instance_valid(shell_npc):
			if pre_ambushed_target == shell_npc:
				shell_ambush_state = {
					"hp": int(shell_npc.hp),
					"poise": int(shell_npc.poise),
					"broken_turns": int(shell_npc.broken_turns),
					"alive": bool(shell_npc.alive),
				}
				# Prevent duplicate civilian corpse satchel on the story shell; live Boss owns the single combat corpse/relic drop!
				if not bool(shell_npc.alive):
					shell_npc.set_meta("corpse_loot_spawned", true)
			shell_npc.set_meta("combat_hidden", true)
			shell_npc.visible = false
			_hidden_enc_boss_shells[encounter_id] = shell_npc

	for ed_v in defs:
		if not (ed_v is Dictionary):
			continue
		var ed: Dictionary = ed_v as Dictionary
		var uid := String(ed.get("id", ""))
		if uid.is_empty() or (uid in remove_enemies):
			continue
		var u = _find_unit_by_id(_enemies, uid)
		if u == null:
			u = _find_unit_by_id(_town_npcs, uid)
		if u == null:
			# Do NOT respawn dynamic reinforcements that were already slain in an earlier attempt (e.g. after [R] retreat)!
			if bool(_flags.get("enc_dead_%s" % uid, false)):
				continue
			u = CRPGUnitScript.new()
			u.setup_from_dict(ed, false, _font_body, false)
			u.set_meta("is_dynamic_encounter", true)
			if _units_root != null:
				_units_root.add_child(u)
			else:
				add_child(u)
			_dynamic_encounter_units.append(u)
			_enemy_initial_states[uid] = {"pos": u.position, "facing": u._facing_world}
			if not bid.is_empty():
				_register_unit_in_building_floor(u, bid, fl_tag)
		else:
			if u in _town_npcs:
				_town_npcs.erase(u)
			if not _enemy_initial_states.has(uid):
				_enemy_initial_states[uid] = {"pos": u.position, "facing": u._facing_world}
		var keep_dmg: bool = (u == pre_ambushed_target) or u.has_meta("_encounter_profile_applied")
		_apply_encounter_enemy_profile(u, ed, keep_dmg)
		if not shell_ambush_state.is_empty() and uid == boss_uid_for_enc:
			var sh_alive: bool = bool(shell_ambush_state.get("alive", true))
			u.alive = sh_alive
			u.hp = clampi(int(shell_ambush_state.get("hp", u.max_hp)), 0, int(u.max_hp))
			u.poise = clampi(int(shell_ambush_state.get("poise", u.max_poise)), 0, int(u.max_poise))
			u.broken_turns = int(shell_ambush_state.get("broken_turns", 0))
			if not sh_alive:
				u.hp = 0
				u.visible = false
				u.set_physics_process(false)
				_flags["enc_dead_%s" % uid] = true
			u.refresh_status_label()
			pre_ambushed_target = u
		if u.has_meta("combat_hidden"):
			u.remove_meta("combat_hidden")
		if not (u in _enemies):
			_enemies.append(u)
		u.set_meta("encounter_id", encounter_id)
		_ensure_unit_combat_widgets(u)
		if u.has_method("set_night_blend"):
			var nb_enc: float = (0.34 if (not bid.is_empty() and fl_tag >= 1) else (0.24 if fl_tag == -1 else 1.0)) if _dusk_mode else 0.0
			u.set_night_blend(nb_enc)
		if bool(u.alive):
			u.visible = true
			roster.append(u)

	_sync_unit_env_rims(_dusk_mode, fl_tag == -1)
	if roster.is_empty():
		return {"ok": false, "reason": "该区域敌阵均已伏诛。"}

	# Lock indoor / cellar / boat / watergate cutaway so roofs/ceilings NEVER close over the tactical battlefield!
	if not bid.is_empty():
		_forced_cutaway_id = bid
		_forced_cutaway_floor = fl_tag
		_active_cutaway_id = bid
		_active_cutaway_floor = fl_tag
		_battle_locked_cutaway = true
		if _chunk_mgr != null and not _party.is_empty():
			var ref_p := Vector3(-37.8, 3.93, -17.0)
			if encounter_id == "cellar":
				ref_p = Vector3(-28.4, -3.36, 25.0)
			elif encounter_id == "yanyu_boat_ambush":
				ref_p = Vector3(219.0, 0.35, 0.0)
			elif encounter_id == "yanyu_watergate":
				ref_p = Vector3(247.0, 0.14, 42.0)
			var enc_cut_r: Dictionary = WuxiaCutawaySystemScript.update_all(
				_chunk_mgr.all_cutaway_buildings, _cutaway_states,
				ref_p, _cam.global_position, 0.016, true,
				_forced_cutaway_id, _forced_cutaway_floor
			)
			if fl_tag >= 1:
				_apply_indoor_sun_blend(float(enc_cut_r.get("max_indoor_blend", 1.0)))
			WuxiaCutawaySystemScript.update_canopy_roofs(
				_chunk_mgr.all_canopy_roofs, [ref_p], _cam.global_position, 0.016, true, fl_tag == -1
			)
			_sync_cutaway_containers()

	var anchor := Vector3(-38.6, 3.93, -16.8)
	if encounter_id == "cellar":
		anchor = Vector3(-28.4, -3.36, 25.4)
	elif encounter_id == "yanyu_boat_ambush":
		anchor = WuxiaYanyuBlueprintScript.BOAT_DECK_SPAWN
	elif encounter_id == "yanyu_watergate":
		anchor = WuxiaYanyuBlueprintScript.WATERGATE_SPAWN
	elif encounter_id != "inn_2f":
		if not roster.is_empty() and is_instance_valid(roster[0]):
			anchor = roster[0].position
		elif not _party.is_empty() and is_instance_valid(_party[_active_party_idx]):
			anchor = _party[_active_party_idx].position
	_enter_battle(mode, pre_ambushed_target, roster, anchor, encounter_id)

	# Pre-battle CRPG strategy payoffs (STRICTLY one-time per encounter so [R] retreat cannot re-farm!)
	if _in_battle:
		if encounter_id == "inn_2f":
			if bool(_flags.get("upstairs_poisoned", false)) and not bool(_flags.get("_enc_payoff_inn_poison", false)):
				_flags["_enc_payoff_inn_poison"] = true
				for e_p in _active_battle_enemies:
					if is_instance_valid(e_p) and bool(e_p.alive):
						e_p.apply_damage(int(round(float(e_p.max_hp) * 0.20)), int(e_p.max_poise))
						e_p.stunned_ap_penalty = maxi(int(e_p.stunned_ap_penalty), 1)
						e_p.refresh_status_label()
				_push_combat_log("【醉仙草发作】二楼敌阵饮过蒙汗花雕，开战即陷入昏沉破势且首回合 -1 AP！")
			if bool(_flags.get("wuguan_allied", false)) and not bool(_flags.get("_enc_payoff_inn_wuguan", false)):
				_flags["_enc_payoff_inn_wuguan"] = true
				for e_w in _active_battle_enemies:
					if is_instance_valid(e_w) and bool(e_w.alive):
						e_w.poise = maxi(0, int(e_w.poise) - 12)
						e_w.refresh_status_label()
				_push_combat_log("【清风武馆截援】周镇山弟子已封锁楼下退路，敌方全员架势 -12！")
		elif encounter_id == "cellar":
			var knows_tunnel: bool = bool(_flags.get("clue_shrine_tunnel", false)) or (_items_db != null and _items_db.count_item("clue_wharf_manifest") > 0)
			if knows_tunnel and not bool(_flags.get("_enc_payoff_cellar_tunnel", false)):
				_flags["_enc_payoff_cellar_tunnel"] = true
				for p_u in _party:
					if is_instance_valid(p_u) and bool(p_u.alive):
						p_u.qi = mini(int(p_u.max_qi), int(p_u.qi) + 15)
				for e_c in _active_battle_enemies:
					if is_instance_valid(e_c) and bool(e_c.alive):
						e_c.poise = maxi(0, int(e_c.poise) - 10)
						e_c.refresh_status_label()
				_push_combat_log("【暗渠识途】早已摸清药铺水门暗道，全队真气 +15、盐窖伏兵架势 -10！")
		elif encounter_id == "yanyu_boat_ambush":
			var boat_sabotaged: bool = bool(_flags.get("ch1_liu_allied", false)) or bool(_flags.get("ch1_contract_burned", false))
			if boat_sabotaged and not bool(_flags.get("_enc_payoff_yanyu_boat_liu", false)):
				_flags["_enc_payoff_yanyu_boat_liu"] = true
				_flags["_enc_payoff_open_yanyu_boat"] = true
				for e_b in _active_battle_enemies:
					if is_instance_valid(e_b) and bool(e_b.alive):
						e_b.apply_damage(int(round(float(e_b.max_hp) * 0.14)), 16)
						e_b.refresh_status_label()
				_push_combat_log("【画舫离间奇袭】柳如烟暗剪警戒铃、生死契灰烬动摇军心，敌方全员受损 14% 且架势 -16！")
		elif encounter_id == "yanyu_watergate":
			if bool(_flags.get("ch1_watergate_flooded", false)):
				if _surface_grid != null and String(_surface_grid.get_surface_at(Vector3(249.5, 0.14, 42.0))) == "":
					_surface_grid.add_surface("water", Vector3(246.2, 0.14, 40.5), 2.6, 6)
					_surface_grid.add_surface("water", Vector3(250.0, 0.14, 42.2), 3.3, 6)
				if not bool(_flags.get("_enc_payoff_yanyu_watergate_flood", false)):
					_flags["_enc_payoff_yanyu_watergate_flood"] = true
					_flags["_enc_payoff_open_yanyu_watergate"] = true
					for e_wg in _active_battle_enemies:
						if is_instance_valid(e_wg) and bool(e_wg.alive):
							e_wg.apply_damage(int(round(float(e_wg.max_hp) * 0.18)), 20)
							e_wg.wet_turns = maxi(int(e_wg.wet_turns), 3)
							e_wg.refresh_status_label()
					_push_combat_log("【墨家水闸泄洪】运河激流灌入总闸房，敌方全员受损 18%、架势 -20 并陷入【湿身】！")
		_spawn_corpse_loots_for_dead_enemies()
		_refresh_battle_ui()
		_check_battle_end()

	return {"ok": _in_battle, "encounter_id": encounter_id, "enemy_count": roster.size()}


func _enter_battle(mode: String = "normal", pre_ambushed_target = null, explicit_enemies: Array = [], encounter_anchor: Vector3 = Vector3(-9999.0, 0.0, 0.0), encounter_id: String = "") -> void:
	if _in_battle:
		return

	# M5.6 P0-3 & P1-2: Resolve exact local enemy roster BEFORE flipping _in_battle (prevents 0-enemy soft-lock & distant Salt Gang teleport pull!)
	var roster: Array = []
	if not explicit_enemies.is_empty():
		for e_ex in explicit_enemies:
			if e_ex != null and is_instance_valid(e_ex) and bool(e_ex.alive) and not (e_ex in roster):
				roster.append(e_ex)
	elif pre_ambushed_target != null and is_instance_valid(pre_ambushed_target):
		var is_provoked_fight: bool = (pre_ambushed_target in _provoked_npcs)
		var ref_ep: Vector3 = pre_ambushed_target.position as Vector3
		var pull_r: float = 14.0 if is_provoked_fight else 26.0
		var ref_enc_id: String = String(pre_ambushed_target.get_meta("encounter_id", "bridge")) if pre_ambushed_target.has_meta("encounter_id") else "bridge"
		for e_cand in _enemies:
			if e_cand == null or not is_instance_valid(e_cand) or not bool(e_cand.alive):
				continue
			if is_provoked_fight:
				if (e_cand in _provoked_npcs) and not (e_cand in roster):
					var d_prov: float = Vector2(float(e_cand.position.x) - ref_ep.x, float(e_cand.position.z) - ref_ep.z).length()
					if e_cand == pre_ambushed_target or (d_prov <= 28.0 and absf(float(e_cand.position.y) - ref_ep.y) <= 3.2):
						roster.append(e_cand)
			else:
				var cand_enc_id: String = String(e_cand.get_meta("encounter_id", "bridge")) if e_cand.has_meta("encounter_id") else "bridge"
				if cand_enc_id != ref_enc_id or (e_cand in _provoked_npcs):
					continue
				if Vector2(float(e_cand.position.x) - ref_ep.x, float(e_cand.position.z) - ref_ep.z).length() <= pull_r and absf(float(e_cand.position.y) - ref_ep.y) <= 2.6:
					roster.append(e_cand)
	else:
		var lp_ref: Vector3 = _party[_active_party_idx].position if not _party.is_empty() else Vector3(-8.8, 0.15, 0.0)
		var near_bridge: bool = Vector2(lp_ref.x - (-2.0), lp_ref.z - 0.0).length() <= 20.0
		if encounter_id != "bridge" and not _provoked_npcs.is_empty() and not near_bridge:
			for e_p in _provoked_npcs:
				if e_p != null and is_instance_valid(e_p) and bool(e_p.alive) and not (e_p in roster):
					# M6 P2-1 Fix: Only pull provoked civilians within <= 28.0m of current leader!
					var d_p28: float = Vector2(float(e_p.position.x) - lp_ref.x, float(e_p.position.z) - lp_ref.z).length()
					if d_p28 <= 28.0:
						roster.append(e_p)
		if roster.is_empty():
			for e_all in _enemies:
				if e_all == null or not is_instance_valid(e_all) or not bool(e_all.alive):
					continue
				var e_enc_id: String = String(e_all.get_meta("encounter_id", "bridge")) if e_all.has_meta("encounter_id") else "bridge"
				if e_enc_id != "bridge" or (e_all in _provoked_npcs):
					continue
				roster.append(e_all)

	# P0-3: If ambush already killed the last remaining enemy, settle victory cleanly in exploration — NEVER open a 0-enemy battle!
	if roster.is_empty():
		_active_battle_enemies.clear()
		if _stealth_sys != null:
			_stealth_sys.clear_all_stealth(_party)
			_sync_stealth_button_ui()
		_spawn_corpse_loots_for_dead_enemies()
		if not _party.is_empty() and is_instance_valid(_party[_active_party_idx]):
			_party[_active_party_idx].spawn_popup("暗影伏诛!", Color(1.0, 0.88, 0.42), 1.48)
		_on_crpg_log_message("先手偷袭当场击杀全部目标，战事已决（可搜刮遗物）！")
		_refresh_party_ui()
		return

	_active_battle_enemies = roster
	var roster_is_provoked: bool = (pre_ambushed_target != null and pre_ambushed_target in _provoked_npcs)
	if not roster_is_provoked and not roster.is_empty():
		var all_prov := true
		for re_chk in roster:
			if not (re_chk in _provoked_npcs):
				all_prov = false
				break
		roster_is_provoked = all_prov
	_active_encounter_id = encounter_id if not encounter_id.is_empty() else ("provoked" if roster_is_provoked else "bridge")
	_active_provoked_participants.clear()
	if _active_encounter_id == "provoked":
		for rp_u in roster:
			if rp_u != null and is_instance_valid(rp_u) and (rp_u in _provoked_npcs) and not (rp_u in _active_provoked_participants):
				_active_provoked_participants.append(rp_u)
		if pre_ambushed_target != null and is_instance_valid(pre_ambushed_target) and (pre_ambushed_target in _provoked_npcs) and not (pre_ambushed_target in _active_provoked_participants):
			_active_provoked_participants.append(pre_ambushed_target)
	_in_battle = true
	_defeat_triggered = false
	if _defeat_overlay != null:
		_defeat_overlay.visible = false
	_battle_round = 1
	_fired_battle_round_events.clear()
	_pending_battle_turn_after_dialogue = false
	_combat_log_lines.clear()
	_last_enemy_ai_results.clear()
	_preview_ap_spend = 0
	_hovered_unit = null
	_last_hover_path.clear()
	_last_hover_pred.clear()
	_pending_pickpocket_target = null
	_pending_ambush_target = null
	_explore_click_container = {}
	if _crpg_menus != null and _crpg_menus.is_any_modal_open():
		_crpg_menus.close_all_modals()
	if _stealth_sys != null:
		_stealth_sys.clear_all_stealth(_party)
		_sync_stealth_button_ui()

	# Crisp DOS2 tactical elevation & reduced DoF blur so whole battlefield is razor sharp!
	var is_indoor_enc: bool = _active_encounter_id in ["inn_2f", "cellar", "yanyu_boat_ambush", "yanyu_watergate"]
	if _active_encounter_id == "inn_2f":
		_target_dist = 17.4
		_target_pitch_deg = -40.0
	elif _active_encounter_id == "cellar":
		_target_dist = 15.0
		_target_pitch_deg = -40.0
	elif _active_encounter_id == "yanyu_boat_ambush":
		_target_dist = 20.4
		_target_pitch_deg = -40.0
	elif _active_encounter_id == "yanyu_watergate":
		_target_dist = 18.6
		_target_pitch_deg = -39.0
	else:
		_target_dist = 18.6
		_target_pitch_deg = -39.0
	if _tilt_mat:
		_tilt_mat.set_shader_parameter("tilt_shift_enabled", 0.14 if is_indoor_enc else 0.24)
		_tilt_mat.set_shader_parameter("vignette_outdoor", 0.075 if is_indoor_enc else 0.105)
	_prompt_box.visible = false
	_battle_top_bar.visible = not _hide_all_hud_for_base
	_battle_bottom_bar.visible = not _hide_all_hud_for_base
	if _combat_log_panel:
		_combat_log_panel.visible = not _hide_all_hud_for_base

	# M5.6 P1-2 + M6-3: Compute true local encounter anchor & indoor/cellar 4-hero staging!
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	var buildings: Array = _chunk_mgr.all_cutaway_buildings if _chunk_mgr != null else []
	var leader_p: Vector3 = _party[_active_party_idx].position if not _party.is_empty() else Vector3(-8.8, 0.15, 0.0)
	var enemy_sum := Vector3.ZERO
	for e_a in _active_battle_enemies:
		enemy_sum += e_a.position as Vector3
	var enemy_center: Vector3 = enemy_sum / float(maxi(1, _active_battle_enemies.size()))
	var is_bridge_encounter: bool = (not is_indoor_enc) and (encounter_anchor.x <= -9000.0) and Vector2(enemy_center.x - (-2.0), enemy_center.z - 0.0).length() <= 16.0 and Vector2(leader_p.x - (-8.8), leader_p.z - 0.0).length() <= 22.0
	if encounter_anchor.x > -9000.0:
		_battle_anchor = encounter_anchor
	elif is_bridge_encounter:
		_battle_anchor = Vector3(-8.8, 0.15, 0.0)
	else:
		_battle_anchor = leader_p

	# Temporarily shelter non-combatant civilian NPCs inside the active battlefield (e.g. Liu Ruyan on Flower Boat 1F) so zero combat ghosting/overlap occurs!
	_hidden_bystander_npcs.clear()
	for b_npc in _town_npcs:
		if b_npc == null or not is_instance_valid(b_npc) or not bool(b_npc.alive):
			continue
		if (b_npc in roster) or (b_npc in _enemies) or (b_npc in _party):
			continue
		var np_p: Vector3 = b_npc.position as Vector3
		var near_arena: bool = (
			absf(np_p.y - enemy_center.y) <= 2.4
			and (
				Vector2(np_p.x - enemy_center.x, np_p.z - enemy_center.z).length() <= 13.5
				or Vector2(np_p.x - _battle_anchor.x, np_p.z - _battle_anchor.z).length() <= 10.5
			)
		)
		if near_arena:
			b_npc.set_meta("combat_hidden", true)
			b_npc.visible = false
			_hidden_bystander_npcs.append(b_npc)

	var face_to_e := Vector3(enemy_center.x - _battle_anchor.x, 0.0, enemy_center.z - _battle_anchor.z)
	if face_to_e.length_squared() < 0.01:
		face_to_e = Vector3(1.0, 0.0, 0.0)
	else:
		face_to_e = face_to_e.normalized()
	var right_e := Vector3(-face_to_e.z, 0.0, face_to_e.x)
	var desired_party_spots: Array[Vector3] = []
	if _active_encounter_id == "inn_2f":
		desired_party_spots = [
			Vector3(-38.6, 3.93, -15.4),
			Vector3(-40.2, 3.93, -13.2),
			Vector3(-41.2, 3.93, -16.0),
			Vector3(-42.8, 3.93, -14.0),
		]
	elif _active_encounter_id == "cellar":
		desired_party_spots = [
			Vector3(-29.2, -3.36, 23.8),
			Vector3(-32.2, -3.36, 24.4),
			Vector3(-28.4, -3.36, 27.0),
			Vector3(-31.4, -3.36, 27.6),
		]
	elif _active_encounter_id == "yanyu_boat_ambush":
		desired_party_spots = [
			Vector3(215.0, 0.35, -1.2),
			Vector3(215.2, 0.35, 2.0),
			Vector3(217.6, 0.35, 0.2),
			Vector3(217.8, 0.35, 3.4),
		]
	elif _active_encounter_id == "yanyu_watergate":
		desired_party_spots = [
			Vector3(242.6, 0.14, 41.2),
			Vector3(243.3, 0.14, 39.8),
			Vector3(243.3, 0.14, 42.8),
			Vector3(241.6, 0.14, 42.2),
		]
	elif is_bridge_encounter:
		# Clear of south tea canopy eaves & bridgehead lanterns so all 4 heroes stand 100% unobstructed!
		desired_party_spots = [
			Vector3(-9.2, 0.15, 0.5),
			Vector3(-11.8, 0.15, 1.35),
			Vector3(-11.6, 0.15, -1.25),
			Vector3(-14.4, 0.15, -0.15),
		]
	else:
		desired_party_spots = [
			_battle_anchor,
			_battle_anchor - face_to_e * 1.45 + right_e * 1.35,
			_battle_anchor - face_to_e * 1.45 - right_e * 1.35,
			_battle_anchor - face_to_e * 2.65,
		]
	var occupied: Array[Vector3] = []
	var outdoors := _active_cutaway_id.is_empty() and not is_indoor_enc
	# Static bridgehead stone-lantern & crate obstacle clearance check for outdoor battle enemies!
	var lantern_hazards: Array[Vector2] = [
		Vector2(-9.15, -2.85), Vector2(-9.15, 2.85),
		Vector2(9.15, -2.85), Vector2(9.15, 2.85),
		Vector2(-10.5, -3.8),
	]
	for e_occ in _active_battle_enemies:
		if not e_occ.alive:
			continue
		if outdoors and _dos2_tactics != null and space != null:
			var ep2 := Vector2(float(e_occ.position.x), float(e_occ.position.z))
			var near_hazard := false
			for hz2 in lantern_hazards:
				if ep2.distance_to(hz2) < 1.65:
					near_hazard = true
					break
			var pr_e: Dictionary = _dos2_tactics.probe_walkable_point(ep2, float(e_occ.position.y), space, _surface_grid, buildings, false, occupied)
			if near_hazard or not bool(pr_e.get("ok", true)):
				var nudge_dir := Vector2(-0.6, -1.6) if ep2.y < 0.0 else Vector2(-0.6, 1.6)
				var safe_ep: Vector3 = _dos2_tactics.find_safe_battle_spot(
					Vector3(ep2.x + nudge_dir.x, float(e_occ.position.y), ep2.y + nudge_dir.y),
					space, _surface_grid, buildings, occupied, false
				)
				e_occ.position = safe_ep
		occupied.append(e_occ.position)
	if is_indoor_enc:
		for pi in range(_party.size()):
			var ally = _party[pi]
			if not ally.alive:
				continue
			var want_in := desired_party_spots[mini(pi, desired_party_spots.size() - 1)]
			var wrong_floor: bool = absf(float(ally.position.y) - want_in.y) > 1.25
			var far_in: bool = Vector2(float(ally.position.x) - want_in.x, float(ally.position.z) - want_in.z).length() > 7.5
			var overlap_in := false
			for op_in in occupied:
				if absf(float(ally.position.y) - op_in.y) < 1.2 and Vector2(float(ally.position.x) - op_in.x, float(ally.position.z) - op_in.z).length() < 1.85:
					overlap_in = true
					break
			if wrong_floor or far_in or overlap_in or _capture_mode:
				if _dos2_tactics != null and space != null:
					var safe_in: Vector3 = _dos2_tactics.find_safe_battle_spot(want_in, space, _surface_grid, buildings, occupied, true)
					if absf(safe_in.y - want_in.y) <= 1.0:
						ally.position = safe_in
					else:
						ally.position = want_in
				else:
					ally.position = want_in
			ally.set_facing_dir(Vector3(enemy_center.x - float(ally.position.x), 0.0, enemy_center.z - float(ally.position.z)))
			occupied.append(ally.position)
	elif outdoors:
		var enemy_count_occ: int = occupied.size()
		for pi in range(_party.size()):
			var ally = _party[pi]
			if not ally.alive:
				continue
			var overlapping_unit := false
			for oi in range(occupied.size()):
				var op: Vector3 = occupied[oi]
				var min_d: float = 2.65 if oi < enemy_count_occ else 2.15
				if absf(float(ally.position.y) - op.y) < 1.4 and Vector2(float(ally.position.x) - op.x, float(ally.position.z) - op.z).length() < min_d:
					overlapping_unit = true
					break
			var need_reloc := overlapping_unit
			if not _capture_mode and not need_reloc:
				var far_away: bool = Vector2(ally.position.x - _battle_anchor.x, ally.position.z - _battle_anchor.z).length() > 11.5
				var in_bldg := false
				for cb in buildings:
					if WuxiaCutawaySystemScript.is_pos_inside(ally.position, cb):
						in_bldg = true
						break
				var cur_ok := true
				if _dos2_tactics != null and space != null:
					var pr_cur: Dictionary = _dos2_tactics.probe_walkable_point(Vector2(ally.position.x, ally.position.z), ally.position.y, space, _surface_grid, buildings, false, occupied)
					cur_ok = bool(pr_cur["ok"])
				need_reloc = far_away or in_bldg or not cur_ok
			if need_reloc:
				var want_p := desired_party_spots[mini(pi, desired_party_spots.size() - 1)]
				if _dos2_tactics != null and space != null:
					ally.position = _dos2_tactics.find_safe_battle_spot(want_p, space, _surface_grid, buildings, occupied, false)
				else:
					ally.position = want_p
				ally.set_facing_dir(face_to_e)
			occupied.append(ally.position)

	# Ensure every living enemy faces the player squad at battle start (never stands back-turned to heroes!)
	var party_sum := Vector3.ZERO
	var party_cnt := 0
	for pu_f in _party:
		if pu_f != null and is_instance_valid(pu_f) and bool(pu_f.alive):
			party_sum += pu_f.position as Vector3
			party_cnt += 1
	if party_cnt > 0:
		var party_center := party_sum / float(party_cnt)
		for e_face in _active_battle_enemies:
			if e_face != null and is_instance_valid(e_face) and bool(e_face.alive):
				var to_p := Vector3(party_center.x - float(e_face.position.x), 0.0, party_center.z - float(e_face.position.z))
				if to_p.length_squared() > 0.01:
					e_face.set_facing_dir(to_p)

	# Reset AP to 0 so Round 1 grants authentic DOS2 starting AP (4 AP, max 6 carry-over!), reset CDs & passives!
	_explore_click_active = false
	_pending_skill_approach.clear()
	for u in _party:
		if not u.alive:
			continue
		_ensure_unit_combat_widgets(u)
		u.ap = 0
		u.free_move_m = 0.0
		u.skill_cooldowns.clear()
		u.passive_used_this_turn = false
		u.set_meta("combat_stealth_crit", false)
		if String(u.passive_id) == "snow_blade":
			u.counter_stance = true
			u.spawn_popup("听雪剑意: 蓄势!", Color(0.56, 0.94, 1.0), 1.15)
		u.refresh_status_label()

	var enc_key: String = _active_encounter_id if not _active_encounter_id.is_empty() else "bridge"
	# M6 P2-4 Fix: Scope provoked civilian opening splash per target unit_id so separate provoked battles independently splash nearby guards!
	var payoff_scope: String = enc_key
	if enc_key == "provoked":
		var p_scope_uid := ""
		if pre_ambushed_target != null and is_instance_valid(pre_ambushed_target):
			p_scope_uid = String(pre_ambushed_target.unit_id)
		elif not _active_battle_enemies.is_empty() and is_instance_valid(_active_battle_enemies[0]):
			p_scope_uid = String(_active_battle_enemies[0].unit_id)
		if not p_scope_uid.is_empty():
			payoff_scope = "provoked_%s" % p_scope_uid
	var poison_payoff_k: String = "_enc_payoff_clue_poison_%s" % payoff_scope
	var apply_clue_poison_now: bool = bool(_flags.get("clue_poison_found", false)) and not bool(_flags.get(poison_payoff_k, false))
	var open_payoff_k: String = "_enc_payoff_open_%s" % payoff_scope
	var apply_open_payoff_now: bool = (mode in ["ambush", "shaken"]) and not bool(_flags.get(open_payoff_k, false))
	for e in _active_battle_enemies:
		if not e.alive:
			continue
		if e.has_method("ensure_combat_ready"):
			e.ensure_combat_ready()
		_ensure_unit_combat_widgets(e)
		e.ap = 0
		e.free_move_m = 0.0
		e.skill_cooldowns.clear()
		if apply_open_payoff_now:
			if mode == "ambush":
				e.stunned_ap_penalty = 2
				if e != pre_ambushed_target:
					e.apply_damage(int(e.max_hp * 0.28), 15)
			elif mode == "shaken":
				if e != pre_ambushed_target:
					e.poise = maxi(0, e.poise - 15)
		if apply_clue_poison_now:
			e.poise = maxi(0, e.poise - 12)
		e.refresh_status_label()
	if apply_open_payoff_now:
		_flags[open_payoff_k] = true
		if enc_key == "yanyu_boat_ambush":
			_flags["_enc_payoff_open_yanyu_boat"] = true
	if apply_clue_poison_now:
		_flags[poison_payoff_k] = true
	_spawn_corpse_loots_for_dead_enemies()

	# Re-verify at least 1 living enemy after ambush opening splash!
	var alive_e_post: Array = []
	for e_chk in _active_battle_enemies:
		if e_chk != null and is_instance_valid(e_chk) and bool(e_chk.alive):
			alive_e_post.append(e_chk)
	if alive_e_post.is_empty():
		var enc_amb := _active_encounter_id
		for e_chk2 in _enemies:
			if e_chk2 != null and is_instance_valid(e_chk2) and not bool(e_chk2.alive):
				var cid2 := String(e_chk2.unit_id)
				if cid2 == "boss_cao":
					_flags["bridge_battle_won"] = true
				elif cid2 == "qian_suanpan":
					_flags["inn_battle_won"] = true
				elif cid2 == "cellar_overseer":
					_flags["cellar_battle_won"] = true
				elif cid2 == "liqi_assassin":
					_flags["enc_win_yanyu_boat"] = true
					_flags["yanyu_boat_battle_won"] = true
				elif cid2 == "yan_tieyi":
					_flags["enc_win_yanyu_watergate"] = true
					_flags["yanyu_watergate_battle_won"] = true
		if enc_amb == "inn_2f":
			_flags["inn_battle_won"] = true
		elif enc_amb == "cellar":
			_flags["cellar_battle_won"] = true
		elif enc_amb == "yanyu_boat_ambush":
			_flags["enc_win_yanyu_boat"] = true
			_flags["yanyu_boat_battle_won"] = true
			_mark_ch1_boss_npc_defeated("liqi_assassin_npc")
		elif enc_amb == "yanyu_watergate":
			_flags["enc_win_yanyu_watergate"] = true
			_flags["yanyu_watergate_battle_won"] = true
			_mark_ch1_boss_npc_defeated("yan_tieyi_npc")
		elif is_bridge_encounter:
			_flags["bridge_battle_won"] = true
		_exit_battle_clean("先手大捷!")
		_sync_quests_and_hud()
		trigger_autosave("先手大捷")
		return

	if not alive_e_post.is_empty():
		alive_e_post[0].show_bark("兄弟们，剁碎了喂青溪鱼！" if is_bridge_encounter else "大胆狂徒，吃我一招！", 3.2, Color(1.0, 0.72, 0.62))

	_turn_order = []
	for u in _party:
		if u.alive:
			_turn_order.append(u)
	for e in alive_e_post:
		_turn_order.append(e)
	_turn_idx = 0
	_apply_lighting_mood(_dusk_mode)
	_push_combat_log("【第 1 回合开战】左键点地绕障走位 | 悬停敌方看弱点与战果预测 | 1-8 选招 | Space 结束回合")
	_start_unit_turn(_turn_order[_turn_idx])


func _start_unit_turn(u) -> void:
	if _dos2_tactics != null:
		_dos2_tactics.clear_turn_cache()
	if not u.alive:
		_end_active_turn()
		return
	if u.is_player:
		var p_idx := _party.find(u)
		if p_idx >= 0:
			_active_party_idx = p_idx
	# Lu Qingshuang keeps Round-1 auto-counter until triggered; normal units clear counter at their next turn start
	if not (_battle_round == 1 and String(u.passive_id) == "snow_blade"):
		u.counter_stance = false
	u.tick_cooldowns()
	u.free_move_m = 0.0
	_pending_skill_approach.clear()
	if u.broken_turns > 0:
		u.broken_turns -= 1
		if u.broken_turns == 0:
			u.poise = u.max_poise
	u.ap = mini(u.max_ap, u.ap + u.ap_per_turn - u.stunned_ap_penalty)
	u.stunned_ap_penalty = 0
	if _sfx != null:
		_sfx.play("turn_start")
	_show_turn_banner("第 %d 回合 · %s" % [_battle_round, u.display_name.split(" · ")[0]], u.is_player)
	if u.is_player and not _capture_mode:
		var hero_barks: Dictionary = {
			"shenjuan": "看准破绽，一刀断脉。",
			"subanxia": "泼完酒再点火，别烧着我药篓。",
			"luqingshuang": "借桥顶地利，一剑足矣。",
			"huasanye": "三爷这折扇一抖，可就不只是看热闹了。",
		}
		if hero_barks.has(u.unit_id) and _battle_round <= 2:
			u.show_bark(String(hero_barks[u.unit_id]), 2.6, Color(0.86, 0.98, 0.94))

	# Surface & Persistent Off-Surface Status DoT / Decay ticks at turn start
	var surf: String = str(_surface_grid.get_surface_at(u.position))
	if surf == "fire":
		u.burning_turns = 2
		var f_res: Dictionary = u.apply_damage(12, 8)
		u.spawn_popup("火海灼烧!", Color(1.0, 0.45, 0.12))
		_push_combat_log("%s身陷火海，受到 %d 点灼烧伤害！" % [u.display_name, int(f_res["hp_loss"])])
	elif u.burning_turns > 0 and u.alive:
		var b_res: Dictionary = u.apply_damage(8, 0)
		u.burning_turns = maxi(0, u.burning_turns - 1)
		u.spawn_popup("余火灼烧 -%d!" % int(b_res["hp_loss"]), Color(1.0, 0.50, 0.16))
		_push_combat_log("%s身带余火，受到 %d 点灼烧伤害（剩余 %d 回合）！" % [u.display_name, int(b_res["hp_loss"]), u.burning_turns])

	if surf == "poison" and u.alive:
		u.poison_turns = 2
		var p_res: Dictionary = u.apply_damage(10, 6)
		u.spawn_popup("毒瘴侵体!", Color(0.36, 0.88, 0.34))
		_push_combat_log("%s身处毒瘴，受到 %d 点毒伤！" % [u.display_name, int(p_res["hp_loss"])])
	elif u.poison_turns > 0 and u.alive:
		var po_res: Dictionary = u.apply_damage(6, 0)
		u.poison_turns = maxi(0, u.poison_turns - 1)
		u.spawn_popup("余毒蚀骨 -%d!" % int(po_res["hp_loss"]), Color(0.36, 0.88, 0.34))
		_push_combat_log("%s余毒攻心，受到 %d 点毒伤（剩余 %d 回合）！" % [u.display_name, int(po_res["hp_loss"]), u.poison_turns])

	if surf == "water" or _surface_grid.is_in_creek(u.position):
		u.wet_turns = maxi(u.wet_turns, 2)
	elif u.wet_turns > 0:
		u.wet_turns = maxi(0, u.wet_turns - 1)

	u.refresh_status_label()
	if not u.alive:
		_check_battle_end()
		if _in_battle:
			_end_active_turn()
		return

	# M4-A Fix #4: ALWAYS clear previous character's skill selection, hover previews & stale error text!
	_selected_move_id = ""
	_preview_ap_spend = 0
	_last_hover_path.clear()
	_last_hover_pred.clear()
	if _dos2_tactics != null:
		_dos2_tactics.hide_all_previews()
	if _combat_vfx != null:
		_combat_vfx.hide_knockback_arc()
	if _preview_lbl != null:
		_preview_lbl.visible = false
	if _cursor_pill != null:
		_cursor_pill.visible = false

	# Smart battle framing: center on active unit biased 26% toward nearest enemy so both stay visible!
	var cam_center: Vector3 = u.position
	var near_foe = null
	var near_d := 999.0
	var foe_pool: Array = _get_battle_enemies() if u.is_player else _party
	for f in foe_pool:
		if f.alive:
			var fd: float = u.position.distance_to(f.position)
			if fd < near_d:
				near_d = fd
				near_foe = f
	if near_foe != null and near_d <= 14.0:
		cam_center = u.position.lerp(near_foe.position, 0.26)
	_focus_goal = cam_center + Vector3(0.0, 1.30, 0.0)
	_focus_gliding = true
	if _capture_mode:
		_focus = _focus_goal
		_focus_gliding = false

	var pass_txt := (" · 天赋【%s】" % u.passive_name) if (u.is_player and u.passive_name != "") else ""
	_push_combat_log("第 %d 回合 · 【%s】行动（剩余 %d AP%s）" % [_battle_round, u.display_name, u.ap, pass_txt])
	_refresh_battle_ui()

	if not u.is_player and not _capture_mode:
		call_deferred("_run_enemy_ai", u)


static func _cn_numeral(n: int) -> String:
	var d := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	if n <= 0:
		return "零"
	if n < 10:
		return d[n]
	if n < 20:
		return "十" + (d[n % 10] if n % 10 != 0 else "")
	if n < 100:
		return d[int(floor(n / 10.0))] + "十" + (d[n % 10] if n % 10 != 0 else "")
	return str(n)


func _make_empty_hotbar_slot(col: int) -> Control:
	var pnl := Panel.new()
	pnl.custom_minimum_size = Vector2(64, 64)
	pnl.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(Color(0.02, 0.035, 0.045, 0.55), Color(0.22, 0.28, 0.30, 0.40), false))
	pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hk := Label.new()
	hk.text = HOTBAR_KEY_LABELS[col]
	hk.position = Vector2(4, 2)
	hk.size = Vector2(16, 18)
	if _font_body:
		hk.add_theme_font_override("font", _font_body)
	hk.add_theme_font_size_override("font_size", 16)
	hk.add_theme_color_override("font_color", Color(0.38, 0.42, 0.42))
	pnl.add_child(hk)
	return pnl


func _hotbar_shift_row(delta: int) -> void:
	_hotbar_row = posmod(_hotbar_row + delta, maxi(_hotbar_row_count, 1))
	if _sfx != null:
		_sfx.play("ui_click")
	_refresh_battle_ui()


func _hotbar_select_col(col: int) -> bool:
	var idx: int = _hotbar_row * HOTBAR_COLS + col
	if idx < 0 or idx >= _hotbar_slot_moves.size():
		return false
	_select_skill(_hotbar_slot_moves[idx])
	return true


func _pin_battle_hotbar() -> void:
	# Keep the polish hotbar centred and pinned 12px above the bottom edge after its content changes.
	if _battle_bottom_bar == null or not is_instance_valid(_battle_bottom_bar):
		return
	var ms: Vector2 = _battle_bottom_bar.get_combined_minimum_size()
	_battle_bottom_bar.offset_left = -round(ms.x * 0.5)
	_battle_bottom_bar.offset_right = round(ms.x * 0.5)
	_battle_bottom_bar.offset_bottom = -12
	_battle_bottom_bar.offset_top = -12 - ms.y


func _refresh_battle_ui() -> void:
	_refresh_party_ui()
	if not _in_battle or _turn_order.is_empty():
		return
	var cur = _turn_order[_turn_idx]

	# B2「玄铁冰裂玉匣」Top Turn-Order Portrait Ribbon (with status corner badges & 行动中/友军/敌阵 tags like design_B2_combat.png!)
	var pol_ui: bool = WuxiaChineseBuildingKit.ART_POLISH
	for c in _turn_order_box.get_children():
		if pol_ui:
			_turn_order_box.remove_child(c)
		c.queue_free()

	var rd_box := PanelContainer.new()
	rd_box.custom_minimum_size = Vector2(44, 50) if pol_ui else Vector2(48, 72)
	rd_box.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("iron", 6, 4))
	var rd_lbl := Label.new()
	rd_lbl.text = "回合\n%02d" % _battle_round
	rd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if _font_body:
		rd_lbl.add_theme_font_override("font", _font_body)
	rd_lbl.add_theme_font_size_override("font_size", 13)
	rd_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.66))
	if pol_ui:
		rd_lbl.text = "第\n%s\n回" % _cn_numeral(_battle_round)
		if _font_brush:
			rd_lbl.add_theme_font_override("font", _font_brush)
		rd_lbl.add_theme_font_size_override("font_size", 13)
		rd_lbl.add_theme_constant_override("line_spacing", -4)
		rd_lbl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.70))
		rd_box.tooltip_text = "第 %d 回合" % _battle_round
	rd_box.add_child(rd_lbl)
	_turn_order_box.add_child(rd_box)

	var total_n := _turn_order.size()
	for offset in range(total_n):
		var i := (_turn_idx + offset) % total_n
		if offset > 0 and i == 0:
			var sep_lbl := Label.new()
			sep_lbl.text = "下轮" if pol_ui else "│下轮│"
			if _font_body:
				sep_lbl.add_theme_font_override("font", _font_body)
			sep_lbl.add_theme_font_size_override("font_size", 11)
			sep_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.74))
			_turn_order_box.add_child(sep_lbl)
		var u = _turn_order[i]
		if not u.alive:
			continue
		var is_cur := (i == _turn_idx)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(76 if is_cur else 68, 74 if is_cur else 70)
		if pol_ui:
			card.custom_minimum_size = Vector2(112 if is_cur else 96, 48)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_b2_artifact_panel("gold" if is_cur else "iron", 4, 3))
		var cap_u = u
		card.mouse_entered.connect(func() -> void:
			if cap_u != null and cap_u.alive:
				cap_u.set_hover_highlight(true)
				_update_examine_plate(cap_u)
		)
		card.mouse_exited.connect(func() -> void:
			if cap_u != null:
				cap_u.set_hover_highlight(false)
			if _hovered_unit == null and _examine_plate != null:
				_examine_plate.visible = false
		)
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if cap_u != null and cap_u.alive:
					_focus_goal = cap_u.position + Vector3(0.0, 1.35, 0.0)
					_focus_gliding = true
		)
		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 1)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var av_holder := Control.new()
		av_holder.custom_minimum_size = Vector2(56 if is_cur else 50, 34 if is_cur else 32)
		av_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if pol_ui:
			# Art polish: portrait left + name/side/HP right, like design_B2_combat.png's ribbon.
			var crow := HBoxContainer.new()
			crow.add_theme_constant_override("separation", 6)
			crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(crow)
			av_holder.custom_minimum_size = Vector2(40, 40)
			crow.add_child(av_holder)
			cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			crow.add_child(cvb)
		else:
			card.add_child(cvb)
			cvb.add_child(av_holder)

		var av_p := _resolve_unit_avatar_path(u.unit_id)
		if av_p != "" and ResourceLoader.exists(av_p):
			var av_tr := TextureRect.new()
			av_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			av_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			av_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			av_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			av_tr.texture = load(av_p)
			av_holder.add_child(av_tr)

		# Top-left corner status badge matching design_B2_combat.png (破/灼/毒/湿)
		var badge_ch := ""
		var badge_bg := Color(0.80, 0.24, 0.16, 0.96)
		if int(u.broken_turns) > 0:
			badge_ch = "破"
			badge_bg = Color(0.84, 0.24, 0.14, 0.96)
		elif int(u.burning_turns) > 0:
			badge_ch = "灼"
			badge_bg = Color(0.88, 0.42, 0.10, 0.96)
		elif int(u.poison_turns) > 0:
			badge_ch = "毒"
			badge_bg = Color(0.18, 0.58, 0.26, 0.96)
		elif int(u.wet_turns) > 0:
			badge_ch = "湿"
			badge_bg = Color(0.16, 0.54, 0.72, 0.96)
		if badge_ch != "":
			var st_p := PanelContainer.new()
			st_p.position = Vector2(0, 0)
			st_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sb_st := StyleBoxFlat.new()
			sb_st.bg_color = badge_bg
			sb_st.border_color = Color(0.96, 0.92, 0.76, 0.95)
			sb_st.set_border_width_all(1)
			sb_st.set_corner_radius_all(2)
			sb_st.content_margin_left = 3; sb_st.content_margin_right = 3; sb_st.content_margin_top = 0; sb_st.content_margin_bottom = 0
			st_p.add_theme_stylebox_override("panel", sb_st)
			var st_l := Label.new()
			st_l.text = badge_ch
			if _font_body:
				st_l.add_theme_font_override("font", _font_body)
			st_l.add_theme_font_size_override("font_size", 10)
			st_l.add_theme_color_override("font_color", Color(1.0, 0.98, 0.94))
			st_p.add_child(st_l)
			av_holder.add_child(st_p)

		var lb := Label.new()
		var raw_nm: String = String(u.display_name)
		var u_short_id := String(u.unit_id)
		if u_short_id == "cellar_alchemist":
			raw_nm = "盐帮毒师"
		elif u_short_id == "cellar_crossbow":
			raw_nm = "暗哨弩手"
		elif u_short_id == "cellar_overseer":
			raw_nm = "疤面洪"
		elif u_short_id == "inn2f_bodyguard":
			raw_nm = "盐帮铁卫"
		elif u_short_id == "inn2f_spy":
			raw_nm = "提刑司暗卫"
		elif u_short_id == "liqi_assassin":
			raw_nm = "血刃厉七"
		elif u_short_id == "xueyi_blade":
			raw_nm = "血衣暗刺"
		elif u_short_id == "yanyu_salt_enforcer":
			raw_nm = "画舫打手"
		elif u_short_id == "yanyu_boat_archer":
			raw_nm = "船楼弩手"
		elif u_short_id == "yan_tieyi":
			raw_nm = "严铁衣"
		elif u_short_id == "watergate_guard":
			raw_nm = "闸房铁卫"
		elif u_short_id == "watergate_alchemist":
			raw_nm = "闸房毒师"
		elif raw_nm.find("盐帮刀手 · 甲") >= 0:
			raw_nm = "刀手·甲"
		elif raw_nm.find("盐帮护院 · 乙") >= 0:
			raw_nm = "护院·乙"
		else:
			raw_nm = raw_nm.split(" · ")[0]
		if raw_nm.length() > 5 and raw_nm != "提刑司暗卫":
			raw_nm = raw_nm.replace("提刑司", "")
		lb.text = raw_nm
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if pol_ui else HORIZONTAL_ALIGNMENT_CENTER
		lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if _font_body:
			lb.add_theme_font_override("font", _font_body)
		lb.add_theme_font_size_override("font_size", 13 if pol_ui else 11)
		lb.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84) if is_cur else Color(0.90, 0.94, 0.92))
		cvb.add_child(lb)

		var role_lb := Label.new()
		role_lb.text = "行动中" if is_cur else ("友军" if u.is_player else "敌阵")
		role_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if pol_ui else HORIZONTAL_ALIGNMENT_CENTER
		if _font_body:
			role_lb.add_theme_font_override("font", _font_body)
		role_lb.add_theme_font_size_override("font_size", 10)
		role_lb.add_theme_color_override("font_color", Color(0.95, 0.80, 0.44) if is_cur else (Color(0.32, 0.80, 0.62) if u.is_player else Color(0.88, 0.36, 0.32)))
		if pol_ui:
			role_lb.queue_free()
			lb.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76) if is_cur else Color(0.80, 0.82, 0.80))
			if is_cur and _font_brush:
				lb.add_theme_font_override("font", _font_brush)
				lb.add_theme_font_size_override("font_size", 17)
		else:
			cvb.add_child(role_lb)

		var mini_hp_bg := ColorRect.new()
		mini_hp_bg.custom_minimum_size = Vector2(54, 4 if pol_ui else 3)
		mini_hp_bg.color = Color(0.14, 0.08, 0.08, 0.94)
		cvb.add_child(mini_hp_bg)
		var mini_hp := ColorRect.new()
		mini_hp.size = Vector2(54.0 * clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0), 4.0 if pol_ui else 3.0)
		mini_hp.color = Color(0.26, 0.84, 0.56) if u.is_player else Color(0.88, 0.28, 0.22)
		if pol_ui:
			mini_hp.color = Color(0.36, 0.70, 0.58) if u.is_player else Color(0.78, 0.30, 0.24)
		mini_hp_bg.add_child(mini_hp)

		_turn_order_box.add_child(card)

	var next_rd_lbl := Label.new()
	next_rd_lbl.text = "  下轮"
	if _font_body:
		next_rd_lbl.add_theme_font_override("font", _font_body)
	next_rd_lbl.add_theme_font_size_override("font_size", 11)
	next_rd_lbl.add_theme_color_override("font_color", Color(0.56, 0.68, 0.68))
	if pol_ui:
		next_rd_lbl.queue_free()
	else:
		_turn_order_box.add_child(next_rd_lbl)
	if pol_ui:
		_battle_top_bar.call_deferred("reset_size")

	_battle_hero_lbl.text = cur.display_name.split(" · ")[0]
	if _battle_passive_lbl != null:
		_battle_passive_lbl.text = ("天赋 · " + cur.passive_name) if (cur.is_player and cur.passive_name != "") else ("敌阵行动" if not cur.is_player else "江湖侠客")
	_refresh_ap_orbs(cur.ap, _preview_ap_spend)
	_qi_bar.value = cur.qi

	# Portrait — use crisp unified 1:1 head-and-shoulders avatar matching top-left party cards, turn order & B2 benchmark!
	var hero_p := _resolve_unit_avatar_path(cur.unit_id, false)
	if hero_p != "" and ResourceLoader.exists(hero_p):
		_battle_portrait.texture = load(hero_p)

	# M4-B B2「玄铁冰裂玉匣」8-Slot Sculpted Icon Sockets: 4 Martial [1-4] + Divider + 4 Universal Tactical [5-8]
	for c in _skill_buttons_box.get_children():
		if pol_ui:
			_skill_buttons_box.remove_child(c)
		c.queue_free()
	if pol_ui:
		call_deferred("_pin_battle_hotbar")
	var moves_db: Dictionary = _data.get("moves", {})
	if cur.is_player:
		var slot_moves: Array[String] = []
		for m_i in cur.move_ids:
			var mid_s := String(m_i)
			var m_def: Dictionary = moves_db.get(mid_s, {}) as Dictionary
			if bool(m_def.get("enemy_only", false)):
				continue
			slot_moves.append(mid_s)
		var n_martial: int = slot_moves.size()
		for um in UNIVERSAL_TACTICAL_MOVES:
			if moves_db.has(um) and not bool((moves_db[um] as Dictionary).get("enemy_only", false)):
				slot_moves.append(um)

		_hotbar_slot_moves = slot_moves
		_hotbar_row_count = maxi(HOTBAR_MIN_ROWS, int(ceil(float(slot_moves.size()) / float(HOTBAR_COLS))))
		_hotbar_row = clampi(_hotbar_row, 0, _hotbar_row_count - 1)
		if _hotbar_row_lbl != null:
			_hotbar_row_lbl.text = "%d" % (_hotbar_row + 1)
		if _hotbar_pager != null:
			# Arrows stay in place but read as inactive until there is a second row of moves.
			_hotbar_pager.modulate = Color(1, 1, 1, 1.0 if _hotbar_row_count > 1 else 0.35)
		var slot_count: int = HOTBAR_COLS if pol_ui else slot_moves.size()
		for col in range(slot_count):
			var mid_idx: int = (_hotbar_row * HOTBAR_COLS + col) if pol_ui else col
			if (pol_ui and col > 0 and mid_idx == n_martial) or (not pol_ui and mid_idx == 4):
				var div := ColorRect.new()
				div.custom_minimum_size = Vector2(2, 76)
				div.color = Color(0.83, 0.76, 0.58, 0.72)
				if pol_ui:
					div.custom_minimum_size = Vector2(1, 44)
					div.color = Color(0.45, 0.48, 0.46, 0.45)
					div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				_skill_buttons_box.add_child(div)

			if mid_idx >= slot_moves.size():
				_skill_buttons_box.add_child(_make_empty_hotbar_slot(col))
				continue
			var mid := slot_moves[mid_idx]
			var mv: Dictionary = moves_db.get(mid, {})
			var ap_c := int(mv.get("ap", 1))
			var qi_c := int(mv.get("qi", 0))
			var cd_rem: int = cur.get_cooldown(mid)
			var is_univ: bool = bool(mv.get("universal", false))
			var is_sel := (_selected_move_id == mid)
			var disabled_now: bool = (int(cur.ap) < ap_c) or (int(cur.qi) < qi_c) or (cd_rem > 0)

			var btn := Button.new()
			btn.custom_minimum_size = Vector2(64, 64) if pol_ui else Vector2(88, 96)
			if pol_ui:
				btn.tooltip_text = "%s  %d 气力%s" % [String(mv.get("name", mid)), ap_c, ("" if qi_c <= 0 else "  %d 真气" % qi_c)]
			btn.disabled = disabled_now
			btn.clip_contents = true
			var sock_n := CRPGWuxiaTheme.make_recessed_socket(
				Color(0.095, 0.18, 0.20, 0.96) if is_sel else Color(0.027, 0.055, 0.071, 0.96),
				Color(0.26, 0.72, 0.62, 0.85) if is_univ else Color(0.32, 0.45, 0.48, 0.92),
				is_sel
			)
			var sock_h := CRPGWuxiaTheme.make_recessed_socket(Color(0.08, 0.16, 0.19, 0.96), Color(0.86, 0.78, 0.56, 0.96), true)
			var sock_d := CRPGWuxiaTheme.make_recessed_socket(Color(0.02, 0.035, 0.045, 0.65), Color(0.18, 0.24, 0.26, 0.45), false)
			btn.add_theme_stylebox_override("normal", sock_n)
			btn.add_theme_stylebox_override("hover", sock_h)
			btn.add_theme_stylebox_override("pressed", sock_h)
			btn.add_theme_stylebox_override("focus", sock_h)
			btn.add_theme_stylebox_override("disabled", sock_d)

			# Bespoke 64x64 B2 Martial / Tactical Icon strictly bounded inside y=[16..54] (ZERO overlap with enlarged label strip!)
			var ic_tex := CRPGWuxiaTheme.load_b2_skill_icon(mid)
			if ic_tex != null:
				var ic_tr := TextureRect.new()
				ic_tr.texture = ic_tex
				ic_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ic_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				ic_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ic_tr.set_anchors_preset(Control.PRESET_TOP_LEFT)
				ic_tr.offset_left = 25
				ic_tr.offset_top = 16
				ic_tr.offset_right = 63
				ic_tr.offset_bottom = 54
				ic_tr.custom_minimum_size = Vector2(38, 38)
				if pol_ui:
					# Icon fills the slot; the name moves to the hover line above the bar.
					ic_tr.offset_left = 9
					ic_tr.offset_top = 7
					ic_tr.offset_right = 55
					ic_tr.offset_bottom = 53
					ic_tr.custom_minimum_size = Vector2(46, 46)
				if disabled_now:
					ic_tr.modulate = Color(0.55, 0.58, 0.60, 0.65)
				btn.add_child(ic_tr)

			var hk_lbl := Label.new()
			# Crisp B2 dark backing badges behind hotkey ("1..8") & AP cost ("1AP/2AP") matching design_B2_combat.png!
			var hk_bg := ColorRect.new()
			hk_bg.color = Color(0.0, 0.0, 0.0, 0.0) if pol_ui else Color(0.02, 0.04, 0.055, 0.88)
			hk_bg.position = Vector2(3, 3)
			hk_bg.size = Vector2(16, 15)
			hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(hk_bg)
			hk_lbl.text = HOTBAR_KEY_LABELS[col] if pol_ui else "%d" % (mid_idx + 1)
			hk_lbl.position = Vector2(3, 2)
			hk_lbl.size = Vector2(16, 16)
			hk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _font_body:
				hk_lbl.add_theme_font_override("font", _font_body)
			hk_lbl.add_theme_font_size_override("font_size", 16 if pol_ui else 11)
			if pol_ui:
				hk_lbl.size = Vector2(18, 20)
				hk_lbl.add_theme_constant_override("outline_size", 4)
				hk_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
			hk_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.54) if is_sel else Color(0.84, 0.93, 0.93))
			if pol_ui:
				hk_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.62) if is_sel else Color(0.80, 0.84, 0.80))
			btn.add_child(hk_lbl)

			var ap_bg := ColorRect.new()
			ap_bg.color = Color(0.0, 0.0, 0.0, 0.0) if pol_ui else Color(0.02, 0.04, 0.055, 0.88)
			ap_bg.position = Vector2(50, 3)
			ap_bg.size = Vector2(35, 15)
			ap_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(ap_bg)
			var ap_lbl := Label.new()
			ap_lbl.text = ("冷%d" % cd_rem) if cd_rem > 0 else ("%dAP" % ap_c)
			ap_lbl.position = Vector2(50, 2)
			ap_lbl.size = Vector2(34, 15)
			ap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _font_body:
				ap_lbl.add_theme_font_override("font", _font_body)
			ap_lbl.add_theme_font_size_override("font_size", 10)
			ap_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42) if cd_rem > 0 else (Color(1.0, 0.86, 0.46) if is_sel else Color(0.54, 0.94, 0.82)))
			if pol_ui:
				ap_lbl.text = ("冷%d" % cd_rem) if cd_rem > 0 else ("◆".repeat(ap_c) if ap_c > 0 else "免")
				ap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				ap_lbl.position = Vector2(44, 2)
				ap_lbl.size = Vector2(36, 15)
				ap_lbl.add_theme_font_size_override("font_size", 9 if cd_rem <= 0 and ap_c > 0 else 11)
				ap_lbl.add_theme_color_override("font_color", Color(0.92, 0.56, 0.42) if cd_rem > 0 else Color(0.40, 0.78, 0.66))
				ap_lbl.tooltip_text = "%d 点气力" % ap_c
			btn.add_child(ap_lbl)

			# Dedicated dark bottom label strip (y=56..94) with crisp 13px font + dark outline (ZERO CJK glyph mushing!)
			var lbl_strip := ColorRect.new()
			lbl_strip.color = Color(0.0, 0.0, 0.0, 0.0) if pol_ui else Color(0.016, 0.036, 0.048, 0.95)
			lbl_strip.position = Vector2(2, 56)
			lbl_strip.size = Vector2(84, 38)
			lbl_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(lbl_strip)

			var nm_lbl := Label.new()
			nm_lbl.text = String(mv.get("name", mid))
			nm_lbl.position = Vector2(1, 57)
			nm_lbl.size = Vector2(86, 20)
			nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _font_body:
				nm_lbl.add_theme_font_override("font", _font_body)
			nm_lbl.add_theme_font_size_override("font_size", 13)
			nm_lbl.add_theme_constant_override("outline_size", 3)
			nm_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.98))
			nm_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.66) if is_sel else Color(0.95, 0.98, 0.98))
			if pol_ui:
				nm_lbl.position = Vector2(0, 58)
				nm_lbl.size = Vector2(84, 20)
				nm_lbl.add_theme_constant_override("outline_size", 0)
				nm_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.68) if is_sel else Color(0.86, 0.87, 0.84))
			btn.add_child(nm_lbl)

			var sub_lbl := Label.new()
			sub_lbl.text = "已选定" if is_sel else (("冷却中" if cd_rem > 0 else ("通用" if is_univ else "武学")))
			sub_lbl.position = Vector2(2, 78)
			sub_lbl.size = Vector2(84, 14)
			sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _font_body:
				sub_lbl.add_theme_font_override("font", _font_body)
			sub_lbl.add_theme_font_size_override("font_size", 10)
			sub_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.52) if is_sel else Color(0.56, 0.72, 0.74))
			if pol_ui:
				sub_lbl.queue_free()
			else:
				btn.add_child(sub_lbl)

			if pol_ui:
				# Slot is icon-only: hide the name strip and the text cost; show cost as pips and cooldown as an overlay.
				lbl_strip.visible = false
				nm_lbl.visible = false
				ap_bg.visible = false
				hk_bg.visible = false
				ap_lbl.visible = cd_rem > 0
				if cd_rem > 0:
					var cd_shade := ColorRect.new()
					cd_shade.color = Color(0.0, 0.0, 0.0, 0.55)
					cd_shade.position = Vector2(3, 3)
					cd_shade.size = Vector2(58, 58)
					cd_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
					btn.add_child(cd_shade)
					ap_lbl.text = "%d" % cd_rem
					ap_lbl.position = Vector2(0, 18)
					ap_lbl.size = Vector2(64, 26)
					ap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					ap_lbl.add_theme_font_size_override("font_size", 20)
					ap_lbl.add_theme_color_override("font_color", Color(0.96, 0.78, 0.60))
					btn.move_child(ap_lbl, btn.get_child_count() - 1)
				else:
					var pip_n: int = clampi(ap_c, 0, 6)
					var pip_w: float = 5.0
					var pip_gap: float = 3.0
					var pips_total: float = float(pip_n) * pip_w + float(maxi(pip_n - 1, 0)) * pip_gap
					for pi in range(pip_n):
						var pip := ColorRect.new()
						pip.color = Color(0.40, 0.76, 0.64, 0.95) if not disabled_now else Color(0.30, 0.36, 0.34, 0.70)
						pip.size = Vector2(pip_w, 3.0)
						pip.position = Vector2(32.0 - pips_total * 0.5 + float(pi) * (pip_w + pip_gap), 56.0)
						pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
						btn.add_child(pip)
				hk_lbl.position = Vector2(4, 1)
				hk_lbl.size = Vector2(16, 20)
				hk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				hk_lbl.add_theme_font_size_override("font_size", 15)
				hk_lbl.add_theme_constant_override("outline_size", 3)
				hk_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))

			var cap_mid := mid
			var cap_ap := ap_c
			var cap_desc := String(mv.get("desc", ""))
			var cap_nm := String(mv.get("name", mid))
			btn.pressed.connect(func() -> void: _select_skill(cap_mid))
			btn.mouse_entered.connect(func() -> void:
				if not btn.disabled:
					_refresh_ap_orbs(cur.ap, cap_ap)
				if _battle_log_lbl != null:
					_battle_log_lbl.text = "【%s】%s" % [cap_nm, cap_desc]
					_battle_log_lbl.visible = true
			)
			btn.mouse_exited.connect(func() -> void:
				_refresh_ap_orbs(cur.ap, _preview_ap_spend)
				if _battle_log_lbl != null and _selected_move_id == "":
					_battle_log_lbl.visible = false
			)
			_skill_buttons_box.add_child(btn)

	# Keep top Examine Plate synchronized live whenever examined unit's HP/Poise/Status changes!
	if _examine_plate != null and _examine_plate.visible and _examined_unit != null:
		if is_instance_valid(_examined_unit) and bool(_examined_unit.alive):
			_update_examine_plate(_examined_unit)
		else:
			_examined_unit = null
			_examine_plate.visible = false

	# M4-A Fix #5 + M5.6 P0-10 + M6 P1-2: Arch- & Room-Conforming Tactical Range Ring (1-AP clean radius indoors/cellar so it NEVER fragments into stray floating arcs!)
	_range_ring.visible = cur.is_player and cur.alive and cur.ap > 0
	if _range_ring.visible:
		var is_tight_indoor: bool = (_active_encounter_id in ["inn_2f", "cellar"]) or (_active_cutaway_floor == -1) or (not _active_cutaway_id.is_empty())
		var r: float = clampf(float(cur.move_per_ap), 2.8, 3.45) if is_tight_indoor else minf(float(cur.move_per_ap) * float(cur.ap), 8.0)
		var ring_col := Color(0.54, 0.86, 0.76, 0.46)
		if _selected_move_id != "":
			var smv: Dictionary = moves_db.get(_selected_move_id, {})
			r = float(smv.get("range", 3.0))
			var stype := String(smv.get("type", "attack"))
			ring_col = Color(0.46, 0.90, 0.78, 0.54) if (stype == "ally" or stype == "leap") else Color(0.94, 0.76, 0.42, 0.58)
		if WuxiaChineseBuildingKit.ART_POLISH:
			# Pale ink instead of bright teal: parchment for movement, muted jade for ally/leap, dull vermilion for attacks.
			if _selected_move_id == "":
				ring_col = Color(0.90, 0.86, 0.76, 0.38)
			else:
				var stype_p := String((moves_db.get(_selected_move_id, {}) as Dictionary).get("type", "attack"))
				ring_col = Color(0.68, 0.80, 0.72, 0.44) if (stype_p == "ally" or stype_p == "leap") else Color(0.86, 0.58, 0.42, 0.50)
		r = maxf(1.8, r)
		_range_ring.position = cur.position + Vector3(0.0, 0.064 if is_tight_indoor else 0.018, 0.0)
		_range_ring.scale = Vector3(r, 1.0, r)
		if _range_ring_mat != null:
			_range_ring_mat.set_shader_parameter("main_color", ring_col)
			var use_clip := 0.0
			var clip_v := Vector4(-999.0, 999.0, -999.0, 999.0)
			var use_excl := 0.0
			var excl_v := Vector4(0.0, 0.0, 0.0, 0.0)
			if _active_encounter_id == "cellar" or _active_cutaway_floor == -1 or float(cur.position.y) < -1.4:
				use_clip = 1.0
				# Salt cellar central stone floor (strictly inside North/South vat aisles & East/West walls!)
				clip_v = Vector4(-41.2, -20.6, 21.4, 29.6)
			elif _active_encounter_id == "inn_2f" or (not _active_cutaway_id.is_empty()):
				var cb_r := _find_cutaway_building("inn_drunken_moon" if _active_encounter_id == "inn_2f" else _active_cutaway_id)
				if not cb_r.is_empty() and cb_r.has("local_inner_rect") and cb_r.has("root_xf"):
					var r_xf: Transform3D = cb_r["root_xf"] as Transform3D
					var lir: Rect2 = cb_r["local_inner_rect"] as Rect2
					var p_a: Vector3 = r_xf * Vector3(lir.position.x, 0.0, lir.position.y)
					var p_b: Vector3 = r_xf * Vector3(lir.end.x, 0.0, lir.position.y)
					var p_c: Vector3 = r_xf * Vector3(lir.position.x, 0.0, lir.end.y)
					var p_d: Vector3 = r_xf * Vector3(lir.end.x, 0.0, lir.end.y)
					var min_x: float = minf(minf(p_a.x, p_b.x), minf(p_c.x, p_d.x)) + 0.55
					var max_x: float = maxf(maxf(p_a.x, p_b.x), maxf(p_c.x, p_d.x)) - 0.55
					var min_z: float = minf(minf(p_a.z, p_b.z), minf(p_c.z, p_d.z)) + 0.55
					var max_z: float = maxf(maxf(p_a.z, p_b.z), maxf(p_c.z, p_d.z)) - 0.55
					use_clip = 1.0
					clip_v = Vector4(min_x, max_x, min_z, max_z)
				if _active_encounter_id == "inn_2f" or (_active_cutaway_id == "inn_drunken_moon" and _active_cutaway_floor == 2):
					# Exclude entire 2F stairwell void + carved dark-walnut guardrails + south/east landing edge cleanly!
					use_excl = 1.0
					excl_v = Vector4(-41.25, -36.15, -25.20, -16.25)
			_range_ring_mat.set_shader_parameter("use_clip_bounds", use_clip)
			_range_ring_mat.set_shader_parameter("clip_xz_bounds", clip_v)
			_range_ring_mat.set_shader_parameter("use_exclude_bounds", use_excl)
			_range_ring_mat.set_shader_parameter("exclude_xz_bounds", excl_v)
			var feet_arr: Array[Vector4] = []
			for u_ft in (_get_battle_enemies() + _party):
				if u_ft == null or not is_instance_valid(u_ft) or not bool(u_ft.alive) or u_ft == cur:
					continue
				if feet_arr.size() >= 12:
					break
				var up: Vector3 = u_ft.position as Vector3
				feet_arr.append(Vector4(up.x, up.y, up.z, 1.28 if not bool(u_ft.is_player) else 0.95))
			_range_ring_mat.set_shader_parameter("unit_count", feet_arr.size())
			while feet_arr.size() < 12:
				feet_arr.append(Vector4(-9999.0, -9999.0, -9999.0, 0.1))
			_range_ring_mat.set_shader_parameter("unit_feet", feet_arr)


func _resolve_unit_avatar_path(uid: String, prefer_bust: bool = false) -> String:
	for p: Dictionary in _data.get("party", []):
		if String(p["id"]) == uid:
			return String(p.get("portrait" if prefer_bust else "avatar", p.get("portrait", "")))
	if _companion_defs.has(uid):
		var cp: Dictionary = _companion_defs[uid] as Dictionary
		return String(cp.get("portrait" if prefer_bust else "avatar", cp.get("portrait", "")))
	var map_id := uid
	if uid.begins_with("guard_") or uid in ["inn2f_bodyguard", "cellar_alchemist", "yanyu_salt_enforcer", "watergate_guard"]:
		map_id = "salt_bandit"
	elif uid in ["inn2f_spy", "cellar_crossbow", "xueyi_blade", "yanyu_boat_archer"]:
		map_id = "spy_archer"
	elif uid == "watergate_alchemist":
		map_id = "qian_suanpan"
	elif uid == "cellar_overseer":
		map_id = "cellar_overseer"
	elif uid.ends_with("_npc"):
		map_id = uid.substr(0, uid.length() - 4)
	var cand := "res://assets/characters/portraits/%s_%s.png" % [map_id, "bust" if prefer_bust else "avatar"]
	if ResourceLoader.exists(cand):
		return cand
	var cand2 := "res://assets/characters/portraits/%s_bust.png" % map_id
	return cand2 if ResourceLoader.exists(cand2) else ""


func _select_skill(mid: String) -> void:
	if not _in_battle or _turn_order.is_empty() or _turn_idx >= _turn_order.size():
		return
	var cur = _turn_order[_turn_idx]
	if cur == null or not bool(cur.alive) or not cur.is_player or cur.is_moving_tactical():
		return
	var mv: Dictionary = _data["moves"].get(mid, {})
	if mv.is_empty():
		return
	var ap_c := int(mv.get("ap", 1))
	var qi_c := int(mv.get("qi", 0))
	var cd_rem: int = cur.get_cooldown(mid)
	if cd_rem > 0:
		if _sfx != null:
			_sfx.play("ui_cancel")
		_push_combat_log("【%s】冷却中（剩余 %d 回合）" % [String(mv.get("name", mid)), cd_rem])
		return
	if cur.ap < ap_c or cur.qi < qi_c:
		if _sfx != null:
			_sfx.play("ui_cancel")
		_push_combat_log("【%s】资源不足（需 %d AP / %d 真气）" % [String(mv.get("name", mid)), ap_c, qi_c])
		return
	if String(mv.get("type", "")) == "self_stance":
		_execute_skill(cur, mid, cur.position, cur)
		if mid == "parry_wait" and _in_battle:
			_end_active_turn()
		return
	_selected_move_id = mid if _selected_move_id != mid else ""
	_preview_ap_spend = ap_c if _selected_move_id != "" else 0
	if _sfx != null:
		_sfx.play("skill_select" if _selected_move_id != "" else "ui_cancel")
	if _dos2_tactics != null:
		_dos2_tactics.hide_all_previews()
	if _selected_move_id != "":
		_battle_log_lbl.text = "已选招式【%s】：%s（悬停看预测，左键自动近身释放，右键/ESC 取消）" % [String(mv.get("name", mid)), String(mv.get("desc", ""))]
	else:
		_battle_log_lbl.text = "已取消选招，左键点敌自动近身普攻，点地绕障走位。"
	_refresh_battle_ui()


func _execute_skill(caster, mid: String, target_pos: Vector3, target_unit = null) -> void:
	var mv: Dictionary = _data["moves"].get(mid, {})
	var ap_c := int(mv.get("ap", 1))
	var qi_c := int(mv.get("qi", 0))
	if caster.ap < ap_c or caster.qi < qi_c or caster.get_cooldown(mid) > 0:
		return
	# Dismiss turn banner immediately upon acting so it NEVER obstructs combat VFX or hit settlement!
	_hide_turn_banner()
	caster.ap -= ap_c
	caster.qi = clampi(caster.qi - qi_c + int(mv.get("qi_gain", 0)), 0, caster.max_qi)
	var cd_t := int(mv.get("cd", 0))
	if cd_t > 0:
		caster.set_cooldown(mid, cd_t)

	var mtype := String(mv.get("type", "attack"))
	var mname := String(mv.get("name", mid))
	caster.spawn_popup(mname, Color(0.98, 0.90, 0.62), 1.08, Vector3(0.0, 0.0, 0.35))

	if mtype == "self_stance":
		if _sfx != null:
			_sfx.play("qinggong" if bool(mv.get("grants_stealth", false)) else "heal_chime")
		var p_rest := int(mv.get("poise_restore", 0))
		if p_rest > 0:
			caster.poise = mini(caster.max_poise, caster.poise + p_rest)
			caster.broken_turns = 0
			caster.spawn_popup("蓄势 +%d势 +%d气" % [p_rest, int(mv.get("qi_gain", 0))], Color(0.46, 0.94, 0.86), 1.22)
		if bool(mv.get("grants_stealth", false)):
			if _stealth_sys != null:
				var space_s := get_world_3d().direct_space_state if get_world_3d() != null else null
				_stealth_sys.set_stealth(caster, true, _get_battle_enemies(), space_s)
				_sync_stealth_button_ui()
			caster.set_meta("combat_stealth_crit", true)
			caster.spawn_popup("迷烟遁影 · 1.4x!", Color(0.56, 0.94, 1.0), 1.32)
			_push_combat_log("%s施展【%s】隐入迷烟并回 %d 架势，下次出招必享 1.4x 暗影暴击！" % [caster.display_name, mname, p_rest])
		elif bool(mv.get("sets_counter", false)) or mid == "counter_stance":
			caster.counter_stance = true
			if mid == "parry_wait":
				caster.spawn_popup("存 %d AP 转守势!" % caster.ap, Color(0.62, 0.94, 0.98), 1.24)
				_push_combat_log("%s转入【待机守势】，保留 %d AP 结转下回合并戒备反击！" % [caster.display_name, caster.ap])
			else:
				caster.spawn_popup("留步反撩蓄势!", Color(0.62, 0.92, 0.98), 1.25)
				_push_combat_log("%s架剑进入【留步反撩】，敌近身将触发反击！" % caster.display_name)
		elif p_rest > 0:
			_push_combat_log("%s施展【%s】，回复 %d 真气与 %d 护体架势。" % [caster.display_name, mname, int(mv.get("qi_gain", 0)), p_rest])
		caster.play_attack_lunge(caster.position + caster._facing_world * 1.5, false)
		if _combat_vfx != null:
			_combat_vfx.play_stance_aura_burst(caster.position, Color(0.32, 0.96, 0.90))
		caster.refresh_status_label()
	elif mtype == "leap":
		if _sfx != null:
			_sfx.play("qinggong")
		if _combat_vfx != null:
			_combat_vfx.play_qinggong_trail(caster.position, target_pos)
		caster.launch_arc(target_pos, 2.6, 0.38)
		if bool(mv.get("grants_stealth", false)):
			if _stealth_sys != null:
				var space_lp := get_world_3d().direct_space_state if get_world_3d() != null else null
				_stealth_sys.set_stealth(caster, true, _get_battle_enemies(), space_lp)
				_sync_stealth_button_ui()
			caster.set_meta("combat_stealth_crit", true)
			caster.spawn_popup("鬼步隐匿 · 1.4x!", Color(0.84, 0.46, 0.98), 1.28)
			_push_combat_log("%s施展【%s】轻功瞬跃绕背并落点隐匿（下次攻击享 1.4x 暗影暴击）！" % [caster.display_name, mname])
		else:
			_push_combat_log("%s施展【%s】轻功瞬跃高台（无视阻挡与借机反击）！" % [caster.display_name, mname])
	elif mtype == "ally":
		if _sfx != null:
			_sfx.play("heal_chime")
		var ally_t = target_unit if target_unit != null else caster
		caster.play_attack_lunge(ally_t.position, false)
		if _combat_vfx != null and ally_t != caster:
			_combat_vfx.play_projectile_arc(caster.position, ally_t.position, "silver_needle_ap")
		var heal_v := int(mv.get("heal", 30))
		var grant_ap := int(mv.get("grant_ap", 0))
		ally_t.heal(heal_v)
		if grant_ap > 0:
			ally_t.ap = mini(ally_t.max_ap, ally_t.ap + grant_ap)
			ally_t.spawn_popup("+%d AP!" % grant_ap, Color(0.45, 0.95, 0.85), 1.2)
		_push_combat_log("%s对%s施展【%s】，疗伤 +%d%s！" % [caster.display_name, ally_t.display_name, mname, heal_v, ("、赐予 +%d AP" % grant_ap) if grant_ap > 0 else ""])
	elif mtype == "area":
		var surf := String(mv.get("surface", ""))
		if _sfx != null:
			_sfx.play("jar_shatter" if surf == "alcohol" else "qinggong")
		var sr := float(mv.get("surface_radius", 2.5))
		if String(caster.passive_id) == "herb_alchemy":
			sr *= 1.25
		caster.play_attack_lunge(target_pos, true)
		if _combat_vfx != null:
			_combat_vfx.play_projectile_arc(caster.position, target_pos, mid)
		_surface_grid.check_and_shatter_jars(target_pos, sr)
		if surf != "":
			_surface_grid.add_surface(surf, target_pos, sr, 4)
		var area_base := int(mv.get("dmg", 10))
		var area_eq := 0
		if area_base > 0:
			if _items_db != null:
				area_eq = _items_db.get_equip_dmg_bonus(caster)
			elif caster.has_meta("equip_dmg_bonus"):
				area_eq = int(caster.get_meta("equip_dmg_bonus"))
		var area_mult := 1.0
		var area_stealth_crit: bool = area_base > 0 and bool(caster.has_meta("combat_stealth_crit")) and bool(caster.get_meta("combat_stealth_crit"))
		if area_stealth_crit:
			area_mult *= 1.40
			caster.set_meta("combat_stealth_crit", false)
			if _stealth_sys != null:
				_stealth_sys.set_stealth(caster, false)
				_sync_stealth_button_ui()
			caster.spawn_popup("暗影伏击 1.4x!", Color(1.0, 0.86, 0.36), 1.32)
		if area_base > 0 and String(caster.passive_id) == "thousand_tricks" and (bool(mv.get("ranged", false)) or area_stealth_crit):
			area_mult *= 1.25
			caster.spawn_popup("千机巧手 1.25x!", Color(0.98, 0.86, 0.44), 1.22)
		var area_dmg := maxi(1, int(round(float(area_base + area_eq) * area_mult))) if area_base > 0 else 0
		var hit_cnt := 0
		for e in _get_battle_enemies():
			if e.alive and Vector2(e.position.x - target_pos.x, e.position.z - target_pos.z).length() <= sr + 0.55:
				var a_res: Dictionary = e.apply_damage(area_dmg, int(mv.get("poise_dmg", 8)))
				e.play_hit_recoil(target_pos, bool(a_res["broke"]))
				hit_cnt += 1
		_push_combat_log("%s施展【%s】铺设范围 %.1fm 地表（波及 %d 敌）！" % [caster.display_name, mname, sr, hit_cnt])
		if hit_cnt > 0 and String(caster.passive_id) == "thousand_tricks" and not caster.passive_used_this_turn:
			caster.passive_used_this_turn = true
			caster.ap = mini(caster.max_ap, caster.ap + 1)
			if _items_db != null:
				_items_db.silver += 8
			caster.spawn_popup("千机摸银 +8两 +1AP!", Color(0.98, 0.86, 0.42), 1.26)
			_push_combat_log("花三爷触发【千机巧手】：顺手摸得 8 两碎银并返还 1 AP！")
	elif mtype == "attack":
		var hit_pos: Vector3 = target_unit.position if target_unit != null else target_pos
		var elem := String(mv.get("element", ""))
		var slash_col := Color(1.0, 0.48, 0.16) if elem == "fire" else (Color(0.56, 0.94, 1.0) if elem == "ice" else (Color(0.46, 0.96, 0.84) if elem == "wind" else Color(0.98, 0.90, 0.68)))
		var is_palm := (mid == "bengshan_palm" or mid == "willow_gust")
		var is_heavy_skill := (mid in ["bengshan_palm", "hanya_execute", "yang_flame_sword", "yin_throat_execute"])

		caster.play_attack_lunge(hit_pos, is_palm)
		if _sfx != null:
			if is_palm:
				_sfx.play("palm_hit")
			elif mid == "hanya_execute" or mid == "yin_throat_execute":
				_sfx.play("heavy_execute")
			elif mid == "ice_needle" or mid == "fan_dart" or mid == "iron_fan_break" or mid == "yin_cold_venom_dagger":
				_sfx.play("ice_needle")
			elif mid == "yang_flame_sword":
				_sfx.play("fire_burst")
			else:
				_sfx.play("blade_slash")
		if _combat_vfx != null:
			if mid == "bengshan_palm":
				_combat_vfx.play_palm_shockwave(caster.position, hit_pos, Color(1.0, 0.80, 0.30))
				_trigger_hit_feedback(0.32, true)
			elif mid == "willow_gust":
				_combat_vfx.play_palm_shockwave(caster.position, hit_pos, Color(0.44, 0.96, 0.82))
				_trigger_hit_feedback(0.24, true)
			elif mid == "hanya_execute" or mid == "yin_throat_execute":
				_combat_vfx.play_execute_cross(hit_pos)
				_trigger_hit_feedback(0.38, true)
			elif mid == "fan_dart" or mid == "iron_fan_break" or mid == "yin_cold_venom_dagger":
				_combat_vfx.play_fan_dart_barrage(caster.position, hit_pos, mid == "iron_fan_break")
				_trigger_hit_feedback(0.24 if mid == "iron_fan_break" else 0.20, true)
			elif mid == "ice_needle":
				_combat_vfx.play_projectile_arc(caster.position, hit_pos, "ice_needle")
				_trigger_hit_feedback(0.18, true)
			elif mid == "yang_flame_sword":
				_combat_vfx.play_projectile_arc(caster.position, hit_pos, "yang_flame_sword")
				_trigger_hit_feedback(0.26, true)
			elif mid == "yin_shadow_slash":
				_combat_vfx.play_slash_arc(caster.position, hit_pos, "blade", Color(0.86, 0.36, 0.98))
				_combat_vfx.play_slash_arc(caster.position, hit_pos + Vector3(0.0, 0.18, 0.0), "counter", Color(0.96, 0.28, 0.36))
				_trigger_hit_feedback(0.24, true)
			elif mid == "wind_thrust":
				_combat_vfx.play_slash_arc(caster.position, hit_pos, "wind_thrust", Color(0.50, 0.94, 1.0))
				_trigger_hit_feedback(0.22, true)
			else:
				_combat_vfx.play_slash_arc(caster.position, hit_pos, "blade", slash_col)
				_trigger_hit_feedback(0.22, true)
		else:
			caster.spawn_slash_vfx(hit_pos, slash_col)

		var high_ground: bool = (float(caster.position.y) - hit_pos.y) >= 0.55
		var flanked := false
		if target_unit != null:
			for ally_f in _party:
				if ally_f != caster and ally_f.alive and Vector2(ally_f.position.x - target_unit.position.x, ally_f.position.z - target_unit.position.z).length() <= 2.8:
					flanked = true
					break
		var bonus_mult := (1.20 if high_ground else 1.0) * (1.15 if flanked else 1.0)
		var was_stealth_crit: bool = bool(caster.has_meta("combat_stealth_crit")) and bool(caster.get_meta("combat_stealth_crit"))
		if was_stealth_crit:
			bonus_mult *= 1.40
			caster.set_meta("combat_stealth_crit", false)
			if _stealth_sys != null:
				_stealth_sys.set_stealth(caster, false)
				_sync_stealth_button_ui()
			caster.spawn_popup("暗影伏击 1.4x!", Color(1.0, 0.86, 0.36), 1.24, Vector3(0.0, 0.0, 0.35))
		var tricks_boosted := false
		if String(caster.passive_id) == "thousand_tricks" and (bool(mv.get("ranged", false)) or was_stealth_crit):
			bonus_mult *= 1.25
			tricks_boosted = true
		if String(caster.passive_id) == "snow_blade" and (high_ground or flanked):
			bonus_mult *= 1.30
			caster.spawn_popup("听雪必暴!", Color(0.62, 0.96, 1.0), 1.20, Vector3(0.0, 0.0, 0.35))
		if String(caster.passive_id) == "coroner_eye" and target_unit != null and target_unit.broken_turns > 0:
			bonus_mult *= 1.20
			caster.spawn_popup("验骨拆招!", Color(1.0, 0.86, 0.42), 1.20, Vector3(0.0, 0.0, 0.35))
		if String(caster.passive_id) == "shadow_chase" and target_unit != null:
			var sc_broken: bool = int(target_unit.broken_turns) > 0
			var sc_behind: bool = (_stealth_sys != null and _stealth_sys.is_behind_target(caster.position, target_unit))
			if sc_broken or sc_behind:
				bonus_mult *= 1.25
				caster.qi = mini(int(caster.max_qi), int(caster.qi) + 10)
				caster.spawn_popup("影刃追魂 1.25x +10气!", Color(0.86, 0.44, 0.98), 1.22, Vector3(0.0, 0.0, 0.35))

		var base_skill_dmg := int(mv.get("dmg", 20))
		var equip_bonus := 0
		if base_skill_dmg > 0:
			if _items_db != null:
				equip_bonus = _items_db.get_equip_dmg_bonus(caster)
			elif caster.has_meta("equip_dmg_bonus"):
				equip_bonus = int(caster.get_meta("equip_dmg_bonus"))
		var raw_dmg := maxi(1, base_skill_dmg + equip_bonus) if base_skill_dmg > 0 else 0
		var dmg := int(round(float(raw_dmg) * bonus_mult))
		var pdmg := int(round(float(mv.get("poise_dmg", 15)) * (1.20 if high_ground else 1.0)))

		# Cache pre-cast water-surface occupancy BEFORE add_surface("ice") overwrites "water" -> "ice"!
		var target_was_on_water: bool = (target_unit != null and _surface_grid != null and String(_surface_grid.get_surface_at(target_unit.position)) == "water")
		_surface_grid.check_and_shatter_jars(hit_pos, 1.4)
		var surf_r := float(mv.get("surface_radius", 2.0))
		if String(caster.passive_id) == "herb_alchemy":
			surf_r *= 1.25
		if String(mv.get("surface", "")) != "":
			_surface_grid.add_surface(String(mv["surface"]), hit_pos, surf_r, 3)
		if elem == "wind":
			_surface_grid.add_surface("wind", caster.position, 4.5, 1)

		if target_unit != null and target_unit.alive:
			if elem == "ice" and (target_unit.wet_turns > 0 or _surface_grid.is_in_creek(target_unit.position) or target_was_on_water):
				pdmg += target_unit.max_poise
				target_unit.spawn_popup("湿身凝冰滑倒!", Color(0.62, 0.92, 1.0), 1.38)
			var res: Dictionary = target_unit.apply_damage(dmg, pdmg, mv.has("execute_mult"), float(mv.get("execute_mult", 1.5)))
			var broke_now: bool = bool(res["broke"])
			target_unit.play_hit_recoil(caster.position, is_heavy_skill or broke_now)
			if _combat_vfx != null:
				_combat_vfx.play_hit_burst(hit_pos + Vector3(0.0, 1.05, 0.0), slash_col, broke_now, is_heavy_skill)
			if broke_now:
				if _sfx != null:
					_sfx.play("poise_break")
				_trigger_hit_feedback(0.36, true)
				if String(caster.passive_id) == "coroner_eye" and not caster.passive_used_this_turn:
					caster.passive_used_this_turn = true
					caster.ap = mini(caster.max_ap, caster.ap + 1)
					caster.spawn_popup("验骨破势 +1 AP!", Color(0.48, 0.98, 0.78), 1.26)
			_push_combat_log("%s以【%s】命中%s，造成 %d 伤害%s！" % [caster.display_name, mname, target_unit.display_name, int(res["hp_loss"]), "并击破架势" if broke_now else ""])
			var kill_ap_ref: int = int(mv.get("kill_ap_refund", 0))
			if kill_ap_ref > 0 and bool(res["killed"]):
				caster.ap = mini(int(caster.max_ap), int(caster.ap) + kill_ap_ref)
				var kill_pop := ("封喉斩杀 +%d AP!" % kill_ap_ref) if mid == "yin_throat_execute" else ("斩杀回 %d AP!" % kill_ap_ref)
				var kill_col := Color(0.98, 0.72, 0.38) if mid == "yin_throat_execute" else Color(0.42, 0.96, 0.72)
				caster.spawn_popup(kill_pop, kill_col, 1.28, Vector3(0.0, 0.14, 0.0))
				_push_combat_log("%s以【%s】斩杀伏诛，立刻返还 %d AP！" % [caster.display_name, mname, kill_ap_ref])
			if String(caster.passive_id) == "thousand_tricks" and not caster.passive_used_this_turn:
				caster.passive_used_this_turn = true
				caster.ap = mini(caster.max_ap, caster.ap + 1)
				if _items_db != null:
					_items_db.silver += 8
				var tk_txt := "千机巧手 1.25x · +8两 +1AP!" if tricks_boosted else "千机摸银 +8两 +1AP!"
				caster.spawn_popup(tk_txt, Color(0.98, 0.86, 0.42), 1.04, Vector3(0.0, 0.18, 0.0))
				_push_combat_log("花三爷触发【千机巧手】：顺手摸得 8 两碎银并返还 1 AP！")
			elif tricks_boosted:
				caster.spawn_popup("千机巧手 1.25x!", Color(0.98, 0.86, 0.44), 1.04, Vector3(0.0, 0.18, 0.0))
			if _examine_plate != null and _examine_plate.visible and (_examined_unit == target_unit or _examined_unit == null):
				_update_examine_plate(target_unit)

			# M5.5 BUG-5 + M5.6 P0-2: Trigger enemy counter_stance on melee hit ONLY if target survives AND is NOT poise-broken!
			var is_melee_attack := float(mv.get("range", 2.6)) <= 3.5
			if is_melee_attack and target_unit.alive and bool(target_unit.counter_stance) and int(target_unit.broken_turns) <= 0 and caster.alive:
				target_unit.counter_stance = false
				target_unit.play_attack_lunge(caster.position, false)
				if _sfx != null:
					_sfx.play("blade_slash")
				if _combat_vfx != null:
					_combat_vfx.play_slash_arc(target_unit.position, caster.position, "blade", Color(1.0, 0.44, 0.20))
				target_unit.spawn_popup("霸体反劈!", Color(1.0, 0.58, 0.24), 1.42)
				var ctr_raw := maxi(1, int(round(float(target_unit.base_dmg) * 0.75)))
				var ctr_res: Dictionary = caster.apply_damage(ctr_raw, 12)
				caster.play_hit_recoil(target_unit.position, bool(ctr_res["broke"]))
				if _combat_vfx != null:
					_combat_vfx.play_hit_burst(caster.position + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.44, 0.20), bool(ctr_res["broke"]), false)
				if bool(ctr_res["broke"]) and _sfx != null:
					_sfx.play("poise_break")
				_trigger_hit_feedback(0.24, true)
				target_unit.refresh_status_label()
				_push_combat_log("%s触发【霸体反劈】反击%s，造成 %d 伤害！" % [target_unit.display_name, caster.display_name, int(ctr_res["hp_loss"])])

			# Knockback + Creek Splash / Wall Crash (DOS2 physics bonus!)
			var kb := float(mv.get("knockback", 0.0))
			if kb > 0.1 and target_unit.alive:
				var dir: Vector3 = target_unit.position - caster.position
				dir.y = 0.0
				if dir.length() < 0.05:
					dir = Vector3(0.0, 0.0, 1.0)
				var dir_n := dir.normalized()
				var dest: Vector3 = target_unit.position + dir_n * kb
				# Raycast horizontal wall crash check!
				var wall_hit := false
				if get_world_3d() != null:
					var wq := PhysicsRayQueryParameters3D.create(target_unit.position + Vector3(0.0, 0.95, 0.0), dest + Vector3(0.0, 0.95, 0.0), 1)
					var whit := get_world_3d().direct_space_state.intersect_ray(wq)
					if not whit.is_empty():
						var wp: Vector3 = whit["position"] as Vector3
						dest = wp - dir_n * 0.45
						wall_hit = true
				if wall_hit:
					dest.y = _sample_walkable_y(dest, target_unit.position.y)
					target_unit.launch_arc(dest, 0.55, 0.26)
					target_unit.apply_damage(12, 18)
					target_unit.spawn_popup("撞墙震伤!", Color(1.0, 0.66, 0.24), 1.34)
					_push_combat_log("%s被震撞障碍物，额外受到 12 撞击伤与 18 破势！" % target_unit.display_name)
				elif _surface_grid.is_in_creek(dest):
					dest.y = -0.52
					target_unit.launch_arc(dest, 1.85, 0.42)
					target_unit.wet_turns = 3
					target_unit.apply_damage(18, 22)
					_surface_grid.spawn_water_ripple(dest)
					target_unit.spawn_popup("坠水湿身!", Color(0.45, 0.90, 1.0), 1.38)
					_push_combat_log("%s一记【%s】将%s震落翡翠清溪！触发坠伤与【湿身】！" % [caster.display_name, mname, target_unit.display_name])
				else:
					dest.y = _sample_walkable_y(dest, dest.y)
					target_unit.launch_arc(dest, 0.8, 0.30)
					_surface_grid.check_and_shatter_jars(dest, 1.2)

	_selected_move_id = ""
	_preview_ap_spend = 0
	if _dos2_tactics != null:
		_dos2_tactics.hide_all_previews()
	if _combat_vfx != null:
		_combat_vfx.hide_knockback_arc()
	_preview_lbl.visible = false
	if _cursor_pill != null:
		_cursor_pill.visible = false
	_spawn_corpse_loots_for_dead_enemies()
	_check_battle_end()
	# M5.6 P0-2: If enemy counter-cleave killed the active caster, immediately advance turn instead of letting a dead invisible hero act!
	if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size():
		var act_u = _turn_order[_turn_idx]
		if act_u == null or not bool(act_u.alive):
			_end_active_turn()
			return
	_refresh_battle_ui()


func _sample_walkable_y(pos: Vector3, fallback_y: float) -> float:
	var w3d := get_world_3d()
	if w3d == null:
		return fallback_y
	# Floor-aware local height window (fallback_y + 1.65 down to fallback_y - 2.4): NEVER hits cellar ceiling or 2F deck overhead!
	var exclude_rids: Array[RID] = []
	for _attempt in range(4):
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(pos.x, fallback_y + 1.65, pos.z),
			Vector3(pos.x, fallback_y - 2.40, pos.z),
			1
		)
		q.exclude = exclude_rids
		var hit := w3d.direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		var hit_y: float = float((hit["position"] as Vector3).y)
		var hit_n: Vector3 = hit.get("normal", Vector3.UP) as Vector3
		if hit_n.y >= 0.45 and hit_y <= fallback_y + 1.55 and absf(hit_y - fallback_y) <= 2.2:
			return hit_y + 0.04
		var rid_v: Variant = hit.get("rid", null)
		if rid_v is RID:
			exclude_rids.append(rid_v as RID)
		else:
			break
	return fallback_y


func _run_enemy_ai(enemy) -> void:
	if _battle_busy or not _in_battle or enemy == null or not enemy.alive:
		return
	_battle_busy = true
	var buildings: Array = _chunk_mgr.all_cutaway_buildings if _chunk_mgr != null else []
	var res: Dictionary = await WuxiaEnemyAIScript.run_enemy_turn(
		self,
		enemy,
		_party,
		_get_battle_enemies(),
		_data,
		_dos2_tactics,
		_surface_grid,
		_combat_vfx,
		_sfx,
		_cam,
		buildings,
		(not _active_cutaway_id.is_empty()) or (_active_encounter_id in ["inn_2f", "cellar", "yanyu_boat_ambush", "yanyu_watergate"]),
		_capture_mode
	)
	_last_enemy_ai_results.append(res)
	_spawn_corpse_loots_for_dead_enemies()
	_battle_busy = false
	_check_battle_end()
	if _in_battle:
		_end_active_turn()


func _trigger_battle_round_events(round_num: int) -> bool:
	if not _in_battle or _active_encounter_id.is_empty():
		return false
	var evs_v = _encounter_round_events.get(_active_encounter_id, null)
	if not (evs_v is Array):
		return false
	var opened_dialogue := false
	for ev_v in (evs_v as Array):
		if not (ev_v is Dictionary):
			continue
		var ev: Dictionary = ev_v as Dictionary
		if int(ev.get("round", -1)) != round_num:
			continue
		var once_key := String(ev.get("once_key", "%s_r%d" % [_active_encounter_id, round_num]))
		if bool(_fired_battle_round_events.get(once_key, false)):
			continue
		_fired_battle_round_events[once_key] = true
		var count_kill := bool(ev.get("count_as_player_kill", false))
		var rem_v = ev.get("remove_enemies", [])
		if rem_v is Array:
			for rem_id_v in (rem_v as Array):
				var rem_id := String(rem_id_v)
				if rem_id.is_empty():
					continue
				var eu = _find_unit_by_id(_active_battle_enemies, rem_id)
				if eu == null:
					eu = _find_unit_by_id(_enemies, rem_id)
				if eu != null and is_instance_valid(eu):
					eu.alive = false
					eu.hp = 0
					eu.visible = false
					eu.set_meta("scripted_removed", not count_kill)
					if not count_kill:
						eu.set_meta("corpse_loot_spawned", true)
					_destroy_unit_combat_widgets(rem_id)
					var ti := _turn_order.find(eu)
					if ti >= 0:
						_turn_order.remove_at(ti)
						if ti < _turn_idx:
							_turn_idx = maxi(0, _turn_idx - 1)
						elif _turn_idx >= _turn_order.size():
							_turn_idx = 0
		var sfl_v = ev.get("set_flags", [])
		if sfl_v is Array:
			for sf_v in (sfl_v as Array):
				var sfs := String(sf_v)
				if not sfs.is_empty():
					_flags[sfs] = true
		var end_enc_now := bool(ev.get("end_encounter", false))
		var dlg_id := String(ev.get("dialogue_id", ""))
		if end_enc_now:
			_exit_battle_clean("")
			_sync_quests_and_hud()
			if not dlg_id.is_empty() and _data.get("dialogues", {}).has(dlg_id):
				_open_crpg_dialogue(dlg_id)
			opened_dialogue = true
			break
		if not dlg_id.is_empty() and _data.get("dialogues", {}).has(dlg_id):
			_open_crpg_dialogue(dlg_id)
			opened_dialogue = true
			break
	return opened_dialogue


func _end_active_turn() -> void:
	if not _in_battle or _battle_busy:
		return
	if _turn_order.is_empty():
		return
	_pending_skill_approach.clear()
	if _sfx != null and not _capture_mode:
		_sfx.play("ui_click")
	var tries := 0
	while tries < _turn_order.size() + 2:
		_turn_idx = (_turn_idx + 1) % _turn_order.size()
		if _turn_idx == 0:
			_battle_round += 1
			_surface_grid.advance_round()
			if _trigger_battle_round_events(_battle_round):
				if _in_battle:
					_pending_battle_turn_after_dialogue = true
				return
			if _turn_order.is_empty():
				break
		if _turn_order[_turn_idx].alive:
			_start_unit_turn(_turn_order[_turn_idx])
			return
		tries += 1
	_check_battle_end()


func _is_defeat_overlay_open() -> bool:
	return _defeat_overlay != null and _defeat_overlay.visible


func _mark_ch1_boss_npc_defeated(npc_uid: String) -> void:
	if npc_uid.is_empty():
		return
	_flags["npc_dead_%s" % npc_uid] = true
	var shell = _find_unit_by_id(_town_npcs, npc_uid)
	if shell == null:
		shell = _find_unit_by_id(_enemies, npc_uid)
	if shell != null and is_instance_valid(shell):
		shell.alive = false
		shell.hp = 0
		shell.visible = false
		shell.set_physics_process(false)
		shell.set_meta("corpse_loot_spawned", true)


func _check_battle_end() -> void:
	_spawn_corpse_loots_for_dead_enemies()
	if not _in_battle:
		return
	var party_alive := 0
	for p in _party:
		if p != null and is_instance_valid(p) and bool(p.alive):
			party_alive += 1
	if party_alive == 0:
		_handle_party_defeat()
		return
	var enemies_alive := 0
	for e in _get_battle_enemies():
		if e != null and is_instance_valid(e) and bool(e.alive):
			enemies_alive += 1
	if enemies_alive == 0:
		var enc_done := _active_encounter_id
		var banner := "青溪桥大捷!"
		for e_chk in _enemies:
			if e_chk != null and is_instance_valid(e_chk) and not bool(e_chk.alive):
				var cid := String(e_chk.unit_id)
				if cid == "boss_cao":
					_flags["bridge_battle_won"] = true
				elif cid == "qian_suanpan":
					_flags["inn_battle_won"] = true
				elif cid == "cellar_overseer":
					_flags["cellar_battle_won"] = true
				elif cid == "liqi_assassin":
					_flags["enc_win_yanyu_boat"] = true
					_flags["yanyu_boat_battle_won"] = true
				elif cid == "yan_tieyi":
					_flags["enc_win_yanyu_watergate"] = true
					_flags["yanyu_watergate_battle_won"] = true
		if enc_done == "inn_2f":
			_flags["inn_battle_won"] = true
			banner = "醉月东厢大捷!"
		elif enc_done == "cellar":
			_flags["cellar_battle_won"] = true
			banner = "地下盐窖大捷!"
		elif enc_done == "yanyu_boat_ambush":
			_flags["enc_win_yanyu_boat"] = true
			_flags["yanyu_boat_battle_won"] = true
			_mark_ch1_boss_npc_defeated("liqi_assassin_npc")
			banner = "听月画舫大捷!"
		elif enc_done == "yanyu_watergate":
			_flags["enc_win_yanyu_watergate"] = true
			_flags["yanyu_watergate_battle_won"] = true
			_mark_ch1_boss_npc_defeated("yan_tieyi_npc")
			banner = "九渡总闸大捷!"
		elif enc_done == "provoked":
			banner = "强袭大捷!"
		if not enc_done.is_empty() and enc_done != "provoked":
			_flags["enc_win_%s" % enc_done] = true
		_exit_battle_clean(banner)
		_sync_quests_and_hud()
		trigger_autosave(banner)
		if not enc_done.is_empty() and _encounter_victory_actions.has(enc_done):
			var v_act := String(_encounter_victory_actions[enc_done])
			if not v_act.is_empty():
				_on_dialogue_action(v_act, "")
		if not enc_done.is_empty() and _encounter_victory_dialogue.has(enc_done):
			var v_dlg := String(_encounter_victory_dialogue[enc_done])
			if not v_dlg.is_empty() and _data.get("dialogues", {}).has(v_dlg):
				_open_crpg_dialogue(v_dlg)


func _destroy_unit_combat_widgets(uid: String) -> void:
	if uid.is_empty():
		return
	if _unit_bar_widgets.has(uid):
		var wd = _unit_bar_widgets[uid]
		if wd is Dictionary and wd.has("root"):
			var r_nd = wd["root"]
			if r_nd != null and is_instance_valid(r_nd):
				(r_nd as Node).queue_free()
		_unit_bar_widgets.erase(uid)
	if _offscreen_pointers.has(uid):
		var ptr_nd = _offscreen_pointers[uid]
		if ptr_nd != null and is_instance_valid(ptr_nd):
			(ptr_nd as Node).queue_free()
		_offscreen_pointers.erase(uid)


func _hide_all_unit_combat_widgets() -> void:
	for wid in _unit_bar_widgets.keys():
		var wd = _unit_bar_widgets[wid]
		if wd is Dictionary and wd.has("root"):
			var r_nd = wd["root"]
			if r_nd != null and is_instance_valid(r_nd):
				(r_nd as Control).visible = false
	for pid in _offscreen_pointers.keys():
		var ptr_nd = _offscreen_pointers[pid]
		if ptr_nd != null and is_instance_valid(ptr_nd):
			(ptr_nd as Control).visible = false


func _reclaim_dynamic_unit(du) -> void:
	if du == null:
		return
	var uid := String(du.unit_id) if is_instance_valid(du) else ""
	_dynamic_encounter_units.erase(du)
	_enemies.erase(du)
	_active_battle_enemies.erase(du)
	_provoked_npcs.erase(du)
	_active_provoked_participants.erase(du)
	_last_defeat_provoked_participants.erase(du)
	for bid_rm in ["inn_drunken_moon", "apothecary_cellar", "yanyu_flower_boat", "yanyu_watergate_hall"]:
		var cb_rm := _find_cutaway_building(bid_rm)
		if not cb_rm.is_empty():
			var fn_rm: Array = cb_rm.get("floor_npcs", []) as Array
			for fi in range(fn_rm.size() - 1, -1, -1):
				if fn_rm[fi] is Dictionary and (fn_rm[fi] as Dictionary).get("node", null) == du:
					fn_rm.remove_at(fi)
	if not uid.is_empty():
		_destroy_unit_combat_widgets(uid)
	if is_instance_valid(du):
		if du.get_parent() != null:
			du.get_parent().remove_child(du)
		du.queue_free()


func _handle_party_defeat() -> void:
	_defeat_triggered = true
	_last_defeat_encounter_id = _active_encounter_id
	_last_defeat_provoked_participants = _active_provoked_participants.duplicate()
	_exit_battle_clean("")
	if _sfx != null and not _capture_mode:
		_sfx.play("poise_break")
	if _defeat_overlay != null:
		_defeat_overlay.visible = true
		if _ui_layer != null:
			_ui_layer.move_child(_defeat_overlay, _ui_layer.get_child_count() - 1)


func _recover_from_defeat() -> void:
	_defeat_triggered = false
	if _defeat_overlay != null:
		_defeat_overlay.visible = false
	var enc_rst := _last_defeat_encounter_id if not _last_defeat_encounter_id.is_empty() else _active_encounter_id
	var def_prov_list: Array = _last_defeat_provoked_participants.duplicate() if not _last_defeat_provoked_participants.is_empty() else _active_provoked_participants.duplicate()
	_last_defeat_encounter_id = ""
	_last_defeat_provoked_participants.clear()
	_active_provoked_participants.clear()
	var reset_e_ids: Array = []
	# M5.6 P1-4 & M6 P1-2: Revert provoked town NPCs ONLY when recovering from a provoked wipe (or generic test reset enc_rst=="").
	# NEVER whitewash unrelated provoked NPCs (e.g. provoked unrecruited Huasanye) when wiping in bridge / inn_2f / cellar!
	if enc_rst in ["", "provoked"]:
		var prov_targets: Array = def_prov_list if (enc_rst == "provoked" and not def_prov_list.is_empty()) else _provoked_npcs.duplicate()
		for pn in prov_targets:
			if pn != null and is_instance_valid(pn):
				var p_uid := String(pn.unit_id)
				if enc_rst == "" and bool(_flags.get("npc_dead_%s" % p_uid, false)) and not (pn in def_prov_list):
					continue
				_flags.erase("npc_dead_%s" % p_uid)
				_flags.erase("npc_hostile_%s" % p_uid)
				_flags.erase("_enc_payoff_open_provoked_%s" % p_uid)
				_flags.erase("_enc_payoff_clue_poison_provoked_%s" % p_uid)
				if not (p_uid in reset_e_ids):
					reset_e_ids.append(p_uid)
				pn.is_npc = true
				pn.alive = true
				pn.visible = true
				pn.set_physics_process(true)
				pn.hp = pn.max_hp
				pn.poise = pn.max_poise
				pn.broken_turns = 0
				pn.burning_turns = 0
				pn.poison_turns = 0
				pn.wet_turns = 0
				pn.counter_stance = false
				pn.stunned_ap_penalty = 0
				pn.free_move_m = 0.0
				pn.skill_cooldowns.clear()
				if pn.has_meta("corpse_loot_spawned"):
					pn.remove_meta("corpse_loot_spawned")
				if _enemy_initial_states.has(p_uid):
					var pst0: Dictionary = _enemy_initial_states[p_uid] as Dictionary
					pn.position = pst0["pos"] as Vector3
					pn.set_facing_dir(pst0["facing"] as Vector3)
				if pn in _enemies:
					_enemies.erase(pn)
				if pn in _provoked_npcs:
					_provoked_npcs.erase(pn)
				if not (pn in _town_npcs):
					_town_npcs.append(pn)
				pn.refresh_status_label()
	_active_battle_enemies.clear()

	for u in _party:
		if u == null or not is_instance_valid(u):
			continue
		u.alive = true
		u.visible = true
		u.set_physics_process(true)
		u.hp = u.max_hp
		u.poise = u.max_poise
		u.qi = clampi(maxi(u.qi, 40), 0, u.max_qi)
		u.broken_turns = 0
		u.burning_turns = 0
		u.poison_turns = 0
		u.wet_turns = 0
		u.counter_stance = false
		u.stunned_ap_penalty = 0
		u.free_move_m = 0.0
		u.skill_cooldowns.clear()
		u.passive_used_this_turn = false
		u.set_meta("combat_stealth_crit", false)
		u.refresh_status_label()

	# Only reset/revive enemies belonging to the defeated unresolved encounter!
	# NEVER resurrect bosses/enemies from already-won encounters!
	var enc_defs_rst: Dictionary = _data.get("encounter_enemies", {}) as Dictionary
	var enc_rst_ids: Dictionary = {}
	var enc_rst_already_won: bool = (
		(enc_rst == "inn_2f" and bool(_flags.get("inn_battle_won", false)))
		or (enc_rst == "cellar" and bool(_flags.get("cellar_battle_won", false)))
		or (enc_rst == "yanyu_boat_ambush" and bool(_flags.get("enc_win_yanyu_boat", false)))
		or (enc_rst == "yanyu_watergate" and bool(_flags.get("enc_win_yanyu_watergate", false)))
	)
	if enc_defs_rst.has(enc_rst) and not enc_rst_already_won:
		for ed_r in enc_defs_rst[enc_rst]:
			if ed_r is Dictionary:
				var er_uid := String((ed_r as Dictionary).get("id", ""))
				if not er_uid.is_empty():
					enc_rst_ids[er_uid] = true
					_flags.erase("enc_dead_%s" % er_uid)
					_flags.erase("npc_dead_%s" % er_uid)
					# M6 P2-2 Fix: Always include dynamic reinforcement IDs (even if already reclaimed during prior [R] retreat!) so leftover ground corpse bags & extraction locks are cleanly purged!
					if not (er_uid in reset_e_ids):
						reset_e_ids.append(er_uid)

	for du_r in _dynamic_encounter_units.duplicate():
		if du_r == null or not is_instance_valid(du_r):
			_dynamic_encounter_units.erase(du_r)
			continue
		var du_enc := String(du_r.get_meta("encounter_id", ""))
		if du_enc == enc_rst or enc_rst.is_empty():
			var du_uid_r := String(du_r.unit_id)
			if not (du_uid_r in reset_e_ids):
				reset_e_ids.append(du_uid_r)
			_reclaim_dynamic_unit(du_r)

	# Restore Chapter 1 boss story shells (even if sneak-killed before party wipe!) when wiped in their unbeaten encounter
	var ch1_shell_rst_uid := ""
	if enc_rst == "yanyu_boat_ambush" and not bool(_flags.get("enc_win_yanyu_boat", false)):
		ch1_shell_rst_uid = "liqi_assassin_npc"
	elif enc_rst == "yanyu_watergate" and not bool(_flags.get("enc_win_yanyu_watergate", false)):
		ch1_shell_rst_uid = "yan_tieyi_npc"
	if not ch1_shell_rst_uid.is_empty():
		_flags.erase("npc_dead_%s" % ch1_shell_rst_uid)
		_flags.erase("npc_hostile_%s" % ch1_shell_rst_uid)
		if not (ch1_shell_rst_uid in reset_e_ids):
			reset_e_ids.append(ch1_shell_rst_uid)
		var sh_rst = _find_unit_by_id(_town_npcs, ch1_shell_rst_uid)
		if sh_rst == null:
			sh_rst = _find_unit_by_id(_enemies, ch1_shell_rst_uid)
		if sh_rst != null and is_instance_valid(sh_rst):
			sh_rst.is_npc = true
			sh_rst.alive = true
			sh_rst.hp = sh_rst.max_hp
			sh_rst.poise = sh_rst.max_poise
			sh_rst.broken_turns = 0
			sh_rst.burning_turns = 0
			sh_rst.poison_turns = 0
			sh_rst.wet_turns = 0
			sh_rst.counter_stance = false
			sh_rst.stunned_ap_penalty = 0
			sh_rst.free_move_m = 0.0
			sh_rst.skill_cooldowns.clear()
			if sh_rst.has_meta("combat_hidden"):
				sh_rst.remove_meta("combat_hidden")
			if sh_rst.has_meta("corpse_loot_spawned"):
				sh_rst.remove_meta("corpse_loot_spawned")
			if _enemy_initial_states.has(ch1_shell_rst_uid):
				var sh_st0: Dictionary = _enemy_initial_states[ch1_shell_rst_uid] as Dictionary
				if sh_st0.has("pos"):
					sh_rst.position = sh_st0["pos"] as Vector3
				if sh_st0.has("facing"):
					sh_rst.set_facing_dir(sh_st0["facing"] as Vector3)
			if sh_rst in _enemies:
				_enemies.erase(sh_rst)
			if sh_rst in _provoked_npcs:
				_provoked_npcs.erase(sh_rst)
			if not (sh_rst in _town_npcs):
				_town_npcs.append(sh_rst)
			sh_rst.visible = true
			sh_rst.set_physics_process(true)
			sh_rst.refresh_status_label()

	for e in _enemies.duplicate():
		if e == null or not is_instance_valid(e):
			continue
		if e in _provoked_npcs:
			continue
		var eid := String(e.unit_id)
		var e_enc := String(e.get_meta("encounter_id", "")) if e.has_meta("encounter_id") else "bridge"
		var should_reset := false
		if enc_rst == "inn_2f":
			should_reset = (not bool(_flags.get("inn_battle_won", false))) and (e_enc == "inn_2f" or enc_rst_ids.has(eid))
		elif enc_rst == "cellar":
			should_reset = (not bool(_flags.get("cellar_battle_won", false))) and (e_enc == "cellar" or enc_rst_ids.has(eid))
		elif enc_rst == "yanyu_boat_ambush":
			should_reset = (not bool(_flags.get("enc_win_yanyu_boat", false))) and (e_enc == "yanyu_boat_ambush" or enc_rst_ids.has(eid))
		elif enc_rst == "yanyu_watergate":
			should_reset = (not bool(_flags.get("enc_win_yanyu_watergate", false))) and (e_enc == "yanyu_watergate" or enc_rst_ids.has(eid))
		elif enc_rst in ["", "bridge"]:
			should_reset = (not bool(_flags.get("bridge_battle_won", false))) and (e_enc == "bridge")
		if not should_reset:
			continue
		if not (eid in reset_e_ids):
			reset_e_ids.append(eid)
		_flags.erase("npc_dead_%s" % eid)
		e.alive = true
		e.visible = (e_enc == "bridge")
		e.set_physics_process(true)
		e.hp = e.max_hp
		e.poise = e.max_poise
		e.broken_turns = 0
		e.burning_turns = 0
		e.poison_turns = 0
		e.wet_turns = 0
		e.counter_stance = false
		e.stunned_ap_penalty = 0
		e.free_move_m = 0.0
		e.skill_cooldowns.clear()
		if e.has_meta("corpse_loot_spawned"):
			e.remove_meta("corpse_loot_spawned")
		if _enemy_initial_states.has(eid):
			var st0: Dictionary = _enemy_initial_states[eid] as Dictionary
			e.position = st0["pos"] as Vector3
			e.set_facing_dir(st0["facing"] as Vector3)
		if e_enc in ["inn_2f", "cellar", "yanyu_boat_ambush", "yanyu_watergate"] and not bool(e.has_meta("is_dynamic_encounter")):
			# Restore named indoor/cellar encounter leaders back to civilian NPC pool so bridge battles NEVER pull them!
			e.is_npc = true
			if e.has_meta("encounter_id"):
				e.remove_meta("encounter_id")
			if e.has_meta("_encounter_profile_applied"):
				e.remove_meta("_encounter_profile_applied")
			_enemies.erase(e)
			if not (e in _town_npcs):
				_town_npcs.append(e)
		e.refresh_status_label()
	# Reset one-time pre-battle strategy & opening payoff guards ONLY for the unbeaten wiped encounter (never for [R] retreats!)
	if enc_rst == "inn_2f" and not bool(_flags.get("inn_battle_won", false)):
		_flags.erase("_enc_payoff_inn_poison")
		_flags.erase("_enc_payoff_inn_wuguan")
		_flags.erase("_enc_payoff_clue_poison_inn_2f")
		_flags.erase("_enc_payoff_open_inn_2f")
	elif enc_rst == "cellar" and not bool(_flags.get("cellar_battle_won", false)):
		_flags.erase("_enc_payoff_cellar_tunnel")
		_flags.erase("_enc_payoff_clue_poison_cellar")
		_flags.erase("_enc_payoff_open_cellar")
	elif enc_rst == "yanyu_boat_ambush" and not bool(_flags.get("enc_win_yanyu_boat", false)):
		_flags.erase("_enc_payoff_yanyu_boat_liu")
		_flags.erase("_enc_payoff_clue_poison_yanyu_boat_ambush")
		_flags.erase("_enc_payoff_open_yanyu_boat_ambush")
		_flags.erase("_enc_payoff_open_yanyu_boat")
	elif enc_rst == "yanyu_watergate" and not bool(_flags.get("enc_win_yanyu_watergate", false)):
		_flags.erase("_enc_payoff_yanyu_watergate_flood")
		_flags.erase("_enc_payoff_clue_poison_yanyu_watergate")
		_flags.erase("_enc_payoff_open_yanyu_watergate")
	elif enc_rst in ["", "bridge"] and not bool(_flags.get("bridge_battle_won", false)):
		_flags.erase("_enc_payoff_clue_poison_bridge")
		_flags.erase("_enc_payoff_open_bridge")
	if enc_rst in ["", "provoked"]:
		_flags.erase("_enc_payoff_clue_poison_provoked")
		_flags.erase("_enc_payoff_open_provoked")
	if _items_db != null and _items_db.has_method("reset_corpse_extractions") and not reset_e_ids.is_empty():
		_items_db.reset_corpse_extractions(reset_e_ids)
	if _stealth_sys != null:
		for rid in reset_e_ids:
			if _stealth_sys.has_method("remove_corpse_loot_for_unit"):
				_stealth_sys.remove_corpse_loot_for_unit(String(rid))
			else:
				var target_cid := "corpse_%s" % String(rid)
				for ci in range(_stealth_sys.containers.size() - 1, -1, -1):
					var cd: Dictionary = _stealth_sys.containers[ci] as Dictionary
					if String(cd.get("id", "")) == target_cid:
						var cnd = cd.get("node", null)
						if cnd != null and is_instance_valid(cnd):
							(cnd as Node).queue_free()
						_stealth_sys.containers.remove_at(ci)
		for bi in range(_stealth_sys._corpse_beacons.size() - 1, -1, -1):
			var b_nd = (_stealth_sys._corpse_beacons[bi] as Dictionary).get("beacon", null)
			if b_nd == null or not is_instance_valid(b_nd) or (b_nd as Node).is_queued_for_deletion():
				_stealth_sys._corpse_beacons.remove_at(bi)
	if _surface_grid != null:
		_surface_grid.clear_all()
		if _surface_grid.has_method("reset_jars"):
			_surface_grid.reset_jars()
	if _combat_vfx != null:
		_combat_vfx.clear_all()
	_clear_combat_popups()
	_hide_all_unit_combat_widgets()
	_active_party_idx = 0
	var in_yanyu_def: bool = (enc_rst in ["yanyu_boat_ambush", "yanyu_watergate"]) or (_battle_anchor.x >= 110.0)
	var rally_pos: Vector3 = WuxiaYanyuBlueprintScript.ENTRY_SPAWN if in_yanyu_def else Vector3(-12.5, 0.15, 2.5)
	_place_party_formation(rally_pos, Vector3(1.0, 0.0, -0.2))
	_reset_leader_trail()
	_focus_goal = rally_pos + Vector3(0.0, 1.35, 0.0)
	_focus_gliding = true
	if _chunk_mgr != null and not _party.is_empty():
		WuxiaCutawaySystemScript.update_all(
			_chunk_mgr.all_cutaway_buildings, _cutaway_states,
			_party[0].position, _cam.global_position, 0.016, true
		)
		_sync_cutaway_containers()
	if _in_battle:
		_exit_battle_clean("重整旗鼓!")
	else:
		_refresh_party_ui()
		if not _party.is_empty():
			_party[0].spawn_popup("重整旗鼓!", Color(0.46, 0.96, 0.78), 1.45)
	_sync_quests_and_hud(true)
	_on_crpg_log_message("小队已退回%s重整旗鼓，当前战圈状态与气血架势已重置。" % ("烟雨画舫渡西口" if in_yanyu_def else "青溪西岸"))


func _exit_battle_clean(popup_txt: String = "脱离战圈") -> void:
	_in_battle = false
	_pending_battle_turn_after_dialogue = false
	_fired_battle_round_events.clear()
	_active_battle_enemies.clear()
	_active_encounter_id = ""
	_active_provoked_participants.clear()
	if _battle_locked_cutaway:
		_battle_locked_cutaway = false
		_forced_cutaway_id = ""
		_forced_cutaway_floor = 0
	_battle_busy = false
	_selected_move_id = ""
	_preview_ap_spend = 0
	_pending_skill_approach.clear()
	_target_dist = 22.0
	_target_pitch_deg = -34.0
	if _tilt_mat:
		_tilt_mat.set_shader_parameter("tilt_shift_enabled", 0.58)
		_tilt_mat.set_shader_parameter("vignette_outdoor", 0.075)
	_battle_top_bar.visible = false
	_battle_bottom_bar.visible = false
	if _combat_log_panel:
		_combat_log_panel.visible = false
	if _examine_plate:
		_examine_plate.visible = false
	if _cursor_pill:
		_cursor_pill.visible = false
	_hide_all_unit_combat_widgets()
	_range_ring.visible = false
	if _active_turn_light != null:
		_active_turn_light.visible = false
	if _dos2_tactics != null:
		_dos2_tactics.hide_all_previews()
	if _combat_vfx != null:
		_combat_vfx.hide_knockback_arc()
	if _stealth_sys != null:
		_stealth_sys.clear_all_stealth(_party)
		_sync_stealth_button_ui()
	for u in _party:
		if is_instance_valid(u):
			u.set_meta("combat_stealth_crit", false)
	for u_cl in _party + _enemies:
		if is_instance_valid(u_cl):
			u_cl.broken_turns = 0
			u_cl.stunned_ap_penalty = 0
			u_cl.counter_stance = false
			u_cl.set_ring_state(false, false)
			u_cl.set_hover_highlight(false)
			if u_cl.has_method("refresh_status_label"):
				u_cl.refresh_status_label()
	# Reclaim dead dynamic reinforcement nodes AND their HP bar widgets/pointers once corpse loot satchel is spawned!
	for di in range(_dynamic_encounter_units.size() - 1, -1, -1):
		var du = _dynamic_encounter_units[di]
		if du == null or not is_instance_valid(du):
			_dynamic_encounter_units.remove_at(di)
			continue
		if not bool(du.alive):
			var du_uid := String(du.unit_id)
			_flags["enc_dead_%s" % du_uid] = true
			_reclaim_dynamic_unit(du)
	# M6 P2-3 Fix: Persist hostile state when unrecruited Huasanye (or Yin Jiuniang) survives a provoked conflict & sync [J]/[P]!
	var hostile_flag_changed := false
	for prov_u in _provoked_npcs:
		if prov_u != null and is_instance_valid(prov_u) and bool(prov_u.alive):
			var p_id := String(prov_u.unit_id)
			if p_id == "huasanye" and not bool(_flags.get("huasanye_recruited", false)):
				if not bool(_flags.get("npc_hostile_huasanye", false)):
					_flags["npc_hostile_huasanye"] = true
					hostile_flag_changed = true
			elif p_id == "yinjiuniang_npc" and not bool(_flags.get("yinjiuniang_recruited", false)):
				if not bool(_flags.get("npc_hostile_yinjiuniang_npc", false)):
					_flags["npc_hostile_yinjiuniang_npc"] = true
					_flags["npc_hostile_yinjiuniang"] = true
					hostile_flag_changed = true
	if hostile_flag_changed:
		_sync_quests_and_hud(true)
		if _crpg_menus != null and String(_crpg_menus._active_mode) == "party_roster":
			_crpg_menus.open_party_roster(_party, _reserve_party, _items_db, _data.get("moves", {}), _flags, _in_battle, _active_party_idx)
	# Restore sheltered non-combatant civilian NPCs (e.g. Liu Ruyan) and unvanquished Chapter 1 Boss story shells after [R] retreat!
	for bn_u in _hidden_bystander_npcs:
		if bn_u != null and is_instance_valid(bn_u):
			if bn_u.has_meta("combat_hidden"):
				bn_u.remove_meta("combat_hidden")
			if bool(bn_u.alive):
				bn_u.visible = true
	_hidden_bystander_npcs.clear()

	for enc_k_sh in _hidden_enc_boss_shells.keys():
		var sh_u = _hidden_enc_boss_shells[enc_k_sh]
		if sh_u == null or not is_instance_valid(sh_u):
			continue
		var sh_uid := String(sh_u.unit_id)
		var enc_won_flag := "enc_win_yanyu_boat" if String(enc_k_sh) == "yanyu_boat_ambush" else ("enc_win_yanyu_watergate" if String(enc_k_sh) == "yanyu_watergate" else "")
		var boss_dyn_uid := "liqi_assassin" if String(enc_k_sh) == "yanyu_boat_ambush" else ("yan_tieyi" if String(enc_k_sh) == "yanyu_watergate" else "")
		var enc_is_won: bool = (not enc_won_flag.is_empty()) and bool(_flags.get(enc_won_flag, false))
		var sh_dead: bool = bool(_flags.get("npc_dead_%s" % sh_uid, false)) or bool(_flags.get("enc_dead_%s" % boss_dyn_uid, false))
		if (not enc_is_won) and (not sh_dead):
			# Retreat while Boss still stands: restore story shell visibility cleanly and sync current damaged HP from dynamic Boss!
			var dyn_b = _find_unit_by_id(_enemies, boss_dyn_uid)
			if dyn_b != null and is_instance_valid(dyn_b) and bool(dyn_b.alive):
				sh_u.alive = true
				sh_u.max_hp = maxi(1, int(dyn_b.max_hp))
				sh_u.max_poise = maxi(1, int(dyn_b.max_poise))
				sh_u.hp = clampi(int(dyn_b.hp), 1, int(sh_u.max_hp))
				sh_u.poise = clampi(int(dyn_b.poise), 0, int(sh_u.max_poise))
				sh_u.set_meta("_encounter_profile_applied", true)
				# Hide dynamic combat copy during exploration so zero twin appears alongside restored story shell!
				dyn_b.set_meta("combat_hidden", true)
				dyn_b.visible = false
			if sh_u.has_meta("combat_hidden"):
				sh_u.remove_meta("combat_hidden")
			sh_u.is_npc = true
			if sh_u in _enemies:
				_enemies.erase(sh_u)
			if not (sh_u in _town_npcs):
				_town_npcs.append(sh_u)
			sh_u.visible = true
			sh_u.set_physics_process(true)
			sh_u.refresh_status_label()
		elif sh_dead:
			# Dynamic Boss died mid-battle before [R] retreat: keep story shell dead & un-talkable and propagate npc_dead flags so solo fallback POIs unlock immediately without duplicate shell corpse!
			sh_u.alive = false
			sh_u.hp = 0
			sh_u.visible = false
			sh_u.set_physics_process(false)
			sh_u.set_meta("combat_hidden", true)
			sh_u.set_meta("corpse_loot_spawned", true)
			_flags["npc_dead_%s" % sh_uid] = true
			if not boss_dyn_uid.is_empty():
				_flags["npc_dead_%s" % boss_dyn_uid] = true
			if sh_u in _enemies:
				_enemies.erase(sh_u)
			_sync_quests_and_hud(_capture_mode)
	_hidden_enc_boss_shells.clear()

	_sync_cutaway_containers()
	_update_unit_bars_2d()
	_apply_lighting_mood(_dusk_mode)
	_refresh_party_ui()
	if not _party.is_empty() and popup_txt != "":
		_party[_active_party_idx].spawn_popup(popup_txt, Color(1.0, 0.88, 0.36), 1.55)


func _is_crpg_modal_open() -> bool:
	return _crpg_menus != null and _crpg_menus.is_any_modal_open()


func _ensure_unit_combat_widgets(u) -> void:
	if u == null or _ui_layer == null:
		return
	var uid := String(u.unit_id)
	if not _unit_bar_widgets.has(uid):
		var bar_w: float = 92.0 if u.is_boss else 74.0
		var holder := VBoxContainer.new()
		holder.visible = false
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_theme_constant_override("separation", 1)

		var name_bg := PanelContainer.new()
		name_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nb_st := StyleBoxFlat.new()
		nb_st.bg_color = Color(0.032, 0.058, 0.074, 0.90)
		nb_st.border_color = Color(0.42, 0.62, 0.64, 0.82) if u.is_player else Color(0.76, 0.34, 0.28, 0.86)
		nb_st.set_border_width_all(1)
		nb_st.set_corner_radius_all(3)
		nb_st.content_margin_left = 5
		nb_st.content_margin_right = 5
		nb_st.content_margin_top = 0
		nb_st.content_margin_bottom = 0
		name_bg.add_theme_stylebox_override("panel", nb_st)
		holder.add_child(name_bg)

		var name_row := HBoxContainer.new()
		name_row.alignment = BoxContainer.ALIGNMENT_CENTER
		name_row.add_theme_constant_override("separation", 4)
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_bg.add_child(name_row)

		var ulbl := Label.new()
		ulbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if _font_body:
			ulbl.add_theme_font_override("font", _font_body)
		ulbl.add_theme_font_size_override("font_size", 12)
		ulbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86) if u.is_player else Color(1.0, 0.86, 0.78))
		ulbl.add_theme_color_override("font_outline_color", Color(0.03, 0.025, 0.02, 0.98))
		ulbl.add_theme_constant_override("outline_size", 4)
		name_row.add_child(ulbl)

		var break_badge := PanelContainer.new()
		break_badge.visible = false
		break_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bb_st := StyleBoxFlat.new()
		bb_st.bg_color = Color(0.76, 0.16, 0.08, 0.96)
		bb_st.border_color = Color(1.0, 0.86, 0.30, 0.98)
		bb_st.set_border_width_all(1)
		bb_st.set_corner_radius_all(2)
		bb_st.content_margin_left = 4; bb_st.content_margin_right = 4; bb_st.content_margin_top = 0; bb_st.content_margin_bottom = 0
		break_badge.add_theme_stylebox_override("panel", bb_st)
		var bb_lbl := Label.new()
		bb_lbl.text = "破势"
		if _font_body:
			bb_lbl.add_theme_font_override("font", _font_body)
		bb_lbl.add_theme_font_size_override("font_size", 10)
		bb_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
		break_badge.add_child(bb_lbl)
		name_row.add_child(break_badge)

		var bar_bg := PanelContainer.new()
		bar_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bar_bg.custom_minimum_size = Vector2(bar_w + 4.0, 15.0)
		var b_st := StyleBoxFlat.new()
		b_st.bg_color = Color(0.05, 0.045, 0.04, 0.92)
		b_st.border_color = Color(0.76, 0.62, 0.36, 0.92) if u.is_boss else Color(0.68, 0.56, 0.34, 0.88)
		b_st.set_border_width_all(1)
		b_st.set_corner_radius_all(2)
		b_st.content_margin_left = 1; b_st.content_margin_right = 1; b_st.content_margin_top = 1; b_st.content_margin_bottom = 1
		bar_bg.add_theme_stylebox_override("panel", b_st)
		holder.add_child(bar_bg)

		var b_vb := VBoxContainer.new()
		b_vb.add_theme_constant_override("separation", 0)
		bar_bg.add_child(b_vb)

		var hp_bg := ColorRect.new(); hp_bg.custom_minimum_size = Vector2(bar_w, 6.0); hp_bg.color = Color(0.16, 0.09, 0.09, 0.95); b_vb.add_child(hp_bg)
		var hp_fg := ColorRect.new(); hp_fg.size = Vector2(bar_w, 6.0); hp_fg.color = Color(0.28, 0.82, 0.50) if u.is_player else Color(0.88, 0.24, 0.18); hp_bg.add_child(hp_fg)
		var hp_hi := ColorRect.new(); hp_hi.size = Vector2(bar_w, 2.0); hp_hi.color = Color(1.0, 1.0, 1.0, 0.22); hp_bg.add_child(hp_hi)
		var sep_ln := ColorRect.new(); sep_ln.custom_minimum_size = Vector2(bar_w, 1.0); sep_ln.color = Color(0.03, 0.025, 0.02, 0.98); b_vb.add_child(sep_ln)
		var ps_bg := ColorRect.new(); ps_bg.custom_minimum_size = Vector2(bar_w, 4.0); ps_bg.color = Color(0.13, 0.13, 0.14, 0.95); b_vb.add_child(ps_bg)
		var ps_fg := ColorRect.new(); ps_fg.size = Vector2(bar_w, 4.0); ps_fg.color = Color(1.0, 0.82, 0.28) if u.is_player else Color(0.92, 0.96, 1.0); ps_bg.add_child(ps_fg)

		var pin_col := Color(0.46, 0.82, 0.76, 0.92) if u.is_player else Color(0.92, 0.42, 0.32, 0.92)
		var pin_box := VBoxContainer.new()
		pin_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pin_box.alignment = BoxContainer.ALIGNMENT_CENTER
		pin_box.add_theme_constant_override("separation", 0)
		pin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pin_top := ColorRect.new(); pin_top.custom_minimum_size = Vector2(6.0, 2.0); pin_top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; pin_top.color = pin_col; pin_top.mouse_filter = Control.MOUSE_FILTER_IGNORE; pin_box.add_child(pin_top)
		var pin_tip := ColorRect.new(); pin_tip.custom_minimum_size = Vector2(2.0, 3.0); pin_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; pin_tip.color = pin_col; pin_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE; pin_box.add_child(pin_tip)
		holder.add_child(pin_box)

		_ui_layer.add_child(holder)
		if _left_hud_col != null and _left_hud_col.get_parent() == _ui_layer:
			_ui_layer.move_child(holder, _left_hud_col.get_index())
		elif _crpg_menus != null:
			_ui_layer.move_child(_crpg_menus, _ui_layer.get_child_count() - 1)
		_unit_bar_widgets[uid] = {
			"root": holder, "label": ulbl, "badge": break_badge,
			"hp": hp_fg, "hp_hi": hp_hi, "poise": ps_fg, "ps_bg": ps_bg, "bar_w": bar_w,
		}
	if not _offscreen_pointers.has(uid) or not is_instance_valid(_offscreen_pointers[uid]):
		var ptr_btn := Button.new()
		ptr_btn.visible = false
		ptr_btn.custom_minimum_size = Vector2(118, 28)
		CRPGWuxiaTheme.style_button(ptr_btn, "jade" if u.is_player else "crimson", _font_body, 12)
		ptr_btn.set_meta("target_unit", u)
		ptr_btn.pressed.connect(func() -> void:
			var tu = ptr_btn.get_meta("target_unit", null)
			if tu != null and is_instance_valid(tu) and bool(tu.alive):
				_focus_goal = (tu.position as Vector3) + Vector3(0.0, 1.35, 0.0)
				_focus_gliding = true
		)
		_ui_layer.add_child(ptr_btn)
		if _crpg_menus != null:
			_ui_layer.move_child(_crpg_menus, _ui_layer.get_child_count() - 1)
		_offscreen_pointers[uid] = ptr_btn
	else:
		var ex_ptr: Button = _offscreen_pointers[uid] as Button
		ex_ptr.set_meta("target_unit", u)
		CRPGWuxiaTheme.style_button(ex_ptr, "jade" if u.is_player else "crimson", _font_body, 12)


func _sync_stealth_button_ui() -> void:
	var st_on := _stealth_sys != null and _stealth_sys.stealth_active
	if _stealth_hud_btn != null:
		_stealth_hud_btn.text = "潜行中 [C]" if st_on else "潜行 [C]"
		CRPGWuxiaTheme.style_button(_stealth_hud_btn, "jade" if st_on else "ink", _font_body, 12)
	if _battle_stealth_btn != null:
		var cur_st := false
		if _in_battle and not _turn_order.is_empty() and _stealth_sys != null:
			cur_st = _stealth_sys.is_unit_stealthed(_turn_order[_turn_idx])
		_battle_stealth_btn.text = "潜行中 [C]" if cur_st else "潜行 [C]"
		CRPGWuxiaTheme.style_button(_battle_stealth_btn, "gold" if cur_st else "jade", _font_body, 12)
	if _explore_hotkey_lbl != null:
		var prefix := "【隐匿潜行中】" if st_on else ""
		_explore_hotkey_lbl.text = prefix + "[WASD/点地] 移动 · [1-4] 切人 · [F] 偷袭 · [Alt] 显影 · 屋门直入"


func _sync_cutaway_containers() -> void:
	if _stealth_sys != null and _stealth_sys.has_method("sync_container_visibility"):
		_stealth_sys.call("sync_container_visibility", _active_cutaway_id, _active_cutaway_floor)
	if _npc_life != null and _npc_life.has_method("sync_indoor_cutaway"):
		var active_cb: Dictionary = {}
		if not _active_cutaway_id.is_empty() and _chunk_mgr != null and _chunk_mgr.all_cutaway_buildings is Array:
			for cb_v in _chunk_mgr.all_cutaway_buildings:
				if cb_v is Dictionary and String((cb_v as Dictionary).get("id", "")) == _active_cutaway_id:
					active_cb = cb_v as Dictionary
					break
		_npc_life.call("sync_indoor_cutaway", active_cb, _active_cutaway_floor)


func _is_dialogue_blocked_by_dead_npc(did: String) -> bool:
	if did.is_empty():
		return false
	var owner_uid := String(DIALOGUE_OWNER_NPC.get(did, ""))
	if owner_uid.is_empty():
		for p_v in _pois:
			if p_v is Dictionary and String((p_v as Dictionary).get("dialogue_id", "")) == did:
				var pn := String((p_v as Dictionary).get("npc_id", ""))
				if not pn.is_empty():
					owner_uid = pn
					break
	if owner_uid.is_empty():
		return false
	for cand in _npc_dead_hook_candidates(owner_uid):
		if WuxiaActionRunnerScript._flag_true(_flags, "npc_dead_%s" % cand) or WuxiaActionRunnerScript._flag_true(_flags, "npc_removed_%s" % cand):
			return true
	var owner_u = _find_unit_by_id(_town_npcs, owner_uid)
	if owner_u == null:
		owner_u = _find_unit_by_id(_enemies, owner_uid)
	if owner_u != null and not bool(owner_u.alive):
		return true
	return false


func _is_dialogue_blocked_by_provoked_npc(did: String) -> bool:
	if did.is_empty() or not DIALOGUE_OWNER_NPC.has(did) or (did in HOSTILE_CONFRONT_DIALOGUES):
		return false
	var owner_uid := String(DIALOGUE_OWNER_NPC[did])
	return _find_unit_by_id(_provoked_npcs, owner_uid) != null


func _can_solo_boat_depart() -> bool:
	return bool(_flags.get("solo_boat_ready", false)) or (_items_db != null and _items_db.count_item("clue_boatman_log") > 0)


func _open_crpg_dialogue(did: String) -> void:
	if _dialogue_ui == null or did.is_empty():
		return
	if not _data.get("dialogues", {}).has(did):
		return
	if _is_dialogue_blocked_by_dead_npc(did):
		_on_crpg_log_message("此人已故，无法交谈（可查验其遗落行囊获取线索）。")
		return
	if _is_dialogue_blocked_by_provoked_npc(did):
		_on_crpg_log_message("对方已与你反目成仇，无法再行交谈。")
		return
	if did == "dock_boat_solo_depart" and not _can_solo_boat_depart():
		_on_crpg_log_message("乌篷船缆绳紧锁，须先搜刮老船夫遗落《水路遗册》方能自行解缆启航！")
		return
	if DIALOGUE_OWNER_NPC.has(did) and not _party.is_empty():
		var owner_uid_f := String(DIALOGUE_OWNER_NPC[did])
		var owner_u_f = _find_unit_by_id(_town_npcs, owner_uid_f)
		if owner_u_f == null:
			owner_u_f = _find_unit_by_id(_enemies, owner_uid_f)
		if owner_u_f != null and is_instance_valid(owner_u_f) and bool(owner_u_f.alive):
			var leader_p: Vector3 = _party[_active_party_idx].position as Vector3
			var face_v := Vector3(leader_p.x - float(owner_u_f.position.x), 0.0, leader_p.z - float(owner_u_f.position.z))
			if face_v.length_squared() > 0.01:
				owner_u_f.set_facing_dir(face_v.normalized())
				if _cam != null:
					owner_u_f.sync_camera_facing(_cam)
	if _npc_life != null and not _party.is_empty() and _npc_life.has_method("set_dialogue_clearance"):
		_npc_life.call("set_dialogue_clearance", true, _party[_active_party_idx].position, 5.4, _party)
	if _dialogue_ui.has_method("set_party_units"):
		_dialogue_ui.set_party_units(_party)
	_sync_party_active_flags()
	_dialogue_ui.open_dialogue(_data["dialogues"][did], _flags)


func _on_dialogue_closed() -> void:
	if _npc_life != null and _npc_life.has_method("set_dialogue_clearance"):
		_npc_life.call("set_dialogue_clearance", false)
	if _in_battle and _pending_battle_turn_after_dialogue:
		_pending_battle_turn_after_dialogue = false
		_check_battle_end()
		if _in_battle and not _turn_order.is_empty():
			var resume_tries := 0
			while resume_tries < _turn_order.size():
				var idx_r := (_turn_idx + resume_tries) % _turn_order.size()
				if _turn_order[idx_r] != null and is_instance_valid(_turn_order[idx_r]) and bool(_turn_order[idx_r].alive):
					_turn_idx = idx_r
					_start_unit_turn(_turn_order[_turn_idx])
					return
				resume_tries += 1
			_check_battle_end()


func _update_stealth_vision_cones(ref_pos: Vector3, watchers: Array, delta: float, space: PhysicsDirectSpaceState3D, stealthed_positions: Array = []) -> void:
	if _stealth_sys == null:
		return
	if _stealth_cones_accepts_space < 0:
		_stealth_cones_accepts_space = 0
		for m: Dictionary in _stealth_sys.get_method_list():
			if String(m.get("name", "")) == "update_vision_cones":
				var args_arr: Array = m.get("args", []) as Array
				if args_arr.size() >= 5:
					_stealth_cones_accepts_space = 2
				elif args_arr.size() >= 4:
					_stealth_cones_accepts_space = 1
				break
	if _stealth_cones_accepts_space == 2:
		_stealth_sys.call("update_vision_cones", ref_pos, watchers, delta, space, stealthed_positions)
	elif _stealth_cones_accepts_space == 1:
		_stealth_sys.call("update_vision_cones", ref_pos, watchers, delta, space)
	else:
		_stealth_sys.update_vision_cones(ref_pos, watchers, delta)


func _tick_stealth_detection(delta: float, force_check: bool = false) -> Dictionary:
	if _stealth_sys == null or _party.is_empty() or _in_battle:
		return {"spotted": false}
	# M5.6 P1-3: Pause stealth detection cleanly while any modal/dialogue/map/defeat overlay is open!
	if not force_check and (_is_crpg_modal_open() or _dialogue_ui.is_open() or _world_map_ui.visible or _is_defeat_overlay_open()):
		return {"spotted": false}
	# M5.6 P1-3: Collect ALL alive stealthed party members (prevents switch-character stealth immunity exploit!)
	var stealthed_heroes: Array = []
	for hu in _party:
		if hu != null and is_instance_valid(hu) and bool(hu.alive) and _stealth_sys.is_unit_stealthed(hu):
			stealthed_heroes.append(hu)
	if stealthed_heroes.is_empty():
		_stealth_spot_accum = 0.0
		return {"spotted": false}
	if not force_check:
		_stealth_spot_accum += delta
		if _stealth_spot_accum < 0.15:
			return {"spotted": false}
		_stealth_spot_accum = 0.0
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	var watchers: Array = _enemies + _town_npcs
	# Keep active rendered cone watcher set 100% synced across ALL stealthed heroes before checking spotted!
	var st_positions: Array = []
	for sh_u in stealthed_heroes:
		st_positions.append(sh_u.position)
	_update_stealth_vision_cones(stealthed_heroes[0].position, watchers, 0.0, space, st_positions)
	for hero in stealthed_heroes:
		var res: Dictionary = _stealth_sys.check_spotted(hero.position, watchers, space, hero)
		if bool(res.get("spotted", false)):
			var spotter = res.get("spotter", null)
			_stealth_sys.set_stealth(hero, false)
			_sync_stealth_button_ui()
			_stealth_cooldown_sec = 2.0
			_stealth_spot_accum = 0.0
			hero.spawn_popup("行迹暴露!", Color(1.0, 0.30, 0.22), 1.38)
			var sname := "警戒者"
			if spotter != null and is_instance_valid(spotter):
				sname = String(spotter.display_name)
				var look_dir: Vector3 = (hero.position as Vector3) - (spotter.position as Vector3)
				look_dir.y = 0.0
				if look_dir.length_squared() > 0.001 and spotter.has_method("set_facing_dir"):
					spotter.set_facing_dir(look_dir.normalized())
				if spotter.has_method("show_bark"):
					spotter.show_bark("谁在那边鬼鬼祟祟？！", 3.2, Color(1.0, 0.44, 0.30))
			if _sfx != null:
				_sfx.play("poise_break")
			_on_crpg_log_message("%s行迹暴露！被【%s】当场识破潜行（2.0s 内无法再度隐匿）！" % [String(hero.display_name), sname])
			return {"spotted": true, "spotter": spotter, "spotter_name": sname, "spotted_hero": hero, "cooldown": _stealth_cooldown_sec}
	return {"spotted": false}


func _on_out_of_battle_stealth_granted(hero) -> void:
	if _stealth_sys == null or hero == null or not is_instance_valid(hero) or not bool(hero.alive):
		return
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	_stealth_cooldown_sec = 0.0
	_stealth_sys.set_stealth(hero, true, _enemies + _town_npcs, space)
	if _sfx != null:
		_sfx.play("qinggong")
	hero.spawn_popup("迷烟遁影!", Color(0.54, 0.90, 1.0), 1.30)
	_sync_stealth_button_ui()


func _toggle_stealth_action() -> void:
	if _stealth_sys == null or _party.is_empty():
		return
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if not _in_battle:
		var leader = _party[_active_party_idx]
		if not _stealth_sys.is_unit_stealthed(leader) and _stealth_cooldown_sec > 0.01:
			if _sfx != null:
				_sfx.play("ui_cancel")
			leader.spawn_popup("隐匿冷却 %.1fs" % _stealth_cooldown_sec, Color(1.0, 0.56, 0.36), 1.18)
			_on_crpg_log_message("行迹刚露，%.1f 秒后方可再次隐匿潜行！" % _stealth_cooldown_sec)
			return
		var res: Dictionary = _stealth_sys.toggle_stealth(leader, _enemies + _town_npcs, space)
		var on: bool = bool(res.get("active", false))
		leader.spawn_popup("隐匿潜行" if on else "显露身形", Color(0.46, 0.88, 1.0) if on else Color(0.92, 0.86, 0.68), 1.24)
		if _sfx != null:
			_sfx.play("qinggong" if on else "ui_click")
		_on_crpg_log_message(String(res.get("msg", "")))
		_sync_stealth_button_ui()
		return

	if _battle_busy or _turn_order.is_empty() or _turn_idx >= _turn_order.size():
		return
	var cur = _turn_order[_turn_idx]
	if cur == null or not bool(cur.alive) or not cur.is_player or cur.is_moving_tactical():
		return
	if _stealth_sys.is_unit_stealthed(cur):
		_stealth_sys.set_stealth(cur, false)
		cur.set_meta("combat_stealth_crit", false)
		cur.spawn_popup("显露身形", Color(0.92, 0.86, 0.68), 1.18)
		_push_combat_log("%s起身解除战中潜行。" % cur.display_name)
		_sync_stealth_button_ui()
		return
	if cur.ap < 1:
		if _sfx != null:
			_sfx.play("ui_cancel")
		_push_combat_log("气力不足（战中潜行需 1 AP）。")
		return
	for e in _get_battle_enemies():
		if e.alive and Vector2(float(e.position.x) - float(cur.position.x), float(e.position.z) - float(cur.position.z)).length() < 2.6:
			if _sfx != null:
				_sfx.play("ui_cancel")
			_push_combat_log("2.6m 内有敌方紧逼，无法施展战中潜行！")
			return
	cur.ap -= 1
	_stealth_sys.set_stealth(cur, true, _get_battle_enemies(), space)
	cur.set_meta("combat_stealth_crit", true)
	if _sfx != null:
		_sfx.play("qinggong")
	cur.spawn_popup("隐匿潜行 · 下击 1.4x!", Color(0.46, 0.90, 1.0), 1.28)
	_push_combat_log("%s耗费 1 AP 施展战中潜行，下次攻击触发 1.4x 暗影暴击！" % cur.display_name)
	_sync_stealth_button_ui()
	_refresh_battle_ui()


func _toggle_inventory_action() -> void:
	if _crpg_menus == null or _items_db == null or _party.is_empty():
		return
	if _in_battle and _battle_busy:
		return
	if _world_map_ui.visible or _dialogue_ui.is_open() or _is_defeat_overlay_open():
		return
	if String(_crpg_menus._active_mode) == "caught":
		return
	var idx := _active_party_idx
	if _in_battle and not _turn_order.is_empty() and _turn_order[_turn_idx].is_player:
		var p_i := _party.find(_turn_order[_turn_idx])
		if p_i >= 0:
			idx = p_i
	if _sfx != null:
		_sfx.play("ui_click")
	_crpg_menus.toggle_inventory(_party, idx, _items_db, _in_battle)


func _trigger_quick_ambush() -> void:
	if _in_battle or _stealth_sys == null or _party.is_empty():
		return
	var leader = _party[_active_party_idx]
	var best_e = null
	var best_d := 5.5
	for e in _enemies:
		if not e.alive or (not bool(e.visible)) or (not e.is_visible_in_tree()) or bool(e.get_meta("combat_hidden", false)):
			continue
		if absf(float(e.position.y) - float(leader.position.y)) > 2.4:
			continue
		var d := Vector2(float(e.position.x) - float(leader.position.x), float(e.position.z) - float(leader.position.z)).length()
		if d <= best_d:
			best_d = d
			best_e = e
	if best_e == null:
		if _sfx != null:
			_sfx.play("ui_cancel")
		leader.spawn_popup("5.5m 内无可偷袭目标", Color(1.0, 0.62, 0.42), 1.15)
		_on_crpg_log_message("5.5m 内无敌方目标，请靠近后再按 [F] 发动偷袭！")
		return
	_perform_exploration_ambush(leader, best_e)


func _try_battle_flee() -> void:
	if not _in_battle or _battle_busy or _turn_order.is_empty():
		return
	var cur = _turn_order[_turn_idx]
	if not cur.is_player:
		return
	var min_d := 999.0
	for e in _get_battle_enemies():
		if e.alive:
			var d := Vector2(float(e.position.x) - float(cur.position.x), float(e.position.z) - float(cur.position.z)).length()
			min_d = minf(min_d, d)
	if min_d >= 14.0:
		if _sfx != null:
			_sfx.play("qinggong")
		_exit_battle_clean("轻功脱战!")
	else:
		if _sfx != null:
			_sfx.play("ui_cancel")
		_push_combat_log("距最近敌方仅 %.1fm（需 ≥ 14m 方可按 [R] 撤离脱战）！" % min_d)


func _find_dialogue_id_for_unit(u) -> String:
	if u == null:
		return ""
	var uid := String(u.unit_id)
	if uid == "boss_cao":
		return "bridge_confront"
	for n: Dictionary in _data.get("town_npcs", []):
		if String(n.get("id", "")) == uid:
			return String(n.get("dialogue_id", ""))
	for n1: Dictionary in _ch1_data.get("town_npcs", []):
		if String(n1.get("id", "")) == uid:
			return String(n1.get("dialogue_id", ""))
	var best_did := ""
	var best_d := 3.4
	for poi: Dictionary in _pois:
		var did := String(poi.get("dialogue_id", ""))
		if did == "" or not _data.get("dialogues", {}).has(did):
			continue
		var pp: Vector3 = poi["pos"] as Vector3
		if absf(pp.y - float(u.position.y)) > 2.4:
			continue
		var d := Vector2(pp.x - float(u.position.x), pp.z - float(u.position.z)).length()
		if d < best_d:
			best_d = d
			best_did = did
	return best_did


func _provoke_unit_into_combat(target, include_nearby_guards: bool = true) -> Array:
	if target == null or not is_instance_valid(target) or not target.alive:
		return []
	var to_add: Array = [target]
	var was_npc: bool = (target in _town_npcs)
	if include_nearby_guards and was_npc:
		var added_guards := 0
		for n in _town_npcs:
			if n == target or not is_instance_valid(n) or not n.alive:
				continue
			if n.has_meta("vigilant") and bool(n.get_meta("vigilant")):
				if Vector2(float(n.position.x) - float(target.position.x), float(n.position.z) - float(target.position.z)).length() <= 7.5:
					to_add.append(n)
					added_guards += 1
					if added_guards >= 1:
						break
	var hostile_marked := false
	for u in to_add:
		var u_uid_p := String(u.unit_id)
		if not _enemy_initial_states.has(u_uid_p):
			_enemy_initial_states[u_uid_p] = {"pos": u.position, "facing": u._facing_world}
		if u in _town_npcs:
			_town_npcs.erase(u)
			if not (u in _provoked_npcs):
				_provoked_npcs.append(u)
		if u_uid_p == "huasanye" and not bool(_flags.get("huasanye_recruited", false)):
			_flags["npc_hostile_huasanye"] = true
			hostile_marked = true
		elif u_uid_p == "yinjiuniang_npc" and not bool(_flags.get("yinjiuniang_recruited", false)):
			_flags["npc_hostile_yinjiuniang_npc"] = true
			_flags["npc_hostile_yinjiuniang"] = true
			hostile_marked = true
		u.is_npc = false
		u.visible = true
		if u.has_method("ensure_combat_ready"):
			u.ensure_combat_ready()
		if not (u in _enemies):
			_enemies.append(u)
		_ensure_unit_combat_widgets(u)
	if hostile_marked:
		_sync_quests_and_hud(true)
	return to_add


func _perform_exploration_ambush(attacker, target) -> void:
	if attacker == null or target == null or not attacker.alive or not target.alive or _stealth_sys == null:
		return
	var t_uid := String(target.unit_id)
	var named_enc := ""
	if t_uid in ["qian_suanpan", "inn2f_spy", "inn2f_bodyguard"]:
		named_enc = "inn_2f"
	elif t_uid in ["cellar_overseer", "cellar_alchemist", "cellar_crossbow"]:
		named_enc = "cellar"
	elif t_uid in ["liqi_assassin_npc", "liqi_assassin", "xueyi_blade", "yanyu_salt_enforcer", "yanyu_boat_archer"]:
		named_enc = "yanyu_boat_ambush"
	elif t_uid in ["yan_tieyi_npc", "yan_tieyi", "watergate_guard", "watergate_alchemist"]:
		named_enc = "yanyu_watergate"

	var boss_shell_to_enc_uid: Dictionary = {
		"liqi_assassin_npc": "liqi_assassin",
		"yan_tieyi_npc": "yan_tieyi",
	}
	var is_ch1_boss_shell: bool = boss_shell_to_enc_uid.has(t_uid)
	var match_enc_uid: String = String(boss_shell_to_enc_uid.get(t_uid, t_uid))

	var local_roster: Array = []
	var is_local_npc_fight: bool = (named_enc == "") and ((target in _town_npcs) or (target in _provoked_npcs))
	if named_enc == "":
		if target in _town_npcs:
			local_roster = _provoke_unit_into_combat(target, true)
		elif target in _provoked_npcs:
			local_roster = [target]
		elif target.has_method("ensure_combat_ready"):
			target.ensure_combat_ready()
	else:
		# Apply real encounter boss/enemy HP & Poise profile BEFORE execute_ambush_strike so ambush hits true stats & carries over cleanly!
		var enc_map_pre: Dictionary = _data.get("encounter_enemies", {}) as Dictionary
		if enc_map_pre.has(named_enc):
			for ed_pv in (enc_map_pre[named_enc] as Array):
				if ed_pv is Dictionary and String((ed_pv as Dictionary).get("id", "")) == match_enc_uid:
					if not is_ch1_boss_shell:
						if target in _town_npcs:
							_town_npcs.erase(target)
						if not (target in _enemies):
							_enemies.append(target)
					if not _enemy_initial_states.has(t_uid):
						_enemy_initial_states[t_uid] = {"pos": target.position, "facing": target._facing_world}
					target.set_meta("encounter_id", named_enc)
					_apply_encounter_enemy_profile(target, ed_pv as Dictionary, target.has_meta("_encounter_profile_applied"))
					if is_ch1_boss_shell:
						target.is_npc = true
					_ensure_unit_combat_widgets(target)
					break
		elif target.has_method("ensure_combat_ready"):
			target.ensure_combat_ready()

	var anchor_pos: Vector3 = attacker.position as Vector3
	var diff := Vector3(float(target.position.x) - float(attacker.position.x), 0.0, float(target.position.z) - float(attacker.position.z))
	if diff.length() > 2.4:
		var dir_n := diff.normalized()
		attacker.position = Vector3(float(target.position.x) - dir_n.x * 1.85, float(target.position.y), float(target.position.z) - dir_n.z * 1.85)
	attacker.set_facing_dir(diff)
	var is_st: bool = _stealth_sys.is_unit_stealthed(attacker)
	var is_bh: bool = _stealth_sys.is_behind_target(attacker.position, target)
	var res: Dictionary = _stealth_sys.execute_ambush_strike(attacker, target, is_st, is_bh, _combat_vfx, _sfx)
	_sync_stealth_button_ui()
	# Defer corpse loot spawn for Ch1 boss shells until start_named_encounter transfers death to canonical Boss (prevents twin satchels!)
	if not is_ch1_boss_shell:
		_spawn_corpse_loots_for_dead_enemies()
	var mode := String(res.get("mode", "shaken"))
	if mode == "none":
		mode = "normal"

	if not named_enc.is_empty():
		var enc_r: Dictionary = start_named_encounter(named_enc, mode, target)
		if is_ch1_boss_shell:
			_spawn_corpse_loots_for_dead_enemies()
		if _in_battle:
			_push_combat_log(String(res.get("log", "先手奇袭爆发遭遇战！")))
		elif not bool(enc_r.get("ok", false)):
			# Ambush one-shotted the final living foe of this named encounter — award victory flag & settle cleanly!
			if named_enc == "inn_2f":
				_flags["inn_battle_won"] = true
			elif named_enc == "cellar":
				_flags["cellar_battle_won"] = true
			elif named_enc == "yanyu_boat_ambush":
				_flags["enc_win_yanyu_boat"] = true
				_flags["yanyu_boat_battle_won"] = true
				_mark_ch1_boss_npc_defeated("liqi_assassin_npc")
			elif named_enc == "yanyu_watergate":
				_flags["enc_win_yanyu_watergate"] = true
				_flags["yanyu_watergate_battle_won"] = true
				_mark_ch1_boss_npc_defeated("yan_tieyi_npc")
			if _stealth_sys != null:
				_stealth_sys.clear_all_stealth(_party)
				_sync_stealth_button_ui()
			_spawn_corpse_loots_for_dead_enemies()
			_sync_quests_and_hud()
			trigger_autosave("暗影伏诛")
			_on_crpg_log_message(String(res.get("log", "暗影偷袭一击毙敌！")))
		return

	# M5.6 P0-3 & P1-2: Filter living foes for this encounter; if ambush killed the last foe, settle immediately without entering 0-enemy battle!
	var living_local: Array = []
	if is_local_npc_fight:
		for lu in local_roster:
			if lu != null and is_instance_valid(lu) and bool(lu.alive):
				living_local.append(lu)
		if living_local.is_empty():
			_active_battle_enemies.clear()
			if _stealth_sys != null:
				_stealth_sys.clear_all_stealth(_party)
				_sync_stealth_button_ui()
			_spawn_corpse_loots_for_dead_enemies()
			_sync_quests_and_hud()
			attacker.spawn_popup("暗影伏诛!", Color(1.0, 0.88, 0.42), 1.48)
			_on_crpg_log_message("先手偷袭当场击杀全部目标，战事已决（可搜刮遗物）！")
			_refresh_party_ui()
			return
		_enter_battle(mode, target, living_local, anchor_pos)
	else:
		_enter_battle(mode, target)
	if _in_battle:
		_push_combat_log(String(res.get("log", "先手偷袭开战！")))
	else:
		_on_crpg_log_message(String(res.get("log", "暗影偷袭一击毙敌！")))


func _spawn_corpse_loots_for_dead_enemies() -> void:
	if _stealth_sys == null or _items_db == null:
		return
	var any_key_npc_died := false
	var last_dead_name := ""
	for e in (_enemies + _town_npcs):
		if e == null or not is_instance_valid(e):
			continue
		if not bool(e.alive):
			if bool(e.get_meta("scripted_removed", false)):
				continue
			# P1-B: Encounters with post-victory disposition dialogue (e.g. Ch3 spare/cripple/kill)
			# defer lethal flags & death hooks to the dialogue action instead of auto-killing at 0 HP!
			var unit_enc_id := String(e.get_meta("encounter_id", ""))
			if unit_enc_id.is_empty() and _in_battle and (e in _active_battle_enemies):
				unit_enc_id = _active_encounter_id
			if not unit_enc_id.is_empty() and _encounter_victory_dialogue.has(unit_enc_id):
				continue
			var uid := String(e.unit_id)
			var dflag := "npc_dead_%s" % uid
			if uid in KEY_FALLBACK_NPC_IDS:
				if not bool(_flags.get(dflag, false)):
					_flags[dflag] = true
					any_key_npc_died = true
					last_dead_name = String(e.display_name)
			elif uid in DIALOGUE_OWNER_NPC.values() or _has_npc_dead_hook(uid):
				_flags[dflag] = true
			_trigger_npc_dead_hook(uid)
			if not e.has_meta("corpse_loot_spawned"):
				e.set_meta("corpse_loot_spawned", true)
				var loot_d: Dictionary = _items_db.extract_corpse_loot(e)
				var blds_corpse: Array = _chunk_mgr.all_cutaway_buildings if _chunk_mgr != null else []
				_stealth_sys.spawn_corpse_loot(e, loot_d, blds_corpse)
	if any_key_npc_died:
		_sync_quests_and_hud()
		_on_crpg_log_message("【遗物留痕】关键人物「%s」已身亡，请查验其遗落行囊中的书信账册续查线索！" % last_dead_name)


func _open_rmb_context_at(mpos: Vector2) -> void:
	if _crpg_menus == null or _items_db == null or _stealth_sys == null or _dos2_tactics == null:
		return
	var pick_pool: Array = (_enemies + _party) if _in_battle else (_enemies + _town_npcs + _party + _reserve_party)
	var picked_u = _dos2_tactics.pick_unit_screen_box(_cam, mpos, pick_pool, Callable(self, "_project_unit_head_2d"))
	if picked_u != null:
		if _sfx != null:
			_sfx.play("ui_click")
		if _in_battle:
			var b_acts: Array[Dictionary] = [
				{"id": "inspect", "label": "查探属性与持有物", "variant": "gold"},
			]
			_crpg_menus.open_context_menu(mpos, picked_u.display_name, "战场目标", b_acts, {"unit": picked_u})
			return
		if picked_u in _enemies:
			var e_acts: Array[Dictionary] = [
				{"id": "ambush", "label": "直接偷袭（暗影先手开战）", "variant": "crimson"},
				{"id": "pickpocket", "label": "妙手窃取", "variant": "gold"},
				{"id": "inspect", "label": "查探属性与持有物", "variant": "ink"},
			]
			if String(picked_u.unit_id) == "boss_cao":
				e_acts.append({"id": "talk", "label": "正面交涉", "variant": "jade"})
			var sub_e := "敌对目标 · " + (String(picked_u.title) if String(picked_u.title) != "" else "九幽盐帮")
			_crpg_menus.open_context_menu(mpos, picked_u.display_name, sub_e, e_acts, {"unit": picked_u})
			return
		if picked_u in _town_npcs:
			var inv: Dictionary = _items_db.get_or_init_unit_inventory(picked_u)
			var n_acts: Array[Dictionary] = [
				{"id": "talk", "label": "交谈", "variant": "jade"},
				{"id": "inspect", "label": "查探持有物", "variant": "ink"},
				{"id": "pickpocket", "label": "妙手窃取", "variant": "gold"},
			]
			if bool(inv.get("is_merchant", false)):
				n_acts.append({"id": "trade", "label": "易物交易", "variant": "gold"})
			n_acts.append({"id": "ambush", "label": "强袭开战", "variant": "crimson"})
			var town_tag := "烟雨镇民" if float(picked_u.position.x) >= 110.0 else "青溪镇民"
			var sub_n := "%s · 商贩" % town_tag if bool(inv.get("is_merchant", false)) else town_tag
			_crpg_menus.open_context_menu(mpos, picked_u.display_name, sub_n, n_acts, {"unit": picked_u})
			return
		if picked_u in _reserve_party:
			var r_acts: Array[Dictionary] = [
				{"id": "talk_reserve", "label": "搭话 / 唤回出战", "variant": "jade"},
				{"id": "open_roster", "label": "江湖编队 [P]", "variant": "gold"},
				{"id": "inspect", "label": "查探属性与装备", "variant": "ink"},
			]
			_crpg_menus.open_context_menu(mpos, picked_u.display_name, "替补同袍 · 客栈休整", r_acts, {"unit": picked_u})
			return
		if picked_u in _party:
			var p_acts: Array[Dictionary] = [
				{"id": "inspect", "label": "查探属性与持有物", "variant": "jade"},
				{"id": "open_inv", "label": "打开行囊装备 [I]", "variant": "gold"},
				{"id": "open_roster", "label": "江湖编队 [P]", "variant": "ink"},
			]
			_crpg_menus.open_context_menu(mpos, picked_u.display_name, "同袍伙伴", p_acts, {"unit": picked_u})
			return

	if not _in_battle:
		var cnt: Dictionary = _stealth_sys.pick_container_screen(_cam, mpos, 60.0)
		if not cnt.is_empty():
			if _sfx != null:
				_sfx.play("ui_click")
			var is_priv: bool = bool(cnt.get("is_private", false))
			var is_locked: bool = bool(cnt.get("locked", false))
			var is_corpse: bool = String(cnt.get("kind", "")) == "corpse"
			var sub_c := "战利遗物" if is_corpse else ("上锁私产" if (is_locked and is_priv) else ("上锁箱匣" if is_locked else ("私产箱匣" if is_priv else "可搜刮箱匣")))
			var c_acts: Array[Dictionary] = [
				{"id": "loot_container", "label": "搜刮 / 撬锁", "variant": "crimson" if is_priv else "gold"},
			]
			_crpg_menus.open_context_menu(mpos, String(cnt.get("name", "箱匣")), sub_c, c_acts, {"container": cnt})


func _on_context_action_chosen(action_id: String, target_data: Dictionary) -> void:
	if _party.is_empty():
		return
	var leader = _party[_active_party_idx]
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	match action_id:
		"talk":
			var tu = target_data.get("unit", null)
			if tu == null or not is_instance_valid(tu):
				return
			var did := _find_dialogue_id_for_unit(tu)
			if did != "" and _data.get("dialogues", {}).has(did):
				_open_crpg_dialogue(did)
			else:
				var line := "客官慢走，青溪渡近日风声紧，小心行事。"
				if tu.has_meta("dialogue_barks"):
					var barks: Array = tu.get_meta("dialogue_barks") as Array
					if not barks.is_empty():
						line = String(barks[randi() % barks.size()])
				tu.show_bark(line, 3.6, Color(0.95, 0.96, 0.90))
				_on_crpg_log_message("%s：「%s」" % [String(tu.display_name), line])
		"inspect":
			var tu = target_data.get("unit", null)
			if tu != null and is_instance_valid(tu):
				_crpg_menus.open_inspect(leader, tu, _items_db, tu in _enemies, _in_battle)
		"open_inv":
			var tu = target_data.get("unit", null)
			var p_i := _party.find(tu) if tu != null else _active_party_idx
			_crpg_menus.open_inventory(_party, p_i if p_i >= 0 else _active_party_idx, _items_db, _in_battle)
		"talk_reserve":
			var tu = target_data.get("unit", null)
			if tu != null and is_instance_valid(tu):
				_open_reserve_companion_dialogue(tu)
		"open_roster":
			_toggle_party_roster_action()
		"pickpocket":
			var tu = target_data.get("unit", null)
			if tu == null or not is_instance_valid(tu) or not tu.alive:
				return
			var watchers: Array = _enemies + _town_npcs
			var dist := Vector2(float(leader.position.x) - float(tu.position.x), float(leader.position.z) - float(tu.position.z)).length()
			var is_st: bool = _stealth_sys.is_unit_stealthed(leader)
			var is_bh: bool = _stealth_sys.is_behind_target(leader.position, tu)
			# M5.6 P1-3: Enforce stealth cooldown & genuine can_pickpocket() check (no cooldown bypass or frontal pickpocket!)
			if not is_st and not is_bh:
				if _stealth_cooldown_sec > 0.01:
					if _sfx != null:
						_sfx.play("ui_cancel")
					leader.spawn_popup("隐匿冷却 %.1fs" % _stealth_cooldown_sec, Color(1.0, 0.56, 0.36), 1.18)
					_on_crpg_log_message("行迹刚露，%.1f 秒后方可再度潜行窃取！" % _stealth_cooldown_sec)
					return
				_stealth_sys.set_stealth(leader, true, watchers, space)
				_sync_stealth_button_ui()
				leader.spawn_popup("请先潜行绕后!", Color(1.0, 0.78, 0.32), 1.25)
				_on_crpg_log_message("请先按 [C] 潜行并绕至目标背后再施展妙手窃取！（已为您开启视线锥）")
			elif dist <= 3.6:
				var pp_chk: Dictionary = _stealth_sys.can_pickpocket(leader, tu, watchers, space)
				if not bool(pp_chk.get("ok", false)):
					if _sfx != null:
						_sfx.play("ui_cancel")
					var r_pp := String(pp_chk.get("reason", "正被目标盯住，无法下手！"))
					leader.spawn_popup("无法下手!", Color(1.0, 0.52, 0.36), 1.20)
					_on_crpg_log_message(r_pp)
					return
				_crpg_menus.open_pickpocket(leader, tu, _items_db, _stealth_sys, watchers, space, _party)
			else:
				var back_dir: Vector3 = -_stealth_sys.get_unit_facing(tu)
				_explore_click_target = (tu.position as Vector3) + back_dir * 1.9
				_explore_click_active = true
				_explore_click_poi = {}
				_explore_click_container = {}
				_pending_pickpocket_target = tu
				_pending_ambush_target = null
				_on_crpg_log_message("正在潜行接近【%s】背后，到位后自动开启妙手探囊……" % String(tu.display_name))
		"ambush", "sneak_attack":
			var tu = target_data.get("unit", null)
			if tu == null or not is_instance_valid(tu) or not tu.alive:
				return
			var dist := Vector2(float(leader.position.x) - float(tu.position.x), float(leader.position.z) - float(tu.position.z)).length()
			if dist <= 4.2:
				_perform_exploration_ambush(leader, tu)
			else:
				_explore_click_target = tu.position as Vector3
				_explore_click_active = true
				_explore_click_poi = {}
				_explore_click_container = {}
				_pending_ambush_target = tu
				_pending_pickpocket_target = null
				_on_crpg_log_message("正在疾步近身突袭【%s】……" % String(tu.display_name))
		"trade":
			var tu = target_data.get("unit", null)
			if tu != null and is_instance_valid(tu):
				var inv: Dictionary = _items_db.get_or_init_unit_inventory(tu)
				_crpg_menus.open_trade(tu.display_name, inv, _items_db)
		"loot_container":
			var cnt: Dictionary = target_data.get("container", {}) as Dictionary
			if cnt.is_empty():
				return
			var cp: Vector3 = cnt["pos"] as Vector3
			var dist := Vector2(float(leader.position.x) - cp.x, float(leader.position.z) - cp.z).length()
			if dist <= 3.6:
				_crpg_menus.open_loot_container(cnt, _items_db, _party, _active_party_idx, _stealth_sys)
			else:
				_explore_click_target = cp
				_explore_click_active = true
				_explore_click_poi = {}
				_explore_click_container = cnt
				_pending_pickpocket_target = null
				_pending_ambush_target = null
		"container_unlocked":
			_sync_quests_and_hud(false)
		"private_loot_taken":
			var watchers: Array = _enemies + _town_npcs
			var spot_r: Dictionary = _stealth_sys.check_spotted(leader.position, watchers, space, leader)
			if bool(spot_r.get("spotted", false)):
				var witness = spot_r.get("spotter", null)
				var cnt: Dictionary = target_data.get("container", {}) as Dictionary
				var st_item: Dictionary = target_data.get("stolen_item", {}) as Dictionary
				var disp_nm: String = String(st_item.get("name", String(cnt.get("name", "私产财物"))))
				_crpg_menus.open_caught_modal(witness, disp_nm, _party, st_item, _items_db)
			_sync_quests_and_hud(false)


func _on_inventory_use_in_battle(unit, item_id: String) -> void:
	if not _in_battle or _battle_busy or _turn_order.is_empty() or _turn_idx >= _turn_order.size() or _items_db == null:
		return
	var caster = _turn_order[_turn_idx]
	if caster == null or not bool(caster.alive) or not caster.is_player or caster.is_moving_tactical():
		return
	if _items_db.count_item(item_id) <= 0:
		return

	var idef: Dictionary = _items_db.get_item_def(item_id)
	var iname := String(idef.get("name", item_id))
	var ce: Dictionary = idef.get("combat_effect", {}) as Dictionary
	var cat := String(idef.get("category", ""))
	var ap_c := maxi(1, int(ce.get("ap_cost", 1)))
	if caster.ap < ap_c:
		if _sfx != null:
			_sfx.play("ui_cancel")
		_push_combat_log("气力不足（施用【%s】需 %d AP）。" % [iname, ap_c])
		return

	if cat == "consumable" or bool(ce.get("stealth_grant", false)) or (int(ce.get("heal", 0)) > 0 or int(ce.get("qi_gain", 0)) > 0 or int(ce.get("poise_restore", 0)) > 0):
		var target_ally = unit if (unit != null and is_instance_valid(unit) and unit.alive and unit.is_player) else caster
		caster.ap -= ap_c
		_items_db.remove_item(item_id, 1, false)
		var hv := int(ce.get("heal", 0))
		var qv := int(ce.get("qi_gain", 0))
		var pv := int(ce.get("poise_restore", 0))
		if hv > 0:
			target_ally.heal(hv)
		if qv > 0:
			target_ally.qi = mini(target_ally.max_qi, target_ally.qi + qv)
			target_ally.spawn_popup("+%d 真气" % qv, Color(0.42, 0.88, 1.0), 1.18)
		if pv > 0:
			target_ally.poise = mini(target_ally.max_poise, target_ally.poise + pv)
			target_ally.broken_turns = 0
			target_ally.spawn_popup("+%d 架势" % pv, Color(0.98, 0.86, 0.42), 1.18)
		if bool(ce.get("cure_poison", false)):
			target_ally.poison_turns = 0
			target_ally.spawn_popup("涤除毒瘴!", Color(0.45, 0.96, 0.72), 1.18)
		if bool(ce.get("stealth_grant", false)) and _stealth_sys != null:
			var space := get_world_3d().direct_space_state if get_world_3d() != null else null
			_stealth_sys.set_stealth(caster, true, _get_battle_enemies(), space)
			caster.set_meta("combat_stealth_crit", true)
			caster.spawn_popup("迷烟遁影 · 1.4x!", Color(0.56, 0.92, 1.0), 1.30)
			_sync_stealth_button_ui()
		if _sfx != null:
			_sfx.play("qinggong" if bool(ce.get("stealth_grant", false)) else "heal_chime")
		if _combat_vfx != null:
			_combat_vfx.play_stance_aura_burst(target_ally.position, Color(0.36, 0.94, 0.78))
		target_ally.refresh_status_label()
		_push_combat_log("%s耗 %d AP 使用【%s】！" % [caster.display_name, ap_c, iname])
		_refresh_battle_ui()
		return

	# Throwable item (con_huadiao, con_thunder_bomb, con_poison_dart): validate range & AP BEFORE consuming item!
	var battle_foes: Array = _get_battle_enemies()
	var throw_rng := float(ce.get("range", 8.0))
	var tgt = _hovered_unit if (_hovered_unit != null and is_instance_valid(_hovered_unit) and _hovered_unit.alive and (_hovered_unit in battle_foes)) else null
	if tgt == null:
		var best_d := 999.0
		for e in battle_foes:
			if e.alive:
				var d := Vector2(float(e.position.x) - float(caster.position.x), float(e.position.z) - float(caster.position.z)).length()
				if d < best_d:
					best_d = d
					tgt = e
	if tgt == null:
		return
	var tgt_dist := Vector2(float(tgt.position.x) - float(caster.position.x), float(tgt.position.z) - float(caster.position.z)).length()
	if tgt_dist > throw_rng:
		if _sfx != null:
			_sfx.play("ui_cancel")
		_push_combat_log("【%s】超出投掷射程 %.1fm（距%s %.1fm，未消耗物品与气力）！" % [iname, throw_rng, String(tgt.display_name), tgt_dist])
		return
	caster.ap -= ap_c
	_items_db.remove_item(item_id, 1, false)
	var tpos: Vector3 = tgt.position as Vector3
	var surf := String(ce.get("surface", ""))
	var sr := float(ce.get("surface_radius", 2.4))
	var dmg := int(ce.get("dmg", 14))
	var pdmg := int(ce.get("poise_dmg", 10))
	caster.play_attack_lunge(tpos, false)
	if _sfx != null:
		_sfx.play("fire_burst" if surf == "fire" else ("jar_shatter" if surf == "alcohol" else "ice_needle"))
	if _combat_vfx != null:
		_combat_vfx.play_projectile_arc(caster.position, tpos, "yang_flame_sword" if surf == "fire" else "throw_wine")
	if surf != "":
		_surface_grid.check_and_shatter_jars(tpos, sr)
		_surface_grid.add_surface(surf, tpos, sr, 4)
	var hit_cnt := 0
	for e in battle_foes:
		if e.alive and Vector2(float(e.position.x) - tpos.x, float(e.position.z) - tpos.z).length() <= sr + 0.55:
			var r_t: Dictionary = e.apply_damage(dmg, pdmg)
			e.play_hit_recoil(tpos, bool(r_t["broke"]))
			hit_cnt += 1
	_push_combat_log("%s耗 %d AP 掷出【%s】命中 %d 敌（铺设 %s 地表）！" % [caster.display_name, ap_c, iname, hit_cnt, surf if surf != "" else "暗器"])
	_spawn_corpse_loots_for_dead_enemies()
	_check_battle_end()
	_refresh_battle_ui()


func _on_steal_caught_resolved(resolution: String, victim, stolen_item: Dictionary) -> void:
	var vname := String(victim.display_name) if (victim != null and is_instance_valid(victim)) else "失主"
	match resolution:
		"bluff":
			if _sfx != null:
				_sfx.play("ui_click")
			if victim != null and is_instance_valid(victim):
				victim.show_bark("哼，暂且信你这一回，离我远点！", 3.4, Color(0.98, 0.88, 0.62))
			_on_crpg_log_message("【机变糊弄】成功打消了%s的疑心！" % vname)
		"intimidate":
			if _sfx != null:
				_sfx.play("poise_break")
			if victim != null and is_instance_valid(victim):
				victim.show_bark("原来是灰道查案的大人……小人失礼了！", 3.4, Color(0.96, 0.78, 0.52))
			_on_crpg_log_message("【威势压服】震慑住了%s，此事就此作罢！" % vname)
		"bribe_return":
			# M5.6 P1-3: Never allow 0-silver freeloading and NEVER deduct player's own legitimately owned items!
			if _items_db != null:
				if int(_items_db.silver) < 15:
					if _sfx != null:
						_sfx.play("ui_cancel")
					_on_crpg_log_message("现银不足 15 两，赔礼失败！%s大怒拔刃！" % vname)
					_on_steal_caught_resolved("fight", victim, stolen_item)
					return
				_items_db.silver -= 15
				if bool(stolen_item.get("actually_stolen", false)):
					var ret_silver: int = int(stolen_item.get("amount", stolen_item.get("silver", 0)))
					if ret_silver > 0:
						var give_s: int = mini(ret_silver, int(_items_db.silver))
						_items_db.silver -= give_s
						if victim != null and is_instance_valid(victim):
							var vinv_s: Dictionary = _items_db.get_or_init_unit_inventory(victim)
							vinv_s["silver"] = int(vinv_s.get("silver", 0)) + give_s
					var sid := String(stolen_item.get("id", ""))
					var sqty := maxi(1, int(stolen_item.get("qty", 1)))
					if sid != "" and _items_db.remove_stolen_only(sid, sqty):
						if victim != null and is_instance_valid(victim):
							var vinv: Dictionary = _items_db.get_or_init_unit_inventory(victim)
							(vinv["items"] as Array).append({"id": sid, "qty": sqty, "alert": _items_db.get_item_alert(sid)})
					var batch_arr: Array = stolen_item.get("batch", []) as Array
					for raw_b in batch_arr:
						var bd: Dictionary = raw_b as Dictionary
						var bid := String(bd.get("id", ""))
						var bqty := maxi(1, int(bd.get("qty", 1)))
						if bid != "" and _items_db.remove_stolen_only(bid, bqty):
							if victim != null and is_instance_valid(victim):
								var vinv_b: Dictionary = _items_db.get_or_init_unit_inventory(victim)
								(vinv_b["items"] as Array).append({"id": bid, "qty": bqty, "alert": _items_db.get_item_alert(bid)})
			if _sfx != null:
				_sfx.play("ui_click")
			if victim != null and is_instance_valid(victim):
				victim.show_bark("看在银子份上，今日饶你一遭！", 3.4, Color(0.96, 0.88, 0.60))
			_on_crpg_log_message("归还赃物并赔礼 15 两碎银，平息了%s的怒火。" % vname)
			_refresh_party_ui()
			_sync_quests_and_hud()
		"fight":
			if victim != null and is_instance_valid(victim):
				var v_uid := String(victim.unit_id)
				var named_enc := ""
				if v_uid in ["qian_suanpan", "inn2f_spy", "inn2f_bodyguard"]:
					named_enc = "inn_2f"
				elif v_uid in ["cellar_overseer", "cellar_alchemist", "cellar_crossbow"]:
					named_enc = "cellar"
				elif v_uid in ["liqi_assassin_npc", "liqi_assassin", "xueyi_blade", "yanyu_salt_enforcer", "yanyu_boat_archer"]:
					named_enc = "yanyu_boat_ambush"
				elif v_uid in ["yan_tieyi_npc", "yan_tieyi", "watergate_guard", "watergate_alchemist"]:
					named_enc = "yanyu_watergate"
				if not named_enc.is_empty():
					victim.show_bark("大胆蟊贼，敢在老子眼皮底下动手！", 3.2, Color(1.0, 0.52, 0.42))
					var enc_res: Dictionary = start_named_encounter(named_enc, "normal")
					if bool(enc_res.get("ok", false)) or _in_battle:
						_push_combat_log("行窃败露撕破脸！与%s原地爆发遭遇战！" % vname)
						return
			var fight_roster: Array = []
			var fight_anchor: Vector3 = _party[_active_party_idx].position if not _party.is_empty() else Vector3(-8.8, 0.15, 0.0)
			if victim != null and is_instance_valid(victim):
				fight_roster = _provoke_unit_into_combat(victim, true)
				victim.show_bark("大胆蟊贼，吃我一刀！", 3.2, Color(1.0, 0.52, 0.42))
				fight_anchor = _party[_active_party_idx].position if not _party.is_empty() else (victim.position as Vector3)
			_enter_battle("normal", victim, fight_roster, fight_anchor)
			_push_combat_log("行窃败露撕破脸！与%s原地拔刃交锋！" % vname)


func _on_crpg_menus_state_changed(_any_open: bool) -> void:
	_refresh_party_ui()
	_sync_quests_and_hud(false)
	if _in_battle:
		_refresh_battle_ui()


func _on_crpg_log_message(msg: String) -> void:
	if msg.is_empty():
		return
	_last_crpg_log = msg
	if _in_battle:
		_push_combat_log(msg)
	else:
		if _battle_log_lbl != null:
			_battle_log_lbl.text = msg
		if _explore_log_panel != null and _explore_log_lbl != null:
			_explore_log_lbl.text = msg
			_explore_log_timer = 5.5
			_explore_log_panel.modulate.a = 1.0
			_explore_log_panel.visible = not _hide_all_hud_for_base


func _update_camera() -> void:
	var shake_off := Vector3.ZERO
	if _cam_shake_amp > 0.002:
		shake_off = Vector3(sin(_t * 68.0), cos(_t * 53.0) * 0.65, sin(_t * 47.0 + 1.3)) * _cam_shake_amp
	_cam_pivot.position = _focus + shake_off
	_cam_pivot.rotation_degrees = Vector3(_pitch_deg, _yaw_deg, 0.0)
	if _cam_attrs != null:
		var dof_in_att: float = 0.25 if (_in_battle or not _active_cutaway_id.is_empty()) else 1.0
		var dof_base: float = 0.055
		if _art_polish:
			# 美术质感轮：探索时远景虚化加强；战斗/剖切时保留一半（原来只剩 1/4，几乎看不出）
			dof_base = 0.085
			dof_in_att = 0.5 if (_in_battle or not _active_cutaway_id.is_empty()) else 1.0
		_cam_attrs.dof_blur_far_distance = maxf(18.0, _dist + 16.0)
		_cam_attrs.dof_blur_near_distance = maxf(3.0, _dist * 0.34)
		_cam_attrs.dof_blur_amount = dof_base * dof_in_att
	_cam.position = Vector3(0.0, 0.0, _dist)


func _raycast_ground(screen_pos: Vector2) -> Dictionary:
	var from := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return hit
	if absf(dir.y) > 0.001:
		var t := (0.1 - from.y) / dir.y
		if t > 0.0:
			return {"position": from + dir * t}
	return {}


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
		return
	if _is_defeat_overlay_open():
		if event is InputEventKey:
			var dk := event as InputEventKey
			if dk.pressed and not dk.echo:
				if _is_crpg_modal_open():
					if dk.physical_keycode in [KEY_ESCAPE, KEY_K]:
						_crpg_menus.close_all_modals()
					return
				if dk.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
					_recover_from_defeat()
				elif dk.physical_keycode == KEY_F9:
					var lr_d: Dictionary = quick_load_game()
					if not bool(lr_d.get("ok", false)):
						_toggle_save_load_action()
				elif dk.physical_keycode == KEY_K:
					_toggle_save_load_action()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_ALT:
			_alt_highlight_on = k.pressed
			_update_alt_pills()
			_refresh_party_ui()
			return
		if not k.pressed or k.echo:
			return
		if k.physical_keycode == KEY_M or (k.physical_keycode == KEY_ESCAPE and _world_map_ui.visible):
			if _world_map_ui.visible:
				_world_map_ui.close_map()
			elif not _in_battle and not _dialogue_ui.is_open() and not _is_crpg_modal_open():
				_open_world_map_action()
			return
		if _world_map_ui.visible:
			return
		if _dialogue_ui.is_open():
			_dialogue_ui.handle_shortcut_key(k.physical_keycode)
			return
		var caught_open: bool = (_crpg_menus != null and String(_crpg_menus._active_mode) == "caught")
		if k.physical_keycode == KEY_I:
			if not caught_open and not (_in_battle and _battle_busy):
				_toggle_inventory_action()
			return
		if k.physical_keycode == KEY_J:
			if not caught_open and not (_in_battle and _battle_busy):
				_toggle_quest_log_action()
			return
		if k.physical_keycode == KEY_P:
			if not caught_open and not (_in_battle and _battle_busy):
				_toggle_party_roster_action()
			return
		if k.physical_keycode == KEY_K:
			if not caught_open and not (_in_battle and _battle_busy):
				_toggle_save_load_action()
			return
		if k.physical_keycode == KEY_F5:
			if not caught_open and not (_in_battle and _battle_busy) and not _is_crpg_modal_open():
				quick_save_game()
			return
		if k.physical_keycode == KEY_F9:
			if not caught_open and not (_in_battle and _battle_busy):
				quick_load_game()
			return
		if k.physical_keycode == KEY_N:
			if _audio_dir != null:
				var muted_now: bool = _audio_dir.toggle_all_mute()
				var n_msg := "【丝竹音画】已切换为：%s（按 [N] 或打开 [K] 随时调整）" % ("静音" if muted_now else "开启")
				_on_crpg_log_message(n_msg)
				if _crpg_menus != null and String(_crpg_menus._active_mode) == "save_load":
					var sv_chk_n := _can_save_game_now()
					_crpg_menus.open_save_load(WuxiaSaveSystemScript.list_slots(_save_base_dir), not bool(sv_chk_n["ok"]), _get_audio_ui_snapshot(), n_msg, Color(0.42, 0.92, 0.78), String(sv_chk_n.get("hdr", "")))
			return
		if _is_crpg_modal_open():
			if k.physical_keycode == KEY_ESCAPE and String(_crpg_menus._active_mode) != "caught":
				_crpg_menus.close_all_modals()
			return

		if WuxiaChineseBuildingKit.ART_POLISH and _in_battle and HOTBAR_KEYCODES.has(int(k.physical_keycode)):
			if not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
				_hotbar_select_col(HOTBAR_KEYCODES.find(int(k.physical_keycode)))
			return

		match k.physical_keycode:
			KEY_C:
				_toggle_stealth_action()
			KEY_F:
				_trigger_quick_ambush()
			KEY_R:
				_try_battle_flee()
			KEY_V:
				if not _in_battle:
					_apply_lighting_mood(not _dusk_mode)
			KEY_G:
				_cycle_story_cg()
			KEY_Q:
				_yaw_deg -= 45.0
			KEY_E:
				if not _in_battle and not _active_interact.is_empty():
					if String(_active_interact.get("kind", "")) == "reserve":
						var ru = _active_interact.get("unit", null)
						if ru != null and is_instance_valid(ru):
							_open_reserve_companion_dialogue(ru)
					else:
						var did := String(_active_interact.get("dialogue_id", ""))
						if _data.get("dialogues", {}).has(did):
							_open_crpg_dialogue(did)
				else:
					_yaw_deg += 45.0
			KEY_TAB:
				if not _in_battle:
					_toggle_split_party()
			KEY_B:
				if not _in_battle:
					_trigger_contextual_battle_hotkey()
			KEY_SPACE:
				if _in_battle:
					_end_active_turn()
			KEY_1:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
					_select_skill(String(_turn_order[_turn_idx].move_ids[0]))
				elif not _in_battle:
					_select_party_member(0)
			KEY_2:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
					_select_skill(String(_turn_order[_turn_idx].move_ids[1]))
				elif not _in_battle:
					_select_party_member(1)
			KEY_3:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
					_select_skill(String(_turn_order[_turn_idx].move_ids[2]))
				elif not _in_battle:
					_select_party_member(2)
			KEY_4:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
					_select_skill(String(_turn_order[_turn_idx].move_ids[3]))
				elif not _in_battle:
					_select_party_member(3)
			KEY_5:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
					_select_skill(UNIVERSAL_TACTICAL_MOVES[0])
			KEY_6:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
					_select_skill(UNIVERSAL_TACTICAL_MOVES[1])
			KEY_ESCAPE:
				if _in_battle and _selected_move_id != "":
					_selected_move_id = ""
					_preview_ap_spend = 0
					if _sfx != null:
						_sfx.play("ui_cancel")
					if _dos2_tactics != null:
						_dos2_tactics.hide_all_previews()
					if _combat_vfx != null:
						_combat_vfx.hide_knockback_arc()
					_preview_lbl.visible = false
					if _cursor_pill != null:
						_cursor_pill.visible = false
					_refresh_battle_ui()
			KEY_7:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player:
					_select_skill(UNIVERSAL_TACTICAL_MOVES[2])
			KEY_8:
				if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and bool(_turn_order[_turn_idx].alive) and _turn_order[_turn_idx].is_player and UNIVERSAL_TACTICAL_MOVES.size() >= 4:
					_select_skill(UNIVERSAL_TACTICAL_MOVES[3])

	elif event is InputEventMouseButton and not _world_map_ui.visible and not _dialogue_ui.is_open() and not _is_crpg_modal_open():
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if _in_battle and mb.pressed and _selected_move_id != "":
				_selected_move_id = ""
				_preview_ap_spend = 0
				if _sfx != null:
					_sfx.play("ui_cancel")
				if _dos2_tactics != null:
					_dos2_tactics.hide_all_previews()
				if _combat_vfx != null:
					_combat_vfx.hide_knockback_arc()
				_preview_lbl.visible = false
				if _cursor_pill != null:
					_cursor_pill.visible = false
				_refresh_battle_ui()
				return
			if mb.pressed:
				_rmb_press_pos = mb.position
				_dragging_rmb = true
				_last_mouse = mb.position
			else:
				_dragging_rmb = false
				if mb.position.distance_to(_rmb_press_pos) < 7.0:
					_open_rmb_context_at(mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_mmb = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_dist = clampf(_target_dist * 0.90, 11.0, 58.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_dist = clampf(_target_dist / 0.90, 11.0, 58.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _in_battle and not _battle_busy:
				_handle_battle_click(mb.position)
			elif not _in_battle:
				# M5 Exploration Left-Click: Containers/Corpse Loot FIRST, then Stealthed Unit Action, then Ground/POI Walk!
				var leader_l = _party[_active_party_idx]
				if _stealth_sys != null:
					var cnt_l: Dictionary = _stealth_sys.pick_container_screen(_cam, mb.position, 54.0)
					if not cnt_l.is_empty():
						var cp_l: Vector3 = cnt_l["pos"] as Vector3
						var d_cnt := Vector2(float(leader_l.position.x) - cp_l.x, float(leader_l.position.z) - cp_l.z).length()
						if _sfx != null:
							_sfx.play("ui_click")
						if d_cnt <= 3.5:
							_crpg_menus.open_loot_container(cnt_l, _items_db, _party, _active_party_idx, _stealth_sys)
						else:
							_explore_click_target = cp_l
							_explore_click_container = cnt_l
							_explore_click_poi = {}
							_pending_pickpocket_target = null
							_pending_ambush_target = null
							_explore_click_active = true
							if _dos2_tactics != null:
								_dos2_tactics.render_hover_ring(cp_l, Color(0.96, 0.80, 0.36, 0.82), 0.72, true)
						return
					if _stealth_sys.is_unit_stealthed(leader_l) and _dos2_tactics != null:
						var picked_st = _dos2_tactics.pick_unit_screen_box(_cam, mb.position, _enemies + _town_npcs, Callable(self, "_project_unit_head_2d"))
						if picked_st != null:
							if picked_st in _enemies:
								_on_context_action_chosen("ambush", {"unit": picked_st})
								return
							elif picked_st in _town_npcs:
								_on_context_action_chosen("pickpocket", {"unit": picked_st})
								return
				var space_e := get_world_3d().direct_space_state if get_world_3d() != null else null
				var max_ye := -0.8 if _active_cutaway_floor == -1 else (6.8 if _active_cutaway_floor == 2 else 3.2)
				var hit_e: Dictionary = _dos2_tactics.raycast_walkable_ground(_cam, mb.position, space_e, max_ye) if (_dos2_tactics != null and space_e != null) else _raycast_ground(mb.position)
				if not hit_e.is_empty():
					var wp_e: Vector3 = hit_e["position"] as Vector3
					_explore_click_poi = {}
					_explore_click_container = {}
					_pending_pickpocket_target = null
					_pending_ambush_target = null
					for poi_c: Dictionary in _pois:
						var did_pc := String(poi_c.get("dialogue_id", ""))
						if _is_dialogue_blocked_by_dead_npc(did_pc) or _is_dialogue_blocked_by_provoked_npc(did_pc):
							continue
						var pp_c: Vector3 = poi_c["pos"] as Vector3
						if Vector2(pp_c.x - wp_e.x, pp_c.z - wp_e.z).length() <= 2.35 and absf(pp_c.y - wp_e.y) <= 2.4:
							_explore_click_poi = poi_c.duplicate()
							wp_e = pp_c
							break
					if _explore_click_poi.is_empty() and bool(_flags.get("npc_dead_boatman_wu", false)) and _can_solo_boat_depart():
						var dock_cp := Vector3(-8.8, 0.14, 18.8)
						if Vector2(dock_cp.x - wp_e.x, dock_cp.z - wp_e.z).length() <= 2.6 and absf(dock_cp.y - wp_e.y) <= 2.4:
							_explore_click_poi = {"pos": dock_cp, "dialogue_id": "dock_boat_solo_depart"}
							wp_e = dock_cp
					if _explore_click_poi.is_empty() and bool(_flags.get("npc_dead_waiter_xiaoer", false)) and not bool(_flags.get("upstairs_poisoned", false)):
						var hearth_cp := Vector3(-34.6, 0.28, -21.4)
						if Vector2(hearth_cp.x - wp_e.x, hearth_cp.z - wp_e.z).length() <= 2.4 and absf(hearth_cp.y - wp_e.y) <= 2.4:
							_explore_click_poi = {"pos": hearth_cp, "dialogue_id": "kitchen_hearth_solo"}
							wp_e = hearth_cp
					var click_boat_dead: bool = (
						bool(_flags.get("npc_dead_liqi_assassin_npc", false))
						or bool(_flags.get("npc_dead_liqi_assassin", false))
						or bool(_flags.get("enc_dead_liqi_assassin", false))
						or bool(_flags.get("npc_dead_liu_ruyan", false))
					)
					if _explore_click_poi.is_empty() and click_boat_dead and not bool(_flags.get("ch1_duanmai_found", false)):
						var altar_cp := Vector3(220.0, 3.93, -3.5)
						if Vector2(altar_cp.x - wp_e.x, altar_cp.z - wp_e.z).length() <= 2.8 and absf(altar_cp.y - wp_e.y) <= 2.4:
							_explore_click_poi = {"pos": altar_cp, "dialogue_id": "ch1_solo_boat_altar"}
							wp_e = altar_cp
					var click_yan_dead: bool = (
						bool(_flags.get("npc_dead_yan_tieyi_npc", false))
						or bool(_flags.get("npc_dead_yan_tieyi", false))
						or bool(_flags.get("enc_dead_yan_tieyi", false))
					)
					if _explore_click_poi.is_empty() and click_yan_dead and not bool(_flags.get("ch1_watergate_flooded", false)):
						var lever_cp := Vector3(250.0, 0.14, 42.0)
						if Vector2(lever_cp.x - wp_e.x, lever_cp.z - wp_e.z).length() <= 2.8 and absf(lever_cp.y - wp_e.y) <= 2.4:
							_explore_click_poi = {"pos": lever_cp, "dialogue_id": "ch1_solo_watergate_lever"}
							wp_e = lever_cp
					_explore_click_target = wp_e
					_explore_click_active = true
					if _sfx != null:
						_sfx.play("ui_click")
					if _dos2_tactics != null:
						_dos2_tactics.render_hover_ring(wp_e, Color(0.36, 0.92, 0.78, 0.76), 0.62, true)

	elif event is InputEventMouseMotion and not _world_map_ui.visible and not _dialogue_ui.is_open() and not _is_crpg_modal_open():
		var mm := event as InputEventMouseMotion
		if _dragging_rmb:
			var d := mm.position - _last_mouse
			_last_mouse = mm.position
			_yaw_deg -= d.x * 0.28
			_target_pitch_deg = clampf(_target_pitch_deg - d.y * 0.22, -62.0, -22.0)
		elif _dragging_mmb:
			var d := mm.position - _last_mouse
			_last_mouse = mm.position
			_focus_gliding = false
			var pan3 := Vector3(-d.x * 0.04, 0.0, -d.y * 0.04).rotated(Vector3.UP, deg_to_rad(_yaw_deg))
			_focus += pan3
		elif _in_battle and not _battle_busy:
			_last_hover_mouse = mm.position
			if _hover_update_accum >= 0.045:
				_hover_update_accum = 0.0
				_update_battle_hover(mm.position)


func _update_examine_plate(u, jar_info: Dictionary = {}) -> void:
	if _examine_plate == null or _hide_all_hud_for_base:
		return
	if u != null and u.alive:
		_examined_unit = u
		_hide_turn_banner()
		if _art_polish and _battle_top_bar != null and _battle_top_bar.visible:
			# The turn ribbon grows with its cards; keep the examine plate 10px below it instead of a fixed offset.
			var ex_h: float = _examine_plate.offset_bottom - _examine_plate.offset_top
			_examine_plate.offset_top = maxf(86.0, _battle_top_bar.get_rect().end.y + 10.0)
			_examine_plate.offset_bottom = _examine_plate.offset_top + ex_h
		var side_tag := "我方" if u.is_player else ("头目" if u.is_boss else "敌阵")
		_examine_name_lbl.text = "%s" % u.display_name
		_examine_nums_lbl.text = "气血 %d/%d  |  架势 %d/%d" % [u.hp, u.max_hp, u.poise, u.max_poise]
		_examine_hp_fg.color = Color(0.24, 0.80, 0.56) if u.is_player else Color(0.84, 0.28, 0.24)
		_examine_hp_fg.size.x = 456.0 * clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
		_examine_poise_fg.size.x = 0.0 if u.broken_turns > 0 else (456.0 * clampf(float(u.poise) / float(maxi(1, u.max_poise)), 0.0, 1.0))
		var details: Array = u.get_status_detail_list()
		if _examine_status_badge != null and _examine_status_lbl != null:
			if not details.is_empty():
				var first_st: Dictionary = details[0] as Dictionary
				var st_nm := String(first_st.get("name", ""))
				_examine_status_lbl.text = st_nm
				var bg_c := Color(0.76, 0.20, 0.14, 0.96) if st_nm == "破势" else (Color(0.84, 0.40, 0.10, 0.96) if st_nm == "灼烧" else (Color(0.14, 0.48, 0.64, 0.96) if st_nm == "湿身" else Color(0.18, 0.56, 0.28, 0.96)))
				_examine_status_badge.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(bg_c, Color(0.96, 0.92, 0.78, 0.94), 1, 3, 6, 1))
				_examine_status_badge.visible = true
			else:
				_examine_status_lbl.text = side_tag
				var bg_s := Color(0.14, 0.38, 0.34, 0.94) if u.is_player else Color(0.46, 0.16, 0.14, 0.94)
				_examine_status_badge.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(bg_s, Color(0.84, 0.76, 0.56, 0.88), 1, 3, 6, 1))
				_examine_status_badge.visible = true
		if not details.is_empty():
			var parts: Array[String] = []
			for st_d in details:
				parts.append("【%s %d回合】%s" % [String(st_d["name"]), int(st_d["turns"]), String(st_d["hint"])])
			_examine_hint_lbl.text = "弱点提示：" + " · ".join(parts)
		elif u.is_player and u.passive_name != "":
			_examine_hint_lbl.text = "天赋【%s】：%s" % [u.passive_name, u.passive_desc]
		else:
			var cur_act = _turn_order[_turn_idx] if (_in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size()) else null
			if cur_act != null and String(cur_act.unit_id) == "huasanye":
				_examine_hint_lbl.text = "弱点提示：远程暗器享【千机巧手】1.25x 并摸银回 1AP；破势后受击 1.5x"
			elif cur_act != null and String(cur_act.unit_id) == "subanxia":
				_examine_hint_lbl.text = "弱点提示：先泼酒/毒雾再引爆连锁；破除架势后全队输出 1.5x"
			elif cur_act != null and String(cur_act.unit_id) == "luqingshuang":
				_examine_hint_lbl.text = "弱点提示：居高临下或夹击触发【听雪剑意】1.3x 必暴；破势后受击 1.5x"
			elif cur_act != null and String(cur_act.unit_id) == "yinjiuniang":
				_examine_hint_lbl.text = "弱点提示：背击/暗影破势享【影刃追魂】1.25x 并回 10 气；封喉斩杀回 2AP"
			else:
				_examine_hint_lbl.text = "弱点提示：破除架势后受击 1.5x；寒鸦处决 1.75x；崩山推掌击退 3.8m"
		_examine_plate.reset_size()
		_examine_plate.visible = true
	elif not jar_info.is_empty():
		_examined_unit = null
		_hide_turn_banner()
		_examine_name_lbl.text = "花雕酒坛"
		_examine_nums_lbl.text = "完整 · 可击碎"
		if _examine_status_badge != null and _examine_status_lbl != null:
			_examine_status_lbl.text = "互动物"
			_examine_status_badge.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.56, 0.38, 0.14, 0.94), Color(0.95, 0.84, 0.54, 0.94), 1, 3, 6, 1))
			_examine_status_badge.visible = true
		_examine_hp_fg.color = Color(0.86, 0.62, 0.24)
		_examine_hp_fg.size.x = 456.0
		_examine_poise_fg.size.x = 0.0
		_examine_hint_lbl.text = "弱点提示：任意攻击/击退可击碎铺设 2.9m【烈酒】，遇阳炎剑气瞬间燃成烈火海！"
		_examine_plate.visible = true
	else:
		_examined_unit = null
		_examine_plate.visible = false


func _update_battle_hover(mpos: Vector2) -> void:
	if not _in_battle or _turn_order.is_empty() or _turn_idx >= _turn_order.size() or _dos2_tactics == null:
		return
	var cur = _turn_order[_turn_idx]
	if cur == null or not bool(cur.alive) or not cur.is_player or cur.is_moving_tactical():
		return

	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	var max_y := -0.8 if _active_cutaway_floor == -1 else (6.8 if _active_cutaway_floor == 2 else 2.65)
	var b_enemies: Array = _get_battle_enemies()
	var all_units: Array = _party + b_enemies

	# Clear previous hover highlight cheaply (avoid looping every unit on every mouse move)
	var prev_hovered = _hovered_unit
	if prev_hovered != null and is_instance_valid(prev_hovered):
		prev_hovered.set_hover_highlight(false)

	# M4-B Step 1: Accurate Screen-Space Sprite Bounding-Box Picking FIRST (never misses tall -42° sprites!)
	var picked_any = _dos2_tactics.pick_unit_screen_box(_cam, mpos, all_units, Callable(self, "_project_unit_head_2d"))
	var wpos: Vector3
	if picked_any != null:
		wpos = picked_any.position as Vector3
	else:
		var hit: Dictionary = _dos2_tactics.raycast_walkable_ground(_cam, mpos, space, max_y)
		if hit.is_empty():
			_dos2_tactics.hide_all_previews()
			if _cursor_pill:
				_cursor_pill.visible = false
			return
		wpos = hit["position"] as Vector3

	if picked_any == null:
		var best_u_d := 1.48
		for u_chk in all_units:
			if not u_chk.alive:
				continue
			var d2 := Vector2(float(u_chk.position.x) - wpos.x, float(u_chk.position.z) - wpos.z).length()
			if d2 < best_u_d:
				best_u_d = d2
				picked_any = u_chk

	_hovered_unit = picked_any
	var picked_jar: Dictionary = {}
	if picked_any != null:
		picked_any.set_hover_highlight(true)
		if picked_any != prev_hovered or not _examine_plate.visible:
			_update_examine_plate(picked_any)
	else:
		for j: Dictionary in _surface_grid.get_intact_jars():
			var jp: Vector3 = j["pos"] as Vector3
			if Vector2(jp.x - wpos.x, jp.z - wpos.z).length() <= 1.15:
				picked_jar = j
				break
		if prev_hovered != null or not picked_jar.is_empty() or _examine_plate.visible:
			_update_examine_plate(null, picked_jar)

	var buildings: Array = _chunk_mgr.all_cutaway_buildings if _chunk_mgr != null else []
	var vp_sz := get_viewport().get_visible_rect().size
	var allow_in := (not _active_cutaway_id.is_empty()) or (_active_encounter_id in ["inn_2f", "cellar"])

	if _selected_move_id == "":
		# M4-B Smart Mode: Hovering an ENEMY previews DOS2 One-Click Auto-Approach + Primary Attack!
		if picked_any != null and not picked_any.is_player and picked_any.alive and not cur.move_ids.is_empty():
			var p_mid := String(cur.move_ids[0])
			var p_mv: Dictionary = _data["moves"].get(p_mid, {})
			var p_rng := float(p_mv.get("range", 2.6))
			var app_res: Dictionary = _dos2_tactics.find_approach_path_to_range(cur, picked_any.position, p_rng, space, _surface_grid, buildings, all_units, b_enemies, allow_in)
			var move_ap := int(app_res.get("ap_cost", 0))
			var skill_ap := int(p_mv.get("ap", 1))
			var total_ap := move_ap + skill_ap
			var can_do: bool = bool(app_res.get("valid", false)) and (total_ap <= cur.ap) and (cur.qi >= int(p_mv.get("qi", 0))) and (cur.get_cooldown(p_mid) == 0)
			if bool(app_res.get("need_move", false)):
				_dos2_tactics.render_move_path_preview(app_res)
			else:
				_dos2_tactics.render_move_path_preview({})
			_dos2_tactics.render_skill_aoe_preview(picked_any.position, 0.0, Color.WHITE, false)
			_dos2_tactics.render_hover_ring(picked_any.position, Color(0.96, 0.74, 0.34, 0.90) if can_do else Color(0.95, 0.30, 0.24, 0.85), 1.0, true)
			_preview_ap_spend = total_ap if can_do else 0
			_refresh_ap_orbs(cur.ap, _preview_ap_spend)
			var pred_p: Dictionary = _dos2_tactics.predict_skill_outcome(cur, p_mid, p_mv, picked_any.position, picked_any, b_enemies, _party, _surface_grid)
			if can_do:
				var p_head := ""
				if bool(app_res.get("need_move", false)):
					p_head = "近身出招【%s】· 共 %d AP（走 %.1fm %dAP + 招 %dAP）" % [String(p_mv.get("name", p_mid)), total_ap, float(app_res.get("length_m", 0.0)), move_ap, skill_ap]
				else:
					p_head = "【%s】%d AP · 左键直接出招" % [String(p_mv.get("name", p_mid)), skill_ap]
				var p_lines: Array[String] = [p_head]
				if int(pred_p.get("dmg_est", 0)) > 0:
					p_lines.append("预计伤害 %d · 削势 %d" % [int(pred_p["dmg_est"]), int(pred_p["poise_est"])])
				var has_warn_p := false
				for tg_p in pred_p.get("tags", []):
					var t_s := String(tg_p)
					p_lines.append(t_s)
					if t_s.begins_with("⚠"):
						has_warn_p = true
				_set_cursor_pill_content("\n".join(p_lines), Color(1.0, 0.68, 0.24) if has_warn_p else Color(1.0, 0.90, 0.58), has_warn_p)
			else:
				var fail_r := String(app_res.get("reason", ""))
				if fail_r == "":
					fail_r = "气力不足（共需 %d AP，余 %d AP）" % [total_ap, cur.ap]
				_set_cursor_pill_content("【%s】\n✗ %s" % [String(p_mv.get("name", p_mid)), fail_r], Color(1.0, 0.54, 0.48), false)
			_cursor_pill.visible = not _hide_all_hud_for_base
		else:
			# Ground Movement mode: real A* path preview + carry-over free_move_m + opportunity attack warning!
			_dos2_tactics.render_skill_aoe_preview(wpos, 0.0, Color.WHITE, false)
			if _combat_vfx != null:
				_combat_vfx.hide_knockback_arc()
			_preview_lbl.visible = false

			var path_res: Dictionary = _dos2_tactics.find_tactical_path(cur, wpos, space, _surface_grid, buildings, all_units, b_enemies, allow_in)
			_last_hover_path = path_res
			_dos2_tactics.render_move_path_preview(path_res)

			var ap_c := int(path_res.get("ap_cost", 0))
			var next_fm := float(path_res.get("next_free_m", 0.0))
			var valid := bool(path_res.get("valid", false))
			_preview_ap_spend = ap_c if valid else 0
			_refresh_ap_orbs(cur.ap, _preview_ap_spend)

			var opp_arr: Array = path_res.get("opp_attackers", [])
			if valid:
				var txt := ""
				if ap_c == 0:
					txt = "免费微调 %.1fm · 0 AP（余 %.1fm）" % [float(path_res.get("length_m", 0.0)), next_fm]
				else:
					txt = "行走 %.1fm · 消耗 %d AP%s" % [float(path_res.get("length_m", 0.0)), ap_c, ("（余 %.1fm 免费步）" % next_fm) if next_fm >= 0.35 else ""]
				if not opp_arr.is_empty():
					txt += "\n⚠ 脱离近战：触发【%s】借机反击！" % String(opp_arr[0].display_name).split(" · ")[0]
					_set_cursor_pill_content(txt, Color(1.0, 0.80, 0.32), true)
				else:
					_set_cursor_pill_content(txt, Color(0.76, 0.98, 0.90), false)
				_cursor_pill.visible = not _hide_all_hud_for_base
			else:
				var rsn := String(path_res.get("reason", ""))
				if rsn != "" and rsn != "已在当前位置":
					_set_cursor_pill_content("不可通行：%s" % rsn, Color(1.0, 0.54, 0.48), false)
					_cursor_pill.visible = not _hide_all_hud_for_base
				else:
					_cursor_pill.visible = false
	else:
		# Skill targeting mode: Screen-Box pick + AoE decal + DOS2 Auto-Approach if out-of-range!
		_dos2_tactics.render_move_path_preview({})
		var mv: Dictionary = _data["moves"].get(_selected_move_id, {})
		var mtype := String(mv.get("type", "attack"))
		var pool: Array = _party if mtype == "ally" else b_enemies
		var picked_t = picked_any if (picked_any != null and picked_any in pool and picked_any.alive) else null
		if picked_t == null:
			for u_p in pool:
				if u_p.alive and Vector2(float(u_p.position.x) - wpos.x, float(u_p.position.z) - wpos.z).length() <= 1.65:
					picked_t = u_p
					break
		var target_p: Vector3 = picked_t.position if picked_t != null else wpos
		var pred: Dictionary = _dos2_tactics.predict_skill_outcome(cur, _selected_move_id, mv, target_p, picked_t, b_enemies, _party, _surface_grid)
		_last_hover_pred = pred

		var elem := String(mv.get("element", ""))
		var surf := String(mv.get("surface", ""))
		var aoe_col := Color(0.96, 0.56, 0.22, 0.78) if (elem == "fire" or surf == "alcohol") else (Color(0.34, 0.92, 0.42, 0.78) if surf == "poison" else (Color(0.46, 0.92, 1.0, 0.78) if elem == "ice" else Color(0.42, 0.92, 0.78, 0.74)))
		var aoe_r := float(pred.get("aoe_radius", 0.0))
		_dos2_tactics.render_skill_aoe_preview(target_p, aoe_r, aoe_col, aoe_r > 0.2)
		for aff in pred.get("affected", []):
			if aff != null and aff.alive:
				aff.set_hover_highlight(true)

		var can_cast_direct := bool(pred["can_cast"])
		var auto_app: Dictionary = {}
		var auto_ok := false
		var total_ap := int(pred.get("ap_cost", 1))
		if not can_cast_direct and mtype in ["attack", "ally", "area"] and String(pred.get("reason", "")).begins_with("超出射程"):
			auto_app = _dos2_tactics.find_approach_path_to_range(cur, target_p, float(mv.get("range", 2.6)), space, _surface_grid, buildings, all_units, b_enemies, allow_in)
			total_ap = int(auto_app.get("ap_cost", 0)) + int(mv.get("ap", 1))
			auto_ok = bool(auto_app.get("valid", false)) and (total_ap <= cur.ap) and (cur.qi >= int(mv.get("qi", 0))) and (mtype != "attack" or picked_t != null)
			if auto_ok:
				_dos2_tactics.render_move_path_preview(auto_app)

		_dos2_tactics.render_hover_ring(target_p, aoe_col if (can_cast_direct or auto_ok) else Color(0.95, 0.30, 0.24, 0.85), 0.95, true)
		_update_knockback_preview(mpos)
		_preview_ap_spend = total_ap if (can_cast_direct or auto_ok) else 0
		_refresh_ap_orbs(cur.ap, _preview_ap_spend)

		var head := "【%s】%d AP" % [String(mv.get("name", _selected_move_id)), int(pred.get("ap_cost", 1))]
		if auto_ok:
			var a_lines: Array[String] = ["走位 +【%s】· 共 %d AP（走 %.1fm + 招 %dAP）" % [String(mv.get("name", _selected_move_id)), total_ap, float(auto_app.get("length_m", 0.0)), int(mv.get("ap", 1))]]
			if int(pred.get("dmg_est", 0)) > 0:
				a_lines.append("预计伤害 %d · 削势 %d · 左键一键近身释放" % [int(pred["dmg_est"]), int(pred["poise_est"])])
			var has_warn_a := false
			for tg_a in pred.get("tags", []):
				var t_sa := String(tg_a)
				a_lines.append(t_sa)
				if t_sa.begins_with("⚠"):
					has_warn_a = true
			_set_cursor_pill_content("\n".join(a_lines), Color(1.0, 0.68, 0.24) if has_warn_a else Color(1.0, 0.90, 0.58), has_warn_a)
		elif not can_cast_direct:
			_set_cursor_pill_content("%s\n✗ %s" % [head, String(pred.get("reason", "无法施展"))], Color(1.0, 0.54, 0.48), false)
		else:
			var lines: Array[String] = [head]
			if int(pred.get("dmg_est", 0)) > 0:
				lines.append("预计伤害 %d · 削势 %d" % [int(pred["dmg_est"]), int(pred["poise_est"])])
			var has_warn_d := false
			for tg in pred.get("tags", []):
				var ts_d := String(tg)
				lines.append(ts_d)
				if ts_d.begins_with("⚠"):
					has_warn_d = true
			_set_cursor_pill_content("\n".join(lines), Color(1.0, 0.68, 0.24) if has_warn_d else Color(0.98, 0.92, 0.72), has_warn_d)
		_cursor_pill.visible = not _hide_all_hud_for_base

	if _cursor_pill != null and _cursor_pill.visible:
		var csz := _cursor_pill.get_combined_minimum_size()
		if _hovered_unit != null and _cam != null:
			# Smart anti-occlusion tooltip solver: collect ALL living fighters' screen boxes (body + overhead HP bar)
			# so the hover pill NEVER covers ANY hero, enemy, or HP nameplate!
			var unit_rects: Array[Rect2] = []
			for ub in all_units:
				if ub == null or not is_instance_valid(ub) or not bool(ub.alive) or not bool(ub.visible):
					continue
				var wp_b: Vector3 = ub.position as Vector3
				if _cam.is_position_behind(wp_b + Vector3(0.0, 1.0, 0.0)):
					continue
				var proj_u: Dictionary = _project_unit_head_2d(ub)
				if bool(proj_u.get("behind", false)):
					continue
				var foot_2d: Vector2 = proj_u.get("foot", _cam.unproject_position(wp_b)) as Vector2
				var head_2d: Vector2 = proj_u.get("head", foot_2d + Vector2(0.0, -90.0)) as Vector2
				var rx0: float = minf(foot_2d.x, head_2d.x) - 72.0
				var rx1: float = maxf(foot_2d.x, head_2d.x) + 72.0
				var ry0: float = head_2d.y - 54.0
				var ry1: float = foot_2d.y + 16.0
				unit_rects.append(Rect2(rx0, ry0, maxf(144.0, rx1 - rx0), maxf(130.0, ry1 - ry0)))
			var pill_max_x: float = maxf(14.0, vp_sz.x - csz.x - 18.0)
			var pill_max_y: float = maxf(124.0, vp_sz.y - csz.y - 190.0)
			var cands: Array[Vector2] = [
				Vector2(clampf(mpos.x + 86.0, 14.0, pill_max_x), clampf(mpos.y - csz.y - 34.0, 124.0, pill_max_y)),
				Vector2(clampf(mpos.x - csz.x - 86.0, 14.0, pill_max_x), clampf(mpos.y - csz.y - 34.0, 124.0, pill_max_y)),
				Vector2(clampf(mpos.x + 86.0, 14.0, pill_max_x), clampf(mpos.y + 22.0, 124.0, pill_max_y)),
				Vector2(clampf(mpos.x - csz.x - 86.0, 14.0, pill_max_x), clampf(mpos.y + 22.0, 124.0, pill_max_y)),
				Vector2(pill_max_x, 126.0),
				Vector2(pill_max_x, pill_max_y),
				Vector2(248.0, 126.0),
			]
			var best_pos: Vector2 = cands[4]
			var best_score: float = 1e18
			for cp in cands:
				var cr := Rect2(cp, csz)
				var ov_area := 0.0
				for ur in unit_rects:
					var inter := cr.intersection(ur)
					if inter.size.x > 0.0 and inter.size.y > 0.0:
						ov_area += inter.size.x * inter.size.y
				var dist_pen: float = cp.distance_to(mpos) * 0.08
				var sc_c: float = ov_area * 100.0 + dist_pen
				if sc_c < best_score:
					best_score = sc_c
					best_pos = cp
			_cursor_pill.position = best_pos
		else:
			_cursor_pill.position = Vector2(
				clampf(mpos.x + 20.0, 14.0, vp_sz.x - csz.x - 14.0),
				clampf(mpos.y - csz.y - 12.0, 14.0, vp_sz.y - csz.y - 185.0)
			)


func _set_cursor_pill_warn_tint(is_warn: bool) -> void:
	if _cursor_pill_style == null or _cursor_pill_is_warn == is_warn:
		return
	_cursor_pill_is_warn = is_warn
	_cursor_pill_style.bg_color = Color(0.11, 0.055, 0.042, 0.95) if is_warn else Color(0.045, 0.075, 0.088, 0.94)
	_cursor_pill_style.border_color = Color(0.98, 0.48, 0.22, 0.96) if is_warn else Color(0.46, 0.78, 0.72, 0.94)


func _set_cursor_pill_content(txt: String, col: Color, is_warn: bool = false) -> void:
	if _cursor_pill_lbl != null:
		if _cursor_pill_lbl.text != txt:
			_cursor_pill_lbl.text = txt
		if _cursor_pill_last_col != col:
			_cursor_pill_last_col = col
			_cursor_pill_lbl.add_theme_color_override("font_color", col)
	_set_cursor_pill_warn_tint(is_warn)


func _trigger_opportunity_attacks(mover, attackers: Array) -> void:
	for atk in attackers:
		if not atk.alive or not mover.alive:
			continue
		atk.play_attack_lunge(mover.position, false)
		if _sfx != null:
			_sfx.play("blade_slash")
		if _combat_vfx != null:
			_combat_vfx.play_slash_arc(atk.position, mover.position, "blade", Color(1.0, 0.46, 0.20))
		atk.spawn_popup("借机反击!", Color(1.0, 0.72, 0.24), 1.32)
		var res: Dictionary = mover.apply_damage(int(round(float(atk.base_dmg) * 0.85)), 10)
		mover.play_hit_recoil(atk.position, bool(res["broke"]))
		if bool(res["broke"]) and _sfx != null:
			_sfx.play("poise_break")
		_trigger_hit_feedback(0.22, true)
		_push_combat_log("%s离身触发【%s】借机反击，受到 %d 伤害！" % [mover.display_name, atk.display_name, int(res["hp_loss"])])


func _handle_battle_click(mpos: Vector2) -> void:
	if not _in_battle or _turn_order.is_empty() or _turn_idx >= _turn_order.size():
		return
	var cur = _turn_order[_turn_idx]
	if cur == null or not bool(cur.alive) or not cur.is_player or cur.is_moving_tactical():
		return
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	var max_y := -0.8 if _active_cutaway_floor == -1 else (6.8 if _active_cutaway_floor == 2 else 2.65)
	var b_enemies: Array = _get_battle_enemies()
	var all_units: Array = _party + b_enemies
	var buildings: Array = _chunk_mgr.all_cutaway_buildings if _chunk_mgr != null else []
	var allow_in := (not _active_cutaway_id.is_empty()) or (_active_encounter_id in ["inn_2f", "cellar"])

	var box_u = _dos2_tactics.pick_unit_screen_box(_cam, mpos, all_units, Callable(self, "_project_unit_head_2d")) if _dos2_tactics != null else null
	var hit: Dictionary = _dos2_tactics.raycast_walkable_ground(_cam, mpos, space, max_y) if _dos2_tactics != null else _raycast_ground(mpos)
	if box_u == null and hit.is_empty():
		return
	var wpos: Vector3 = (box_u.position as Vector3) if (box_u != null and hit.is_empty()) else (hit["position"] as Vector3)

	if _selected_move_id != "":
		var mv: Dictionary = _data["moves"][_selected_move_id]
		var mtype := String(mv.get("type", "attack"))
		var pool := _party if mtype == "ally" else b_enemies
		var picked_u = box_u if (box_u != null and box_u in pool and box_u.alive) else null
		if picked_u == null:
			for u in pool:
				if u.alive and Vector2(float(u.position.x) - wpos.x, float(u.position.z) - wpos.z).length() <= 1.65:
					picked_u = u
					break
		var target_p: Vector3 = picked_u.position if picked_u != null else wpos
		if mtype == "leap" and _dos2_tactics != null and space != null:
			var occ_l: Array[Vector3] = []
			for u_o in all_units:
				if u_o != cur and u_o.alive:
					occ_l.append(u_o.position)
			var lp_pr: Dictionary = _dos2_tactics.probe_walkable_point(Vector2(target_p.x, target_p.z), target_p.y, space, _surface_grid, buildings, allow_in, occ_l)
			if not bool(lp_pr["ok"]):
				if _sfx != null:
					_sfx.play("ui_cancel")
				_push_combat_log("轻功落点不可立足：%s" % String(lp_pr["reason"]))
				return
			target_p = lp_pr["pos"] as Vector3
		var pred: Dictionary = _dos2_tactics.predict_skill_outcome(cur, _selected_move_id, mv, target_p, picked_u, b_enemies, _party, _surface_grid)
		if bool(pred["can_cast"]):
			_execute_skill(cur, _selected_move_id, target_p, picked_u)
		elif mtype in ["attack", "ally", "area"] and String(pred.get("reason", "")).begins_with("超出射程") and (mtype != "attack" or picked_u != null):
			# M4-B One-Click Auto-Approach + Cast!
			var app_res: Dictionary = _dos2_tactics.find_approach_path_to_range(cur, target_p, float(mv.get("range", 2.6)), space, _surface_grid, buildings, all_units, b_enemies, allow_in, 360)
			var move_ap := int(app_res.get("ap_cost", 0))
			var total_ap := move_ap + int(mv.get("ap", 1))
			if bool(app_res.get("valid", false)) and total_ap <= cur.ap and cur.qi >= int(mv.get("qi", 0)):
				var opp_a: Array = app_res.get("opp_attackers", [])
				if not opp_a.is_empty():
					_trigger_opportunity_attacks(cur, opp_a)
					if not cur.alive:
						_check_battle_end()
						if _in_battle:
							_end_active_turn()
						return
				cur.ap = maxi(0, cur.ap - move_ap)
				cur.free_move_m = float(app_res.get("next_free_m", 0.0))
				if _sfx != null:
					_sfx.play("step")
				cur.walk_along_path(app_res["points"], _cam, 6.2)
				_pending_skill_approach = {"caster": cur, "mid": _selected_move_id, "target_pos": target_p, "target_unit": picked_u}
				_selected_move_id = ""
				_preview_ap_spend = 0
				_dos2_tactics.hide_all_previews()
				if _cursor_pill:
					_cursor_pill.visible = false
				_refresh_battle_ui()
			else:
				if _sfx != null:
					_sfx.play("ui_cancel")
				_push_combat_log("【%s】气力不足以近身释放（共需 %d AP，余 %d AP）" % [String(mv["name"]), total_ap, cur.ap])
		else:
			if _sfx != null:
				_sfx.play("ui_cancel")
			_push_combat_log("【%s】无法施展：%s" % [String(mv["name"]), String(pred["reason"])])
	else:
		# M4-B Smart Mode: Clicking an ENEMY with no skill selected triggers One-Click Auto-Approach + Primary Attack!
		var clicked_enemy = box_u if (box_u != null and not box_u.is_player and box_u.alive) else null
		if clicked_enemy == null:
			for e_c in b_enemies:
				if e_c.alive and Vector2(float(e_c.position.x) - wpos.x, float(e_c.position.z) - wpos.z).length() <= 1.48:
					clicked_enemy = e_c
					break
		if clicked_enemy != null and not cur.move_ids.is_empty():
			var p_mid := String(cur.move_ids[0])
			var p_mv: Dictionary = _data["moves"].get(p_mid, {})
			var app_e: Dictionary = _dos2_tactics.find_approach_path_to_range(cur, clicked_enemy.position, float(p_mv.get("range", 2.6)), space, _surface_grid, buildings, all_units, b_enemies, allow_in, 360)
			var m_ap := int(app_e.get("ap_cost", 0))
			var tot_ap := m_ap + int(p_mv.get("ap", 1))
			if bool(app_e.get("valid", false)) and tot_ap <= cur.ap and cur.qi >= int(p_mv.get("qi", 0)):
				if not bool(app_e.get("need_move", false)):
					_execute_skill(cur, p_mid, clicked_enemy.position, clicked_enemy)
				else:
					var opp_e: Array = app_e.get("opp_attackers", [])
					if not opp_e.is_empty():
						_trigger_opportunity_attacks(cur, opp_e)
						if not cur.alive:
							_check_battle_end()
							if _in_battle:
								_end_active_turn()
							return
					cur.ap = maxi(0, cur.ap - m_ap)
					cur.free_move_m = float(app_e.get("next_free_m", 0.0))
					if _sfx != null:
						_sfx.play("step")
					cur.walk_along_path(app_e["points"], _cam, 6.2)
					_pending_skill_approach = {"caster": cur, "mid": p_mid, "target_pos": clicked_enemy.position, "target_unit": clicked_enemy}
					_preview_ap_spend = 0
					_dos2_tactics.hide_all_previews()
					if _cursor_pill:
						_cursor_pill.visible = false
					_refresh_battle_ui()
			else:
				if _sfx != null:
					_sfx.play("ui_cancel")
				_push_combat_log("无法近身攻击：%s" % (String(app_e.get("reason", "")) if String(app_e.get("reason", "")) != "" else ("需 %d AP，余 %d AP" % [tot_ap, cur.ap])))
			return

		# Ground walk with carry-over free_move_m + DOS2 Opportunity Attack!
		var path_res: Dictionary = _dos2_tactics.find_tactical_path(cur, wpos, space, _surface_grid, buildings, all_units, b_enemies, allow_in, 360)
		if bool(path_res.get("valid", false)):
			var opp_list: Array = path_res.get("opp_attackers", [])
			if not opp_list.is_empty():
				_trigger_opportunity_attacks(cur, opp_list)
				if not cur.alive:
					_check_battle_end()
					if _in_battle:
						_end_active_turn()
					return
			var ap_need := int(path_res.get("ap_cost", 0))
			cur.ap = maxi(0, cur.ap - ap_need)
			cur.free_move_m = float(path_res.get("next_free_m", 0.0))
			if _sfx != null:
				_sfx.play("step")
			cur.walk_along_path(path_res["points"], _cam, 6.0)
			if ap_need == 0:
				_push_combat_log("%s免费微调 %.1fm（0 AP，余 %.1fm 步距）。" % [cur.display_name, float(path_res["length_m"]), cur.free_move_m])
			else:
				_push_combat_log("%s绕障走位 %.1fm（消耗 %d AP，余 %d AP）。" % [cur.display_name, float(path_res["length_m"]), ap_need, cur.ap])
			_preview_ap_spend = 0
			_dos2_tactics.hide_all_previews()
			if _cursor_pill:
				_cursor_pill.visible = false
			_refresh_battle_ui()
		else:
			var rsn := String(path_res.get("reason", "无法通行"))
			if rsn != "已在当前位置":
				if _sfx != null:
					_sfx.play("ui_cancel")
				_push_combat_log("无法移动至此处：%s" % rsn)


func _update_knockback_preview(mpos: Vector2) -> void:
	var cur = _turn_order[_turn_idx]
	var mv: Dictionary = _data["moves"].get(_selected_move_id, {})
	var kb := float(mv.get("knockback", 0.0))
	if kb <= 0.1:
		if _combat_vfx != null:
			_combat_vfx.hide_knockback_arc()
		_preview_lbl.visible = false
		return
	var space_kb := get_world_3d().direct_space_state if get_world_3d() != null else null
	var max_y_kb := -0.8 if _active_cutaway_floor == -1 else (6.8 if _active_cutaway_floor == 2 else 2.65)
	var hit: Dictionary = _dos2_tactics.raycast_walkable_ground(_cam, mpos, space_kb, max_y_kb) if (_dos2_tactics != null and space_kb != null) else _raycast_ground(mpos)
	if hit.is_empty():
		return
	var wpos: Vector3 = hit["position"]
	for e in _get_battle_enemies():
		if e.alive and Vector2(e.position.x - wpos.x, e.position.z - wpos.z).length() <= 1.8:
			var dir: Vector3 = e.position - cur.position
			dir.y = 0.0
			dir = dir.normalized() if dir.length() > 0.05 else Vector3(0, 0, 1)
			var dest: Vector3 = e.position + dir * kb
			var is_creek: bool = _surface_grid.is_in_creek(dest)
			dest.y = -0.45 if is_creek else _sample_walkable_y(dest, dest.y)
			if _combat_vfx != null:
				_combat_vfx.update_knockback_arc(e.position, dest, is_creek, true)
			_preview_lbl.visible = true
			_preview_lbl.position = dest + Vector3(0.0, 1.55, 0.0)
			_preview_lbl.modulate = Color(0.42, 0.96, 1.0) if is_creek else Color(1.0, 0.76, 0.24)
			_preview_lbl.text = "预计落点：坠水湿身!" if is_creek else "击退 %.1fm" % kb
			return
	if _combat_vfx != null:
		_combat_vfx.hide_knockback_arc()
	_preview_lbl.visible = false


func _step_exploration_movement(move_input: Vector2, is_running: bool, delta: float) -> Dictionary:
	var dt := clampf(delta, 0.001, 0.08)
	var leader = _party[_active_party_idx]
	var target_speed := LEADER_RUN_SPEED if is_running else LEADER_WALK_SPEED
	var has_input := move_input.length_squared() > 0.01
	var desired_vel := Vector3.ZERO
	var move_dir := Vector3.ZERO
	if has_input:
		move_dir = Vector3(move_input.x, 0.0, move_input.y).normalized().rotated(Vector3.UP, deg_to_rad(_yaw_deg))
		desired_vel = move_dir * target_speed

	var accel_rate := 14.0 if has_input else 16.0
	_leader_smooth_vel = _leader_smooth_vel.lerp(desired_vel, 1.0 - exp(-accel_rate * dt))
	if not has_input and _leader_smooth_vel.length() < 0.05:
		_leader_smooth_vel = Vector3.ZERO

	var prev_l: Vector3 = leader.position
	leader.velocity.x = _leader_smooth_vel.x
	leader.velocity.z = _leader_smooth_vel.z
	leader.velocity.y = -0.5 if leader.is_on_floor() else (leader.velocity.y - 18.0 * dt)
	leader.move_and_slide()
	leader.position = _clamp_pos_to_current_location(leader.position)

	var moved_l := Vector2(leader.position.x - prev_l.x, leader.position.z - prev_l.z).length()
	var leader_speed_now := moved_l / dt
	var l_anim_dir := move_dir if has_input else _leader_smooth_vel
	leader.update_locomotion(l_anim_dir, moved_l, has_input or moved_l > 0.0022, _cam, dt)

	# Record clean breadcrumb trail along leader's real walked path (every 0.22m)
	if _leader_trail.is_empty() or Vector2(leader.position.x - _leader_trail[0].x, leader.position.z - _leader_trail[0].z).length() >= 0.22:
		_leader_trail.push_front(leader.position)
		if _leader_trail.size() > 96:
			_leader_trail.resize(96)

	var max_ally_speed := 0.0
	var min_pair_sep := 99.0

	# Calm, natural breadcrumb-trail party follow (ZERO 4.5 m/s sudden sprints, ZERO crab-walking, holds arrival facing!)
	if not _split_party:
		var slot := 0
		for i in range(_party.size()):
			if i == _active_party_idx or not _party[i].alive:
				continue
			var ally = _party[i]
			var trail_d := 1.38 if slot == 0 else (2.42 if slot == 1 else 3.45)
			var lat_off := -0.44 if slot == 0 else (0.44 if slot == 1 else 0.0)
			var sample := _sample_trail_point(trail_d)
			var tang: Vector3 = sample["tan"]
			var perp := Vector3(-tang.z, 0.0, tang.x)
			var goal: Vector3 = sample["pos"] + perp * lat_off

			var diff := Vector3(goal.x - ally.position.x, 0.0, goal.z - ally.position.z)
			var dist := diff.length()
			var was_moving: bool = bool(_ally_moving_state.get(ally.unit_id, false))
			var should_move := (dist > 0.24) if was_moving else (dist > 0.48)
			_ally_moving_state[ally.unit_id] = should_move

			var desired_a := Vector3.ZERO
			var sep_push := Vector3.ZERO
			for j in range(_party.size()):
				if j == i or not _party[j].alive:
					continue
				var sep_v := Vector3(ally.position.x - _party[j].position.x, 0.0, ally.position.z - _party[j].position.z)
				var sep_d := sep_v.length()
				var min_r := 1.12 if j == _active_party_idx else 0.96
				if sep_d > 0.001 and sep_d < min_r:
					sep_push += (sep_v / sep_d) * ((min_r - sep_d) * 2.65)
			if should_move and dist > 0.02:
				var steer := (diff / dist) + sep_push
				if steer.length_squared() > 0.001:
					steer = steer.normalized()
				var cap_spd := maxf(LEADER_WALK_SPEED * 0.96, minf(LEADER_RUN_SPEED * 0.95, leader_speed_now * 1.02))
				var ramp_spd := clampf(0.85 + (dist - 0.22) * 1.40, 0.85, cap_spd)
				desired_a = steer * ramp_spd
			elif sep_push.length_squared() > 0.04:
				# Graceful lateral yield when leader reverses into a stationary companion
				desired_a = sep_push.normalized() * clampf(sep_push.length() * 1.25, 0.55, 1.85)

			var cur_av: Vector3 = _ally_smooth_vel.get(ally.unit_id, Vector3.ZERO)
			var a_rate := 9.5 if should_move else 15.0
			cur_av = cur_av.lerp(desired_a, 1.0 - exp(-a_rate * dt))
			if not should_move and cur_av.length() < 0.04:
				cur_av = Vector3.ZERO
			_ally_smooth_vel[ally.unit_id] = cur_av

			var prev_a: Vector3 = ally.position
			var moved_a := 0.0
			if should_move or cur_av.length_squared() > 0.0004 or not ally.is_on_floor():
				ally.velocity.x = cur_av.x
				ally.velocity.z = cur_av.z
				ally.velocity.y = -0.5 if ally.is_on_floor() else (ally.velocity.y - 18.0 * dt)
				ally.move_and_slide()
				ally.position = _clamp_pos_to_current_location(ally.position)
				moved_a = Vector2(ally.position.x - prev_a.x, ally.position.z - prev_a.z).length()
				var a_spd := moved_a / dt
				max_ally_speed = maxf(max_ally_speed, a_spd)
				ally.update_locomotion(cur_av, moved_a, should_move and moved_a > 0.0010, _cam, dt)
			elif bool(ally._is_advancing):
				ally.update_locomotion(Vector3.ZERO, 0.0, false, _cam, dt)
			slot += 1

	for i in range(_party.size()):
		for j in range(i + 1, _party.size()):
			var sd := Vector2(_party[i].position.x - _party[j].position.x, _party[i].position.z - _party[j].position.z).length()
			min_pair_sep = minf(min_pair_sep, sd)

	_focus = _focus.lerp(leader.position + Vector3(0.0, 1.35, 0.0), 1.0 - exp(-6.8 * dt))

	return {
		"leader_speed": leader_speed_now,
		"ally_max_speed": max_ally_speed,
		"min_sep": min_pair_sep,
		"leader_row": leader._dir_row,
	}


func _physics_process(delta: float) -> void:
	if _capture_mode or _world_map_ui.visible or _dialogue_ui.is_open() or _is_crpg_modal_open() or _is_defeat_overlay_open():
		return
	if _in_battle:
		var pan := Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_W): pan.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S): pan.y += 1.0
		if Input.is_physical_key_pressed(KEY_A): pan.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D): pan.x += 1.0
		if pan.length_squared() > 0.01:
			_focus_gliding = false
			_focus += Vector3(pan.x, 0.0, pan.y).normalized().rotated(Vector3.UP, deg_to_rad(_yaw_deg)) * 11.0 * delta
		return

	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): move.y += 1.0
	if Input.is_physical_key_pressed(KEY_A): move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): move.x += 1.0
	var is_run := Input.is_physical_key_pressed(KEY_SHIFT)
	if move.length_squared() > 0.01:
		_explore_click_active = false
		_explore_click_poi = {}
		_explore_click_container = {}
		_pending_pickpocket_target = null
		_pending_ambush_target = null
		if _dos2_tactics != null:
			_dos2_tactics.render_hover_ring(Vector3.ZERO, Color.WHITE, 0.5, false)
	elif _explore_click_active:
		var leader_c = _party[_active_party_idx]
		if _pending_ambush_target != null and is_instance_valid(_pending_ambush_target) and _pending_ambush_target.alive:
			_explore_click_target = _pending_ambush_target.position as Vector3
		var diff_c := Vector3(_explore_click_target.x - float(leader_c.position.x), 0.0, _explore_click_target.z - float(leader_c.position.z))
		var dist_c := diff_c.length()
		var arrive_r := 2.45 if (_pending_ambush_target != null or _pending_pickpocket_target != null) else (2.35 if (not _explore_click_poi.is_empty() or not _explore_click_container.is_empty()) else 0.72)
		if dist_c <= arrive_r:
			_explore_click_active = false
			if _dos2_tactics != null:
				_dos2_tactics.render_hover_ring(Vector3.ZERO, Color.WHITE, 0.5, false)
			if _pending_ambush_target != null and is_instance_valid(_pending_ambush_target) and _pending_ambush_target.alive:
				var amb_t = _pending_ambush_target
				_pending_ambush_target = null
				_perform_exploration_ambush(leader_c, amb_t)
			elif _pending_pickpocket_target != null and is_instance_valid(_pending_pickpocket_target) and _pending_pickpocket_target.alive:
				var pp_t = _pending_pickpocket_target
				_pending_pickpocket_target = null
				var space_pp := get_world_3d().direct_space_state if get_world_3d() != null else null
				var watchers_pp: Array = _enemies + _town_npcs
				var pp_chk2: Dictionary = _stealth_sys.can_pickpocket(leader_c, pp_t, watchers_pp, space_pp)
				if not bool(pp_chk2.get("ok", false)):
					if _sfx != null:
						_sfx.play("ui_cancel")
					leader_c.spawn_popup("无法下手!", Color(1.0, 0.52, 0.36), 1.20)
					_on_crpg_log_message(String(pp_chk2.get("reason", "目标已警觉，无法妙手探囊！")))
				else:
					_crpg_menus.open_pickpocket(leader_c, pp_t, _items_db, _stealth_sys, watchers_pp, space_pp, _party)
			elif not _explore_click_container.is_empty():
				var cnt_arr := _explore_click_container
				_explore_click_container = {}
				_crpg_menus.open_loot_container(cnt_arr, _items_db, _party, _active_party_idx, _stealth_sys)
			elif not _explore_click_poi.is_empty():
				var did_c := String(_explore_click_poi.get("dialogue_id", ""))
				_explore_click_poi = {}
				if not _is_dialogue_blocked_by_dead_npc(did_c) and not _is_dialogue_blocked_by_provoked_npc(did_c) and _data.get("dialogues", {}).has(did_c):
					_open_crpg_dialogue(did_c)
		else:
			var wdir_c := diff_c / dist_c
			var loc_c := wdir_c.rotated(Vector3.UP, deg_to_rad(-_yaw_deg))
			move = Vector2(loc_c.x, loc_c.z)
			is_run = is_run or (dist_c > 4.2 and not (_stealth_sys != null and _stealth_sys.is_unit_stealthed(leader_c)))
	_step_exploration_movement(move, is_run, delta)


func _update_party_xray_occlusion() -> void:
	if _cam == null or not _cam.is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var cam_p := _cam.global_position
	var active_cb: Dictionary = {}
	if not _active_cutaway_id.is_empty() and _chunk_mgr != null and _chunk_mgr.all_cutaway_buildings is Array:
		for cb_item in _chunk_mgr.all_cutaway_buildings:
			if cb_item is Dictionary and String((cb_item as Dictionary).get("id", "")) == _active_cutaway_id:
				active_cb = cb_item as Dictionary
				break
	var check_units: Array = _party + (_enemies if _in_battle else [])
	for u in check_units:
		if not u.alive:
			u.set_xray_visible(false)
			continue
		var ugp: Vector3 = u.global_position
		# Inside an active cutaway room, foreground wall colliders remain tall while visually sliced away — never flash phantom X-ray silhouettes over low dado curbs!
		if not active_cb.is_empty() and WuxiaCutawaySystemScript.is_pos_inside(ugp, active_cb):
			u.set_xray_visible(false)
			continue
		var chest: Vector3 = ugp + Vector3(0.0, 1.15, 0.0)
		var q := PhysicsRayQueryParameters3D.create(cam_p, chest, 1)
		var hit := space.intersect_ray(q)
		var occluded := false
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			if hp.distance_to(chest) > 0.55:
				occluded = true
		u.set_xray_visible(occluded)


func _process(delta: float) -> void:
	if _hitstop_end_msec > 0 and Time.get_ticks_msec() >= _hitstop_end_msec:
		Engine.time_scale = 1.0
		_hitstop_end_msec = 0

	_t += delta
	_hover_update_accum += delta
	if _stealth_cooldown_sec > 0.0:
		_stealth_cooldown_sec = maxf(0.0, _stealth_cooldown_sec - delta)
	if delta > 0.0001:
		_fps_samples.append(1.0 / delta)
		_frame_ms_samples.append(delta * 1000.0)
	_cam_shake_amp = maxf(0.0, _cam_shake_amp - delta * 1.45)
	_update_context_exposure(delta)
	_pitch_deg = lerpf(_pitch_deg, _target_pitch_deg, 1.0 - exp(-7.0 * delta))
	_dist = lerpf(_dist, _target_dist, 1.0 - exp(-6.2 * delta))
	if _focus_gliding:
		_focus = _focus.lerp(_focus_goal, 1.0 - exp(-7.5 * delta))
		if _focus.distance_to(_focus_goal) < 0.08:
			_focus = _focus_goal
			_focus_gliding = false
	_update_camera()

	# Restrained Warm Active-Turn Spotlight tracking current combatant (clamped so ZERO bleed under bridge onto water!)
	if _active_turn_light != null:
		if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and _turn_order[_turn_idx].alive:
			var cur_u = _turn_order[_turn_idx]
			var goal_lp: Vector3 = cur_u.position + cur_u._visual_offset + Vector3(0.0, 2.55, 0.45)
			if not _active_turn_light.visible:
				_active_turn_light.position = goal_lp
				_active_turn_light.visible = true
			else:
				_active_turn_light.position = _active_turn_light.position.lerp(goal_lp, 1.0 - exp(-10.0 * delta))
			var turn_lt_base := 0.52 if (_active_cutaway_floor == -1) else 1.22
			_active_turn_light.light_energy = turn_lt_base * (0.94 + 0.06 * sin(_t * 4.5))
		else:
			_active_turn_light.visible = false

	# M4-A Fix #2: Live Chunk Streaming + 360-Degree Cutaway tracking Active Battle Unit + ALL Party Members!
	if _chunk_mgr != null and not _party.is_empty():
		var primary_u = _party[_active_party_idx]
		var extra_cut_pts: Array = []
		if _in_battle and not _turn_order.is_empty() and _turn_idx < _turn_order.size() and _turn_order[_turn_idx].alive:
			primary_u = _turn_order[_turn_idx]
			extra_cut_pts.append(_focus)
		for pu in _party:
			if pu.alive and pu != primary_u:
				extra_cut_pts.append(pu.position)
		_chunk_mgr.update_streaming(primary_u.position)
		# Auto-track seamless walk between Qingxi (X < 110) and Yanyu Boat Crossing (X >= 110)
		var cur_wnode := "yanyu_boat" if float(primary_u.position.x) >= 110.0 else "qingxi_town"
		if cur_wnode != _active_world_node:
			_active_world_node = cur_wnode
			if _world_map_ui != null and _world_map_ui.has_method("set_current_node"):
				_world_map_ui.set_current_node(_active_world_node)
			if cur_wnode == "yanyu_boat" and not bool(_flags.get("ch1_yanyu_arrived", false)):
				_flags["ch1_yanyu_arrived"] = true
				_sync_quests_and_hud(_capture_mode)
			if cur_wnode == "yanyu_boat" and not _capture_mode and DisplayServer.get_name() != "headless" and not bool(_flags.get("ch1_arrival_cg_shown", false)):
				_flags["ch1_arrival_cg_shown"] = true
				_open_story_cg_by_key("ch1_yanyu_arrival")
			_apply_lighting_mood(_dusk_mode)
			_refresh_top_location_label()
		elif not _capture_mode:
			var cur_ct := _chunk_mgr.get_current_chunk_title(primary_u.position)
			if cur_ct != _last_chunk_title:
				_refresh_top_location_label()
		var cut_res: Dictionary = WuxiaCutawaySystemScript.update_all(
			_chunk_mgr.all_cutaway_buildings,
			_cutaway_states,
			primary_u.position,
			_cam.global_position,
			delta,
			false,
			_forced_cutaway_id,
			_forced_cutaway_floor,
			extra_cut_pts
		)
		var new_id: String = str(cut_res.get("active_id", ""))
		var new_title: String = str(cut_res.get("active_title", ""))
		var new_fl: int = int(cut_res.get("active_floor", 1))
		var canopy_pts: Array = [primary_u.position] + extra_cut_pts
		WuxiaCutawaySystemScript.update_canopy_roofs(
			_chunk_mgr.all_canopy_roofs,
			canopy_pts,
			_cam.global_position,
			delta,
			false,
			new_fl == -1 or _forced_cutaway_floor == -1
		)
		if new_id != _active_cutaway_id or new_title != _active_cutaway_title or new_fl != _active_cutaway_floor:
			var prev_fl := _active_cutaway_floor
			var prev_cid := _active_cutaway_id
			_active_cutaway_id = new_id
			_active_cutaway_title = new_title
			_active_cutaway_floor = new_fl
			_refresh_top_location_label()
			_sync_cutaway_containers()
			if (prev_fl == -1) != (_active_cutaway_floor == -1) or (_active_cutaway_floor == -1) != _cellar_lighting_active or (prev_cid.is_empty() != _active_cutaway_id.is_empty() and _active_world_node == "yanyu_boat"):
				_apply_lighting_mood(_dusk_mode)
		var ib_now: float = float(cut_res.get("max_indoor_blend", 0.0))
		if _tilt_mat != null:
			_tilt_mat.set_shader_parameter("indoor_blend", 0.32 if _active_cutaway_floor == -1 else ib_now * 0.48)
		_apply_indoor_sun_blend(ib_now)
		_sync_cellar_road_overlay()
		# 剖切/灯光翻转之后再按新状态取一次曝光，保证与灯光同帧（避免进出地窖首帧失配）
		_update_context_exposure(0.0)

		# Animate bobbing Wupeng boats & spinning canal waterwheels (skip hibernated chunks!)
		for b_item: Dictionary in _chunk_mgr.all_anim_boats:
			var bn: Node3D = b_item.get("node", null) as Node3D
			if bn != null and is_instance_valid(bn) and bn.is_visible_in_tree():
				var ph: float = float(b_item.get("phase", 0.0))
				bn.position.y = float(b_item.get("base_y", -0.46)) + sin(_t * 1.55 + ph) * 0.045
				bn.rotation_degrees.z = sin(_t * 1.15 + ph) * 1.5
		for wh: Node3D in _chunk_mgr.all_anim_wheels:
			if wh != null and is_instance_valid(wh) and wh.is_visible_in_tree():
				wh.rotation_degrees.x += delta * 24.0

	# M4-B: Execute queued DOS2 Auto-Approach skill as soon as tactical walk arrives!
	if _in_battle and not _pending_skill_approach.is_empty():
		var p_caster = _pending_skill_approach.get("caster", null)
		if p_caster == null or not is_instance_valid(p_caster) or not p_caster.alive:
			_pending_skill_approach.clear()
		elif not p_caster.is_moving_tactical():
			var p_mid := String(_pending_skill_approach.get("mid", ""))
			var p_pos: Vector3 = _pending_skill_approach.get("target_pos", Vector3.ZERO) as Vector3
			var p_u = _pending_skill_approach.get("target_unit", null)
			_pending_skill_approach.clear()
			if p_u != null and is_instance_valid(p_u) and p_u.alive:
				p_pos = p_u.position
			_execute_skill(p_caster, p_mid, p_pos, p_u)

	# M4-B + M5.6: Step 35 Purposeful-Activity Living Town NPCs (respect battle anchor & modal pause!)
	var ui_paused_life: bool = _is_crpg_modal_open() or bool(_dialogue_ui.is_open()) or _world_map_ui.visible or _is_defeat_overlay_open()
	if _npc_life != null and not _party.is_empty():
		if not ui_paused_life:
			_npc_life.step_life(delta, _party[_active_party_idx].position, _in_battle, _battle_anchor)
		if _in_battle:
			for e_vis in _get_battle_enemies():
				if is_instance_valid(e_vis) and e_vis.alive and not e_vis.visible:
					e_vis.visible = true

	# M5.5 + M5.6 P1-3: Live Stealth Vision Cones across ALL stealthed heroes + Real-Time Exploration Spot Detection!
	if _stealth_sys != null and _stealth_sys.stealth_active and not _party.is_empty():
		var space_st := get_world_3d().direct_space_state if get_world_3d() != null else null
		var st_positions: Array = []
		for hu_s in _party:
			if hu_s != null and is_instance_valid(hu_s) and bool(hu_s.alive) and _stealth_sys.is_unit_stealthed(hu_s):
				st_positions.append(hu_s.position as Vector3)
		_update_stealth_vision_cones(_party[_active_party_idx].position, _enemies + _town_npcs, delta, space_st, st_positions)
		if not _in_battle and not _capture_mode:
			_tick_stealth_detection(delta, false)

	# M5.6 Exploration Dynamic Log Strip Auto-Fade (remains visible in capture mode & restores cleanly after modal closes!)
	if _explore_log_panel != null:
		if _in_battle or _hide_all_hud_for_base or ui_paused_life:
			_explore_log_panel.visible = false
		elif _explore_log_timer > 0.0:
			_explore_log_panel.visible = true
			_explore_log_timer = maxf(0.0, _explore_log_timer - delta)
			if _explore_log_timer <= 0.6:
				_explore_log_panel.modulate.a = clampf(_explore_log_timer / 0.6, 0.0, 1.0)
			else:
				_explore_log_panel.modulate.a = 1.0
			if _explore_log_timer <= 0.0:
				_explore_log_panel.visible = false

	# M4-B: Smooth Turn Banner Fade
	if _turn_banner != null and _turn_banner.visible:
		if _hide_all_hud_for_base or not _in_battle:
			_turn_banner.visible = false
			_turn_banner_t = 0.0
		elif _turn_banner_t > 0.0:
			_turn_banner_t -= delta
			if _turn_banner_t <= 0.35:
				_turn_banner.modulate.a = clampf(_turn_banner_t / 0.35, 0.0, 1.0)
			if _turn_banner_t <= 0.0:
				_turn_banner.visible = false

	_sync_all_sprite_facings()
	_xray_frame_counter += 1
	var xray_mod := 3 if _in_battle else 5
	if (_xray_frame_counter % xray_mod) == 0:
		_update_party_xray_occlusion()

	_refl_lantern_frame += 1
	if _art_polish and _dusk_mode and (_refl_lantern_frame % 20) == 0:
		_sync_water_reflections(false)
	if (_xray_frame_counter % 2) == 0:
		var cam_p_lt := _cam.global_position if _cam != null else Vector3.ZERO
		var base_e := 2.45 if _dusk_mode else 0.72
		for i in range(_lantern_lights.size()):
			var lt_i := _lantern_lights[i]
			if is_instance_valid(lt_i) and lt_i.visible and lt_i.is_visible_in_tree() and cam_p_lt.distance_squared_to(lt_i.global_position) <= 1225.0:
				lt_i.light_energy = base_e * (0.95 + 0.05 * sin(_t * 4.2 + float(i) * 1.7))
	if _active_cutaway_floor == -1 and _chunk_mgr != null:
		for cb_lt in _chunk_mgr.all_cutaway_buildings:
			if cb_lt is Dictionary and String((cb_lt as Dictionary).get("id", "")) == "apothecary_cellar":
				var il_arr: Array = (cb_lt as Dictionary).get("interior_lights", []) as Array
				for ti in range(il_arr.size()):
					if il_arr[ti] is Dictionary and int((il_arr[ti] as Dictionary).get("floor", 1)) == -1:
						var tl_o: Light3D = (il_arr[ti] as Dictionary).get("light", null) as Light3D
						var tl_base: float = float((il_arr[ti] as Dictionary).get("base", 4.6))
						if tl_o != null and is_instance_valid(tl_o):
							tl_o.light_energy = tl_base * (0.93 + 0.07 * sin(_t * 6.8 + float(ti) * 2.3))
				break

	if _items_db != null and _quest_log != null and int(_items_db.bag_revision) != _last_quest_bag_rev:
		_sync_quests_and_hud(_capture_mode)

	var crpg_modal_open: bool = _is_crpg_modal_open()
	var overlay_open: bool = bool(_dialogue_ui.is_open()) or _world_map_ui.visible or _is_defeat_overlay_open()
	var hide_hud: bool = overlay_open or _hide_all_hud_for_base
	if _left_hud_col:
		_left_hud_col.visible = not hide_hud
	if _quest_plaque:
		_quest_plaque.visible = (not hide_hud) and (not _in_battle)
	# Hide exploration-only left quick buttons (split/roster/stealth/inventory/quest) during battle so left margin stays clean & never clips combat popups!
	if _left_latch_row != null:
		_left_latch_row.visible = not _in_battle
	if _stealth_hud_btn != null:
		_stealth_hud_btn.visible = not _in_battle
	if _inv_hud_btn != null:
		_inv_hud_btn.visible = not _in_battle
	if _quest_hud_btn != null:
		_quest_hud_btn.visible = not _in_battle
	if _bottom_hotkey_pill:
		_bottom_hotkey_pill.visible = (not hide_hud) and (not _in_battle)
	if _battle_top_bar:
		_battle_top_bar.visible = _in_battle and (not hide_hud)
	if _battle_bottom_bar:
		_battle_bottom_bar.visible = _in_battle and (not hide_hud)
	if _roster_hud_btn != null:
		_roster_hud_btn.disabled = _in_battle and _battle_busy
	if _battle_inv_btn != null:
		_battle_inv_btn.disabled = _in_battle and _battle_busy
	if _combat_log_panel:
		_combat_log_panel.visible = _in_battle and (not hide_hud)
	if hide_hud or crpg_modal_open:
		if _prompt_box:
			_prompt_box.visible = false
		if _examine_plate:
			_examine_plate.visible = false
		if _cursor_pill:
			_cursor_pill.visible = false

	var allow_alt_now: bool = _alt_highlight_on and (not hide_hud) and ((not crpg_modal_open) or String(_crpg_menus._active_mode) == "context")
	if allow_alt_now:
		_update_alt_pills()
	else:
		for p in _alt_pills:
			p.visible = false
	_update_unit_bars_2d()

	# M6-6 Real-Time Jiangnan Silk-and-Bamboo BGM + Spatial Canal/Market/Inn/Cellar Ambience Mix
	if _audio_dir != null and not _party.is_empty():
		var listen_u = _party[_active_party_idx]
		if listen_u != null and is_instance_valid(listen_u):
			_audio_dir.update_mix(delta, listen_u.position, _in_battle, _dusk_mode, _active_cutaway_id, _active_cutaway_floor, false)

	if not _capture_mode and not _in_battle and not hide_hud and not crpg_modal_open:
		var leader = _party[_active_party_idx]
		var best_item: Dictionary = {}
		var best_d := 99.0
		for poi: Dictionary in _pois:
			var did_chk := String(poi.get("dialogue_id", ""))
			if _is_dialogue_blocked_by_dead_npc(did_chk) or _is_dialogue_blocked_by_provoked_npc(did_chk):
				continue
			var p: Vector3 = poi["pos"] as Vector3
			if absf(leader.position.y - p.y) > 2.35:
				continue
			var rad := float(poi.get("radius", 3.5))
			var d := Vector2(leader.position.x - p.x, leader.position.z - p.z).length()
			if d < rad and d < best_d:
				best_d = d
				best_item = poi.duplicate()
				best_item["kind"] = "poi"
		# M6-4 Fallback Solo POIs when key NPCs are killed (ZERO soft-lock, strictly requires Water Log!)
		if bool(_flags.get("npc_dead_boatman_wu", false)):
			var dock_p := Vector3(-8.8, 0.14, 18.8)
			if absf(leader.position.y - dock_p.y) <= 2.35:
				var d_dk := Vector2(leader.position.x - dock_p.x, leader.position.z - dock_p.z).length()
				if d_dk < 3.6 and d_dk < best_d:
					best_d = d_dk
					if _can_solo_boat_depart():
						best_item = {
							"kind": "poi",
							"pos": dock_p,
							"dialogue_id": "dock_boat_solo_depart",
							"hint": "[E] 凭《水路遗册》自行解缆撑船北上沧州",
						}
					else:
						best_item = {
							"kind": "poi",
							"pos": dock_p,
							"dialogue_id": "",
							"hint": "乌篷船缆绳紧锁：请先寻回老船夫遗落《水路遗册》方能自行解缆",
						}
		if bool(_flags.get("npc_dead_waiter_xiaoer", false)) and not bool(_flags.get("upstairs_poisoned", false)):
			var hearth_p := Vector3(-34.6, 0.28, -21.4)
			if absf(leader.position.y - hearth_p.y) <= 2.35:
				var d_hr := Vector2(leader.position.x - hearth_p.x, leader.position.z - hearth_p.z).length()
				if d_hr < 3.4 and d_hr < best_d:
					best_d = d_hr
					best_item = {
						"kind": "poi",
						"pos": hearth_p,
						"dialogue_id": "kitchen_hearth_solo",
						"hint": "[E] 查看客栈后厨温酒炉灶（趁无人施计下药）",
					}
		# M7 Chapter 1 Solo Fallback POIs when key Yanyu NPCs are slain (ZERO soft-lock!)
		var ch1_boat_npcs_dead: bool = (
			bool(_flags.get("npc_dead_liqi_assassin_npc", false))
			or bool(_flags.get("npc_dead_liqi_assassin", false))
			or bool(_flags.get("enc_dead_liqi_assassin", false))
			or bool(_flags.get("npc_dead_liu_ruyan", false))
		)
		if ch1_boat_npcs_dead and not bool(_flags.get("ch1_duanmai_found", false)):
			var altar_p := Vector3(220.0, 3.93, -3.5)
			if absf(leader.position.y - altar_p.y) <= 2.35:
				var d_al := Vector2(leader.position.x - altar_p.x, leader.position.z - altar_p.z).length()
				if d_al < 3.8 and d_al < best_d:
					best_d = d_al
					best_item = {
						"kind": "poi",
						"pos": altar_p,
						"dialogue_id": "ch1_solo_boat_altar",
						"hint": "[E] 勘验听月画舫二楼血衣暗案（独狼检证）",
					}
		var ch1_yan_dead: bool = (
			bool(_flags.get("npc_dead_yan_tieyi_npc", false))
			or bool(_flags.get("npc_dead_yan_tieyi", false))
			or bool(_flags.get("enc_dead_yan_tieyi", false))
		)
		if ch1_yan_dead and not bool(_flags.get("ch1_watergate_flooded", false)):
			var lever_p := Vector3(250.0, 0.14, 42.0)
			if absf(leader.position.y - lever_p.y) <= 2.35:
				var d_lv := Vector2(leader.position.x - lever_p.x, leader.position.z - lever_p.z).length()
				if d_lv < 3.8 and d_lv < best_d:
					best_d = d_lv
					best_item = {
						"kind": "poi",
						"pos": lever_p,
						"dialogue_id": "ch1_solo_watergate_lever",
						"hint": "[E] 拉下九渡总闸手动泄洪扳手（独狼开闸）",
					}
		for ru in _reserve_party:
			if ru == null or not is_instance_valid(ru) or not bool(ru.visible) or not bool(ru.alive):
				continue
			var rp: Vector3 = ru.position as Vector3
			if absf(leader.position.y - rp.y) > 2.35:
				continue
			var rd := Vector2(leader.position.x - rp.x, leader.position.z - rp.z).length()
			if rd < 3.2 and rd < best_d:
				best_d = rd
				best_item = {
					"kind": "reserve",
					"unit": ru,
					"pos": rp,
					"hint": "[E] 与客栈休整中的「%s」搭话 / 唤回出战" % String(ru.display_name),
				}

		_active_interact = best_item
		if not best_item.is_empty():
			_prompt_lbl.text = String(best_item.get("hint", "[E] 交互"))
			_prompt_box.visible = true
		else:
			_prompt_box.visible = false


func _set_combat_popups_visible(vis: bool) -> void:
	if get_tree() != null:
		for nd in get_tree().get_nodes_in_group("combat_popups"):
			if nd is Label3D and is_instance_valid(nd):
				(nd as Label3D).visible = vis
	var units_root := get_node_or_null("CRPGUnits")
	if units_root != null:
		for ch in units_root.get_children():
			if ch is Label3D and (ch.has_meta("is_combat_popup") or ch != _preview_lbl):
				(ch as Label3D).visible = vis
	for ch in get_children():
		if ch is Label3D and ch.has_meta("is_combat_popup"):
			(ch as Label3D).visible = vis


func _clear_combat_popups() -> void:
	if get_tree() != null:
		for nd in get_tree().get_nodes_in_group("combat_popups"):
			if nd != null and is_instance_valid(nd):
				nd.queue_free()
	var units_root := get_node_or_null("CRPGUnits")
	if units_root != null:
		for ch in units_root.get_children():
			if ch is Label3D and ch.has_meta("is_combat_popup"):
				ch.queue_free()
	for ch in get_children():
		if ch is Label3D and ch.has_meta("is_combat_popup"):
			ch.queue_free()


## Exact screen projection matching wuxia_hd2d_sprite.gdshader's Camera-Plane Billboard!
## Uses per-sprite measured opaque crown height (minus 3.5/160 sole sink) so bars sit snugly on real hair/hat tops.
func _project_unit_head_2d(u: Node3D, head_pad: float = 0.06) -> Dictionary:
	var foot_vis: Vector3 = u.position + u._visual_offset
	var foot_view: Vector3 = _cam.global_transform.affine_inverse() * foot_vis
	if foot_view.z >= -0.25:
		return {"behind": true, "head": Vector2(-9999.0, -9999.0), "foot": Vector2(-9999.0, -9999.0)}
	var p_scale: float = 1.0
	if u._sprite_mat != null:
		var ps_v: Variant = u._sprite_mat.get_shader_parameter("pitch_scale")
		if ps_v != null:
			p_scale = clampf(float(ps_v), 0.75, 1.15)
	var quad_h: float = 2.58 if u.is_boss else 2.28
	if u._sprite_mesh != null and u._sprite_mesh.mesh is QuadMesh:
		quad_h = (u._sprite_mesh.mesh as QuadMesh).size.y
	var head_ratio: float = float(u.sprite_head_ratio) if ("sprite_head_ratio" in u) else 0.85
	var eff_h: float = quad_h * maxf(0.68, head_ratio - 0.022) * (1.0 - float(u._cur_squash)) * (1.0 - float(u._cur_stagger) * 0.16)
	var lean_x: float = (float(u._cur_lean) * eff_h + float(u._cur_stagger) * 0.09) * p_scale
	var head_view: Vector3 = foot_view + Vector3(lean_x, (eff_h + head_pad) * p_scale, 0.0)
	var head_world: Vector3 = _cam.global_transform * head_view
	return {
		"behind": false,
		"head": _cam.unproject_position(head_world),
		"foot": _cam.unproject_position(foot_vis),
	}


func _export_combat_unit_screen_coords(out_dir: String) -> void:
	if _cam == null:
		return
	var vp_sz := get_viewport().get_visible_rect().size
	var units_arr: Array[Dictionary] = []
	var all_u: Array = _party + _enemies
	for u in all_u:
		var proj := _project_unit_head_2d(u, 0.08)
		var behind: bool = bool(proj["behind"])
		var sp_vis: Vector2 = proj["head"]
		var sp_foot: Vector2 = proj["foot"]
		units_arr.append({
			"id": u.unit_id,
			"name": u.display_name,
			"short_name": u.display_name.split(" · ")[0],
			"side": "player" if u.is_player else "enemy",
			"is_boss": u.is_boss,
			"alive": u.alive,
			"hp": u.hp,
			"max_hp": u.max_hp,
			"poise": u.poise,
			"max_poise": u.max_poise,
			"broken": u.broken_turns > 0,
			"status_tags": u.get_non_broken_status_tags(),
			"behind_camera": behind,
			"x": snappedf(sp_vis.x, 0.5),
			"y": snappedf(sp_vis.y, 0.5),
			"foot_x": snappedf(sp_foot.x, 0.5),
			"foot_y": snappedf(sp_foot.y, 0.5),
		})
	var payload := {
		"vp_w": int(vp_sz.x),
		"vp_h": int(vp_sz.y),
		"units": units_arr,
	}
	var p := out_dir.path_join("m3_combat_unit_screen_coords.json")
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
		print("M3_COORDS_SAVED: ", p)


func _set_hud_hidden_for_base(hidden: bool) -> void:
	_hide_all_hud_for_base = hidden
	if _left_hud_col:
		_left_hud_col.visible = not hidden
	if _quest_plaque:
		_quest_plaque.visible = (not hidden) and (not _in_battle)
	if _explore_log_panel and hidden:
		_explore_log_panel.visible = false
	if _bottom_hotkey_pill:
		_bottom_hotkey_pill.visible = (not hidden) and (not _in_battle)
	if _battle_top_bar:
		_battle_top_bar.visible = _in_battle and (not hidden)
	if _battle_bottom_bar:
		_battle_bottom_bar.visible = _in_battle and (not hidden)
	if _combat_log_panel:
		_combat_log_panel.visible = _in_battle and (not hidden)
	if _examine_plate and hidden:
		_examine_plate.visible = false
	if _cursor_pill and hidden:
		_cursor_pill.visible = false
	if _prompt_box:
		_prompt_box.visible = false
	for p in _alt_pills:
		p.visible = false
	for pid in _offscreen_pointers.keys():
		if hidden:
			(_offscreen_pointers[pid] as Control).visible = false
	_update_unit_bars_2d()


func _set_shot(f: Vector3, yaw: float, pitch: float, dist: float) -> void:
	_focus = f
	_focus_goal = f
	_focus_gliding = false
	_yaw_deg = yaw
	_pitch_deg = pitch
	_target_pitch_deg = pitch
	_dist = dist
	_target_dist = dist
	_cam_shake_amp = 0.0
	_update_camera()
	_sync_all_sprite_facings()


func _save_wait(frames: int) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _save_shot(out_dir: String, fname: String, wait_frames: int = 24) -> void:
	for _i in range(wait_frames):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var p := out_dir.path_join(fname)
	img.save_png(p)
	print("M3_CAPTURED: ", p)


func _update_unit_bars_2d() -> void:
	if _cam == null:
		return
	var show_bars: bool = _in_battle and (not _hide_all_hud_for_base) and not bool(_dialogue_ui.is_open()) and not _world_map_ui.visible
	var show_barks: bool = (not _hide_all_hud_for_base) and (not bool(_dialogue_ui.is_open())) and (not _world_map_ui.visible)

	# Fast-path in exploration when no combat bars are active and no unit has a live bark!
	if not show_bars:
		if _any_unit_bars_shown:
			_hide_all_unit_combat_widgets()
			_any_unit_bars_shown = false
		if not show_barks:
			if _any_bark_pills_shown:
				for bp0: Dictionary in _bark_pills:
					(bp0["panel"] as Control).visible = false
				_any_bark_pills_shown = false
			return
		var has_live_bark := false
		for bu_chk in _party:
			if bu_chk != null and is_instance_valid(bu_chk) and bool(bu_chk.visible) and bu_chk.has_active_bark():
				has_live_bark = true; break
		if not has_live_bark:
			for bu_chk in _reserve_party:
				if bu_chk != null and is_instance_valid(bu_chk) and bool(bu_chk.visible) and bu_chk.has_active_bark():
					has_live_bark = true; break
		if not has_live_bark:
			for bu_chk in _enemies:
				if bu_chk != null and is_instance_valid(bu_chk) and bool(bu_chk.visible) and bu_chk.has_active_bark():
					has_live_bark = true; break
		if not has_live_bark:
			for bu_chk in _town_npcs:
				if bu_chk != null and is_instance_valid(bu_chk) and bool(bu_chk.visible) and bu_chk.has_active_bark():
					has_live_bark = true; break
		if not has_live_bark:
			if _any_bark_pills_shown:
				for bp1: Dictionary in _bark_pills:
					(bp1["panel"] as Control).visible = false
				_any_bark_pills_shown = false
			return

	var vp_sz := get_viewport().get_visible_rect().size
	var min_x := 40.0
	var max_x := maxf(240.0, vp_sz.x - 40.0)
	var min_y := 96.0 # Strictly below Top-Center Turn Order Bar!
	var max_y := maxf(260.0, vp_sz.y - 186.0) # Strictly above Bottom AP Combat Bar!

	var b_enemies_hud: Array = _get_battle_enemies() if _in_battle else []
	if show_bars or _any_unit_bars_shown:
		_hide_all_unit_combat_widgets()
	_any_unit_bars_shown = false
	var candidates: Array[Dictionary] = []
	var head_rects_by_uid: Dictionary = {}
	var body_rects: Array[Rect2] = []
	var left_edge_slot := 0
	var right_edge_slot := 0
	_last_offscreen_clamped_count = 0

	if show_bars:
		var all_u: Array = _party + b_enemies_hud
		for u in all_u:
			if u == null or not is_instance_valid(u) or not u.alive or not u.visible:
				continue
			var uid_s := String(u.unit_id)
			var w: Dictionary = _unit_bar_widgets.get(uid_s, {})
			var ptr: Button = _offscreen_pointers.get(uid_s, null) as Button
			if w.is_empty():
				continue
			var root: VBoxContainer = w["root"]
			var proj := _project_unit_head_2d(u, 0.02)
			var behind: bool = bool(proj["behind"])
			var sp: Vector2 = proj["head"]
			var sp_foot: Vector2 = proj["foot"]

			# Never clamp off-screen unit HP bars onto screen edges; use clickable Edge Pointers instead!
			var offscreen: bool = behind or sp.x < 16.0 or sp.x > vp_sz.x - 16.0 or sp.y < 16.0 or sp.y > vp_sz.y - 16.0
			if offscreen:
				root.visible = false
				if ptr != null:
					var short_nm_o: String = u.display_name.split(" · ")[0]
					var dist_m: int = int(round(_focus.distance_to(u.position)))
					var cam_local_x: float = (_cam.global_transform.affine_inverse() * u.position).x
					var on_left: bool = cam_local_x < 0.0
					ptr.text = ("◀ %s %dm" % [short_nm_o, dist_m]) if on_left else ("%s %dm ▶" % [short_nm_o, dist_m])
					var py: float = clampf(sp_foot.y, 175.0, vp_sz.y - 240.0) if not behind else (210.0 + float(left_edge_slot if on_left else right_edge_slot) * 34.0)
					if on_left:
						py = clampf(maxf(py, 265.0 + float(left_edge_slot) * 34.0), 265.0, vp_sz.y - 230.0)
						left_edge_slot += 1
						ptr.position = Vector2(16.0, py)
					else:
						py = clampf(maxf(py, 175.0 + float(right_edge_slot) * 34.0), 175.0, vp_sz.y - 230.0)
						right_edge_slot += 1
						ptr.position = Vector2(vp_sz.x - 144.0, py)
					ptr.visible = true
					_any_unit_bars_shown = true
				continue

			if ptr != null:
				ptr.visible = false

			# Compact head/face box ONLY (44x38px) — NEVER treat distant back-row legs as a high-penalty barrier that launches front-row bars onto back-row shoulders!
			var hrect := Rect2(sp.x - 22.0, sp.y + 2.0, 44.0, 38.0)
			head_rects_by_uid[uid_s] = hrect
			body_rects.append(hrect)

			var tag_s: String = u.get_non_broken_status_tags()
			var raw_disp: String = String(u.display_name)
			var short_nm: String = raw_disp if (raw_disp.find(" · 甲") >= 0 or raw_disp.find(" · 乙") >= 0) else raw_disp.split(" · ")[0]
			(w["label"] as Label).text = short_nm + ((" [" + tag_s + "]") if tag_s != "" else "")

			var badge: PanelContainer = w["badge"]
			var is_broken: bool = (u.broken_turns > 0)
			badge.visible = is_broken
			if is_broken:
				badge.modulate = Color(1.0, 0.92 + 0.08 * sin(_t * 8.0), 0.85, 1.0)

			var bw: float = float(w["bar_w"])
			var hp_w: float = bw * clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
			(w["hp"] as ColorRect).size.x = hp_w
			(w["hp_hi"] as ColorRect).size.x = hp_w
			(w["poise"] as ColorRect).size.x = 0.0 if is_broken else (bw * clampf(float(u.poise) / float(maxi(1, u.max_poise)), 0.0, 1.0))
			(w["ps_bg"] as ColorRect).color = Color(0.46, 0.16, 0.06, 0.95) if is_broken else Color(0.13, 0.13, 0.14, 0.95)

			var rsz := root.get_combined_minimum_size()
			var lbl_txt_w := 0.0
			if _font_body != null:
				lbl_txt_w = _font_body.get_string_size((w["label"] as Label).text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
			rsz.x = maxf(rsz.x, maxf(bw + 6.0, lbl_txt_w))
			if rsz.y < 32.0:
				rsz.y = 32.0
			candidates.append({
				"unit_id": uid_s,
				"root": root,
				"sp": sp,
				"sp_foot": sp_foot,
				"sz": rsz,
				"y_sort": sp.y,
			})

	# Place back-row units FIRST (ascending sp.y) with a tight leash (+/-26px X, -28..+10px Y) so NO bar ever leaps onto another fighter!
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y_sort"]) < float(b["y_sort"]))
	var placed: Array[Rect2] = []
	if _left_hud_col != null and _left_hud_col.visible:
		placed.append(_left_hud_col.get_global_rect().grow(6.0))
	else:
		placed.append(Rect2(0.0, 0.0, 250.0, 380.0))
	if _in_battle and _battle_top_bar != null and _battle_top_bar.visible:
		placed.append(_battle_top_bar.get_global_rect().grow(4.0))
	elif not _in_battle and _quest_plaque != null and _quest_plaque.visible:
		placed.append(_quest_plaque.get_global_rect().grow(6.0))
	if _in_battle and _turn_banner != null and _turn_banner.visible:
		placed.append(_turn_banner.get_global_rect().grow(4.0))
	if _examine_plate != null and _examine_plate.visible:
		placed.append(Rect2(vp_sz.x * 0.5 - 260.0, 94.0, 520.0, 108.0))
	var bar_rects: Dictionary = {}
	for item: Dictionary in candidates:
		var uid_i: String = String(item["unit_id"])
		var root: VBoxContainer = item["root"]
		var sp: Vector2 = item["sp"]
		var rsz: Vector2 = item["sz"]
		var base_x: float = clampf(sp.x - rsz.x * 0.5, min_x, max_x - rsz.x)
		var base_y: float = clampf(sp.y - rsz.y - 2.0, min_y, max_y - rsz.y)
		# Tight leash strictly tethered to each unit's own crown — ZERO -80/-118px sky-launch!
		var try_pos: Array[Vector2] = [
			Vector2(base_x, base_y),
			Vector2(base_x, base_y - 14.0),
			Vector2(base_x - 20.0, base_y),
			Vector2(base_x + 20.0, base_y),
			Vector2(base_x, base_y + 10.0),
			Vector2(base_x - 26.0, base_y - 14.0),
			Vector2(base_x + 26.0, base_y - 14.0),
			Vector2(base_x, base_y - 28.0),
		]
		var best_rect := Rect2(Vector2(base_x, base_y), rsz)
		var best_cost := 1e12
		for tp: Vector2 in try_pos:
			var cx: float = clampf(tp.x, min_x, max_x - rsz.x)
			var cy: float = clampf(tp.y, min_y, max_y - rsz.y)
			var cand := Rect2(Vector2(cx, cy), rsz)
			var ov_cost := 0.0
			for pl_k: Rect2 in placed:
				var inter2: Rect2 = cand.intersection(pl_k.grow(3.0))
				if inter2.has_area():
					ov_cost += inter2.get_area() * 52.0
			for hk in head_rects_by_uid.keys():
				if String(hk) == uid_i:
					continue
				var inter_h: Rect2 = cand.intersection((head_rects_by_uid[hk] as Rect2))
				if inter_h.has_area():
					ov_cost += inter_h.get_area() * 5.0
			var dist_pen: float = absf(cx - base_x) * 3.2 + absf(cy - base_y) * 4.2
			var tot_cost: float = ov_cost + dist_pen
			if tot_cost < best_cost:
				best_cost = tot_cost
				best_rect = cand
		placed.append(best_rect)
		bar_rects[uid_i] = best_rect
		root.position = best_rect.position
		root.visible = true
		_any_unit_bars_shown = true

	# Render Active 2D B2 Dark-Ink Speech Barks strictly on VISIBLE units (including _reserve_party!) tightly tethered to own head/bar!
	for bp: Dictionary in _bark_pills:
		(bp["panel"] as Control).visible = false
	_any_bark_pills_shown = false
	if show_barks and not _bark_pills.is_empty():
		var bk_idx := 0
		var bark_pool: Array = (_party + b_enemies_hud) if _in_battle else (_party + _reserve_party + _enemies + _town_npcs)
		var built_exp_bodies := false
		for bu in bark_pool:
			if bk_idx >= _bark_pills.size():
				break
			if bu == null or not is_instance_valid(bu) or not bool(bu.visible) or not bu.has_active_bark():
				continue
			if not _in_battle and not built_exp_bodies:
				built_exp_bodies = true
				for pu_br in _party + _reserve_party:
					if pu_br != null and is_instance_valid(pu_br) and bool(pu_br.visible) and bool(pu_br.alive):
						var pbr := _project_unit_head_2d(pu_br, 0.02)
						if not bool(pbr["behind"]):
							var h2: Vector2 = pbr["head"]
							body_rects.append(Rect2(h2.x - 22.0, h2.y + 2.0, 44.0, 38.0))
			var bproj := _project_unit_head_2d(bu, 0.02)
			if bool(bproj["behind"]):
				continue
			var bsp: Vector2 = bproj["head"]
			if bsp.x < 96.0 or bsp.x > vp_sz.x - 96.0 or bsp.y < 52.0 or bsp.y > vp_sz.y - 140.0:
				continue
			var bp_d: Dictionary = _bark_pills[bk_idx]
			var pnl: PanelContainer = bp_d["panel"] as PanelContainer
			var lbl: Label = bp_d["label"] as Label
			var btxt := String(bu.bark_text)
			lbl.add_theme_color_override("font_color", bu.bark_color)
			var psz: Vector2
			if String(bp_d.get("cached_txt", "")) != btxt:
				lbl.text = btxt
				pnl.size = Vector2.ZERO
				pnl.reset_size()
				psz = pnl.get_combined_minimum_size()
				if _font_body != null:
					var tsz := _font_body.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
					psz.x = maxf(psz.x, ceilf(tsz.x) + 26.0)
					psz.y = maxf(psz.y, ceilf(tsz.y) + 12.0)
				pnl.size = psz
				bp_d["cached_txt"] = btxt
				bp_d["cached_sz"] = psz
			else:
				psz = bp_d.get("cached_sz", pnl.size) as Vector2
				if pnl.size != psz:
					pnl.size = psz
			var min_top_y := 20.0 if _in_battle else 48.0
			var max_bot_y := maxf(min_top_y, vp_sz.y - psz.y - 196.0)
			var min_left_x := 20.0
			var max_right_x := maxf(min_left_x, vp_sz.x - psz.x - 24.0)

			var anchor_x := clampf(bsp.x - psz.x * 0.5, min_left_x, max_right_x)
			var anchor_y := clampf(bsp.y - psz.y - 8.0, min_top_y, max_bot_y)
			var bark_cands: Array[Vector2] = []
			if bar_rects.has(String(bu.unit_id)):
				var br: Rect2 = bar_rects[String(bu.unit_id)]
				anchor_x = clampf(br.position.x + br.size.x * 0.5 - psz.x * 0.5, min_left_x, max_right_x)
				anchor_y = clampf(br.position.y - psz.y - 8.0, min_top_y, max_bot_y)
				bark_cands = [
					Vector2(anchor_x, anchor_y),
					Vector2(anchor_x, anchor_y - 38.0),
					Vector2(anchor_x, anchor_y - 72.0),
					Vector2(anchor_x + 48.0, anchor_y - 42.0),
					Vector2(anchor_x - 48.0, anchor_y - 42.0),
					Vector2(br.position.x - psz.x - 16.0, br.position.y + 42.0),
					Vector2(br.position.x - psz.x - 16.0, br.position.y + 78.0),
					Vector2(br.position.x - psz.x - 16.0, br.position.y - 6.0),
					Vector2(br.position.x - psz.x - 16.0, br.position.y - psz.y - 8.0),
					Vector2(anchor_x - 140.0, anchor_y + 52.0),
					Vector2(anchor_x - 180.0, anchor_y + 18.0),
					Vector2(br.end.x + 16.0, br.position.y - 6.0),
					Vector2(br.end.x + 16.0, br.position.y + 42.0),
				]
			else:
				bark_cands = [
					Vector2(anchor_x, anchor_y),
					Vector2(anchor_x, anchor_y - 32.0),
					Vector2(anchor_x - 64.0, anchor_y),
					Vector2(anchor_x + 64.0, anchor_y),
					Vector2(anchor_x - 96.0, anchor_y + 40.0),
				]
			var best_brect := Rect2(Vector2(anchor_x, anchor_y), psz)
			var best_bcost := 1e12
			for bc: Vector2 in bark_cands:
				var cx := clampf(bc.x, min_left_x, max_right_x)
				var cy := clampf(bc.y, min_top_y, max_bot_y)
				var cand := Rect2(Vector2(cx, cy), psz)
				var bcost := 0.0
				for pl_b: Rect2 in placed:
					var ib := cand.intersection(pl_b.grow(10.0))
					if ib.has_area():
						bcost += ib.get_area() * 320.0
				for br_b: Rect2 in body_rects:
					var ib2 := cand.intersection(br_b.grow(2.0))
					if ib2.has_area():
						bcost += ib2.get_area() * 14.0
				bcost += absf(cx - anchor_x) * 1.2 + absf(cy - anchor_y) * 1.8
				if bcost < best_bcost:
					best_bcost = bcost
					best_brect = cand
			best_brect.position.x = clampf(best_brect.position.x, min_left_x, max_right_x)
			best_brect.position.y = clampf(best_brect.position.y, min_top_y, max_bot_y)
			placed.append(best_brect)
			pnl.position = best_brect.position
			pnl.visible = true
			_any_bark_pills_shown = true
			bk_idx += 1


func _ensure_alt_pill_pool(needed: int) -> void:
	var cap := mini(36, needed)
	while _alt_pills.size() < cap:
		var p := PanelContainer.new()
		p.visible = false
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", _make_ink_style(Color(0.055, 0.052, 0.048, 0.88), Color(0.84, 0.70, 0.40, 0.90), 1))
		var lb := Label.new()
		if _font_body:
			lb.add_theme_font_override("font", _font_body)
		lb.add_theme_font_size_override("font_size", 13)
		lb.add_theme_color_override("font_color", Color(0.98, 0.91, 0.68))
		p.add_child(lb)
		_ui_layer.add_child(p)
		_alt_pills.append(p)
	if _crpg_menus != null and _ui_layer != null:
		_ui_layer.move_child(_crpg_menus, _ui_layer.get_child_count() - 1)


func _update_alt_pills() -> void:
	if _cam == null:
		return
	var combined: Array[Dictionary] = []
	for item: Dictionary in _alt_items:
		var bid_lbl := String(item.get("building_id", ""))
		if not bid_lbl.is_empty() and not _active_cutaway_id.is_empty() and bid_lbl == _active_cutaway_id:
			continue
		var ouid := String(item.get("owner_uid", ""))
		if not ouid.is_empty():
			if bool(_flags.get("npc_dead_%s" % ouid, false)):
				continue
			var ou = _find_unit_by_id(_town_npcs, ouid)
			if ou == null:
				ou = _find_unit_by_id(_enemies, ouid)
			if ou != null and not bool(ou.alive):
				continue
		combined.append(item)
	if _stealth_sys != null:
		for c_lbl: Dictionary in _stealth_sys.get_alt_labels():
			combined.append(c_lbl)

	_ensure_alt_pill_pool(combined.size())

	var vp_sz := get_viewport().get_visible_rect().size
	var placed: Array[Rect2] = []
	if _left_hud_col != null and _left_hud_col.visible:
		placed.append(_left_hud_col.get_global_rect().grow(10.0))
	else:
		placed.append(Rect2(0.0, 0.0, 390.0, 370.0))
	if _quest_plaque != null and _quest_plaque.visible:
		placed.append(_quest_plaque.get_global_rect().grow(10.0))
	else:
		placed.append(Rect2(vp_sz.x - 330.0, 0.0, 330.0, 104.0))
	if _bottom_hotkey_pill != null and _bottom_hotkey_pill.visible:
		placed.append(_bottom_hotkey_pill.get_global_rect().grow(10.0))
	else:
		placed.append(Rect2(vp_sz.x - 1280.0, vp_sz.y - 72.0, 1280.0, 72.0))
	if _crpg_menus != null and String(_crpg_menus._active_mode) == "context" and _crpg_menus._context_panel != null and _crpg_menus._context_panel.visible:
		var cp_rect := Rect2(_crpg_menus._context_panel.position, Vector2(276.0, 248.0))
		placed.append(cp_rect.grow(8.0))
	var all_u: Array = _party + _enemies + _town_npcs
	for u in all_u:
		if not u.alive or _cam.is_position_behind(u.position):
			continue
		var usp := _cam.unproject_position(u.position + Vector3(0.0, 1.1, 0.0))
		placed.append(Rect2(usp.x - 42.0, usp.y - 88.0, 84.0, 138.0))

	var allow_show: bool = _alt_highlight_on and (not _in_battle) and (not _dialogue_ui.is_open()) and (not _world_map_ui.visible) and ((not _is_crpg_modal_open()) or String(_crpg_menus._active_mode) == "context")
	var used_n := mini(combined.size(), _alt_pills.size())
	var ref_p: Vector3 = _party[_active_party_idx].position if not _party.is_empty() else _cam.global_position
	for i in range(_alt_pills.size()):
		var pill: PanelContainer = _alt_pills[i]
		if i >= used_n or not allow_show:
			pill.visible = false
			continue
		var entry: Dictionary = combined[i]
		var wp: Vector3 = entry["pos"] as Vector3
		if _cam.is_position_behind(wp) or wp.distance_to(ref_p) > 18.0 or wp.distance_to(_cam.global_position) > 34.0:
			pill.visible = false
			continue
		var sp := _cam.unproject_position(wp)
		# Strictly cull off-screen world labels instead of clamping them onto screen edge / river!
		if sp.x < 32.0 or sp.x > vp_sz.x - 32.0 or sp.y < 32.0 or sp.y > vp_sz.y - 72.0:
			pill.visible = false
			continue
		var lb: Label = pill.get_child(0) as Label
		var txt := String(entry.get("text", ""))
		var col: Color = entry.get("color", Color(0.98, 0.91, 0.68)) as Color
		if lb.text != txt:
			lb.text = txt
		lb.add_theme_color_override("font_color", col)
		var border_c := Color(col.r * 0.88, col.g * 0.88, col.b * 0.88, 0.90)
		pill.add_theme_stylebox_override("panel", _make_ink_style(Color(0.045, 0.068, 0.082, 0.90), border_c, 1))
		var psz := pill.get_combined_minimum_size()
		var orig_pos := sp - Vector2(psz.x * 0.5, psz.y + 10.0)
		var rect := Rect2(orig_pos, psz)
		for _step in range(10):
			var hit := false
			for pr: Rect2 in placed:
				if rect.intersects(pr.grow(5.0)):
					if pr.position.y - rect.size.y - 6.0 > 46.0:
						rect.position.y = pr.position.y - rect.size.y - 6.0
					elif pr.end.x + 8.0 + rect.size.x <= vp_sz.x - 24.0:
						rect.position.x = pr.end.x + 8.0
					else:
						rect.position.y = clampf(pr.end.y + 6.0, 46.0, vp_sz.y - 96.0 - rect.size.y)
					hit = true
					break
			if not hit:
				break
		rect.position.x = clampf(rect.position.x, 24.0, vp_sz.x - 24.0 - rect.size.x)
		rect.position.y = clampf(rect.position.y, 24.0, vp_sz.y - 84.0 - rect.size.y)
		# Never float an Alt pill >48px away from its real 3D object (prevents floating labels over empty river/roofs!)
		if rect.position.distance_to(orig_pos) > 48.0:
			pill.visible = false
			continue
		var blocked_hud := false
		for h_idx in range(mini(3, placed.size())):
			if rect.intersects(placed[h_idx]):
				blocked_hud = true
				break
		if blocked_hud:
			pill.visible = false
			continue
		placed.append(rect)
		pill.position = rect.position
		pill.visible = true


func _snap_seamless_at(pos: Vector3, yaw_d: float, pitch_d: float, dist_m: float, facing: Vector3 = Vector3(0.0, 0.0, -1.0), focus_off: Vector3 = Vector3(0.0, 1.35, 0.0)) -> Dictionary:
	_place_party_formation(pos, facing)
	_reset_leader_trail()
	_set_shot(pos + focus_off, yaw_d, pitch_d, dist_m)
	var cut_res: Dictionary = WuxiaCutawaySystemScript.update_all(
		_chunk_mgr.all_cutaway_buildings, _cutaway_states,
		pos, _cam.global_position, 0.016, true, _forced_cutaway_id, _forced_cutaway_floor
	)
	var snap_canopy_pts: Array = [pos]
	for pu_sc in _party:
		if pu_sc != null and is_instance_valid(pu_sc) and bool(pu_sc.alive):
			snap_canopy_pts.append(pu_sc.position)
	WuxiaCutawaySystemScript.update_canopy_roofs(
		_chunk_mgr.all_canopy_roofs, snap_canopy_pts, _cam.global_position, 0.016, true
	)
	_active_cutaway_id = str(cut_res.get("active_id", ""))
	_active_cutaway_title = str(cut_res.get("active_title", ""))
	_active_cutaway_floor = int(cut_res.get("active_floor", 1))
	var snap_wnode := "yanyu_boat" if float(pos.x) >= 110.0 else "qingxi_town"
	var wnode_changed := (snap_wnode != _active_world_node)
	_active_world_node = snap_wnode
	var want_rain_now := (_active_world_node == "yanyu_boat") and _active_cutaway_id.is_empty() and (_active_cutaway_floor != -1)
	if (_active_cutaway_floor == -1) != _cellar_lighting_active or wnode_changed or (want_rain_now != _yanyu_rain_active):
		_apply_lighting_mood(_dusk_mode)
	else:
		_apply_indoor_sun_blend(float(cut_res.get("max_indoor_blend", 0.0)))
	_refresh_top_location_label()
	_sync_cutaway_containers()
	_sync_all_sprite_facings()
	if _audio_dir != null:
		_audio_dir.update_mix(0.016, pos, _in_battle, _dusk_mode, _active_cutaway_id, _active_cutaway_floor, true)
	return cut_res


# ======================== M6-5 JSON SAVE / LOAD & AUDIO PANEL HANDLERS ========================
func _serialize_unit_snapshot(u) -> Dictionary:
	var p: Vector3 = u.position as Vector3
	var f: Vector3 = u._facing_world as Vector3
	return {
		"id": String(u.unit_id),
		"pos": [p.x, p.y, p.z],
		"facing": [f.x, f.y, f.z],
		"hp": int(u.hp),
		"max_hp": int(u.max_hp),
		"poise": int(u.poise),
		"max_poise": int(u.max_poise),
		"qi": int(u.qi),
		"max_qi": int(u.max_qi),
		"alive": bool(u.alive),
		"is_npc": bool(u.is_npc),
		"broken_turns": int(u.broken_turns),
		"burning_turns": int(u.burning_turns),
		"poison_turns": int(u.poison_turns),
		"wet_turns": int(u.wet_turns),
		"provoked": u in _provoked_npcs,
		"combat_hidden": bool(u.get_meta("combat_hidden", false)),
		"corpse_loot_spawned": bool(u.has_meta("corpse_loot_spawned")),
		"encounter_profile_applied": bool(u.has_meta("_encounter_profile_applied")),
		"encounter_id": String(u.get_meta("encounter_id", "")) if u.has_meta("encounter_id") else "",
	}


func capture_save_data() -> Dictionary:
	var party_arr: Array = []
	for u in _party:
		if u != null and is_instance_valid(u):
			party_arr.append(_serialize_unit_snapshot(u))
	var reserve_arr: Array = []
	for ru in _reserve_party:
		if ru != null and is_instance_valid(ru):
			reserve_arr.append(_serialize_unit_snapshot(ru))

	var units_map: Dictionary = {}
	for eu in (_enemies + _town_npcs):
		if eu == null or not is_instance_valid(eu):
			continue
		var uid := String(eu.unit_id)
		var snap_u: Dictionary = _serialize_unit_snapshot(eu)
		snap_u["is_dynamic"] = bool(eu.has_meta("is_dynamic_encounter")) or (eu in _dynamic_encounter_units)
		units_map[uid] = snap_u

	var trk_sum: Dictionary = _quest_log.get_tracked_summary() if _quest_log != null else {}
	var lead_x: float = float(_party[_active_party_idx].position.x) if not _party.is_empty() else 0.0
	var default_loc: String = "烟雨画舫渡" if lead_x >= 110.0 else "青溪渡"
	var loc_title := _active_cutaway_title if not _active_cutaway_title.is_empty() else default_loc
	return {
		"version": WuxiaSaveSystemScript.SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"active_world_node": _active_world_node,
		"summary": {
			"location": loc_title,
			"quest_stage": String(trk_sum.get("stage_title", "浮尸惊渡")),
			"party_count": party_arr.size(),
			"reserve_count": reserve_arr.size(),
			"silver": int(_items_db.silver) if _items_db != null else 0,
			"dusk": _dusk_mode,
		},
		"world": {
			"dusk_mode": _dusk_mode,
			"active_world_node": _active_world_node,
			"active_party_idx": _active_party_idx,
			"split_party": _split_party,
			"yaw_deg": _yaw_deg,
			"pitch_deg": _target_pitch_deg,
			"dist": _target_dist,
			"focus": [_focus.x, _focus.y, _focus.z],
			"active_cutaway_id": _active_cutaway_id,
			"active_cutaway_floor": _active_cutaway_floor,
		},
		"flags": _flags.duplicate(true),
		"factions": _faction_sys.serialize_state() if _faction_sys != null else {},
		"party": party_arr,
		"reserve_party": reserve_arr,
		"items_db": _items_db.serialize_state() if _items_db != null else {},
		"quest_log": _quest_log.serialize_state() if _quest_log != null else {},
		"units_state": units_map,
		"containers_state": _stealth_sys.serialize_state() if _stealth_sys != null else {},
		"audio_state": _audio_dir.serialize_state() if _audio_dir != null else {},
		"npc_runtime_overrides": _npc_runtime_overrides.duplicate(true),
		"dynamic_triggers": _serialize_dynamic_triggers(),
		"world_map_state": {
			"unlocked_nodes": _world_map_ui.get_unlocked_nodes() if (_world_map_ui != null and _world_map_ui.has_method("get_unlocked_nodes")) else ["qingxi_town", "yanyu_boat"],
			"completed_nodes": _world_map_ui.get_completed_nodes() if (_world_map_ui != null and _world_map_ui.has_method("get_completed_nodes")) else [],
		},
	}


func _serialize_dynamic_triggers() -> Dictionary:
	var out: Dictionary = {}
	for tid_k in _dynamic_triggers.keys():
		var tv = _dynamic_triggers[tid_k]
		if not (tv is Dictionary):
			continue
		var td: Dictionary = (tv as Dictionary).duplicate(true)
		var pv = td.get("pos", Vector3.ZERO)
		if pv is Vector3:
			var vp: Vector3 = pv as Vector3
			td["pos"] = [vp.x, vp.y, vp.z]
		out[String(tid_k)] = td
	return out


func _reapply_data_driven_state(data: Dictionary) -> void:
	# 1. World Map unlocked & completed nodes (reset to defaults, apply saved list, then replay flag prefixes)
	if _world_map_ui != null:
		if _world_map_ui.has_method("set_unlocked_nodes"):
			_world_map_ui.set_unlocked_nodes(["qingxi_town", "yanyu_boat"])
		if _world_map_ui.has_method("set_completed_nodes"):
			_world_map_ui.set_completed_nodes([])
		var wms_v = data.get("world_map_state", null)
		if wms_v is Dictionary:
			var wms: Dictionary = wms_v as Dictionary
			var ul_v = wms.get("unlocked_nodes", null)
			if ul_v is Array and _world_map_ui.has_method("set_unlocked_nodes"):
				_world_map_ui.set_unlocked_nodes(ul_v as Array)
			var cp_v = wms.get("completed_nodes", null)
			if cp_v is Array and _world_map_ui.has_method("set_completed_nodes"):
				_world_map_ui.set_completed_nodes(cp_v as Array)
		for fk in _flags.keys():
			var fks := String(fk)
			if not WuxiaActionRunnerScript._flag_true(_flags, fks):
				continue
			if fks.begins_with("map_unlocked_"):
				var unid := fks.substr("map_unlocked_".length())
				if _world_map_ui.has_method("unlock_node"):
					_world_map_ui.unlock_node(unid)
			elif fks.begins_with("map_completed_"):
				var cnid := fks.substr("map_completed_".length())
				if _world_map_ui.has_method("mark_node_completed"):
					_world_map_ui.mark_node_completed(cnid)

	# 2. Replay saved NPC runtime overrides (positions / facing / building floor)
	var saved_ovs = data.get("npc_runtime_overrides", {})
	if saved_ovs is Dictionary:
		for nid_k in (saved_ovs as Dictionary).keys():
			var nids := String(nid_k)
			if WuxiaActionRunnerScript._flag_true(_flags, "npc_removed_%s" % nids):
				continue
			var ov_v = (saved_ovs as Dictionary)[nid_k]
			if ov_v is Dictionary:
				apply_data_move_npc(nids, ov_v as Dictionary)

	# 3. Replay npc_removed_* flags (hide & remove from _town_npcs & _pois without re-firing death hooks)
	for fk_r in _flags.keys():
		var fkr_s := String(fk_r)
		if fkr_s.begins_with("npc_removed_") and WuxiaActionRunnerScript._flag_true(_flags, fkr_s):
			var rm_nid := fkr_s.substr("npc_removed_".length())
			var is_dead_rm := WuxiaActionRunnerScript._flag_true(_flags, "npc_dead_%s" % rm_nid)
			apply_data_remove_npc(rm_nid, is_dead_rm, false)

	# 4. Replay unlocked_container_* flags onto stealth containers
	if _stealth_sys != null and _stealth_sys.containers is Array:
		for fk_c in _flags.keys():
			var fkc_s := String(fk_c)
			if fkc_s.begins_with("unlocked_container_") and WuxiaActionRunnerScript._flag_true(_flags, fkc_s):
				var cid_u := fkc_s.substr("unlocked_container_".length())
				for c_v in _stealth_sys.containers:
					if c_v is Dictionary and String((c_v as Dictionary).get("id", "")) == cid_u:
						(c_v as Dictionary)["locked"] = false

	# 5. Restore saved dynamic triggers into _dynamic_triggers & _pois
	var saved_trigs = data.get("dynamic_triggers", {})
	if saved_trigs is Dictionary:
		for tid_k in (saved_trigs as Dictionary).keys():
			var tv = (saved_trigs as Dictionary)[tid_k]
			if tv is Dictionary:
				apply_data_spawn_trigger(tv as Dictionary)


func _apply_unit_snapshot(u, st: Dictionary) -> void:
	if u == null or not is_instance_valid(u):
		return
	if u.has_method("cancel_active_motion"):
		u.cancel_active_motion()
	var pa: Array = st.get("pos", []) as Array
	if pa.size() >= 3:
		u.position = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
	var fa: Array = st.get("facing", []) as Array
	if fa.size() >= 3:
		u.set_facing_dir(Vector3(float(fa[0]), float(fa[1]), float(fa[2])))
	u.max_hp = int(st.get("max_hp", u.max_hp))
	u.hp = clampi(int(st.get("hp", u.max_hp)), 0, u.max_hp)
	u.max_poise = int(st.get("max_poise", u.max_poise))
	u.poise = clampi(int(st.get("poise", u.max_poise)), 0, u.max_poise)
	u.max_qi = int(st.get("max_qi", u.max_qi))
	u.qi = clampi(int(st.get("qi", u.qi)), 0, u.max_qi)
	u.alive = bool(st.get("alive", true))
	u.broken_turns = int(st.get("broken_turns", 0))
	u.burning_turns = int(st.get("burning_turns", 0))
	u.poison_turns = int(st.get("poison_turns", 0))
	u.wet_turns = int(st.get("wet_turns", 0))
	var is_ch_hidden: bool = bool(st.get("combat_hidden", false))
	if is_ch_hidden:
		u.set_meta("combat_hidden", true)
	elif u.has_meta("combat_hidden"):
		u.remove_meta("combat_hidden")
	if bool(st.get("encounter_profile_applied", false)):
		u.set_meta("_encounter_profile_applied", true)
	u.visible = u.alive and not is_ch_hidden
	u.set_physics_process(u.alive and not is_ch_hidden)
	if bool(st.get("corpse_loot_spawned", false)):
		u.set_meta("corpse_loot_spawned", true)
	elif u.has_meta("corpse_loot_spawned"):
		u.remove_meta("corpse_loot_spawned")
	u.refresh_status_label()


func _ensure_companion_unit_for_load(uid: String) -> Variant:
	var existing = _find_unit_by_id(_party, uid)
	if existing != null:
		return existing
	existing = _find_unit_by_id(_reserve_party, uid)
	if existing != null:
		return existing
	if not _companion_defs.has(uid):
		return null
	# Clean ANY leftover NPC / provoked / enemy shell for this companion (both uid and uid+"_npc") across ALL pools (prevents twin clones & node leaks!)
	var npc_alias_ld := "%s_npc" % uid
	var cleaned_shells: Array = []
	for sh_id in [uid, npc_alias_ld]:
		for pool_old in [_town_npcs, _enemies, _provoked_npcs]:
			var sh_old = _find_unit_by_id(pool_old, sh_id)
			while sh_old != null:
				pool_old.erase(sh_old)
				if not (sh_old in cleaned_shells):
					cleaned_shells.append(sh_old)
				sh_old = _find_unit_by_id(pool_old, sh_id)
	for sh_u in cleaned_shells:
		if sh_u != null and is_instance_valid(sh_u):
			if uid == "huasanye" and not _camp_slots.has(uid):
				_camp_slots[uid] = sh_u.position as Vector3
			_remove_unit_from_camp_floor_npcs(sh_u)
			if sh_u.get_parent() != null:
				sh_u.get_parent().remove_child(sh_u)
			sh_u.queue_free()
	_destroy_unit_combat_widgets(uid)
	_destroy_unit_combat_widgets(npc_alias_ld)
	for pi in range(_pois.size() - 1, -1, -1):
		if String((_pois[pi] as Dictionary).get("dialogue_id", "")) == ("%s_talk" % uid):
			_pois.remove_at(pi)
	var cdef: Dictionary = (_companion_defs[uid] as Dictionary).duplicate(true)
	var comp_u = CRPGUnitScript.new()
	comp_u.setup_from_dict(cdef, true, _font_body, false)
	if _units_root != null:
		_units_root.add_child(comp_u)
	else:
		add_child(comp_u)
	_ensure_unit_combat_widgets(comp_u)
	if _items_db != null:
		_items_db.ensure_unit_base_cached(comp_u)
	return comp_u


func _revert_companion_to_inn_npc_for_load(uid: String) -> void:
	for pool in [_party, _reserve_party]:
		var cu = _find_unit_by_id(pool, uid)
		if cu != null:
			pool.erase(cu)
			_remove_unit_from_camp_floor_npcs(cu)
			if cu.get_parent() != null:
				cu.get_parent().remove_child(cu)
			cu.queue_free()
	_destroy_unit_combat_widgets(uid)
	var is_yanyu_comp := (uid == "yinjiuniang")
	var shell_uid := "yinjiuniang_npc" if is_yanyu_comp else uid
	# Gather ALL existing shells of shell_uid across _town_npcs & _enemies (reusing single shell rather than spawning twins!)
	var existing_shells: Array = []
	for pool_chk in [_town_npcs, _enemies]:
		for u_chk in pool_chk:
			if u_chk != null and is_instance_valid(u_chk) and String(u_chk.unit_id) == shell_uid and not (u_chk in existing_shells):
				existing_shells.append(u_chk)
	for prov_chk in _provoked_npcs.duplicate():
		if prov_chk != null and is_instance_valid(prov_chk) and String(prov_chk.unit_id) in [uid, shell_uid]:
			_provoked_npcs.erase(prov_chk)
	var cpos: Vector3 = Vector3(199.5, 0.14, -6.8) if is_yanyu_comp else (_camp_slots.get(uid, Vector3(-43.4, 0.44, -4.6)) as Vector3)
	var npc_u = null
	if not existing_shells.is_empty():
		npc_u = existing_shells[0]
		for extra_i in range(1, existing_shells.size()):
			var ex_u = existing_shells[extra_i]
			_town_npcs.erase(ex_u)
			_enemies.erase(ex_u)
			_remove_unit_from_camp_floor_npcs(ex_u)
			if ex_u.get_parent() != null:
				ex_u.get_parent().remove_child(ex_u)
			ex_u.queue_free()
		_enemies.erase(npc_u)
		npc_u.is_npc = true
		if not (npc_u in _town_npcs):
			_town_npcs.append(npc_u)
		# Revive & reset shell to pristine alive state (subsequent units_state snapshot in step 4 overrides if dead in save!)
		npc_u.alive = true
		npc_u.hp = npc_u.max_hp
		npc_u.poise = npc_u.max_poise
		npc_u.broken_turns = 0
		npc_u.burning_turns = 0
		npc_u.poison_turns = 0
		npc_u.wet_turns = 0
		npc_u.position = cpos
		npc_u.set_physics_process(true)
		if npc_u.has_meta("corpse_loot_spawned"):
			npc_u.remove_meta("corpse_loot_spawned")
		npc_u.refresh_status_label()
		if not is_yanyu_comp:
			_register_unit_in_camp_floor_npcs(npc_u)
			npc_u.visible = _is_inn_1f_visible_now()
		else:
			npc_u.visible = true
	elif is_yanyu_comp and _ch1_mounted:
		var y_def: Dictionary = {}
		for nd_y in _ch1_data.get("town_npcs", []):
			if nd_y is Dictionary and String((nd_y as Dictionary).get("id", "")) == "yinjiuniang_npc":
				y_def = (nd_y as Dictionary).duplicate(true)
				break
		if not y_def.is_empty():
			npc_u = CRPGUnitScript.new()
			npc_u.setup_from_dict(y_def, false, _font_body, true)
			if _units_root != null:
				_units_root.add_child(npc_u)
			else:
				add_child(npc_u)
			_town_npcs.append(npc_u)
			npc_u.visible = true
	elif (not is_yanyu_comp) and _companion_defs.has(uid):
		var cdef: Dictionary = (_companion_defs[uid] as Dictionary).duplicate(true)
		cdef["spawn"] = [cpos.x, cpos.y, cpos.z]
		npc_u = CRPGUnitScript.new()
		npc_u.setup_from_dict(cdef, false, _font_body, true)
		if _units_root != null:
			_units_root.add_child(npc_u)
		else:
			add_child(npc_u)
		_town_npcs.append(npc_u)
		_register_unit_in_camp_floor_npcs(npc_u)
		npc_u.visible = _is_inn_1f_visible_now()
	if npc_u != null:
		var has_poi := false
		for poi_v in _pois:
			if String((poi_v as Dictionary).get("dialogue_id", "")) == ("%s_talk" % uid):
				has_poi = true
				break
		if not has_poi:
			var poi_hint := "[E] 与红灯连廊下的冷面女刺客「殷九娘」搭话" if is_yanyu_comp else "[E] 与窗角神秘客「花三爷」密谈"
			_pois.append({"pos": cpos, "hint": poi_hint, "dialogue_id": "%s_talk" % uid, "radius": 3.4})


func apply_save_data(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {"ok": false, "msg": "存档数据为空。"}
	if _in_battle:
		_exit_battle_clean("")
	_defeat_triggered = false
	if _defeat_overlay != null:
		_defeat_overlay.visible = false
	# Unconditionally reset exploration click queues, pending actions, stealth state & stale barks before restoring snapshot!
	_stealth_cooldown_sec = 0.0
	_stealth_spot_accum = 0.0
	_explore_click_active = false
	_explore_click_poi = {}
	_explore_click_container = {}
	_pending_pickpocket_target = null
	_pending_ambush_target = null
	_pending_skill_approach.clear()
	_hovered_unit = null
	clear_all_barks()
	if _dos2_tactics != null:
		_dos2_tactics.hide_all_previews()
		_dos2_tactics.render_hover_ring(Vector3.ZERO, Color.WHITE, 0.5, false)
	if _stealth_sys != null:
		_stealth_sys.clear_all_stealth(_party + _reserve_party)
	if _crpg_menus != null and _crpg_menus.is_any_modal_open():
		_crpg_menus.close_all_modals()
	if _dialogue_ui != null and _dialogue_ui.is_open():
		if _dialogue_ui.has_method("force_reset_for_load"):
			_dialogue_ui.force_reset_for_load()
		else:
			_dialogue_ui.close_dialogue()
		_on_dialogue_closed()
	if _world_map_ui != null and _world_map_ui.visible:
		_world_map_ui.close_map()

	# 1. Restore flags, active world node & pre-mount Chunk(1,0) if save belongs to / touched Yanyu Boat Crossing!
	_flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	var w_pre: Dictionary = data.get("world", {}) as Dictionary
	var saved_wnode := String(data.get("active_world_node", w_pre.get("active_world_node", "qingxi_town")))
	if saved_wnode.is_empty():
		saved_wnode = "qingxi_town"
	var need_yanyu_chunk := (saved_wnode == "yanyu_boat")
	var chunk_probe_pos := WuxiaYanyuBlueprintScript.ENTRY_SPAWN
	var saved_party_pre: Array = data.get("party", []) as Array
	for sp_chk in saved_party_pre:
		if sp_chk is Dictionary:
			var pa_chk: Array = (sp_chk as Dictionary).get("pos", []) as Array
			if pa_chk.size() >= 3 and float(pa_chk[0]) >= 110.0:
				need_yanyu_chunk = true
				chunk_probe_pos = Vector3(float(pa_chk[0]), float(pa_chk[1]), float(pa_chk[2]))
				saved_wnode = "yanyu_boat"
				break
	if not need_yanyu_chunk:
		var umap_chk: Dictionary = data.get("units_state", {}) as Dictionary
		for uk_chk in ["liu_ruyan", "hu_banxian", "liqi_assassin_npc", "yan_tieyi_npc", "yinjiuniang_npc"]:
			if umap_chk.has(uk_chk):
				need_yanyu_chunk = true
				break
	if need_yanyu_chunk and _chunk_mgr != null and _chunk_mgr.has_method("ensure_chunk_loaded_at"):
		_chunk_mgr.ensure_chunk_loaded_at(chunk_probe_pos)
	_active_world_node = saved_wnode
	if _world_map_ui != null and _world_map_ui.has_method("set_current_node"):
		_world_map_ui.set_current_node(_active_world_node)

	# 1b. Restore Seven Factions state (or derive from flags cleanly for v1 -> v2 migrated saves!)
	if _faction_sys != null:
		var saved_fac = data.get("factions", {})
		if saved_fac is Dictionary and not (saved_fac as Dictionary).is_empty():
			_faction_sys.deserialize_state(saved_fac as Dictionary)
		else:
			_faction_sys.reset()
			_faction_sys.sync_from_flags(_flags, true)

	# 2. Restore party & reserve_party roster cleanly
	var saved_party: Array = data.get("party", []) as Array
	var saved_reserve: Array = data.get("reserve_party", []) as Array
	var wanted_ids: Dictionary = {}
	for sp_v in saved_party + saved_reserve:
		if sp_v is Dictionary:
			wanted_ids[String((sp_v as Dictionary).get("id", ""))] = true
	for cid in _companion_defs.keys():
		if not wanted_ids.has(String(cid)):
			_revert_companion_to_inn_npc_for_load(String(cid))

	var all_existing_heroes: Dictionary = {}
	for u in (_party + _reserve_party):
		if u != null and is_instance_valid(u):
			all_existing_heroes[String(u.unit_id)] = u
			_remove_unit_from_camp_floor_npcs(u)
	if _units_root != null:
		for ch_u in _units_root.get_children():
			if ch_u != null and is_instance_valid(ch_u) and ch_u.get("is_player") == true:
				var cu_id := String(ch_u.unit_id)
				if not cu_id.is_empty() and not all_existing_heroes.has(cu_id):
					all_existing_heroes[cu_id] = ch_u

	var new_party: Array = []
	for sp_v in saved_party:
		if not (sp_v is Dictionary):
			continue
		var st: Dictionary = sp_v as Dictionary
		var uid := String(st.get("id", ""))
		var u = all_existing_heroes.get(uid, null)
		if u == null:
			u = _ensure_companion_unit_for_load(uid)
		if u != null:
			new_party.append(u)
			u.visible = true
	var new_reserve: Array = []
	for sr_v in saved_reserve:
		if not (sr_v is Dictionary):
			continue
		var st_r: Dictionary = sr_v as Dictionary
		var uid_r := String(st_r.get("id", ""))
		var ru = all_existing_heroes.get(uid_r, null)
		if ru == null:
			ru = _ensure_companion_unit_for_load(uid_r)
		if ru != null:
			new_reserve.append(ru)
			_register_unit_in_camp_floor_npcs(ru)

	if not new_party.is_empty():
		_party = new_party
	_reserve_party = new_reserve
	for eh_id in all_existing_heroes.keys():
		if not wanted_ids.has(String(eh_id)):
			var drop_h = all_existing_heroes[eh_id]
			if drop_h != null and is_instance_valid(drop_h) and not (drop_h in _party) and not (drop_h in _reserve_party):
				drop_h.visible = false
				drop_h.set_physics_process(false)

	# 3. Restore items_db & recompute equipment bonuses before restoring exact saved HP/Poise/Qi!
	if _items_db != null:
		var idb_v: Variant = data.get("items_db", {})
		_items_db.deserialize_state((idb_v as Dictionary) if (idb_v is Dictionary) else {}, _party + _reserve_party)
	for sp_v in saved_party:
		if sp_v is Dictionary:
			var u = _find_unit_by_id(_party, String((sp_v as Dictionary).get("id", "")))
			if u != null:
				_apply_unit_snapshot(u, sp_v as Dictionary)
	for sr_v in saved_reserve:
		if sr_v is Dictionary:
			var ru = _find_unit_by_id(_reserve_party, String((sr_v as Dictionary).get("id", "")))
			if ru != null:
				_apply_unit_snapshot(ru, sr_v as Dictionary)

	# Clear all combat surfaces, shattered jars, VFX, floating popups, orphaned widgets & live dynamic encounter units!
	if _surface_grid != null:
		_surface_grid.clear_all()
		if _surface_grid.has_method("reset_jars"):
			_surface_grid.reset_jars()
	if _combat_vfx != null:
		_combat_vfx.clear_all()
	_clear_combat_popups()
	_hide_all_unit_combat_widgets()
	for du_old in _dynamic_encounter_units.duplicate():
		_reclaim_dynamic_unit(du_old)
	_dynamic_encounter_units.clear()
	_provoked_npcs.clear()
	_active_provoked_participants.clear()
	_last_defeat_provoked_participants.clear()
	_last_defeat_encounter_id = ""

	for ch_clr in (_town_npcs + _enemies):
		if ch_clr != null and is_instance_valid(ch_clr) and ch_clr.has_meta("combat_hidden"):
			ch_clr.remove_meta("combat_hidden")
	# Restore previously data-removed static NPCs to _town_npcs before re-applying snapshot & data-driven state
	for rm_k in _removed_data_npcs.keys():
		var rm_u = _removed_data_npcs[rm_k]
		if rm_u != null and is_instance_valid(rm_u):
			if rm_u.has_meta("combat_hidden"):
				rm_u.remove_meta("combat_hidden")
			if not (rm_u in _town_npcs) and not (rm_u in _enemies):
				_town_npcs.append(rm_u)
	_removed_data_npcs.clear()
	for pi_d in range(_pois.size() - 1, -1, -1):
		var pd_rst: Dictionary = _pois[pi_d] as Dictionary
		if bool(pd_rst.get("dynamic", false)):
			_pois.remove_at(pi_d)
		elif pd_rst.has("_orig_pos"):
			pd_rst["pos"] = pd_rst["_orig_pos"]
			pd_rst.erase("_orig_pos")
	_dynamic_triggers.clear()
	_npc_runtime_overrides.clear()
	_hidden_bystander_npcs.clear()
	_hidden_enc_boss_shells.clear()

	# 4. Restore enemies, dynamic encounter units & ALL town NPCs
	var units_map: Dictionary = data.get("units_state", {}) as Dictionary
	var enc_defs: Dictionary = _data.get("encounter_enemies", {}) as Dictionary
	var restored_uids: Dictionary = {}
	for uid_k in units_map.keys():
		var st_u: Dictionary = units_map[uid_k] as Dictionary
		var u = _find_unit_by_id(_enemies, String(uid_k))
		if u == null:
			u = _find_unit_by_id(_town_npcs, String(uid_k))
		if u == null:
			# Rebuild dynamic encounter unit if present in save
			var enc_id := String(st_u.get("encounter_id", ""))
			if enc_defs.has(enc_id):
				for ed_v in enc_defs[enc_id]:
					if ed_v is Dictionary and String((ed_v as Dictionary).get("id", "")) == String(uid_k):
						u = CRPGUnitScript.new()
						u.setup_from_dict(ed_v as Dictionary, false, _font_body, false)
						u.set_meta("is_dynamic_encounter", true)
						u.set_meta("encounter_id", enc_id)
						if _units_root != null:
							_units_root.add_child(u)
						else:
							add_child(u)
						_dynamic_encounter_units.append(u)
						_enemies.append(u)
						_ensure_unit_combat_widgets(u)
						var bid_d := ""
						var fl_d := 1
						match enc_id:
							"inn_2f":
								bid_d = "inn_drunken_moon"
								fl_d = 2
							"cellar":
								bid_d = "apothecary_cellar"
								fl_d = -1
							"yanyu_boat_ambush":
								bid_d = "yanyu_flower_boat"
								fl_d = 1
							"yanyu_watergate":
								bid_d = "yanyu_watergate_hall"
								fl_d = 1
						if not bid_d.is_empty():
							_register_unit_in_building_floor(u, bid_d, fl_d)
						break
		if u == null:
			continue
		restored_uids[String(uid_k)] = true
		var enc_id_saved := String(st_u.get("encounter_id", ""))
		if not enc_id_saved.is_empty():
			u.set_meta("encounter_id", enc_id_saved)
		elif u.has_meta("encounter_id"):
			u.remove_meta("encounter_id")
		var want_npc := bool(st_u.get("is_npc", true))
		var want_prov := bool(st_u.get("provoked", false))
		u.is_npc = want_npc
		if want_prov:
			if not (u in _provoked_npcs):
				_provoked_npcs.append(u)
			if u in _town_npcs:
				_town_npcs.erase(u)
			if not (u in _enemies):
				_enemies.append(u)
			if String(uid_k) == "huasanye" and bool(st_u.get("alive", true)) and not bool(_flags.get("huasanye_recruited", false)):
				_flags["npc_hostile_huasanye"] = true
			_ensure_unit_combat_widgets(u)
		elif want_npc:
			if u in _provoked_npcs:
				_provoked_npcs.erase(u)
			if u in _enemies:
				_enemies.erase(u)
			if not (u in _town_npcs):
				_town_npcs.append(u)
			if not bool(st_u.get("encounter_profile_applied", false)) and u.has_meta("_encounter_profile_applied"):
				u.remove_meta("_encounter_profile_applied")
			u.is_boss = false
		else:
			if u in _town_npcs:
				_town_npcs.erase(u)
			if not (u in _enemies):
				_enemies.append(u)
			if not enc_id_saved.is_empty() and enc_defs.has(enc_id_saved):
				for ed_lv in (enc_defs[enc_id_saved] as Array):
					if ed_lv is Dictionary and String((ed_lv as Dictionary).get("id", "")) == String(uid_k):
						_apply_encounter_enemy_profile(u, ed_lv as Dictionary, true)
						break
			_ensure_unit_combat_widgets(u)
		_apply_unit_snapshot(u, st_u)

	# 4b. Cross-Chunk Rollback Guarantee (P0 Anti-Softlock):
	# Any already-mounted static NPC or enemy (e.g. Chunk(1,0) Yanyu NPCs when loading a pre-Yanyu or M6 v1 save)
	# absent from saved units_map MUST be cleanly revived and restored to pristine initial state!
	var base_enemy_ids: Dictionary = {}
	for ed_init in _data.get("enemies", []):
		if ed_init is Dictionary:
			base_enemy_ids[String((ed_init as Dictionary).get("id", ""))] = true
	var mounted_static_units: Array = []
	for u_s in (_town_npcs + _enemies):
		if u_s != null and is_instance_valid(u_s) and not bool(u_s.get_meta("is_dynamic_encounter", false)) and not (u_s in mounted_static_units):
			mounted_static_units.append(u_s)
	for u_reset in mounted_static_units:
		var uid_r := String(u_reset.unit_id)
		if restored_uids.has(uid_r):
			continue
		if uid_r == "yinjiuniang_npc" and (_find_unit_by_id(_party, "yinjiuniang") != null or _find_unit_by_id(_reserve_party, "yinjiuniang") != null):
			continue
		if uid_r == "huasanye" and (_find_unit_by_id(_party, "huasanye") != null or _find_unit_by_id(_reserve_party, "huasanye") != null):
			continue
		if u_reset.has_method("cancel_active_motion"):
			u_reset.cancel_active_motion()
		var should_be_enemy: bool = base_enemy_ids.has(uid_r)
		u_reset.is_npc = not should_be_enemy
		if u_reset.has_meta("encounter_id"):
			u_reset.remove_meta("encounter_id")
		if u_reset.has_meta("_encounter_profile_applied"):
			u_reset.remove_meta("_encounter_profile_applied")
		if u_reset.has_meta("corpse_loot_spawned"):
			u_reset.remove_meta("corpse_loot_spawned")
		if should_be_enemy:
			if u_reset in _town_npcs:
				_town_npcs.erase(u_reset)
			if not (u_reset in _enemies):
				_enemies.append(u_reset)
		else:
			u_reset.is_boss = false
			if u_reset in _enemies:
				_enemies.erase(u_reset)
			if u_reset in _provoked_npcs:
				_provoked_npcs.erase(u_reset)
			if not (u_reset in _town_npcs):
				_town_npcs.append(u_reset)
		if _enemy_initial_states.has(uid_r):
			var st0_r: Dictionary = _enemy_initial_states[uid_r] as Dictionary
			if st0_r.has("pos"):
				u_reset.position = st0_r["pos"] as Vector3
			if st0_r.has("facing"):
				u_reset.set_facing_dir(st0_r["facing"] as Vector3)
		u_reset.alive = true
		u_reset.hp = u_reset.max_hp
		u_reset.poise = u_reset.max_poise
		u_reset.broken_turns = 0
		u_reset.burning_turns = 0
		u_reset.poison_turns = 0
		u_reset.wet_turns = 0
		u_reset.counter_stance = false
		u_reset.visible = true
		u_reset.set_physics_process(true)
		u_reset.refresh_status_label()

	# 5. Restore containers, corpse loots & pickpocket alertness, and guarantee ZERO residual stealth cones!
	if _stealth_sys != null:
		var c_state_v: Variant = data.get("containers_state", {})
		_stealth_sys.deserialize_state((c_state_v as Dictionary) if (c_state_v is Dictionary) else {})
		_stealth_sys.clear_all_stealth(_party + _reserve_party)
		_sync_stealth_button_ui()

	# 6. Restore quest log & world camera / lighting / cutaway / audio
	var w_st: Dictionary = data.get("world", {}) as Dictionary
	_active_party_idx = clampi(int(w_st.get("active_party_idx", 0)), 0, maxi(0, _party.size() - 1))
	_split_party = bool(w_st.get("split_party", false))
	_sync_split_party_ui()
	_yaw_deg = float(w_st.get("yaw_deg", -24.0))
	_target_pitch_deg = float(w_st.get("pitch_deg", -36.0))
	_pitch_deg = _target_pitch_deg
	_target_dist = float(w_st.get("dist", 25.0))
	_dist = _target_dist
	var foc_a: Array = w_st.get("focus", []) as Array
	if foc_a.size() >= 3:
		_focus = Vector3(float(foc_a[0]), float(foc_a[1]), float(foc_a[2]))
		_focus_goal = _focus
	elif not _party.is_empty():
		_focus = (_party[_active_party_idx].position as Vector3) + Vector3(0.0, 1.35, 0.0)
		_focus_goal = _focus
	_focus_gliding = false
	_update_camera()

	_apply_lighting_mood(bool(w_st.get("dusk_mode", false)))
	if _quest_log != null:
		if data.has("quest_log") and (data["quest_log"] is Dictionary):
			_quest_log.deserialize_state(data["quest_log"] as Dictionary)
		else:
			_quest_log.reset()
	if _audio_dir != null and data.has("audio_state") and (data["audio_state"] is Dictionary):
		_audio_dir.deserialize_state(data["audio_state"] as Dictionary)

	_sync_party_references()
	_reset_leader_trail()
	if _chunk_mgr != null and not _party.is_empty():
		var lp_l: Vector3 = _party[_active_party_idx].position as Vector3
		_chunk_mgr.update_streaming(lp_l)
		var cut_l: Dictionary = WuxiaCutawaySystemScript.update_all(
			_chunk_mgr.all_cutaway_buildings, _cutaway_states,
			lp_l, _cam.global_position, 0.016, true
		)
		_active_cutaway_id = str(cut_l.get("active_id", ""))
		_active_cutaway_title = str(cut_l.get("active_title", ""))
		_active_cutaway_floor = int(cut_l.get("active_floor", 1))
		WuxiaCutawaySystemScript.update_canopy_roofs(
			_chunk_mgr.all_canopy_roofs, [lp_l], _cam.global_position, 0.016, true, _active_cutaway_floor == -1
		)
		if (_active_cutaway_floor == -1) != _cellar_lighting_active:
			_apply_lighting_mood(_dusk_mode)
		_refresh_top_location_label()
		_sync_cutaway_containers()
		if _audio_dir != null:
			_audio_dir.update_mix(0.016, lp_l, false, _dusk_mode, _active_cutaway_id, _active_cutaway_floor, true)
	for ru_v in _reserve_party:
		if ru_v != null and is_instance_valid(ru_v):
			ru_v.visible = _is_inn_1f_visible_now() and bool(ru_v.alive)
	_hide_all_unit_combat_widgets()
	_reapply_data_driven_state(data)
	_update_unit_bars_2d()
	_sync_all_sprite_facings()
	_sync_quests_and_hud(true)
	_refresh_party_ui()
	return {"ok": true, "msg": "纪档读取成功，江湖百态已无损还原！"}


func _can_save_game_now() -> Dictionary:
	if _in_battle:
		return {"ok": false, "msg": "交战正酣，暂不可写入纪档（请脱战后再存）。", "hdr": "交战中仅支持读档 · 脱战后可存入"}
	if _defeat_triggered or _is_defeat_overlay_open():
		return {"ok": false, "msg": "全队覆没战败，不可保存坏档（请读档重来或就地休整）。", "hdr": "战败状态仅支持读档 · 不可覆盖存盘"}
	var alive_cnt := 0
	for pu in _party:
		if pu != null and is_instance_valid(pu) and bool(pu.alive) and int(pu.hp) > 0:
			alive_cnt += 1
	if alive_cnt <= 0:
		return {"ok": false, "msg": "全队已无存活侠客，不可写入坏档（请读档重来）。", "hdr": "全队覆没仅支持读档 · 不可存盘"}
	return {"ok": true, "msg": "", "hdr": ""}


func save_game_slot(slot_id: String, base_dir: String = "") -> Dictionary:
	var chk := _can_save_game_now()
	if not bool(chk.get("ok", false)):
		var bmsg := String(chk.get("msg", "当前状态暂不可写入纪档。"))
		_on_crpg_log_message(bmsg)
		return {"ok": false, "msg": bmsg}
	var dir_use := base_dir if not base_dir.is_empty() else _save_base_dir
	var p := WuxiaSaveSystemScript.get_slot_path(slot_id, dir_use)
	var snap := capture_save_data()
	var res := WuxiaSaveSystemScript.save_atomic(p, snap)
	if bool(res.get("ok", false)):
		if _sfx != null and not _capture_mode:
			_sfx.play("heal_chime")
		var sm := "【纪档已存】%s（%s）" % [WuxiaSaveSystemScript.get_slot_title(slot_id), String(res.get("saved_at", ""))]
		_on_crpg_log_message(sm)
		res["msg"] = sm
	else:
		_on_crpg_log_message("【存档失败】" + String(res.get("msg", "")))
	return res


func load_game_slot(slot_id: String, base_dir: String = "") -> Dictionary:
	var dir_use := base_dir if not base_dir.is_empty() else _save_base_dir
	var p := WuxiaSaveSystemScript.get_slot_path(slot_id, dir_use)
	var lr := WuxiaSaveSystemScript.load_safe(p)
	if not bool(lr.get("ok", false)):
		var em := "【读档失败】" + String(lr.get("msg", "未找到可用存档"))
		_on_crpg_log_message(em)
		return lr
	var ar := apply_save_data(lr["data"] as Dictionary)
	if bool(ar.get("ok", false)):
		if _sfx != null and not _capture_mode:
			_sfx.play("heal_chime")
		var note := "（已从 .bak 容灾恢复）" if bool(lr.get("used_backup", false)) else ""
		var lm := "【纪档已读】%s%s" % [WuxiaSaveSystemScript.get_slot_title(slot_id), note]
		_on_crpg_log_message(lm)
		ar["used_backup"] = bool(lr.get("used_backup", false))
		ar["msg"] = lm
	return ar


func quick_save_game(base_dir: String = "") -> Dictionary:
	return save_game_slot("quicksave", base_dir)


func quick_load_game(base_dir: String = "") -> Dictionary:
	var r := load_game_slot("quicksave", base_dir)
	if not bool(r.get("ok", false)):
		return load_game_slot("autosave", base_dir)
	return r


func trigger_autosave(reason: String = "") -> Dictionary:
	if _in_battle or _capture_mode or not bool(_can_save_game_now().get("ok", false)):
		return {"ok": false, "skipped": true}
	if DisplayServer.get_name() == "headless" and (_save_base_dir == "user://" or _save_base_dir == "user:/" or _save_base_dir.is_empty()):
		return {"ok": false, "skipped": true, "reason": "headless_user_dir_guard"}
	var r := save_game_slot("autosave", _save_base_dir)
	if bool(r.get("ok", false)) and not reason.is_empty():
		_on_crpg_log_message("【自动纪档】已记录节点：%s" % reason)
	return r


func _get_audio_ui_snapshot() -> Dictionary:
	if _audio_dir == null:
		return {"bgm_title": "青溪晨雾 · 江南丝竹", "bgm_muted": false, "ambience_muted": false, "master_volume": 0.85}
	var st := _audio_dir.serialize_state()
	st["bgm_title"] = _audio_dir.get_bgm_title_cn()
	return st


func _toggle_save_load_action() -> void:
	if _crpg_menus == null:
		return
	if _in_battle and _battle_busy:
		return
	if _world_map_ui.visible or _dialogue_ui.is_open():
		return
	if String(_crpg_menus._active_mode) == "caught":
		return
	if _sfx != null and not _capture_mode:
		_sfx.play("ui_click")
	var slots := WuxiaSaveSystemScript.list_slots(_save_base_dir)
	var sv_chk := _can_save_game_now()
	_crpg_menus.toggle_save_load(slots, not bool(sv_chk["ok"]), _get_audio_ui_snapshot(), String(sv_chk.get("hdr", "")))
	# Ensure Save/Load panel ALWAYS renders above _defeat_overlay when opened from Defeat screen!
	if _ui_layer != null and _crpg_menus.get_parent() == _ui_layer and _crpg_menus.is_any_modal_open():
		_ui_layer.move_child(_crpg_menus, _ui_layer.get_child_count() - 1)


func _on_save_load_action(action_id: String, slot_id: String) -> void:
	var msg := ""
	var col := Color(0.42, 0.92, 0.78)
	match action_id:
		"save":
			var r := save_game_slot(slot_id)
			msg = String(r.get("msg", ""))
			col = Color(0.42, 0.92, 0.78) if bool(r.get("ok", false)) else Color(0.98, 0.38, 0.34)
		"load":
			var rl := load_game_slot(slot_id)
			if bool(rl.get("ok", false)):
				return
			msg = String(rl.get("msg", ""))
			col = Color(0.98, 0.38, 0.34)
		"delete":
			var ok_d := WuxiaSaveSystemScript.delete_slot(slot_id, _save_base_dir)
			msg = "已删除【%s】。" % WuxiaSaveSystemScript.get_slot_title(slot_id) if ok_d else "未找到可删除的纪档。"
			col = Color(0.98, 0.76, 0.34)
	if _crpg_menus != null and String(_crpg_menus._active_mode) == "save_load":
		var sv_chk2 := _can_save_game_now()
		_crpg_menus.open_save_load(WuxiaSaveSystemScript.list_slots(_save_base_dir), not bool(sv_chk2["ok"]), _get_audio_ui_snapshot(), msg, col, String(sv_chk2.get("hdr", "")))


func _on_audio_setting_changed(setting_key: String, value: Variant) -> void:
	if _audio_dir == null:
		return
	match setting_key:
		"bgm_muted":
			_audio_dir.set_bgm_muted(bool(value))
		"ambience_muted":
			_audio_dir.set_ambience_muted(bool(value))
		"master_volume":
			_audio_dir.set_master_volume(float(value))
	if _crpg_menus != null and String(_crpg_menus._active_mode) == "save_load":
		var sv_chk3 := _can_save_game_now()
		_crpg_menus.open_save_load(WuxiaSaveSystemScript.list_slots(_save_base_dir), not bool(sv_chk3["ok"]), _get_audio_ui_snapshot(), "已更新丝竹与环境音设置。", Color(0.42, 0.92, 0.78), String(sv_chk3.get("hdr", "")))


func _trigger_contextual_battle_hotkey() -> void:
	if _in_battle or _party.is_empty():
		return
	var leader = _party[_active_party_idx]
	var lp: Vector3 = leader.position as Vector3
	# 1. Floor-aware indoor/cellar encounter dispatch
	if _active_cutaway_id == "inn_drunken_moon" and _active_cutaway_floor == 2:
		if not bool(_flags.get("inn_battle_won", false)):
			var r2 := start_named_encounter("inn_2f", "normal")
			if not bool(r2.get("ok", false)):
				_on_crpg_log_message("【醉月二楼】东厢敌阵已清，无需再战。")
		else:
			_on_crpg_log_message("【醉月二楼】东厢敌阵已伏诛。")
		return
	if _active_cutaway_floor == -1 or lp.y < -1.4:
		if not bool(_flags.get("cellar_battle_won", false)):
			var rc := start_named_encounter("cellar", "normal")
			if not bool(rc.get("ok", false)):
				_on_crpg_log_message("【地下盐窖】窖内伏兵已清，无需再战。")
		else:
			_on_crpg_log_message("【地下盐窖】盐窖伏兵已尽数伏诛。")
		return
	if _active_cutaway_id == "yanyu_flower_boat":
		if not bool(_flags.get("enc_win_yanyu_boat", false)):
			var rb := start_named_encounter("yanyu_boat_ambush", "normal")
			if not bool(rb.get("ok", false)):
				_on_crpg_log_message("【听月画舫】船楼暗桩已清，无需再战。")
		else:
			_on_crpg_log_message("【听月画舫】血刃厉七与暗桩均已伏诛。")
		return
	if _active_cutaway_id == "yanyu_watergate_hall":
		if not bool(_flags.get("enc_win_yanyu_watergate", false)):
			var rw := start_named_encounter("yanyu_watergate", "normal")
			if not bool(rw.get("ok", false)):
				_on_crpg_log_message("【九渡总闸房】守军已清，无需再战。")
		else:
			_on_crpg_log_message("【九渡总闸房】严铁衣与闸房守军已尽数伏诛。")
		return
	# 2. Same-floor nearby hostile check (only visible non-hidden provoked civilians or outdoor Qingxi Bridge enemies!)
	var has_nearby_foe := false
	for ec in (_provoked_npcs + _enemies):
		if ec == null or not is_instance_valid(ec) or not bool(ec.alive):
			continue
		if (not bool(ec.visible)) or (not ec.is_visible_in_tree()) or bool(ec.get_meta("combat_hidden", false)):
			continue
		var is_prov_ec: bool = (ec in _provoked_npcs)
		var enc_ec: String = String(ec.get_meta("encounter_id", "bridge")) if ec.has_meta("encounter_id") else "bridge"
		if (not is_prov_ec) and enc_ec != "bridge":
			continue
		if absf(float(ec.position.y) - lp.y) > 1.8:
			continue
		var d2 := Vector2(float(ec.position.x) - lp.x, float(ec.position.z) - lp.z).length()
		if d2 <= 28.0:
			has_nearby_foe = true
			break
	var near_bridge_out: bool = _active_cutaway_id.is_empty() and Vector2(lp.x - (-2.0), lp.z).length() <= 24.0
	if has_nearby_foe or near_bridge_out:
		_enter_battle("normal")
	else:
		_on_crpg_log_message("附近并无临战敌阵，请靠近青溪拱桥、醉月二楼、地下盐窖、听月画舫或九渡总闸房再行开战。")


func _dispatch_capture_gate() -> void:
	var runner = WuxiaGateRunnerScript.new()
	if _capture_art:
		await WuxiaGateRunnerScript.run_art_polish_capture(self)
	elif _capture_ground_compare:
		await WuxiaGateRunnerScript.run_ground_redo_compare_gate(self)
	elif _capture_rain_confirm:
		await WuxiaGateRunnerScript.run_rain_waterb_confirm_gate(self)
	elif _capture_stage2_compare:
		await WuxiaGateRunnerScript.run_stage2_compare_gate(self)
	elif _capture_ch1:
		await WuxiaGateRunnerScript.run_ch1_capture_gate(self)
	elif _capture_m6:
		await runner.run_m6_capture_gate(self)
	elif _capture_m55:
		await runner.run_m55_capture_gate(self)
	elif _capture_m5:
		await runner.run_m5_capture_gate(self)
	elif _capture_m4b:
		await runner.run_m4b_capture_gate(self)
	elif _capture_m4:
		await runner.run_m4_capture_gate(self)
	else:
		await runner.run_m0_capture_gate(self)

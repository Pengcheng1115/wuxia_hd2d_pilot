extends CharacterBody3D
class_name CRPGUnit

## HD-2D CRPG Zero-Drift 8-Direction Grounded Character Entity (Party / NPC / Enemy)
## - Supports 512x1280 4x8 8-direction sheets (Row 0=F, 1=FL, 2=L, 3=BL, 4=B, 5=BR, 6=R, 7=FR)
##   with graceful fallback to legacy 4-row sheets.
## - Walk stride driven STRICTLY by true traveled ground distance (STRIDE_STEP_M = 0.58 m/frame).
## - R6 Ray-Slid Camera-Plane Billboard pitch_scale (1.00 -> 0.90) with billboard_tilt_deg=0 / height_comp=1.
## - Full Combat Action State Machine (attack lunge, hit recoil, poise-broken kneel + orbiting sparks,
##   aura & env rim light, Bagua calligraphic foot ring, elastic combat popups).

const STRIDE_STEP_M: float = 0.58
const SECTOR_STEP_DEG: float = 45.0
const ANGULAR_HYST_DEG: float = 6.5
const WALL_STALL_RESET_SEC: float = 0.055

const TACTICAL_RING_SHADER_PATH: String = "res://shaders/wuxia_tactical_ring.gdshader"
const SLASH_ARC_SHADER_PATH: String = "res://shaders/wuxia_slash_arc.gdshader"
const SPRITE_SHADER_PATH: String = "res://shaders/r34_wuxia/wuxia_hd2d_sprite.gdshader"
const XRAY_SHADER_PATH: String = "res://shaders/r34_wuxia/wuxia_hd2d_sprite_xray.gdshader"
const DISTANT_NPC_CULL_DIST_SQ: float = 1156.0 # 34m * 34m

static var _SHARED_SHADOW_TEX: ImageTexture = null
static var _SHARED_SHADOW_ORM_TEX: ImageTexture = null
static var _SHARED_GROUND_SHADOW_MESH: PlaneMesh = null
static var _SHARED_GROUND_SHADOW_MAT: StandardMaterial3D = null
static var _SHARED_CONTACT_AO_MAT: ShaderMaterial = null
static var _SHARED_SPRITE_SHADER: Shader = null
static var _SHARED_XRAY_SHADER: Shader = null
static var _SHARED_RING_SHADER: Shader = null
static var _SHARED_STAGGER_MAT: StandardMaterial3D = null
static var _SHARED_STAGGER_QUAD: QuadMesh = null
static var _SHARED_STAGGER_TEX: ImageTexture = null
static var _SPRITE_HEAD_RATIO_CACHE: Dictionary = {}

var unit_id: String = ""
var sprite_head_ratio: float = 0.85
var display_name: String = ""
var title: String = ""
var is_player: bool = true
var is_npc: bool = false
var is_boss: bool = false
var alive: bool = true

var max_hp: int = 100
var hp: int = 100
var max_poise: int = 40
var poise: int = 40
var max_ap: int = 6
var ap_per_turn: int = 4
var ap: int = 4
var free_move_m: float = 0.0
var max_qi: int = 100
var qi: int = 35
var move_per_ap: float = 3.4
var move_ids: Array = []
var skills_crpg: Dictionary = {}
var base_dmg: int = 16
var atk_range: float = 2.5
var passive_id: String = ""
var passive_name: String = ""
var passive_desc: String = ""
var passive_used_this_turn: bool = false
var skill_cooldowns: Dictionary = {}

# Combat status flags
var broken_turns: int = 0
var stunned_ap_penalty: int = 0
var wet_turns: int = 0
var burning_turns: int = 0
var poison_turns: int = 0
var counter_stance: bool = false

# Visual & Kinematic Locomotion State
var _sprite_mesh: MeshInstance3D
var _sprite_mat: ShaderMaterial
var _xray_mesh: MeshInstance3D
var _xray_mat: ShaderMaterial
var _shadow_mesh: Node3D
var _shadow_decal: Decal
var _shadow_plane: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _ring_mat: ShaderMaterial
var _stagger_fx_node: Node3D
var _unit_scale: float = 1.08

var _vframes: int = 8
var _dir_row: int = 0
var _frame_col: int = 0
var _facing_world: Vector3 = Vector3(0.0, 0.0, 1.0)
var _dist_accum: float = 0.0
var _wall_stall_t: float = 0.0
var _breath_phase: float = 0.0
var _is_advancing: bool = false
var _hit_flash_t: float = 0.0
var _base_tint: Color = Color.WHITE
var _tilt_deg: float = 0.0
var _height_comp: float = 1.0
var _pitch_scale: float = 1.0
var _night_blend: float = 0.0
var _stealth_blend: float = 0.0
var _hue_shift_deg: float = 0.0

# Cached shader uniform values so _process NEVER spams set_shader_parameter when unchanged!
var _last_sent_flash: float = -1.0
var _last_sent_lean: float = 999.0
var _last_sent_squash: float = 999.0
var _last_sent_stagger: float = 999.0
var _last_sent_aura_str: float = -1.0
var _last_sent_aura_col: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _last_sent_row: int = -1
var _last_sent_col: int = -1
var _last_sent_pitch_scale: float = -1.0
var _last_sent_env_rim: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _cellar_shadow_boost: bool = false
var _last_shadow_tilt_z: float = 0.0
var _last_shadow_pos: Vector3 = Vector3(999.0, 999.0, 999.0)
var _last_vis_offset: Vector3 = Vector3(999.0, 999.0, 999.0)

# Combat Action Animation State Machine (drives _visual_offset + shader deform ONLY; never breaks physics position!)
var _anim_mode: String = "idle"
var _anim_t: float = 0.0
var _anim_dur: float = 0.42
var _anim_dir: Vector3 = Vector3.ZERO
var _anim_is_palm: bool = false
var _anim_heavy: bool = false
var _anim_lunge_dist: float = 0.62
var _anim_lean_sign: float = 1.0
var _cam_right_xz: Vector3 = Vector3(1.0, 0.0, 0.0)
var _visual_offset: Vector3 = Vector3.ZERO
var _cur_lean: float = 0.0
var _cur_squash: float = 0.0
var _cur_stagger: float = 0.0
var _ring_active_selected: bool = false
var _ring_hovered: bool = false
var _in_battle_state: bool = false
var _last_ring_broken: bool = false

# Arc motion (knockback / qinggong leap) & True Waypoint Tactical Walk
var _arc_active: bool = false
var _arc_from: Vector3 = Vector3.ZERO
var _arc_to: Vector3 = Vector3.ZERO
var _arc_height: float = 1.6
var _arc_t: float = 0.0
var _arc_dur: float = 0.35

var _walk_path: Array[Vector3] = []
var _walk_path_idx: int = 0
var _walk_path_speed: float = 5.4
var _walk_path_cam: Camera3D = null
var _walk_path_active: bool = false

var _font_body: Font
var _popup_slot: int = 0
var _popup_reset_t: float = 0.0
var _bark_lbl: Label3D = null
var _bark_timer: float = 0.0
var bark_text: String = ""
var bark_color: Color = Color(0.95, 0.96, 0.90)


func setup_from_dict(d: Dictionary, player_side: bool, font_body: Font, npc_mode: bool = false) -> void:
	_font_body = font_body
	unit_id = String(d.get("id", "unit"))
	display_name = String(d.get("name", unit_id))
	title = String(d.get("title", ""))
	is_player = player_side
	is_npc = npc_mode
	is_boss = bool(d.get("is_boss", false))
	name = "Unit_" + unit_id

	max_hp = int(d.get("max_hp", 100))
	hp = max_hp
	max_poise = int(d.get("max_poise", 40))
	poise = max_poise
	max_ap = int(d.get("max_ap", 6))
	ap_per_turn = int(d.get("ap_per_turn", 4))
	ap = ap_per_turn
	max_qi = int(d.get("max_qi", 100))
	qi = int(d.get("start_qi", 30))
	move_per_ap = float(d.get("move_per_ap", 3.0))
	move_ids = d.get("moves", [])
	skills_crpg = d.get("skills_crpg", {})
	base_dmg = int(d.get("dmg", 16))
	atk_range = float(d.get("range", 2.5))
	passive_id = String(d.get("passive_id", ""))
	passive_name = String(d.get("passive_name", ""))
	passive_desc = String(d.get("passive_desc", ""))
	passive_used_this_turn = false
	skill_cooldowns.clear()

	var sp_v = d.get("spawn", null)
	var sp: Array = sp_v if (sp_v is Array and (sp_v as Array).size() >= 3) else [0.0, 0.2, 0.0]
	position = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
	var face_yaw := float(d.get("facing_deg", 0.0))
	set_facing_yaw_deg(face_yaw)
	_breath_phase = float(abs(unit_id.hash()) % 100) * 0.0628

	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.35
	safe_margin = 0.015
	max_slides = 6
	wall_min_slide_angle = 0.0

	if is_player:
		collision_layer = 4
		collision_mask = 1
	elif is_npc:
		collision_layer = 8
		collision_mask = 1
	else:
		collision_layer = 8
		collision_mask = 1

	var tint_arr: Array = d.get("tint", [1.0, 1.0, 1.0])
	_base_tint = Color(float(tint_arr[0]), float(tint_arr[1]), float(tint_arr[2]))

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.60
	col.shape = cap
	col.position = Vector3(0.0, 0.80, 0.0)
	add_child(col)

	var tex_path := String(d.get("sprite_8dir", d.get("sprite", "res://assets/sprites/wuxia_8dir/shenjuan_sheet.png")))
	var nrm_path := String(d.get("normal_8dir", d.get("normal", "")))
	var orm_path := String(d.get("orm_8dir", ""))
	if not ResourceLoader.exists(tex_path):
		tex_path = String(d.get("sprite", "res://assets/sprites/wuxia_hero_sheet.png"))
		nrm_path = String(d.get("normal", "res://assets/sprites/wuxia_hero_sheet_normal.png"))
		orm_path = ""
	if nrm_path == "":
		nrm_path = tex_path.replace("_sheet.png", "_sheet_normal.png")
	if orm_path == "":
		orm_path = tex_path.replace("_sheet.png", "_sheet_orm.png")

	var tex: Texture2D = load(tex_path) if ResourceLoader.exists(tex_path) else null
	var nrm: Texture2D = load(nrm_path) if ResourceLoader.exists(nrm_path) else null
	var orm: Texture2D = load(orm_path) if ResourceLoader.exists(orm_path) else null

	_vframes = 8 if (tex != null and tex.get_width() > 0 and (float(tex.get_height()) / float(tex.get_width())) >= 2.0) else 4
	sprite_head_ratio = _resolve_sprite_head_ratio(tex_path, tex, _vframes)

	var sc := 1.32 if is_boss else float(d.get("scale", 1.08))
	_unit_scale = sc
	var quad_h := 2.42 * sc
	var quad_w := quad_h * (128.0 / 160.0)
	var sole_offset_y := quad_h * (0.5 - 3.5 / 160.0)

	var qm := QuadMesh.new()
	qm.size = Vector2(quad_w, quad_h)
	qm.center_offset = Vector3(0.0, sole_offset_y, 0.0)

	_sprite_mesh = MeshInstance3D.new()
	_sprite_mesh.name = "SpriteQuad"
	_sprite_mesh.mesh = qm
	_sprite_mesh.extra_cull_margin = 0.85
	_sprite_mesh.layers = 2 # Immune to layer-1 ground ContactShadowDecal projection!

	if _SHARED_SPRITE_SHADER == null:
		_SHARED_SPRITE_SHADER = load(SPRITE_SHADER_PATH) as Shader
	_sprite_mat = ShaderMaterial.new()
	_sprite_mat.shader = _SHARED_SPRITE_SHADER
	if tex:
		_sprite_mat.set_shader_parameter("sprite_tex", tex)
	if nrm:
		_sprite_mat.set_shader_parameter("normal_tex", nrm)
		_sprite_mat.set_shader_parameter("use_normal_map", true)
	else:
		_sprite_mat.set_shader_parameter("use_normal_map", false)
	if orm:
		_sprite_mat.set_shader_parameter("orm_tex", orm)
		_sprite_mat.set_shader_parameter("use_orm", true)
	else:
		_sprite_mat.set_shader_parameter("use_orm", false)
	_sprite_mat.set_shader_parameter("tint", _base_tint)
	if WuxiaChineseBuildingKit.ART_POLISH:
		# 第六轮后：头顶和两侧一圈环境轮廓光（颜色由场景按白天/夜晚/地窖设）。
		_sprite_mat.set_shader_parameter("env_rim_amt", ENV_RIM_AMT)
	_sprite_mat.set_shader_parameter("hframes", 4)
	_sprite_mat.set_shader_parameter("vframes", _vframes)
	_sprite_mat.set_shader_parameter("billboard_tilt_deg", 0.0)
	_sprite_mat.set_shader_parameter("height_comp", 1.0)
	_sprite_mat.set_shader_parameter("pitch_scale", 1.0)
	_sprite_mat.set_shader_parameter("action_lean", 0.0)
	_sprite_mat.set_shader_parameter("action_squash", 0.0)
	_sprite_mat.set_shader_parameter("stagger_kneel", 0.0)
	_sprite_mat.set_shader_parameter("aura_color", Color(0.98, 0.84, 0.40, 1.0))
	_sprite_mat.set_shader_parameter("aura_strength", 0.0)
	_sprite_mat.set_shader_parameter("env_rim_color", Color(0.92, 0.90, 0.82, 1.0))
	_sprite_mat.set_shader_parameter("hit_flash", 0.0)
	_sprite_mat.set_shader_parameter("night_blend", 0.0)
	# 2026-12-04 美术质感轮：夜里少压人物本色，冷色交给月光，灯笼下能看出暖光
	_sprite_mat.set_shader_parameter("night_albedo_keep", 1.0 if WuxiaChineseBuildingKit.ART_POLISH else 0.0)
	_sprite_mat.set_shader_parameter("stealth_blend", 0.0)
	var init_hue := float(d.get("hue_shift_deg", 0.0))
	_hue_shift_deg = clampf(init_hue, -180.0, 180.0)
	_sprite_mat.set_shader_parameter("hue_shift_deg", _hue_shift_deg)
	_last_sent_flash = 0.0
	_last_sent_lean = 0.0
	_last_sent_squash = 0.0
	_last_sent_stagger = 0.0
	_last_sent_aura_str = 0.0
	_last_sent_aura_col = Color(0.98, 0.84, 0.40, 1.0)
	_last_sent_pitch_scale = 1.0
	_last_sent_env_rim = Color(0.92, 0.90, 0.82, 1.0)
	_sprite_mesh.material_override = _sprite_mat
	_sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_sprite_mesh)

	if (is_player or not is_npc) and ResourceLoader.exists(XRAY_SHADER_PATH):
		if _SHARED_XRAY_SHADER == null:
			_SHARED_XRAY_SHADER = load(XRAY_SHADER_PATH) as Shader
		_xray_mesh = MeshInstance3D.new()
		_xray_mesh.name = "SpriteXRay"
		_xray_mesh.mesh = qm
		_xray_mesh.layers = 2
		_xray_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_xray_mesh.extra_cull_margin = 0.85
		_xray_mat = ShaderMaterial.new()
		_xray_mat.shader = _SHARED_XRAY_SHADER
		_xray_mat.render_priority = 4
		if tex:
			_xray_mat.set_shader_parameter("sprite_tex", tex)
		_xray_mat.set_shader_parameter("hframes", 4)
		_xray_mat.set_shader_parameter("vframes", _vframes)
		_xray_mat.set_shader_parameter("billboard_tilt_deg", 0.0)
		_xray_mat.set_shader_parameter("height_comp", 1.0)
		_xray_mat.set_shader_parameter("pitch_scale", 1.0)
		_xray_mat.set_shader_parameter("action_lean", 0.0)
		_xray_mat.set_shader_parameter("action_squash", 0.0)
		_xray_mat.set_shader_parameter("stagger_kneel", 0.0)
		_xray_mat.set_shader_parameter("stealth_blend", 0.0)
		_xray_mat.set_shader_parameter("silhouette_color", Color(0.46, 0.92, 0.84, 0.36) if is_player else Color(0.96, 0.40, 0.30, 0.34))
		_xray_mesh.material_override = _xray_mat
		_xray_mesh.visible = false
		add_child(_xray_mesh)

	_add_contact_shadow(sc)
	# Civilian NPCs defer BaguaFootRing & StaggerSparks until ensure_combat_ready() / battle entry!
	# Combatants defer StaggerSparks until first Poise-Break or ensure_combat_ready()!
	if not is_npc:
		_add_selection_ring(sc)
	update_uv(0, 0)


func _resolve_sprite_head_ratio(tex_path: String, tex: Texture2D, vframes_cnt: int) -> float:
	if _SPRITE_HEAD_RATIO_CACHE.has(tex_path):
		return float(_SPRITE_HEAD_RATIO_CACHE[tex_path])
	var ratio := 0.85
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty():
			var cw := maxi(1, img.get_width() / 4)
			var ch := maxi(1, img.get_height() / maxi(1, vframes_cnt))
			# Scan center torso/head band (30%..70% of cell width) on front idle frame so raised side weapons never lift the bar!
			var x0 := int(float(cw) * 0.30)
			var x1 := int(float(cw) * 0.70)
			var top_y := ch
			var bot_y := 0
			for yy in range(ch):
				for xx in range(x0, x1):
					if img.get_pixel(xx, yy).a > 0.5:
						if yy < top_y:
							top_y = yy
						if yy > bot_y:
							bot_y = yy
						break
			if bot_y > top_y:
				ratio = clampf(float(bot_y - top_y) / float(ch), 0.74, 0.89)
	_SPRITE_HEAD_RATIO_CACHE[tex_path] = ratio
	return ratio


func set_xray_visible(v: bool) -> void:
	if _xray_mesh:
		_xray_mesh.visible = v and alive


func set_facing_dir(dir_xz: Vector3) -> void:
	var flat := Vector3(dir_xz.x, 0.0, dir_xz.z)
	if flat.length_squared() > 0.0004:
		_facing_world = flat.normalized()


func set_facing_yaw_deg(yaw_deg: float) -> void:
	var r := deg_to_rad(yaw_deg)
	_facing_world = Vector3(sin(r), 0.0, cos(r)).normalized()


func set_env_rim_color(col: Color) -> void:
	if _sprite_mat != null and (
		absf(col.r - _last_sent_env_rim.r) > 0.002
		or absf(col.g - _last_sent_env_rim.g) > 0.002
		or absf(col.b - _last_sent_env_rim.b) > 0.002
	):
		_last_sent_env_rim = col
		_sprite_mat.set_shader_parameter("env_rim_color", col)


# 第七轮后：环境轮廓光强度（上一轮 0.30 像描边，减半）；灯笼旁由场景调低到 0。
const ENV_RIM_AMT: float = 0.15
var _env_rim_amt_now: float = -1.0
var _lantern_near_now: float = 0.0


func set_env_rim_amt(v: float) -> void:
	if _sprite_mat != null and absf(v - _env_rim_amt_now) > 0.005:
		_env_rim_amt_now = v
		_sprite_mat.set_shader_parameter("env_rim_amt", v)


func set_lantern_near(v: float) -> void:
	if _sprite_mat != null and absf(v - _lantern_near_now) > 0.01:
		_lantern_near_now = v
		_sprite_mat.set_shader_parameter("lantern_near", v)


func set_night_blend(v: float) -> void:
	var c := clampf(v, 0.0, 1.0)
	if absf(c - _night_blend) > 0.001:
		_night_blend = c
		if _sprite_mat != null:
			_sprite_mat.set_shader_parameter("night_blend", _night_blend)


func set_cellar_contact_boost(in_cellar: bool) -> void:
	_cellar_shadow_boost = in_cellar
	if _shadow_plane != null and is_instance_valid(_shadow_plane):
		var mul_x: float = 1.24 if in_cellar else 1.0
		var mul_z: float = 1.28 if in_cellar else 1.0
		var core_k: float = _sole_core_k()
		_shadow_plane.scale = Vector3(_unit_scale * mul_x * core_k, 1.0, _unit_scale * mul_z * core_k)
	if _shadow_decal != null and is_instance_valid(_shadow_decal):
		var dmul: float = 1.25 if in_cellar else 1.0
		_shadow_decal.size = Vector3(1.52 * _unit_scale * dmul, 2.6, 1.18 * _unit_scale * dmul)
		_shadow_decal.modulate = Color(1.0, 1.0, 1.0, 1.0 if in_cellar else 0.96)


func set_stealth_visual(on: bool) -> void:
	var target := 1.0 if on else 0.0
	if absf(target - _stealth_blend) > 0.001:
		_stealth_blend = target
		if _sprite_mat != null:
			_sprite_mat.set_shader_parameter("stealth_blend", _stealth_blend)
		if _xray_mat != null:
			_xray_mat.set_shader_parameter("stealth_blend", _stealth_blend)


func set_hue_shift_deg(deg: float) -> void:
	var c := clampf(deg, -180.0, 180.0)
	if absf(c - _hue_shift_deg) > 0.01:
		_hue_shift_deg = c
		if _sprite_mat != null:
			_sprite_mat.set_shader_parameter("hue_shift_deg", _hue_shift_deg)


func ensure_combat_ready() -> void:
	_ensure_combat_fx()


func _ensure_combat_fx() -> void:
	if _ring_mesh == null:
		_add_selection_ring(_unit_scale)
	if _stagger_fx_node == null:
		_add_stagger_fx(_unit_scale)


func set_camera_pitch_deg(pitch_deg: float) -> void:
	# R6 Ray-Slid Camera-Plane Billboard: lock tilt=0 & height_comp=1, smoothly scale pitch_scale 1.00 -> 0.90
	var abs_p := absf(pitch_deg)
	_tilt_deg = 0.0
	_height_comp = 1.0
	_pitch_scale = lerpf(1.0, 0.90, clampf((abs_p - 20.0) / 50.0, 0.0, 1.0))
	if absf(_pitch_scale - _last_sent_pitch_scale) <= 0.001:
		return
	_last_sent_pitch_scale = _pitch_scale
	if _sprite_mat:
		_sprite_mat.set_shader_parameter("pitch_scale", _pitch_scale)
	if _xray_mat:
		_xray_mat.set_shader_parameter("pitch_scale", _pitch_scale)


func _compute_row_from_camera(cam: Camera3D) -> int:
	var cam_fwd := Vector3(0.0, 0.0, -1.0)
	var cam_right := Vector3(1.0, 0.0, 0.0)
	if cam != null and is_instance_valid(cam):
		var cb: Basis = cam.global_basis if cam.is_inside_tree() else cam.basis
		var rf := Vector3(-cb.z.x, 0.0, -cb.z.z)
		if rf.length_squared() > 0.0004:
			cam_fwd = rf.normalized()
		var rr := Vector3(cb.x.x, 0.0, cb.x.z)
		if rr.length_squared() > 0.0004:
			cam_right = rr.normalized()
	_cam_right_xz = cam_right

	var fwd_dot := _facing_world.dot(cam_fwd)
	var right_dot := _facing_world.dot(cam_right)

	if _vframes >= 8:
		var raw_deg := rad_to_deg(atan2(right_dot, -fwd_dot))
		var sector_deg := fposmod(-raw_deg, 360.0)
		if _dir_row >= 0 and _dir_row < 8:
			var cur_center := float(_dir_row) * SECTOR_STEP_DEG
			var diff := absf(fposmod(sector_deg - cur_center + 180.0, 360.0) - 180.0)
			if diff <= (SECTOR_STEP_DEG * 0.5 + ANGULAR_HYST_DEG):
				return _dir_row
		return int(round(sector_deg / SECTOR_STEP_DEG)) % 8

	var abs_f := absf(fwd_dot)
	var abs_r := absf(right_dot)
	if abs_r > abs_f * 1.18:
		return 1 if right_dot >= 0.0 else 2
	return 0 if fwd_dot <= 0.0 else 3


func sync_camera_facing(cam: Camera3D) -> void:
	if _sprite_mat == null:
		return
	var row := _compute_row_from_camera(cam)
	if row != _dir_row:
		update_uv(row, _frame_col)


func update_locomotion(move_dir_xz: Vector3, moved_dist_m: float, is_moving: bool, cam: Camera3D, delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	var flat := Vector3(move_dir_xz.x, 0.0, move_dir_xz.z)
	if is_moving and flat.length_squared() > 0.002:
		_facing_world = flat.normalized()

	var row := _compute_row_from_camera(cam)
	var col := 0
	_is_advancing = false
	var d_clamped := maxf(0.0, moved_dist_m)

	if not is_moving:
		_dist_accum = 0.0
		_wall_stall_t = 0.0
		col = 0
	elif d_clamped <= 0.0012:
		_wall_stall_t += dt
		if _wall_stall_t >= WALL_STALL_RESET_SEC:
			_dist_accum = 0.0
			col = 0
		else:
			col = _frame_col
	else:
		_is_advancing = true
		_wall_stall_t = 0.0
		_dist_accum += d_clamped
		var step_idx := int(floorf((_dist_accum + STRIDE_STEP_M * 0.5) / STRIDE_STEP_M))
		col = step_idx % 4

	update_uv(row, col)


static func _get_shared_shadow_tex() -> ImageTexture:
	if _SHARED_SHADOW_TEX != null:
		return _SHARED_SHADOW_TEX
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var falloff := clampf(1.0 - smoothstep(0.32, 0.96, r), 0.0, 1.0)
			var a := pow(falloff, 1.05) * 0.98
			img.set_pixel(x, y, Color(0.01, 0.01, 0.018, a))
	img.generate_mipmaps()
	_SHARED_SHADOW_TEX = ImageTexture.create_from_image(img)
	return _SHARED_SHADOW_TEX


static func _get_shared_shadow_orm_tex() -> ImageTexture:
	if _SHARED_SHADOW_ORM_TEX != null:
		return _SHARED_SHADOW_ORM_TEX
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var falloff := clampf(1.0 - smoothstep(0.14, 0.96, r), 0.0, 1.0)
			var a := pow(falloff, 1.25) * 0.98
			# R=0.02 extreme AO darkening, G=1.0 full matte roughness (kills specular sheen under soles), B=0.0 dielectric
			img.set_pixel(x, y, Color(0.02, 1.0, 0.0, a))
	img.generate_mipmaps()
	_SHARED_SHADOW_ORM_TEX = ImageTexture.create_from_image(img)
	return _SHARED_SHADOW_ORM_TEX


func _add_contact_shadow(sc: float) -> void:
	# 1. Projected Godot 4 Decal with Albedo + ORM (AO=0.02, Rough=1.0) and normal_fade=0.0 for curved arched stone bridges!
	var dec := Decal.new()
	dec.name = "ContactShadowDecal"
	dec.texture_albedo = _get_shared_shadow_tex()
	dec.texture_orm = _get_shared_shadow_orm_tex()
	dec.size = Vector3(1.42 * sc, 2.6, 1.08 * sc)
	dec.cull_mask = 1
	dec.albedo_mix = 1.0
	dec.modulate = Color(1.0, 1.0, 1.0, 0.96)
	dec.upper_fade = 0.22
	dec.lower_fade = 0.22
	dec.normal_fade = 0.0
	dec.distance_fade_enabled = true
	dec.distance_fade_begin = 34.0
	dec.distance_fade_length = 8.0
	dec.position = Vector3.ZERO
	add_child(dec)
	_shadow_decal = dec
	_shadow_mesh = dec

	# 2. Dual-insurance slope-conforming grounded sole-shadow ellipse (velvety contact blob grounding characters even in shadowless torchlit cellars!)
	if _SHARED_GROUND_SHADOW_MESH == null:
		_SHARED_GROUND_SHADOW_MESH = PlaneMesh.new()
		_SHARED_GROUND_SHADOW_MESH.size = Vector2(1.86, 1.32)
	if _SHARED_GROUND_SHADOW_MAT == null:
		_SHARED_GROUND_SHADOW_MAT = StandardMaterial3D.new()
		_SHARED_GROUND_SHADOW_MAT.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_SHARED_GROUND_SHADOW_MAT.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_SHARED_GROUND_SHADOW_MAT.albedo_texture = _get_shared_shadow_tex()
		_SHARED_GROUND_SHADOW_MAT.albedo_color = Color(0.008, 0.008, 0.014, 0.94)
		if WuxiaChineseBuildingKit.ART_POLISH:
			# Art polish: lighter sole core so units read as standing on the floor, not on a black puck.
			_SHARED_GROUND_SHADOW_MAT.albedo_color = Color(0.012, 0.010, 0.016, 0.70)
		_SHARED_GROUND_SHADOW_MAT.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_SHARED_GROUND_SHADOW_MAT.cull_mode = BaseMaterial3D.CULL_DISABLED
		_SHARED_GROUND_SHADOW_MAT.render_priority = 2
	if WuxiaChineseBuildingKit.ART_POLISH and _SHARED_CONTACT_AO_MAT == null:
		_SHARED_CONTACT_AO_MAT = ShaderMaterial.new()
		_SHARED_CONTACT_AO_MAT.shader = load("res://shaders/r34_wuxia/wuxia_contact_ao.gdshader") as Shader
		_SHARED_CONTACT_AO_MAT.render_priority = 2
	var sp := MeshInstance3D.new()
	sp.name = "ContactShadowSoleCore"
	sp.mesh = _SHARED_GROUND_SHADOW_MESH
	sp.material_override = _SHARED_CONTACT_AO_MAT if (WuxiaChineseBuildingKit.ART_POLISH and _SHARED_CONTACT_AO_MAT != null) else _SHARED_GROUND_SHADOW_MAT
	sp.position = Vector3(0.0, 0.062, 0.0)
	sp.scale = Vector3(sc * _sole_core_k(), 1.0, sc * _sole_core_k())
	sp.layers = 2
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(sp)
	_shadow_plane = sp


func _sole_core_k() -> float:
	# Art polish: shrink the dark sole ellipse to sit inside the foot ring instead of filling it.
	return 0.74 if WuxiaChineseBuildingKit.ART_POLISH else 1.0


func _add_selection_ring(sc: float = 1.0) -> void:
	if _ring_mesh != null:
		return
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "BaguaFootRing"
	var pm := PlaneMesh.new()
	var d := 1.72 * sc
	pm.size = Vector2(d, d)
	_ring_mesh.mesh = pm
	_ring_mesh.position = Vector3(0.0, 0.145, 0.0)

	if _SHARED_RING_SHADER == null:
		_SHARED_RING_SHADER = load(TACTICAL_RING_SHADER_PATH) as Shader
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = _SHARED_RING_SHADER
	_ring_mat.render_priority = 9
	_ring_mat.set_shader_parameter("mode", 0)
	_ring_mat.set_shader_parameter("main_color", Color(0.32, 0.88, 0.78, 0.90) if is_player else Color(0.92, 0.30, 0.22, 0.88))
	if WuxiaChineseBuildingKit.ART_POLISH:
		# Deeper jade + darker ink edge: the pale jade vanished on light stone (GPU check).
		_ring_mat.set_shader_parameter("main_color", Color(0.30, 0.66, 0.58, 0.90) if is_player else Color(0.82, 0.38, 0.30, 0.84))
	_ring_mat.set_shader_parameter("ink_color", Color(0.04, 0.038, 0.035, 0.78 if WuxiaChineseBuildingKit.ART_POLISH else 0.92))
	_ring_mat.set_shader_parameter("pulse_speed", 2.2)
	_ring_mat.set_shader_parameter("broken_state", 0.0)
	_ring_mat.set_shader_parameter("intensity", 1.12)

	_ring_mesh.material_override = _ring_mat
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_ring_mesh.visible = false
	add_child(_ring_mesh)


func _add_stagger_fx(sc: float) -> void:
	if _stagger_fx_node != null:
		return
	_stagger_fx_node = Node3D.new()
	_stagger_fx_node.name = "StaggerSparks"
	_stagger_fx_node.position = Vector3(0.0, 1.98 * sc, 0.0)
	_stagger_fx_node.visible = false
	add_child(_stagger_fx_node)

	if _SHARED_STAGGER_TEX == null:
		# Soft 4-pointed golden ink-sparkle star with smooth radial halo (ZERO untextured solid yellow squares!)
		var s_sz := 48
		var simg := Image.create(s_sz, s_sz, false, Image.FORMAT_RGBA8)
		for sy in range(s_sz):
			var ny := ((float(sy) + 0.5) / float(s_sz)) * 2.0 - 1.0
			for sx in range(s_sz):
				var nx := ((float(sx) + 0.5) / float(s_sz)) * 2.0 - 1.0
				var rr := sqrt(nx * nx + ny * ny)
				var core := clampf(1.0 - smoothstep(0.06, 0.34, rr), 0.0, 1.0)
				var ray_h := clampf(1.0 - absf(ny) / maxf(0.05, (1.0 - absf(nx)) * 0.24), 0.0, 1.0) * clampf(1.0 - absf(nx), 0.0, 1.0)
				var ray_v := clampf(1.0 - absf(nx) / maxf(0.05, (1.0 - absf(ny)) * 0.24), 0.0, 1.0) * clampf(1.0 - absf(ny), 0.0, 1.0)
				var star := maxf(core, maxf(ray_h, ray_v) * 0.85)
				var halo := clampf(1.0 - smoothstep(0.18, 0.92, rr), 0.0, 1.0) * 0.32
				var a := clampf(maxf(star, halo) * smoothstep(1.0, 0.72, rr), 0.0, 1.0)
				var tint := Color(1.0, 0.94, 0.70, a).lerp(Color(0.95, 0.66, 0.18, a), clampf(rr * 0.9, 0.0, 1.0))
				simg.set_pixel(sx, sy, tint)
		simg.generate_mipmaps()
		_SHARED_STAGGER_TEX = ImageTexture.create_from_image(simg)

	if _SHARED_STAGGER_MAT == null:
		_SHARED_STAGGER_MAT = StandardMaterial3D.new()
		_SHARED_STAGGER_MAT.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_SHARED_STAGGER_MAT.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_SHARED_STAGGER_MAT.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		_SHARED_STAGGER_MAT.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_SHARED_STAGGER_MAT.cull_mode = BaseMaterial3D.CULL_DISABLED
		_SHARED_STAGGER_MAT.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_SHARED_STAGGER_MAT.albedo_texture = _SHARED_STAGGER_TEX
		_SHARED_STAGGER_MAT.albedo_color = Color(1.0, 0.86, 0.42, 0.88)
		_SHARED_STAGGER_MAT.render_priority = 5

	if _SHARED_STAGGER_QUAD == null:
		_SHARED_STAGGER_QUAD = QuadMesh.new()
		_SHARED_STAGGER_QUAD.size = Vector2(0.18, 0.18)

	for i in range(3):
		var a := float(i) * (TAU / 3.0)
		var sp := MeshInstance3D.new()
		sp.mesh = _SHARED_STAGGER_QUAD
		sp.material_override = _SHARED_STAGGER_MAT
		sp.position = Vector3(cos(a) * 0.42 * sc, sin(a * 2.0) * 0.05, sin(a) * 0.42 * sc)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_stagger_fx_node.add_child(sp)


func _apply_ring_visuals() -> void:
	if _in_battle_state and _ring_mesh == null and (not is_npc):
		_add_selection_ring(_unit_scale)
	if _ring_mesh == null or _ring_mat == null:
		return
	_ring_mesh.visible = _in_battle_state and (not is_npc) and alive and (position.y > -0.25 or position.y < -2.6)
	_last_ring_broken = (broken_turns > 0)
	if _ring_active_selected:
		# Active turn actor gets a high-contrast luminous gold (player) or crimson-amber (enemy) halo distinct from quiet inactive rings!
		_ring_mat.set_shader_parameter("broken_state", 1.0 if broken_turns > 0 else 0.0)
		_ring_mat.set_shader_parameter("main_color", Color(1.0, 0.88, 0.34, 1.0) if is_player else Color(1.0, 0.42, 0.24, 0.98))
		_ring_mat.set_shader_parameter("pulse_speed", 3.6)
		_ring_mat.set_shader_parameter("intensity", 1.72)
		_ring_mesh.scale = Vector3(1.30, 1.0, 1.30)
		if WuxiaChineseBuildingKit.ART_POLISH:
			# Calmer active ring: warm bronze, less glow.
			_ring_mat.set_shader_parameter("main_color", Color(0.92, 0.80, 0.52, 0.92) if is_player else Color(0.90, 0.46, 0.30, 0.92))
			_ring_mat.set_shader_parameter("intensity", 1.25)
			_ring_mat.set_shader_parameter("pulse_speed", 2.4)
	elif broken_turns > 0:
		_ring_mat.set_shader_parameter("broken_state", 1.0)
		_ring_mat.set_shader_parameter("main_color", Color(0.96, 0.62, 0.16, 0.72))
		_ring_mat.set_shader_parameter("pulse_speed", 4.6)
		_ring_mat.set_shader_parameter("intensity", 1.12)
		_ring_mesh.scale = Vector3(0.94, 1.0, 0.94)
	elif is_player:
		_ring_mat.set_shader_parameter("broken_state", 0.0)
		_ring_mat.set_shader_parameter("main_color", Color(0.32, 0.64, 0.57, 0.70) if WuxiaChineseBuildingKit.ART_POLISH else Color(0.28, 0.76, 0.68, 0.50))
		_ring_mat.set_shader_parameter("pulse_speed", 1.8)
		_ring_mat.set_shader_parameter("intensity", 0.85)
		_ring_mesh.scale = Vector3(0.92, 1.0, 0.92)
	else:
		_ring_mat.set_shader_parameter("broken_state", 0.0)
		_ring_mat.set_shader_parameter("main_color", Color(0.86, 0.28, 0.22, 0.56))
		_ring_mat.set_shader_parameter("pulse_speed", 2.0)
		_ring_mat.set_shader_parameter("intensity", 0.88)
		_ring_mesh.scale = Vector3(0.92, 1.0, 0.92)


func set_ring_state(active_selected: bool, in_battle: bool) -> void:
	_ring_active_selected = active_selected
	_in_battle_state = in_battle
	if not in_battle and _ring_mesh != null and is_instance_valid(_ring_mesh):
		_ring_mesh.queue_free()
		_ring_mesh = null
		_ring_mat = null
		return
	_apply_ring_visuals()


func set_hover_highlight(v: bool) -> void:
	if _ring_hovered != v:
		_ring_hovered = v
		_apply_ring_visuals()


func tick_cooldowns() -> void:
	passive_used_this_turn = false
	for k in skill_cooldowns.keys():
		var v: int = int(skill_cooldowns[k]) - 1
		if v <= 0:
			skill_cooldowns.erase(k)
		else:
			skill_cooldowns[k] = v


func set_cooldown(mid: String, turns: int) -> void:
	if turns > 0:
		skill_cooldowns[mid] = turns


func get_cooldown(mid: String) -> int:
	return int(skill_cooldowns.get(mid, 0))


func get_status_detail_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if broken_turns > 0:
		out.append({"name": "破势", "turns": broken_turns, "hint": "受击伤害 1.5x / 寒鸦处决 1.75x"})
	if wet_turns > 0:
		out.append({"name": "湿身", "turns": wet_turns, "hint": "寒冰招式命中直接破势"})
	if burning_turns > 0:
		out.append({"name": "灼烧", "turns": burning_turns, "hint": "回合初受烈火灼伤"})
	if poison_turns > 0:
		out.append({"name": "中毒", "turns": poison_turns, "hint": "回合初受毒瘴侵蚀"})
	if counter_stance:
		out.append({"name": "留步反撩", "turns": 1, "hint": "敌近身攻击时自动反斩削势"})
	return out


func is_moving_tactical() -> bool:
	return _arc_active or _walk_path_active


func walk_along_path(pts: Array, cam: Camera3D = null, speed: float = 5.4) -> void:
	_walk_path.clear()
	for p in pts:
		if p is Vector3:
			_walk_path.append(p as Vector3)
	if _walk_path.size() < 2:
		_walk_path_active = false
		return
	_walk_path_idx = 1
	_walk_path_speed = maxf(2.0, speed)
	_walk_path_cam = cam
	_walk_path_active = true
	_arc_active = false


func set_overhead_visible(_show_bar: bool) -> void:
	pass


func refresh_status_label() -> void:
	_apply_ring_visuals()


func get_status_tags() -> String:
	var tags: Array[String] = []
	if broken_turns > 0: tags.append("破势!")
	if wet_turns > 0: tags.append("湿身")
	if burning_turns > 0: tags.append("灼烧")
	if poison_turns > 0: tags.append("中毒")
	if counter_stance: tags.append("反撩")
	return "·".join(tags)


func get_non_broken_status_tags() -> String:
	var tags: Array[String] = []
	if wet_turns > 0: tags.append("湿身")
	if burning_turns > 0: tags.append("灼烧")
	if poison_turns > 0: tags.append("中毒")
	if counter_stance: tags.append("反撩")
	return "·".join(tags)


func update_uv(row: int, col: int) -> void:
	_dir_row = clampi(row, 0, maxi(0, _vframes - 1))
	_frame_col = clampi(col, 0, 3)
	if _dir_row == _last_sent_row and _frame_col == _last_sent_col:
		return
	_last_sent_row = _dir_row
	_last_sent_col = _frame_col
	if _sprite_mat != null:
		_sprite_mat.set_shader_parameter("frame_row", _dir_row)
		_sprite_mat.set_shader_parameter("frame_col", _frame_col)
	if _xray_mat != null:
		_xray_mat.set_shader_parameter("frame_row", _dir_row)
		_xray_mat.set_shader_parameter("frame_col", _frame_col)


## Combat Keyframe Action 1: Crisp 3-Phase Attack Lunge (0.08s Windup -> 0.12s Forward Strike -> 0.22s Recovery)
func play_attack_lunge(target_pos: Vector3, is_palm: bool = false) -> void:
	if not alive:
		return
	var d := Vector3(target_pos.x - position.x, 0.0, target_pos.z - position.z)
	if d.length_squared() > 0.0004:
		d = d.normalized()
		_facing_world = d
	else:
		d = _facing_world
	_anim_mode = "lunge"
	_anim_t = 0.0
	_anim_dur = 0.42
	_anim_dir = d
	_anim_is_palm = is_palm
	_anim_lunge_dist = 0.68 if is_palm else 0.62
	_anim_lean_sign = 1.0 if d.dot(_cam_right_xz) >= -0.05 else -1.0
	update_uv(_dir_row, 2)


## Combat Keyframe Action 2: Impact Flash + Backward Stagger Recoil + Squash + Shiver
func play_hit_recoil(from_pos: Vector3, heavy: bool = false) -> void:
	if not alive:
		return
	var away := Vector3(position.x - from_pos.x, 0.0, position.z - from_pos.z)
	if away.length_squared() > 0.0004:
		away = away.normalized()
	else:
		away = -_facing_world
	_hit_flash_t = 0.32 if heavy else 0.24
	if _sprite_mat != null:
		_last_sent_flash = 1.0
		_sprite_mat.set_shader_parameter("hit_flash", 1.0)
	_anim_mode = "recoil"
	_anim_t = 0.0
	_anim_dur = 0.38 if heavy else 0.28
	_anim_dir = away
	_anim_heavy = heavy
	_anim_lean_sign = 1.0 if away.dot(_cam_right_xz) >= 0.0 else -1.0


## Upgraded fallback calligraphic slash arc if invoked directly on a unit
func spawn_slash_vfx(target_pos: Vector3, col: Color = Color(0.45, 0.94, 0.98)) -> void:
	if get_parent() == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := lerpf(-1.75, 1.75, t0)
		var a1 := lerpf(-1.75, 1.75, t1)
		var r_in := 0.72
		var r_out := 1.92
		var p_in0 := Vector3(cos(a0) * r_in, 0.04 * sin(t0 * PI), sin(a0) * r_in)
		var p_out0 := Vector3(cos(a0) * r_out, 0.14 * sin(t0 * PI), sin(a0) * r_out)
		var p_in1 := Vector3(cos(a1) * r_in, 0.04 * sin(t1 * PI), sin(a1) * r_in)
		var p_out1 := Vector3(cos(a1) * r_out, 0.14 * sin(t1 * PI), sin(a1) * r_out)
		st.set_uv(Vector2(t0, 0.0)); st.add_vertex(p_in0)
		st.set_uv(Vector2(t0, 1.0)); st.add_vertex(p_out0)
		st.set_uv(Vector2(t1, 1.0)); st.add_vertex(p_out1)
		st.set_uv(Vector2(t0, 0.0)); st.add_vertex(p_in0)
		st.set_uv(Vector2(t1, 1.0)); st.add_vertex(p_out1)
		st.set_uv(Vector2(t1, 0.0)); st.add_vertex(p_in1)

	var slash := MeshInstance3D.new()
	slash.mesh = st.commit()
	var smat := ShaderMaterial.new()
	smat.shader = load(SLASH_ARC_SHADER_PATH)
	smat.render_priority = 5
	smat.set_shader_parameter("core_color", Color(col.r, col.g, col.b, 0.96))
	smat.set_shader_parameter("ink_color", Color(0.015, 0.015, 0.020, 0.97))
	smat.set_shader_parameter("progress", 0.12)
	smat.set_shader_parameter("arc_width", 0.44)
	smat.set_shader_parameter("hdr_boost", 1.25)
	smat.set_shader_parameter("seed", randf_range(0.0, 9.0))
	slash.material_override = smat
	slash.position = target_pos + Vector3(0.0, 1.12, 0.0)
	slash.rotation_degrees = Vector3(18.0, randf_range(-35.0, 35.0), -24.0)
	slash.scale = Vector3(0.90, 1.0, 0.90)
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	get_parent().add_child(slash)
	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float) -> void: smat.set_shader_parameter("progress", v), 0.10, 1.42, 0.36)
	tw.tween_property(slash, "scale", Vector3(1.22, 1.0, 1.22), 0.36).set_ease(Tween.EASE_OUT)
	tw.tween_property(slash, "rotation_degrees:y", slash.rotation_degrees.y + 38.0, 0.36)
	tw.chain().tween_callback(slash.queue_free)


func launch_arc(target_pos: Vector3, arc_h: float = 1.6, dur: float = 0.35) -> void:
	_arc_active = true
	_arc_from = position
	_arc_to = target_pos
	_arc_height = arc_h
	_arc_t = 0.0
	_arc_dur = maxf(0.12, dur)
	var diff := Vector3(target_pos.x - position.x, 0.0, target_pos.z - position.z)
	if diff.length_squared() > 0.01:
		_facing_world = diff.normalized()


func apply_damage(raw_dmg: int, poise_dmg: int, is_execute: bool = false, execute_mult: float = 1.0) -> Dictionary:
	if not alive:
		return {"hp_loss": 0, "broke": false, "killed": false}
	var mult := 1.0
	if broken_turns > 0:
		mult = execute_mult if is_execute else 1.5
	elif poise > 0:
		mult = 0.70
	var final_dmg := maxi(1, int(round(float(raw_dmg) * mult)))
	hp = maxi(0, hp - final_dmg)
	_hit_flash_t = 0.28

	var broke_now := false
	if poise_dmg > 0 and broken_turns <= 0:
		poise = maxi(0, poise - poise_dmg)
		if poise <= 0:
			broken_turns = 1
			broke_now = true
			spawn_popup("破势!", Color(1.0, 0.84, 0.16), 1.55)

	spawn_popup("-%d" % final_dmg, Color(1.0, 0.34, 0.22) if not is_player else Color(1.0, 0.56, 0.34), 1.28 if (is_execute or broken_turns > 0) else 1.15)

	var killed := false
	if hp <= 0:
		alive = false
		killed = true
		visible = false
		set_physics_process(false)
		if _stagger_fx_node != null and is_instance_valid(_stagger_fx_node):
			_stagger_fx_node.queue_free()
			_stagger_fx_node = null
		if _ring_mesh != null and is_instance_valid(_ring_mesh):
			_ring_mesh.queue_free()
			_ring_mesh = null
			_ring_mat = null
		spawn_popup("伏诛!", Color(1.0, 0.24, 0.18), 1.55)

	refresh_status_label()
	return {"hp_loss": final_dmg, "broke": broke_now, "killed": killed}


func heal(amount: int) -> void:
	if not alive:
		return
	hp = mini(max_hp, hp + amount)
	spawn_popup("+%d" % amount, Color(0.42, 0.96, 0.58), 1.18)
	refresh_status_label()


func spawn_popup(txt: String, col: Color, scale_mult: float = 1.0, lateral_off: Vector3 = Vector3.ZERO) -> void:
	if get_parent() == null:
		return
	var slot := _popup_slot
	_popup_slot = mini(5, _popup_slot + 1)
	_popup_reset_t = 0.85

	var eff_scale := clampf(scale_mult, 0.85, 1.22)
	var is_major := (txt.find("破势") >= 0 or txt.find("伏诛") >= 0 or txt.find("大捷") >= 0 or scale_mult >= 1.35)
	var lb := Label3D.new()
	lb.set_meta("is_combat_popup", true)
	lb.add_to_group("combat_popups")
	lb.text = txt
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.render_priority = 20
	lb.outline_render_priority = 19
	lb.pixel_size = (0.0070 if is_major else 0.0062) * eff_scale
	lb.font_size = 22 if is_major else 18
	lb.outline_size = 9 if is_major else 8
	lb.outline_modulate = Color(0.03, 0.02, 0.015, 0.98)
	lb.modulate = col
	lb.scale = Vector3.ONE * 0.45
	if _font_body:
		lb.font = _font_body
	# Compact 2-column vertical stagger (max 3 rows * 0.48m) above nameplate & below top enemy status bar!
	var base_y := 3.16 if is_boss else 2.94
	var row_i: int = slot % 3
	var col_i: int = int(slot / 3)
	var col_off := Vector3(float(col_i) * 1.75, 0.0, 0.0)
	lb.position = global_position + Vector3(0.0, base_y + float(row_i) * 0.48, 0.0) + lateral_off + col_off
	get_parent().add_child(lb)

	# Crisp elastic punch-in bounce + compact upward float (never collides with top turn-order bar or rear units!)
	var tw_scale := get_tree().create_tween()
	tw_scale.tween_property(lb, "scale", Vector3.ONE * (1.26 if is_major else 1.16), 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw_scale.tween_property(lb, "scale", Vector3.ONE * 1.0, 0.14).set_ease(Tween.EASE_IN_OUT)

	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_property(lb, "position:y", lb.position.y + (0.30 if is_major else 0.22), 0.82).set_ease(Tween.EASE_OUT)
	tw.tween_property(lb, "modulate:a", 0.0, 0.38).set_delay(0.44)
	tw.chain().tween_callback(lb.queue_free)


## Living character / NPC speech bark (rendered cleanly via 2D B2 dark-ink pills in scene HUD!)
func show_bark(txt: String, duration: float = 3.2, col: Color = Color(0.95, 0.96, 0.90)) -> void:
	if not alive or txt.is_empty():
		return
	bark_text = "「%s」" % txt
	bark_color = col
	_bark_timer = duration
	if _bark_lbl != null and is_instance_valid(_bark_lbl):
		_bark_lbl.visible = false


func has_active_bark() -> bool:
	return alive and _bark_timer > 0.0 and not bark_text.is_empty()


func clear_bark() -> void:
	bark_text = ""
	_bark_timer = 0.0
	if _bark_lbl != null and is_instance_valid(_bark_lbl):
		_bark_lbl.visible = false


func cancel_active_motion() -> void:
	_arc_active = false
	_arc_t = 0.0
	_walk_path_active = false
	_walk_path.clear()
	_walk_path_idx = 0
	_is_advancing = false
	_anim_mode = "idle"
	_visual_offset = Vector3.ZERO
	velocity = Vector3.ZERO


func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.08)
	if _popup_reset_t > 0.0:
		_popup_reset_t -= dt
		if _popup_reset_t <= 0.0:
			_popup_slot = 0
	if _bark_timer > 0.0:
		_bark_timer -= dt
		if _bark_timer <= 0.0:
			bark_text = ""
	if not alive:
		bark_text = ""
		_bark_timer = 0.0
		if _bark_lbl != null and is_instance_valid(_bark_lbl):
			_bark_lbl.visible = false
		if _stagger_fx_node != null:
			_stagger_fx_node.visible = false
		return
	if not visible or not is_visible_in_tree():
		return

	# Skip breathing, scale & shader uniform work for distant (>34m) idle NPCs!
	if (
		is_npc
		and _anim_mode == "idle"
		and not _arc_active
		and not _walk_path_active
		and not _is_advancing
		and _hit_flash_t <= 0.0
		and broken_turns <= 0
		and not _in_battle_state
		and _visual_offset.length_squared() < 0.00001
		and absf(_cur_lean) < 0.001
		and absf(_cur_squash) < 0.001
		and absf(_cur_stagger) < 0.001
	):
		var vp := get_viewport()
		var cam := vp.get_camera_3d() if vp != null else null
		if cam != null and cam.global_position.distance_squared_to(global_position) > DISTANT_NPC_CULL_DIST_SQ:
			return

	if _arc_active:
		_arc_t = minf(1.0, _arc_t + dt / _arc_dur)
		var p := _arc_from.lerp(_arc_to, _arc_t)
		p.y += sin(_arc_t * PI) * _arc_height
		position = p
		if _arc_t >= 1.0:
			_arc_active = false
	elif _walk_path_active and _walk_path_idx < _walk_path.size():
		var tgt: Vector3 = _walk_path[_walk_path_idx]
		var diff := tgt - position
		var flat := Vector3(diff.x, 0.0, diff.z)
		var flat_d := flat.length()
		var step_m := _walk_path_speed * dt
		if flat_d <= step_m + 0.04:
			position = tgt
			_walk_path_idx += 1
			if _walk_path_idx >= _walk_path.size():
				_walk_path_active = false
				update_locomotion(_facing_world, 0.0, false, _walk_path_cam, dt)
			else:
				update_locomotion(flat, flat_d, true, _walk_path_cam, dt)
		else:
			var dir_xz := flat / flat_d
			var frac := clampf(step_m / flat_d, 0.0, 1.0)
			position = Vector3(position.x + dir_xz.x * step_m, lerpf(position.y, tgt.y, frac), position.z + dir_xz.z * step_m)
			update_locomotion(dir_xz, step_m, true, _walk_path_cam, dt)

	var flash_val := 0.0
	if _hit_flash_t > 0.0:
		_hit_flash_t = maxf(0.0, _hit_flash_t - dt)
		flash_val = clampf(_hit_flash_t * 3.8, 0.0, 1.0)

	# 1. Step Combat Action Keyframe State Machine (visual offset + shader lean/squash)
	_breath_phase += dt
	var target_lean := 0.0
	var target_squash := 0.0
	var lunge_aura_boost := 0.0

	if _anim_mode == "lunge":
		_anim_t += dt
		var eff_dist := 0.22 if is_npc else _anim_lunge_dist
		var max_lean := 0.11 if is_npc else (0.40 if _anim_is_palm else 0.36)
		if _anim_t >= _anim_dur:
			_anim_mode = "idle"
			_visual_offset = Vector3.ZERO
			update_uv(_dir_row, 0)
		elif _anim_t < 0.08:
			var u := _anim_t / 0.08
			_visual_offset = -_anim_dir * ((0.06 if is_npc else 0.14) * u)
			target_lean = (-0.06 if is_npc else -0.20) * _anim_lean_sign * u
			target_squash = (0.04 if is_npc else 0.10) * u
			lunge_aura_boost = 0.0 if is_npc else (0.45 * u)
		elif _anim_t < 0.20:
			var u := clampf((_anim_t - 0.08) / 0.12, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - u, 3.0)
			_visual_offset = _anim_dir * lerpf(-0.06 if is_npc else -0.14, eff_dist, e) + Vector3(0.0, sin(u * PI) * (0.03 if is_npc else 0.08), 0.0)
			target_lean = lerpf(-0.06 if is_npc else -0.20, max_lean, e) * _anim_lean_sign
			target_squash = lerpf(0.04 if is_npc else 0.10, -0.04 if is_npc else -0.10, e)
			lunge_aura_boost = 0.0 if is_npc else 0.95
			if _frame_col != 1:
				update_uv(_dir_row, 1)
		else:
			var u := clampf((_anim_t - 0.20) / maxf(0.05, _anim_dur - 0.20), 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			_visual_offset = _anim_dir * lerpf(eff_dist, 0.0, e)
			target_lean = lerpf(max_lean, 0.0, e) * _anim_lean_sign
			target_squash = lerpf(-0.04 if is_npc else -0.10, 0.0, e)
			lunge_aura_boost = 0.0 if is_npc else lerpf(0.85, 0.0, e)
			if u > 0.65 and _frame_col != 0:
				update_uv(_dir_row, 0)

	elif _anim_mode == "recoil":
		_anim_t += dt
		if _anim_t >= _anim_dur:
			_anim_mode = "idle"
			_visual_offset = Vector3.ZERO
		else:
			var t_r := clampf(_anim_t / _anim_dur, 0.0, 1.0)
			var peak := 0.38 if _anim_heavy else 0.30
			var recoil_k := (t_r / 0.24) if t_r < 0.24 else pow(1.0 - (t_r - 0.24) / 0.76, 1.8)
			var perp := Vector3(-_anim_dir.z, 0.0, _anim_dir.x)
			var shiver := sin(_anim_t * 64.0) * (0.075 if _anim_heavy else 0.05) * (1.0 - t_r)
			_visual_offset = _anim_dir * (peak * recoil_k) + perp * shiver
			# Lean away along screen-projected recoil direction so victim reels BACKWARD away from the blow!
			target_lean = (0.38 if _anim_heavy else 0.34) * _anim_lean_sign * recoil_k
			target_squash = (0.18 if _anim_heavy else 0.15) * recoil_k
	else:
		_visual_offset = _visual_offset.lerp(Vector3.ZERO, 1.0 - exp(-14.0 * dt))
		if broken_turns > 0:
			# Subtle exhausted swaying while kneeling in Poise-Broken state
			target_lean = sin(_breath_phase * 3.8) * 0.055
			target_squash = 0.05 + sin(_breath_phase * 3.8) * 0.02

	_cur_lean = lerpf(_cur_lean, target_lean, 1.0 - exp(-28.0 * dt))
	_cur_squash = lerpf(_cur_squash, target_squash, 1.0 - exp(-28.0 * dt))

	# 2. Smooth Poise-Broken Kneel Transition + Lazy Overhead Guard-Shatter Sparks
	var goal_stagger := 1.0 if broken_turns > 0 else 0.0
	_cur_stagger = lerpf(_cur_stagger, goal_stagger, 1.0 - exp(-12.0 * dt))
	if _last_ring_broken != (broken_turns > 0):
		_apply_ring_visuals()

	if broken_turns > 0 and _stagger_fx_node == null:
		_add_stagger_fx(_unit_scale)
	if _stagger_fx_node != null:
		_stagger_fx_node.visible = (broken_turns > 0) and alive
		if _stagger_fx_node.visible:
			_stagger_fx_node.position.x = _visual_offset.x
			_stagger_fx_node.position.z = _visual_offset.z
			_stagger_fx_node.rotation.y += dt * 3.8

	# 3. Priority Aura Rim Lighting (Lunge Gold > Broken Amber > Counter Jade > Active Turn Gold)
	var aura_col := Color(0.98, 0.84, 0.40, 1.0)
	var aura_str := 0.0
	if lunge_aura_boost > 0.05:
		aura_col = Color(1.0, 0.86, 0.38, 1.0)
		aura_str = clampf(lunge_aura_boost + 0.25, 0.0, 1.35)
	elif broken_turns > 0:
		aura_col = Color(1.0, 0.62, 0.14, 1.0)
		aura_str = 0.72 + 0.42 * absf(sin(_breath_phase * 5.4))
	elif counter_stance:
		aura_col = Color(0.32, 0.96, 0.88, 1.0)
		aura_str = 0.82 + 0.24 * sin(_breath_phase * 4.5)
	elif _ring_hovered and _in_battle_state:
		aura_col = Color(0.56, 0.96, 0.88, 1.0) if is_player else Color(1.0, 0.42, 0.30, 1.0)
		aura_str = 0.78 + 0.22 * sin(_breath_phase * 5.0)
	elif _ring_active_selected and _in_battle_state:
		aura_col = Color(0.98, 0.84, 0.40, 1.0)
		aura_str = 0.44 + 0.14 * sin(_breath_phase * 3.0)

	# 4. Push ONLY changed shader uniforms (> 0.001 delta -> zero per-frame uniform spam!)
	var clamped_lean := clampf(_cur_lean, -0.6, 0.6)
	var clamped_squash := clampf(_cur_squash, -0.3, 0.3)
	var clamped_stagger := clampf(_cur_stagger, 0.0, 1.0)
	var lean_chg := absf(clamped_lean - _last_sent_lean) > 0.001
	var squash_chg := absf(clamped_squash - _last_sent_squash) > 0.001
	var stag_chg := absf(clamped_stagger - _last_sent_stagger) > 0.001

	if _sprite_mat != null:
		if absf(flash_val - _last_sent_flash) > 0.001:
			_last_sent_flash = flash_val
			_sprite_mat.set_shader_parameter("hit_flash", flash_val)
		if lean_chg:
			_sprite_mat.set_shader_parameter("action_lean", clamped_lean)
		if squash_chg:
			_sprite_mat.set_shader_parameter("action_squash", clamped_squash)
		if stag_chg:
			_sprite_mat.set_shader_parameter("stagger_kneel", clamped_stagger)
		if absf(aura_str - _last_sent_aura_str) > 0.001:
			_last_sent_aura_str = aura_str
			_sprite_mat.set_shader_parameter("aura_strength", aura_str)
		if aura_str > 0.001 and (
			absf(aura_col.r - _last_sent_aura_col.r) > 0.002
			or absf(aura_col.g - _last_sent_aura_col.g) > 0.002
			or absf(aura_col.b - _last_sent_aura_col.b) > 0.002
		):
			_last_sent_aura_col = aura_col
			_sprite_mat.set_shader_parameter("aura_color", aura_col)

	if _xray_mat != null:
		if lean_chg:
			_xray_mat.set_shader_parameter("action_lean", clamped_lean)
		if squash_chg:
			_xray_mat.set_shader_parameter("action_squash", clamped_squash)
		if stag_chg:
			_xray_mat.set_shader_parameter("stagger_kneel", clamped_stagger)

	if lean_chg:
		_last_sent_lean = clamped_lean
	if squash_chg:
		_last_sent_squash = clamped_squash
	if stag_chg:
		_last_sent_stagger = clamped_stagger

	# Subtle idle breathing + visual offset (keeps physics position 100% pure!)
	var sy := 1.0 if (_is_advancing or _anim_mode != "idle") else (1.0 + sin(_breath_phase * 2.15) * 0.0045)
	var sx := 1.0 if (_is_advancing or _anim_mode != "idle") else (1.0 - sin(_breath_phase * 2.15) * 0.0020)
	var offset_chg := _visual_offset.distance_squared_to(_last_vis_offset) > 0.000001
	if _sprite_mesh != null:
		if offset_chg:
			_sprite_mesh.position = _visual_offset
		_sprite_mesh.scale = Vector3(sx, sy, 1.0)
	if _xray_mesh != null and _xray_mesh.visible:
		if offset_chg:
			_xray_mesh.position = _visual_offset
		_xray_mesh.scale = Vector3(sx, sy, 1.0)
	if _shadow_decal != null and offset_chg:
		_shadow_decal.position = Vector3(_visual_offset.x, 0.0, _visual_offset.z)
	if _shadow_plane != null:
		var pos_chg := position.distance_squared_to(_last_shadow_pos) > 0.0001
		if offset_chg or pos_chg:
			_last_shadow_pos = position
			var bridge_tilt_z: float = 0.0
			var on_center_arch: bool = absf(position.x) < 9.1 and absf(position.z) < 2.6 and position.y > -0.5
			if on_center_arch:
				var bt := clampf((position.x + 9.2) / 18.4, 0.0, 1.0)
				var dy_dx := cos(bt * PI) * PI * 1.52 / 18.4
				bridge_tilt_z = atan(dy_dx)
			if absf(bridge_tilt_z - _last_shadow_tilt_z) > 0.001:
				_last_shadow_tilt_z = bridge_tilt_z
				_shadow_plane.rotation.z = bridge_tilt_z
			var sole_y := 0.072 if on_center_arch else (0.068 if _cellar_shadow_boost else 0.056)
			if offset_chg or absf(_shadow_plane.position.y - sole_y) > 0.002:
				_shadow_plane.position = Vector3(_visual_offset.x, sole_y, _visual_offset.z)
	if offset_chg:
		_last_vis_offset = _visual_offset

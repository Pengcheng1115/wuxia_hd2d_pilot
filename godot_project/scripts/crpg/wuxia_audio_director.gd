extends Node
class_name WuxiaAudioDirector

## 《青溪寒刃》M6-6 江南丝竹动态 BGM 与青溪空间环境音导演
## - 3 首原创无缝循环纯器乐轨：昼间江南丝竹 / 暮夜与盐窖古琴洞箫 / 武侠琵琶战鼓战斗曲
## - 4 轨实时空间交叉淡变环境音：青溪运河流水 / 青溪集市烟火 / 醉月客栈室内 / 地下盐窖水滴回声
## - 全自动随玩家坐标、室内楼层、昼夜与战斗状态平滑 1.2s 淡变；兼容 Headless 无声状态机验收

const BGM_PATHS: Dictionary = {
	"day": "res://assets/audio/bgm/bgm_qingxi_day.ogg",
	"night": "res://assets/audio/bgm/bgm_qingxi_night.ogg",
	"battle": "res://assets/audio/bgm/bgm_wuxia_battle.ogg",
}

const AMB_PATHS: Dictionary = {
	"canal": "res://assets/audio/ambience/amb_canal_water.ogg",
	"market": "res://assets/audio/ambience/amb_market_bustle.ogg",
	"inn": "res://assets/audio/ambience/amb_indoor_inn.ogg",
	"cellar": "res://assets/audio/ambience/amb_salt_cellar.ogg",
}

const BGM_BASE_DB: float = -10.0
const AMB_BASE_DB: Dictionary = {
	"canal": -11.5,
	"market": -14.0,
	"inn": -13.5,
	"cellar": -11.0,
}

var silent_headless: bool = false
var master_volume: float = 0.85
var bgm_muted: bool = false
var ambience_muted: bool = false

var current_bgm_id: String = "day"
var target_bgm_id: String = "day"
var bgm_weights: Dictionary = {"day": 1.0, "night": 0.0, "battle": 0.0}
var ambience_weights: Dictionary = {"canal": 0.6, "market": 0.4, "inn": 0.0, "cellar": 0.0}
var loaded_tracks: Dictionary = {}

var _bgm_streams: Dictionary = {}
var _amb_streams: Dictionary = {}
var _bgm_players: Dictionary = {}
var _amb_players: Dictionary = {}
var _mix_accum: float = 0.0
var _last_state_sig: String = ""


func setup(is_silent_headless: bool = false) -> void:
	silent_headless = is_silent_headless
	_load_all_streams()
	_build_players()
	_apply_mix_to_players()


func _load_ogg_stream(res_path: String) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		var res = load(res_path)
		if res is AudioStream:
			stream = res as AudioStream
	if stream == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			stream = AudioStreamOggVorbis.load_from_file(abs_p)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


func _load_all_streams() -> void:
	_bgm_streams.clear()
	_amb_streams.clear()
	loaded_tracks.clear()
	for k in BGM_PATHS.keys():
		var st := _load_ogg_stream(String(BGM_PATHS[k]))
		if st != null:
			_bgm_streams[k] = st
			loaded_tracks["bgm_" + String(k)] = true
		else:
			loaded_tracks["bgm_" + String(k)] = false
	for k in AMB_PATHS.keys():
		var st := _load_ogg_stream(String(AMB_PATHS[k]))
		if st != null:
			_amb_streams[k] = st
			loaded_tracks["amb_" + String(k)] = true
		else:
			loaded_tracks["amb_" + String(k)] = false


func _build_players() -> void:
	for p in _bgm_players.values():
		if p != null and is_instance_valid(p):
			(p as Node).queue_free()
	for p in _amb_players.values():
		if p != null and is_instance_valid(p):
			(p as Node).queue_free()
	_bgm_players.clear()
	_amb_players.clear()

	for k in BGM_PATHS.keys():
		var p := AudioStreamPlayer.new()
		p.name = "WuxiaBgm_%s" % String(k)
		p.volume_db = -80.0
		if _bgm_streams.has(k):
			p.stream = _bgm_streams[k] as AudioStream
		add_child(p)
		_bgm_players[k] = p

	for k in AMB_PATHS.keys():
		var p := AudioStreamPlayer.new()
		p.name = "WuxiaAmb_%s" % String(k)
		p.volume_db = -80.0
		if _amb_streams.has(k):
			p.stream = _amb_streams[k] as AudioStream
		add_child(p)
		_amb_players[k] = p


func get_loaded_track_count() -> int:
	var n := 0
	for k in loaded_tracks.keys():
		if bool(loaded_tracks[k]):
			n += 1
	return n


func update_mix(
	delta: float,
	listener_pos: Vector3,
	in_battle: bool,
	dusk_mode: bool,
	active_building_id: String,
	active_floor: int,
	instant: bool = false
) -> void:
	var state_sig := "%s|%s|%s|%d" % [str(in_battle), str(dusk_mode), active_building_id, active_floor]
	if not instant and state_sig == _last_state_sig:
		_mix_accum += maxf(0.001, delta)
		if _mix_accum < 0.08:
			return
		delta = _mix_accum
		_mix_accum = 0.0
	else:
		_last_state_sig = state_sig
		_mix_accum = 0.0

	# 1. Decide target BGM
	var in_watergate: bool = (active_building_id == "yanyu_watergate_hall")
	if in_battle:
		target_bgm_id = "battle"
	elif active_floor == -1 or dusk_mode or in_watergate:
		target_bgm_id = "night"
	else:
		target_bgm_id = "day"
	current_bgm_id = target_bgm_id

	# 2. Compute spatial target weights for all 4 ambience channels across Qingxi (X=0) & Yanyu (X=220)
	var in_cellar: bool = (active_floor == -1) or (listener_pos.y < -1.4)
	var in_damp_chamber: bool = in_cellar or in_watergate
	var in_inn_or_tea: bool = (not in_damp_chamber) and (active_building_id in [
		"inn_drunken_moon", "teahouse_tingyu",
		"yanyu_flower_boat", "yanyu_rain_teahouse", "yanyu_east_inn",
	])
	var indoors_other: bool = (not in_damp_chamber) and (not in_inn_or_tea) and (not active_building_id.is_empty())

	# Distance to Qingxi Canal (X = 0, half-width 7.5m) & Yanyu Grand Canal (X = 220, half-width 13.0m)
	var canal_d_qingxi: float = maxf(0.0, absf(listener_pos.x) - 7.5)
	var canal_d_yanyu: float = maxf(0.0, absf(listener_pos.x - 220.0) - 13.0)
	var canal_dist: float = minf(canal_d_qingxi, canal_d_yanyu)
	var w_canal: float = clampf(1.0 - canal_dist / 36.0, 0.10, 1.0)

	# Distance to Qingxi plazas + Yanyu water-street markets
	var market_west_d: float = Vector2(listener_pos.x - (-17.5), listener_pos.z - 2.0).length()
	var market_east_d: float = Vector2(listener_pos.x - 16.5, listener_pos.z - 3.0).length()
	var yanyu_west_d: float = Vector2(listener_pos.x - 198.0, listener_pos.z - 0.0).length()
	var yanyu_east_d: float = Vector2(listener_pos.x - 238.0, listener_pos.z - 0.0).length()
	var yanyu_boat_d: float = Vector2(listener_pos.x - 220.0, listener_pos.z - 0.0).length()
	var m_dist: float = minf(minf(market_west_d, market_east_d), minf(minf(yanyu_west_d, yanyu_east_d), yanyu_boat_d))
	var w_market: float = clampf(1.0 - m_dist / 42.0, 0.08, 0.95)
	if dusk_mode:
		w_market *= 0.34

	var w_inn: float = 0.0
	var w_cellar: float = 0.0
	if in_cellar:
		w_cellar = 0.95
		w_canal = 0.22 # faint underground watergate seepage
		w_market = 0.0
		w_inn = 0.0
	elif in_watergate:
		w_cellar = 0.88
		w_canal = 0.34 # Mohist sluice channel water echo
		w_market = 0.06
		w_inn = 0.0
	elif in_inn_or_tea:
		w_inn = 0.85 if not dusk_mode else 0.72
		w_canal *= (0.32 if active_building_id == "yanyu_flower_boat" else 0.22)
		w_market *= 0.20
	elif indoors_other:
		w_canal *= 0.24
		w_market *= 0.18

	if in_battle:
		w_canal *= 0.45
		w_market *= 0.22
		w_inn *= 0.35
		w_cellar *= 0.60

	var amb_targets := {
		"canal": w_canal,
		"market": w_market,
		"inn": w_inn,
		"cellar": w_cellar,
	}

	var blend := 1.0 if instant else clampf(1.0 - exp(-2.4 * maxf(0.001, delta)), 0.0, 1.0)
	for k in BGM_PATHS.keys():
		var tgt := 1.0 if String(k) == target_bgm_id else 0.0
		bgm_weights[k] = lerpf(float(bgm_weights.get(k, 0.0)), tgt, blend)
	for k in AMB_PATHS.keys():
		var tgt_a := float(amb_targets.get(k, 0.0))
		ambience_weights[k] = lerpf(float(ambience_weights.get(k, 0.0)), tgt_a, blend)

	_apply_mix_to_players()


func _weight_to_db(weight: float, base_db: float) -> float:
	var eff := clampf(weight * master_volume, 0.0, 1.2)
	if eff <= 0.004:
		return -80.0
	return base_db + linear_to_db(eff)


func _apply_mix_to_players() -> void:
	for k in _bgm_players.keys():
		var p: AudioStreamPlayer = _bgm_players[k] as AudioStreamPlayer
		if p == null or not is_instance_valid(p):
			continue
		var w := 0.0 if (bgm_muted or silent_headless) else float(bgm_weights.get(k, 0.0))
		if w <= 0.004 or p.stream == null:
			p.volume_db = -80.0
			if p.playing:
				p.stop()
		else:
			p.volume_db = _weight_to_db(w, BGM_BASE_DB)
			if not p.playing:
				p.play()

	for k in _amb_players.keys():
		var p: AudioStreamPlayer = _amb_players[k] as AudioStreamPlayer
		if p == null or not is_instance_valid(p):
			continue
		var w := 0.0 if (ambience_muted or silent_headless) else float(ambience_weights.get(k, 0.0))
		if w <= 0.004 or p.stream == null:
			p.volume_db = -80.0
			if p.playing:
				p.stop()
		else:
			p.volume_db = _weight_to_db(w, float(AMB_BASE_DB.get(k, -12.0)))
			if not p.playing:
				p.play()


func set_bgm_muted(m: bool) -> void:
	bgm_muted = m
	_apply_mix_to_players()


func set_ambience_muted(m: bool) -> void:
	ambience_muted = m
	_apply_mix_to_players()


func toggle_all_mute() -> bool:
	var next_m := not (bgm_muted and ambience_muted)
	bgm_muted = next_m
	ambience_muted = next_m
	_apply_mix_to_players()
	return next_m


func set_master_volume(vol: float) -> void:
	master_volume = clampf(vol, 0.0, 1.0)
	_apply_mix_to_players()


func get_bgm_title_cn() -> String:
	match current_bgm_id:
		"battle":
			return "青溪寒刃 · 琵琶战鼓"
		"night":
			return "寒月暗渠 · 古琴洞箫"
		_:
			return "青溪晨雾 · 江南丝竹"


func serialize_state() -> Dictionary:
	return {
		"master_volume": snappedf(master_volume, 0.01),
		"bgm_muted": bgm_muted,
		"ambience_muted": ambience_muted,
	}


func deserialize_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	master_volume = clampf(float(data.get("master_volume", 0.85)), 0.0, 1.0)
	bgm_muted = bool(data.get("bgm_muted", false))
	ambience_muted = bool(data.get("ambience_muted", false))
	_apply_mix_to_players()

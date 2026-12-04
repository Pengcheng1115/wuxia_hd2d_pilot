extends RefCounted
class_name WuxiaFactionSystem

## 《青溪寒刃》第一章（M7）七方江湖势力声望与因果演进引擎
## - 严格对应《剧本总纲》七大实体势力：青崖剑派、九幽盐帮、血衣楼、提刑司、徽州程氏盐号、药王幽谷、墨影机巧坊
## - 纯数据 RefCounted（零 Node / 零场景耦合），支持按事件键幂等同步旗标、历史记录与 JSON v2 无损存读档

const REP_MIN: int = -100
const REP_MAX: int = 100
const MAX_HISTORY_ENTRIES: int = 48

const FACTION_ORDER: Array[String] = [
	"qingya",
	"jiuyou",
	"xueyilou",
	"tixingsi",
	"chengshi",
	"yaowang",
	"moying",
]

const FACTION_DEFS: Dictionary = {
	"qingya": {
		"id": "qingya",
		"name": "青崖剑派 · 江南正道盟",
		"short_name": "青崖剑派",
		"leader": "谢孤舟（掌门）",
		"hub": "翠微竹海 · 断剑庄",
		"color_hex": "#5EA6B8",
		"init_rep": 5,
		"desc": "江南名门正派之首，执掌武林盟约与盐道护卫，门中清流与老派各怀算盘，暗与寒鸦旧案纠葛极深。",
	},
	"jiuyou": {
		"id": "jiuyou",
		"name": "九幽盐帮",
		"short_name": "九幽盐帮",
		"leader": "雷千帆 / 鬼手陈",
		"hub": "黑水鬼市 · 沉船寨",
		"color_hex": "#C97848",
		"init_rep": -10,
		"desc": "盘踞沧州运河的私盐巨帮，收容流民并把持黑市水路，在青溪渡与烟雨画舫渡广布刀手暗哨。",
	},
	"xueyilou": {
		"id": "xueyilou",
		"name": "血衣楼",
		"short_name": "血衣楼",
		"leader": "无面姑（楼主）",
		"hub": "各地暗桩 · 听雨杀手楼",
		"color_hex": "#B83B3B",
		"init_rep": -5,
		"desc": "拿钱买命、买卖绝密情报的暗杀宗门，以卖身生死契役使死士刺客，近来借听月画舫设局截杀。",
	},
	"tixingsi": {
		"id": "tixingsi",
		"name": "提刑司 · 锦衣暗卫",
		"short_name": "提刑司",
		"leader": "严九龄 / 萧临川",
		"hub": "金陵暗坊 · 提刑司大狱",
		"color_hex": "#8A6EB5",
		"init_rep": -5,
		"desc": "朝廷直属刑狱暗卫，内部暗分为替权贵洗账灭口的严九龄一系与奉密旨查腐的清流千户萧临川一系。",
	},
	"chengshi": {
		"id": "chengshi",
		"name": "徽州程氏盐号",
		"short_name": "程氏盐号",
		"leader": "程万金 / 沈仲平",
		"hub": "徽州商都 · 聚银庄",
		"color_hex": "#D4AF5A",
		"init_rep": 0,
		"desc": "富甲东南的徽州盐商巨贾，借盐引暗票与无影当行洗白三百万两寒鸦官银，手眼通达朝野。",
	},
	"yaowang": {
		"id": "yaowang",
		"name": "药王幽谷",
		"short_name": "药王幽谷",
		"leader": "百草翁（谷主）",
		"hub": "药王幽谷 · 瘴林石窟",
		"color_hex": "#5CA874",
		"init_rep": 0,
		"desc": "隐世毒医宗门，苏半夏旧日师门；嘴上不问江湖是非，实则屡向权贵秘售「寒蝉散」等失传奇毒。",
	},
	"moying": {
		"id": "moying",
		"name": "墨影机巧坊 · 天狼马帮",
		"short_name": "墨影机巧",
		"leader": "公输晏 / 红拂沙",
		"hub": "秦岭机关古道 · 风陵黄沙驿",
		"color_hex": "#6E9C8E",
		"init_rep": 5,
		"desc": "执掌关外精铁水道、墨家水闸机括与银库阵钥的江湖奇匠联盟，重诺守信，最恨盐枭强占前朝机括。",
	},
}

## 序章 + 第一章全部因果事件表（支持旧/新旗标别名共用同一 event_key，保证绝对幂等不重复刷分！）
const CAUSAL_EVENTS: Array[Dictionary] = [
	{
		"key": "ev_wuguan_allied",
		"any_flags": ["wuguan_allied"],
		"reason": "助清风武馆馆主周镇山疗伤结盟",
		"deltas": {"qingya": 15, "jiuyou": -10},
	},
	{
		"key": "ev_win_bridge",
		"any_flags": ["enc_win_bridge", "bridge_battle_won"],
		"reason": "青溪石拱桥击溃黑面曹盐帮伏兵",
		"deltas": {"jiuyou": -15},
	},
	{
		"key": "ev_win_cellar",
		"any_flags": ["enc_win_cellar", "cellar_battle_won"],
		"reason": "肃清青溪药铺地下私盐暗窖",
		"deltas": {"jiuyou": -15},
	},
	{
		"key": "ev_win_inn_2f",
		"any_flags": ["enc_win_inn_2f", "inn_battle_won"],
		"reason": "醉月客栈二楼掀桌击溃钱算盘与暗卫",
		"deltas": {"jiuyou": -15, "tixingsi": -10},
	},
	{
		"key": "ev_cellar_ledger",
		"any_flags": ["clue_cellar_ledger"],
		"reason": "查获地下盐窖徽州程氏洗银密账",
		"deltas": {"chengshi": -15},
	},
	{
		"key": "ev_salt_permit",
		"any_flags": ["got_salt_permit"],
		"reason": "截获《徽州盐引密契》断其暗线",
		"deltas": {"chengshi": -10, "jiuyou": -5},
	},
	{
		"key": "ev_smithy_spy",
		"any_flags": ["clue_smithy_spy"],
		"reason": "铁坊追查墨家冷锻寒鸦铁印与连弩线索",
		"deltas": {"moying": 10},
	},
	{
		"key": "ev_corpse_poison",
		"any_flags": ["corpse_poison_found", "clue_poison_found"],
		"reason": "剖验青溪夜尸揭露药王谷奇毒「寒蝉散」",
		"deltas": {"yaowang": -5},
	},
	{
		"key": "ev_dead_master_zhou",
		"any_flags": ["npc_dead_master_zhou"],
		"reason": "清风武馆馆主周镇山死于青溪风波",
		"deltas": {"qingya": -20},
	},
	{
		"key": "ev_ch1_liu_allied",
		"any_flags": ["ch1_liu_allied"],
		"reason": "识破花魁柳如烟苦衷并结成画舫内应",
		"deltas": {"xueyilou": -10, "qingya": 5},
	},
	{
		"key": "ev_ch1_contract_burned",
		"any_flags": ["ch1_contract_burned"],
		"reason": "当众焚毁血衣楼卖身生死契",
		"deltas": {"xueyilou": -25, "qingya": 10},
	},
	{
		"key": "ev_ch1_pawn_deal",
		"any_flags": ["ch1_pawn_deal"],
		"reason": "与无影当行胡半仙就程氏黑票私下分赃",
		"deltas": {"chengshi": 20, "qingya": -15},
	},
	{
		"key": "ev_ch1_pawn_exposed",
		"any_flags": ["ch1_pawn_exposed"],
		"reason": "曝光并捣毁无影当行徽州程氏洗银黑票",
		"deltas": {"chengshi": -25, "qingya": 15, "tixingsi": 10},
	},
	{
		"key": "ev_ch1_watergate_flooded",
		"any_flags": ["ch1_watergate_flooded"],
		"reason": "重启前朝墨家九渡总闸泄洪破敌",
		"deltas": {"moying": 20, "jiuyou": -15},
	},
	{
		"key": "ev_win_yanyu_boat",
		"any_flags": ["enc_win_yanyu_boat", "yanyu_boat_battle_won"],
		"reason": "听月花魁大画舫击溃血刃厉七暗桩",
		"deltas": {"xueyilou": -25},
	},
	{
		"key": "ev_win_yanyu_watergate",
		"any_flags": ["enc_win_yanyu_watergate", "yanyu_watergate_battle_won"],
		"reason": "强攻九渡总闸房击溃严铁衣与盐帮铁卫",
		"deltas": {"tixingsi": -20, "jiuyou": -15},
	},
	{
		"key": "ev_yinjiuniang_recruited",
		"any_flags": ["yinjiuniang_recruited"],
		"reason": "策反血衣楼叛出暗影刺客殷九娘入队",
		"deltas": {"xueyilou": -15},
	},
	{
		"key": "ev_ch1_yan_truce",
		"any_flags": ["ch1_yan_truce"],
		"reason": "与提刑司暗探严铁衣达成水闸放行密约",
		"deltas": {"tixingsi": 15, "qingya": -10},
	},
	{
		"key": "ev_ch1_duanmai_found",
		"any_flags": ["ch1_duanmai_found"],
		"reason": "自画舫密匣夺得《断脉图谱·初卷残拓》",
		"deltas": {"moying": 10, "xueyilou": -10},
	},
	{
		"key": "ev_dead_hu_banxian",
		"any_flags": ["npc_dead_hu_banxian"],
		"reason": "无影当行暗桩掌柜胡半仙伏诛",
		"deltas": {"chengshi": -15},
	},
	{
		"key": "ev_dead_liu_ruyan",
		"any_flags": ["npc_dead_liu_ruyan"],
		"reason": "听月画舫花魁柳如烟命丧乱战",
		"deltas": {"qingya": -10, "xueyilou": -5},
	},
]

var _reps: Dictionary = {}
var _recent_events: Dictionary = {}
var _applied_events: Dictionary = {}
var _history_log: Array[Dictionary] = []


func _init() -> void:
	reset()


func reset() -> void:
	_reps.clear()
	_recent_events.clear()
	_applied_events.clear()
	_history_log.clear()
	for fid: String in FACTION_ORDER:
		var def: Dictionary = FACTION_DEFS[fid] as Dictionary
		_reps[fid] = int(def.get("init_rep", 0))
		_recent_events[fid] = "江湖初逢，尚无恩怨记录。"


static func get_standing_cn(rep: int) -> String:
	if rep <= -50:
		return "死敌"
	if rep <= -20:
		return "敌视"
	if rep <= -5:
		return "戒备"
	if rep < 15:
		return "中立"
	if rep < 45:
		return "友善"
	return "结盟"


static func get_standing_color_hex(rep: int) -> String:
	if rep <= -50:
		return "#D93829"
	if rep <= -20:
		return "#E06A4B"
	if rep <= -5:
		return "#D9A35F"
	if rep < 15:
		return "#B8C0BC"
	if rep < 45:
		return "#59C99B"
	return "#F2D272"


func get_rep(fid: String) -> int:
	if not _reps.has(fid):
		return 0
	return int(_reps[fid])


func get_faction(fid: String) -> Dictionary:
	if not FACTION_DEFS.has(fid):
		return {}
	var def: Dictionary = FACTION_DEFS[fid] as Dictionary
	var rep_v: int = int(_reps.get(fid, int(def.get("init_rep", 0))))
	return {
		"id": fid,
		"name": String(def["name"]),
		"short_name": String(def.get("short_name", def["name"])),
		"leader": String(def["leader"]),
		"hub": String(def["hub"]),
		"color_hex": String(def["color_hex"]),
		"rep": rep_v,
		"standing_cn": get_standing_cn(rep_v),
		"standing_color_hex": get_standing_color_hex(rep_v),
		"desc": String(def["desc"]),
		"recent_event": String(_recent_events.get(fid, "江湖初逢，尚无恩怨记录。")),
	}


func get_all_factions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for fid: String in FACTION_ORDER:
		out.append(get_faction(fid))
	return out


func modify_rep(fid: String, delta: int, reason: String) -> Dictionary:
	if not FACTION_DEFS.has(fid):
		return {"ok": false, "faction_id": fid, "msg": "未知势力：%s" % fid}
	var prev_rep: int = int(_reps.get(fid, 0))
	var new_rep: int = clampi(prev_rep + delta, REP_MIN, REP_MAX)
	var prev_st: String = get_standing_cn(prev_rep)
	var new_st: String = get_standing_cn(new_rep)
	_reps[fid] = new_rep

	var def: Dictionary = FACTION_DEFS[fid] as Dictionary
	var fname: String = String(def["name"])
	var fshort: String = String(def.get("short_name", fname))
	var sign_s: String = "+%d" % delta if delta >= 0 else "%d" % delta
	var clean_reason: String = reason.strip_edges()
	if clean_reason.is_empty():
		clean_reason = "江湖因果变动"

	var ev_line: String = "%s（%s，现 %d·%s）" % [clean_reason, sign_s, new_rep, new_st]
	_recent_events[fid] = ev_line

	var msg: String = "【势力声望】%s %s（%s，%d）— %s" % [fshort, sign_s, new_st, new_rep, clean_reason]
	if new_st != prev_st:
		msg = "【势力转向】%s %s（%s → %s，%d）— %s" % [fshort, sign_s, prev_st, new_st, new_rep, clean_reason]

	var entry: Dictionary = {
		"ok": true,
		"faction_id": fid,
		"faction_name": fname,
		"short_name": fshort,
		"delta": delta,
		"prev_rep": prev_rep,
		"new_rep": new_rep,
		"prev_standing": prev_st,
		"new_standing": new_st,
		"standing_cn": new_st,
		"reason": clean_reason,
		"msg": msg,
	}
	_history_log.push_front(entry.duplicate(true))
	if _history_log.size() > MAX_HISTORY_ENTRIES:
		_history_log.resize(MAX_HISTORY_ENTRIES)
	return entry


static func _flag_true(flags: Dictionary, key: String) -> bool:
	if not flags.has(key):
		return false
	var fv: Variant = flags[key]
	if fv is bool:
		return bool(fv)
	if fv is int:
		return int(fv) != 0
	if fv is float:
		return float(fv) != 0.0
	if fv is String:
		return not String(fv).is_empty()
	return false


func sync_from_flags(flags: Dictionary, silent: bool = false) -> Array[Dictionary]:
	var changes: Array[Dictionary] = []
	if flags.is_empty():
		return changes
	for ev_v in CAUSAL_EVENTS:
		var ev: Dictionary = ev_v as Dictionary
		var ev_key: String = String(ev["key"])
		if _flag_true(_applied_events, ev_key):
			continue
		var triggered: bool = false
		for flg_v in (ev.get("any_flags", []) as Array):
			if _flag_true(flags, String(flg_v)):
				triggered = true
				break
		if not triggered:
			continue
		_applied_events[ev_key] = true
		var reason: String = String(ev.get("reason", ""))
		var deltas: Dictionary = ev.get("deltas", {}) as Dictionary
		for fid_k in deltas.keys():
			var fid: String = String(fid_k)
			var dv: int = int(deltas[fid_k])
			if dv == 0:
				continue
			var res: Dictionary = modify_rep(fid, dv, reason)
			if bool(res.get("ok", false)) and not silent:
				changes.append(res)
	return changes


func get_history_log() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in _history_log:
		out.append(item.duplicate(true))
	return out


func serialize_state() -> Dictionary:
	var reps_out: Dictionary = {}
	var rec_out: Dictionary = {}
	for fid: String in FACTION_ORDER:
		reps_out[fid] = int(_reps.get(fid, 0))
		rec_out[fid] = String(_recent_events.get(fid, ""))
	var app_out: Dictionary = {}
	for k in _applied_events.keys():
		if _flag_true(_applied_events, String(k)):
			app_out[String(k)] = true
	var hist_out: Array = []
	for h: Dictionary in _history_log:
		hist_out.append(h.duplicate(true))
	return {
		"reps": reps_out,
		"recent_events": rec_out,
		"applied_events": app_out,
		"history_log": hist_out,
	}


func deserialize_state(data: Dictionary) -> void:
	reset()
	if data.is_empty():
		return
	var reps_in = data.get("reps", {})
	if reps_in is Dictionary:
		for fid: String in FACTION_ORDER:
			if (reps_in as Dictionary).has(fid):
				_reps[fid] = clampi(int((reps_in as Dictionary)[fid]), REP_MIN, REP_MAX)
	var rec_in = data.get("recent_events", {})
	if rec_in is Dictionary:
		for fid: String in FACTION_ORDER:
			if (rec_in as Dictionary).has(fid):
				_recent_events[fid] = String((rec_in as Dictionary)[fid])
	var app_in = data.get("applied_events", {})
	if app_in is Dictionary:
		for k in (app_in as Dictionary).keys():
			if _flag_true(app_in as Dictionary, String(k)):
				_applied_events[String(k)] = true
	var hist_in = data.get("history_log", [])
	if hist_in is Array:
		_history_log.clear()
		for h_v in (hist_in as Array):
			if h_v is Dictionary:
				_history_log.append((h_v as Dictionary).duplicate(true))
				if _history_log.size() >= MAX_HISTORY_ENTRIES:
					break

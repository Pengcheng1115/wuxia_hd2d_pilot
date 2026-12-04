extends RefCounted
class_name WuxiaQuestLog

## 《青溪寒刃》M6 动态任务日志与卷宗引擎
## - 1 条序章主线 + 4 条网状支线，全面实时联动对话 Flag、行囊物证、箱匣状态、战斗胜负与花三爷入队/替补编队
## - 纯数据与逻辑层（零 3D Mesh / 零场景节点耦合），支持重复无损 sync_state 与物品失去后的动态状态回落

const KIND_MAIN: String = "main"
const KIND_SIDE: String = "side"

const STATUS_ACTIVE: String = "active"
const STATUS_COMPLETED: String = "completed"
const PROLOGUE_QUEST_IDS: Array[String] = [
	"mq_qingxi_corpse",
	"sq_huasanye_ally",
	"sq_salt_cellar",
	"sq_wuguan_aid",
	"sq_town_whispers",
]

var quests: Dictionary = {}
var quest_order: Array[String] = []
var tracked_quest_id: String = "mq_qingxi_corpse"
var recent_updates: Array[Dictionary] = []
var _recorded_notes: Dictionary = {}
var _initialized: bool = false
var _ch1_unlocked: bool = false


func _init() -> void:
	reset()


func reset() -> void:
	quests.clear()
	quest_order.clear()
	recent_updates.clear()
	_recorded_notes.clear()
	tracked_quest_id = "mq_qingxi_corpse"
	_initialized = false
	_ch1_unlocked = false
	_define_prologue_quests()


func _define_prologue_quests() -> void:
	_register_quest({
		"id": "mq_qingxi_corpse",
		"kind": KIND_MAIN,
		"title": "青溪夜尸 · 盐引迷踪",
		"chapter": "第一幕 · 青溪渡",
		"summary": "单孔石拱桥下浮起紧攥沈家焦黑旧镖牌的无名湿尸。盐帮、提刑司暗卫与徽州盐商三方潜伏小镇，须查明毒源、夺取盐引密契或肃清桥头盐帮，携铁证乘乌篷船北入沧州。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "浮尸惊渡",
		"hud_hint": "查验河畔无名浮尸，或前往拱桥与黑面曹交涉",
		"related_items": ["clue_shen_token", "clue_salt_permit", "clue_salt_ledger", "clue_spy_edict", "clue_qian_will_ledger", "clue_cao_blood_letter", "clue_boatman_log"],
		"objectives": [
			{"id": "mq_obj_corpse", "text": "查验河畔无名浮尸，查清致命毒源或桥上敌情", "done": false, "optional": false, "source_hint": "河畔浮尸对话 / 见识与内察代检"},
			{"id": "mq_obj_route", "text": "探明青溪破局门路（客栈打探 / 药铺取药 / 结交花三爷 / 武馆结盟 / 遗书账册）", "done": false, "optional": false, "source_hint": "客栈 / 药铺 / 花三爷 / 武馆 / 遗书账本任一破局支路"},
			{"id": "mq_obj_climax", "text": "夺得《徽州盐引密契》（智取或客栈二楼掀桌），或击溃桥头/盐窖盐帮", "done": false, "optional": false, "source_hint": "客栈二楼摊牌与遭遇战 / 拱桥决战 / 盐窖伏击战"},
			{"id": "mq_obj_depart", "text": "备齐铁证并向老船夫交代起篙（或凭《水路遗册》自行解缆入沧州）", "done": false, "optional": false, "source_hint": "南岸码头老船夫 / 遗册独狼自驾乌篷船"},
		],
		"entries": [
			"青溪渡单孔石拱桥下漂来一具紧攥沈家旧镖牌的无名湿尸，桥头已被九幽盐帮头目黑面曹封锁。",
		],
	})

	_register_quest({
		"id": "sq_huasanye_ally",
		"kind": KIND_SIDE,
		"title": "窗角折扇 · 结交花三爷",
		"chapter": "同伴招揽",
		"summary": "醉月客栈一楼窗角坐着一名摇玄铁折扇的灰道奇人「花三爷」，通晓江南暗锁与盐帮内情。若能将其邀入青溪小队，全队【巧手】【机变】与暗器战力将骤增。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "客栈寻侠",
		"hud_hint": "步入醉月客栈一楼窗角，寻访神秘客花三爷",
		"related_items": ["tool_lockpick", "clue_hua_notebook"],
		"objectives": [
			{"id": "sq_hua_find", "text": "探听或在醉月客栈一楼窗角结识「花三爷」（或其遗留密录）", "done": false, "optional": false, "source_hint": "醉月客栈一楼窗角 / 孙掌柜线索 / 遗留密录"},
			{"id": "sq_hua_recruit", "text": "以【机变 5】或 25 两碎银邀花三爷入伙，或研读其《江湖袖珍密录》独行破锁", "done": false, "optional": false, "source_hint": "花三爷招募 · 入队后按 [P] 调配编队 / 遗留密录"},
		],
		"entries": [
			"听说醉月客栈一楼窗角有位穿酱褐马甲的江湖百晓生正盯着二楼动静，或许能拉他入伙。",
		],
	})

	_register_quest({
		"id": "sq_salt_cellar",
		"kind": KIND_SIDE,
		"title": "水门暗渠 · 徽州洗银账",
		"chapter": "暗线追查",
		"summary": "传闻西街济世药铺底下藏着连通青溪水门的旧盐窖，九幽盐帮借此暗渡私盐并藏匿徽州程氏的洗银密账。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "暗渠传闻",
		"hud_hint": "向老船夫或河神古祠打听地下盐窖暗渠",
		"related_items": ["key_salt_cellar", "key_herb_cellar", "clue_salt_ledger", "clue_wharf_manifest", "clue_chen_notes", "clue_cao_blood_letter"],
		"objectives": [
			{"id": "sq_cel_lead", "text": "向老船夫/河神古祠打听暗渠，或凭《陈掌柜密记》《血染密函》锁定盐窖", "done": false, "optional": false, "source_hint": "老船夫 / 河神古祠 / 码头货单 / 遗书账本"},
			{"id": "sq_cel_key", "text": "备妥盐窖钥匙（铁钥/铜钥）、万能铁丝撬锁器，或击溃盐窖守卫疤面洪", "done": false, "optional": false, "source_hint": "黑面曹铁钥 / 陈掌柜铜钥 / 盐窖管事疤面洪"},
			{"id": "sq_cel_open", "text": "潜入或强闯药铺地下盐窖开启铁箍密箱，夺取程氏洗银密账", "done": false, "optional": false, "source_hint": "地下盐窖铁箱 / 地下盐窖遭遇战 / 密账残页"},
		],
		"entries": [
			"青溪渡上下游夜航吃水极深，若能顺藤摸瓜查清地下盐窖，必能挖出十五年前官银去向。",
		],
	})

	_register_quest({
		"id": "sq_wuguan_aid",
		"kind": KIND_SIDE,
		"title": "清风正气 · 疗伤结盟",
		"chapter": "势力助拳",
		"summary": "清风武馆馆主周镇山对盐帮横行积怨已久，却因练功岔气闭门不出。若能识破其暗伤并助其疏通经脉，可获武馆强援；倘若周馆主遇害，其绝笔书信亦留有盐帮布防破绽。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "登门拜会",
		"hud_hint": "步入清风武馆正堂拜会馆主周镇山",
		"related_items": ["clue_zhou_will"],
		"objectives": [
			{"id": "sq_wg_meet", "text": "助周镇山疗伤结盟，或在其身亡后寻获《周镇山绝笔书信》独行破局", "done": false, "optional": false, "source_hint": "清风武馆正堂 · 内察 6 代检 / 绝笔遗书"},
		],
		"entries": [
			"街对面清风武馆向来与九幽盐帮水火不容，或许能登门争取周镇山出手牵制。",
		],
	})

	_register_quest({
		"id": "sq_town_whispers",
		"kind": KIND_SIDE,
		"title": "青溪耳目 · 暗流拼图",
		"chapter": "江湖情报",
		"summary": "茶肆说书、铁坊淬火、提刑司密信与码头黑船货单，四处零散情报拼凑起来正指向沧州九渡背后的庞大阴谋（集齐任意 3 项即结案）。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "广布耳目",
		"hud_hint": "走访茶肆、铁坊或搜集码头货单与提刑司手谕 (0/3)",
		"related_items": ["clue_spy_edict", "clue_wharf_manifest", "clue_shen_token"],
		"objectives": [
			{"id": "sq_wh_tea", "text": "听雨茶肆听书印证「徽州程氏别院」夜间动静", "done": false, "optional": true, "source_hint": "听雨茶肆说书先生"},
			{"id": "sq_wh_smith", "text": "青溪铁坊向赵铁匠追查提刑司暗卫配弩线索", "done": false, "optional": true, "source_hint": "青溪铁坊赵铁匠"},
			{"id": "sq_wh_edict", "text": "持有物证《提刑司绝密手谕》（搜刮或窃取暗卫弩手）", "done": false, "optional": true, "source_hint": "行囊持有《提刑司绝密手谕》自动达成"},
			{"id": "sq_wh_manifest", "text": "持有物证《漕运黑船货单》（开启码头走私盐货箱）", "done": false, "optional": true, "source_hint": "行囊持有《漕运黑船货单》自动达成"},
		],
		"entries": [
			"青溪渡虽小，却汇集了盐商、暗卫与江湖耳目，多方打探必有所获。",
		],
	})


func _register_quest(q: Dictionary) -> void:
	var qid := String(q["id"])
	quests[qid] = q
	if not (qid in quest_order):
		quest_order.append(qid)


func is_chapter1_unlocked() -> bool:
	return _ch1_unlocked


func unlock_chapter1_quests(_silent: bool = false) -> bool:
	if _ch1_unlocked:
		return false
	_ch1_unlocked = true
	_define_chapter1_quests()
	var cur_q: Dictionary = quests.get(tracked_quest_id, {}) as Dictionary
	var is_prologue_uncompleted: bool = (tracked_quest_id in PROLOGUE_QUEST_IDS) and String(cur_q.get("status", STATUS_ACTIVE)) != STATUS_COMPLETED
	if tracked_quest_id.is_empty() or tracked_quest_id == "mq_qingxi_corpse" or is_prologue_uncompleted:
		tracked_quest_id = "mq_ch1_yanyu_plot"
	return true


func _define_chapter1_quests() -> void:
	_register_quest({
		"id": "mq_ch1_yanyu_plot",
		"kind": KIND_MAIN,
		"title": "烟雨画舫 · 血衣断脉",
		"chapter": "第一章 · 烟雨画舫渡",
		"summary": "顺运河东进烟雨画舫渡，红灯水街下血衣楼、徽州程氏与提刑司暗探三方交锋。须破除听月画舫暗桩、夺得《断脉图谱·初卷残拓》，并开启九渡总闸打通北上沧州航道。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "烟雨初泊",
		"hud_hint": "探查烟雨西水街、无影当行与听月花魁大画舫",
		"related_items": ["clue_blood_contract", "clue_duanmai_rubbing_1", "clue_liu_letter", "clue_liqi_token", "clue_yan_edict", "clue_mohist_sluice_map"],
		"objectives": [
			{"id": "ch1_mq_arrive", "text": "踏足烟雨画舫渡水街，探明听月画舫、无影当行与九渡总闸暗局", "done": false, "optional": false, "source_hint": "烟雨西水街 / 柳如烟 / 胡半仙 / 遗物线索"},
			{"id": "ch1_mq_boat", "text": "破除听月画舫血衣楼暗桩（击溃血刃厉七，或拾取其《执事铁令》独行结证）", "done": false, "optional": false, "source_hint": "听月画舫水上遭遇战 / 血刃厉七遗物袋"},
			{"id": "ch1_mq_rubbing", "text": "夺得《断脉图谱·初卷残拓》（开启二楼绣阁密匣、血刃厉七遗物或暗案检证）", "done": false, "optional": false, "source_hint": "听月画舫二楼绣阁密匣 / 血衣暗案独狼推进"},
			{"id": "ch1_mq_sluice", "text": "打通九渡总闸航道（墨家水闸泄洪、击溃严铁衣、达成密约或凭密札独行开闸）", "done": false, "optional": false, "source_hint": "九渡总闸墨家机关 / 严铁衣交涉或遭遇战 / 手动扳手"},
		],
		"entries": [
			"青溪渡以东即是运河水街「烟雨画舫渡」，听月花魁大画舫泊于运河波心，暗藏血衣楼执事与《断脉图谱》残拓。",
		],
	})

	_register_quest({
		"id": "sq_ch1_yinjiuniang",
		"kind": KIND_SIDE,
		"title": "血衣断契 · 收服殷九娘",
		"chapter": "同伴招揽",
		"summary": "血衣楼叛出暗影刺客「殷九娘」藏身烟雨西水街红灯连廊，其卖身生死契被押在无影当行暗格。若能焚契、威势/机变招揽或斩杀厉七收编，可邀其成为第五位同行侠客。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "雨廊寻影",
		"hud_hint": "于烟雨西水街红灯连廊寻访血衣楼叛出刺客殷九娘",
		"related_items": ["clue_blood_contract", "clue_yin_dagger_notes", "clue_liqi_token"],
		"objectives": [
			{"id": "ch1_yin_meet", "text": "结识殷九娘，或探明无影当行暗格内《血衣楼卖身生死契》下落", "done": false, "optional": false, "source_hint": "烟雨西水街殷九娘 / 无影当行暗格 / 遗留手记"},
			{"id": "ch1_yin_resolve", "text": "归还焚毁生死契、以【威势7/机变6】或斩杀厉七邀殷九娘入队（亡故则研读《影刃暗杀手记》）", "done": false, "optional": false, "source_hint": "殷九娘三路招募 · 按 [P] 调配 5 人编队 / 遗留手记"},
		],
		"entries": [
			"听闻烟雨西水街红灯连廊下立着一名叛出血衣楼的女刺客「殷九娘」，正暗中盯着听月画舫二楼动静。",
		],
	})

	_register_quest({
		"id": "sq_ch1_watergate_lock",
		"kind": KIND_SIDE,
		"title": "墨家铁闸 · 九渡泄洪",
		"chapter": "机关暗线",
		"summary": "九渡总闸房被提刑司暗探严铁衣与盐帮铁卫把守，锁死了运河航道。若能取得《墨家水闸机关图》或铜钥、破译齿序泄洪，可冲溃敌阵并赢得墨影机巧坊重诺。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "铁闸锁江",
		"hud_hint": "前往运河南岸九渡总闸房查探墨家齿轮机括与严铁衣布防",
		"related_items": ["clue_mohist_sluice_map", "key_watergate_sluice", "clue_yan_edict"],
		"objectives": [
			{"id": "ch1_wg_clue", "text": "取得《墨家九渡水闸机关图》/《水闸机括铜钥》，或以【见识6/巧手6】破译齿序", "done": false, "optional": false, "source_hint": "九渡闸房墨家铁柜 / 严铁衣随身铜钥 / 墨家机关交互"},
			{"id": "ch1_wg_open", "text": "启动九渡总闸泄洪破敌，或击溃/迫降严铁衣夺回水闸控制权", "done": false, "optional": false, "source_hint": "九渡总闸机关泄洪 / 水闸遭遇战 / 独狼手动扳手"},
		],
		"entries": [
			"南岸九渡总闸控扼沧州水路命脉，由前朝墨家精铁齿轮铸造，此刻却被严铁衣强行落闸封江。",
		],
	})

	_register_quest({
		"id": "sq_ch1_pawnshop_ledger",
		"kind": KIND_SIDE,
		"title": "无影黑票 · 程氏洗银",
		"chapter": "暗线追查",
		"summary": "西水街「无影当行」掌柜胡半仙暗中替徽州程氏倒腾洗银黑票，更替血衣楼压着画舫与刺客的卖身生死契。勒索分赃还是当众曝光，将直接牵动七方势力消长。",
		"status": STATUS_ACTIVE,
		"stage_idx": 0,
		"stage_title": "暗桩当行",
		"hud_hint": "步入西水街「无影当行」探查掌柜胡半仙与后堂暗格铁匣",
		"related_items": ["clue_cheng_pawn_ticket", "clue_blood_contract", "clue_hu_ledger", "key_pawnshop_vault"],
		"objectives": [
			{"id": "ch1_pawn_inspect", "text": "探明无影当行后堂暗格，夺取《徽州程氏黑银当票》或《胡半仙典当密账》", "done": false, "optional": false, "source_hint": "无影当行暗格铁匣 / 胡半仙密账遗物"},
			{"id": "ch1_pawn_verdict", "text": "对程氏洗银黑票做出决断（勒索分赃 / 曝光毁票 / 凭遗留密账独行结案）", "done": false, "optional": false, "source_hint": "胡半仙见识拆穿分岔 / 独狼夺账"},
		],
		"entries": [
			"西水街北侧的无影当行门面冷清，却常有徽州盐号与血衣楼暗桩深夜出入。",
		],
	})


func set_tracked_quest(quest_id: String) -> bool:
	if not quests.has(quest_id):
		return false
	tracked_quest_id = quest_id
	return true


func get_quest(quest_id: String) -> Dictionary:
	return quests.get(quest_id, {}) as Dictionary


func get_all_quests(filter_mode: String = "all") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for qid: String in quest_order:
		var q: Dictionary = quests[qid] as Dictionary
		var kind := String(q.get("kind", KIND_SIDE))
		var st := String(q.get("status", STATUS_ACTIVE))
		match filter_mode:
			"main":
				if kind != KIND_MAIN:
					continue
			"side":
				if kind != KIND_SIDE:
					continue
			"completed":
				if st != STATUS_COMPLETED:
					continue
			"active":
				if st != STATUS_ACTIVE:
					continue
		out.append(q)
	return out


func get_counts() -> Dictionary:
	var active_cnt := 0
	var done_cnt := 0
	for qid: String in quest_order:
		var q: Dictionary = quests[qid] as Dictionary
		if String(q.get("status", STATUS_ACTIVE)) == STATUS_COMPLETED:
			done_cnt += 1
		else:
			active_cnt += 1
	return {"active": active_cnt, "completed": done_cnt, "total": quest_order.size()}


func _has_item(items_db, item_id: String) -> bool:
	if items_db == null or not items_db.has_method("count_item"):
		return false
	return int(items_db.count_item(item_id)) > 0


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


func _append_note_once(qid: String, note_key: String, text: String) -> void:
	var full_key := "%s::%s" % [qid, note_key]
	if _recorded_notes.has(full_key):
		return
	_recorded_notes[full_key] = true
	var q: Dictionary = quests[qid] as Dictionary
	var entries: Array = q["entries"] as Array
	entries.append(text)


func _remove_note_if_present(qid: String, note_key: String, text: String) -> void:
	var full_key := "%s::%s" % [qid, note_key]
	if not _recorded_notes.has(full_key):
		return
	_recorded_notes.erase(full_key)
	var q: Dictionary = quests.get(qid, {}) as Dictionary
	var entries: Array = q.get("entries", []) as Array
	entries.erase(text)


func _is_unit_in_list(units: Array, uid: String) -> bool:
	for u in units:
		if u != null and is_instance_valid(u) and String(u.unit_id) == uid:
			return true
	return false


func _is_boss_cao_defeated(enemies: Array) -> bool:
	for e in enemies:
		if e != null and is_instance_valid(e) and String(e.unit_id) == "boss_cao":
			return not bool(e.alive)
	return false


func _is_container_opened_or_looted(containers: Array, cid: String) -> bool:
	for c_v in containers:
		if not (c_v is Dictionary):
			continue
		var c: Dictionary = c_v as Dictionary
		if String(c.get("id", "")) == cid:
			var locked: bool = bool(c.get("locked", false))
			var items_arr: Array = c.get("items", []) as Array
			return (not locked) or items_arr.is_empty()
	return false


func sync_state(flags: Dictionary, items_db, active_party: Array = [], reserve_party: Array = [], enemies: Array = [], containers: Array = []) -> Array[Dictionary]:
	var silent := not _initialized
	_initialized = true
	var changes: Array[Dictionary] = []

	var has_poison := _flag_true(flags, "clue_poison_found")
	var has_spy := _flag_true(flags, "clue_spy_found")
	var has_token_flag := _flag_true(flags, "token_taken")
	var has_wine_route := _flag_true(flags, "clue_wine_route")
	var has_sleep_herb := _flag_true(flags, "has_sleep_herb") or _has_item(items_db, "clue_sleep_herb")
	var has_upstairs_poisoned := _flag_true(flags, "upstairs_poisoned")
	var has_lockpick_flag := _flag_true(flags, "has_lockpick")
	var has_salt_permit := _flag_true(flags, "got_salt_permit") or _has_item(items_db, "clue_salt_permit")
	var has_salt_ledger := _has_item(items_db, "clue_salt_ledger")
	var has_spy_edict := _has_item(items_db, "clue_spy_edict")
	var has_wharf_manifest := _has_item(items_db, "clue_wharf_manifest")
	var has_key_salt := _has_item(items_db, "key_salt_cellar")
	var has_key_herb := _has_item(items_db, "key_herb_cellar")
	var has_lockpick_tool := _has_item(items_db, "tool_lockpick")
	var has_cao_letter := _has_item(items_db, "clue_cao_blood_letter")
	var has_qian_ledger := _has_item(items_db, "clue_qian_will_ledger")
	var has_inn_ledger := _has_item(items_db, "clue_innkeeper_ledger")
	var has_chen_notes := _has_item(items_db, "clue_chen_notes")
	var has_zhou_will := _has_item(items_db, "clue_zhou_will")
	var has_hua_notebook := _has_item(items_db, "clue_hua_notebook")
	var has_boatman_log := _has_item(items_db, "clue_boatman_log")

	var dead_cao := _flag_true(flags, "npc_dead_boss_cao") or _is_boss_cao_defeated(enemies)
	var dead_qian := _flag_true(flags, "npc_dead_qian_suanpan")
	var dead_sun := _flag_true(flags, "npc_dead_innkeeper_sun")
	var dead_chen := _flag_true(flags, "npc_dead_apothecary_chen")
	var dead_zhou := _flag_true(flags, "npc_dead_master_zhou")
	var dead_hua := _flag_true(flags, "npc_dead_huasanye")
	var dead_boatman := _flag_true(flags, "npc_dead_boatman_wu")

	var bridge_won := _flag_true(flags, "bridge_battle_won") or dead_cao
	var inn_battle_won := _flag_true(flags, "inn_battle_won")
	var cellar_battle_won := _flag_true(flags, "cellar_battle_won")
	var depart_viewed := _flag_true(flags, "depart_cg_viewed")
	var wuguan_allied := _flag_true(flags, "wuguan_allied")
	var hua_active := _is_unit_in_list(active_party, "huasanye")
	var hua_reserve := _is_unit_in_list(reserve_party, "huasanye")
	var hua_recruited := _flag_true(flags, "huasanye_recruited") or hua_active or hua_reserve
	var cellar_lead := _flag_true(flags, "clue_cellar_found") or _flag_true(flags, "clue_shrine_tunnel") or has_wharf_manifest or has_chen_notes or has_cao_letter or has_boatman_log or cellar_battle_won
	var cellar_opened := _flag_true(flags, "clue_cellar_ledger") or _is_container_opened_or_looted(containers, "cnt_cellar_secret_box") or has_salt_ledger
	var tea_clue := _flag_true(flags, "clue_cheng_manor")
	var smith_clue := _flag_true(flags, "clue_smithy_spy")

	# ── 1. 主线：青溪夜尸 · 盐引迷踪 ──
	var mq: Dictionary = quests["mq_qingxi_corpse"] as Dictionary
	var mq_prev_stage := int(mq["stage_idx"])
	var mq_prev_status := String(mq["status"])

	var mq_corpse_done: bool = has_poison or has_spy or has_token_flag or has_cao_letter or has_qian_ledger
	var mq_route_done: bool = has_wine_route or has_sleep_herb or has_upstairs_poisoned or has_lockpick_flag or hua_recruited or wuguan_allied or has_inn_ledger or has_chen_notes or has_hua_notebook or has_zhou_will or has_cao_letter
	var mq_climax_done: bool = has_salt_permit or bridge_won or inn_battle_won or cellar_battle_won or has_qian_ledger or (has_salt_ledger and has_spy_edict)
	var mq_depart_done: bool = mq_climax_done and (depart_viewed or ((has_salt_permit or has_qian_ledger) and (bridge_won or inn_battle_won or cellar_opened or cellar_battle_won))) and ((not dead_boatman) or has_boatman_log or depart_viewed)

	_set_objective_done(mq, "mq_obj_corpse", mq_corpse_done)
	_set_objective_done(mq, "mq_obj_route", mq_route_done)
	_set_objective_done(mq, "mq_obj_climax", mq_climax_done)
	_set_objective_done(mq, "mq_obj_depart", mq_depart_done)

	if has_poison:
		_append_note_once("mq_qingxi_corpse", "poison", "苏半夏验出死者中了十五年前奇毒「寒蝉散」，实为盐帮灭口同伙（黑面曹机变门槛已降）。")
	if has_spy:
		_append_note_once("mq_qingxi_corpse", "spy", "陆青霜听息识破桥东弩手乃金陵提刑司暗卫，已解锁拱桥与客栈离间选项。")
	if has_token_flag:
		_append_note_once("mq_qingxi_corpse", "token", "指缝焦黑旧镖牌唤起寒鸦谷火海旧忆，此案直指当年灭门元凶。")
	if has_wine_route:
		_append_note_once("mq_qingxi_corpse", "wine_route", "孙掌柜透风：二楼钱算盘专喝后厨陈年花雕，窗角花三爷亦在暗察二楼。")
	if dead_sun and not has_inn_ledger:
		_append_note_once("mq_qingxi_corpse", "dead_sun_warn", "【人去留痕】孙掌柜已陨，请查验其遗落行囊中的《醉月客栈暗房账簿》续查线索。")
	elif not dead_sun:
		_remove_note_if_present("mq_qingxi_corpse", "dead_sun_warn", "【人去留痕】孙掌柜已陨，请查验其遗落行囊中的《醉月客栈暗房账簿》续查线索。")
	if has_inn_ledger:
		_append_note_once("mq_qingxi_corpse", "inn_ledger", "【账簿循踪】自孙掌柜遗物《暗房账簿》获知二楼钱算盘饮后厨花雕与花三爷动向，查案脉络未断。")
	if dead_chen and not has_chen_notes:
		_append_note_once("mq_qingxi_corpse", "dead_chen_warn", "【人去留痕】陈老掌柜已陨，请查验其遗物中的《药房密记》与醉仙草续查线索。")
	elif not dead_chen:
		_remove_note_if_present("mq_qingxi_corpse", "dead_chen_warn", "【人去留痕】陈老掌柜已陨，请查验其遗物中的《药房密记》与醉仙草续查线索。")
	if has_chen_notes:
		_append_note_once("mq_qingxi_corpse", "chen_notes", "【密记循踪】自《陈掌柜药房密记》获知醉仙草下药法与屋后地下私盐暗窖入口。")
	if has_sleep_herb:
		_append_note_once("mq_qingxi_corpse", "sleep_herb", "已取得「醉仙草药包」，可在醉月客栈后厨烫酒中下药削弱二楼敌阵。")
	if has_upstairs_poisoned:
		_append_note_once("mq_qingxi_corpse", "upstairs_poisoned", "已在醉月客栈后厨烫酒混入醉仙草，二楼盐帮账房与暗卫陷入昏沉破势。")
	if inn_battle_won:
		_append_note_once("mq_qingxi_corpse", "inn_battle_won", "已在醉月客栈二楼东厢掀桌血战击溃钱算盘、护法与提刑司暗卫！")
	if cellar_battle_won:
		_append_note_once("mq_qingxi_corpse", "cellar_battle_won", "已在药铺地下盐窖击溃管事疤面洪与水门暗哨伏兵！")
	if dead_qian and not has_salt_permit and not has_qian_ledger:
		_append_note_once("mq_qingxi_corpse", "dead_qian_warn", "【人去留痕】钱算盘已伏诛，请搜刮其遗物袋夺取《徽州盐引密契》与《染血私账》！")
	elif not dead_qian:
		_remove_note_if_present("mq_qingxi_corpse", "dead_qian_warn", "【人去留痕】钱算盘已伏诛，请搜刮其遗物袋夺取《徽州盐引密契》与《染血私账》！")
	if has_qian_ledger:
		_append_note_once("mq_qingxi_corpse", "qian_ledger", "【私账坐实】自钱算盘遗物查获《染血私账》，强闯掀桌路线铁证完备。")
	if has_cao_letter:
		_append_note_once("mq_qingxi_corpse", "cao_letter", "【密函坐实】自黑面曹遗物查获《血染密函》，坐实地下盐窖与客栈东厢勾连。")
	if has_salt_permit:
		_append_note_once("mq_qingxi_corpse", "salt_permit", "已夺得《徽州盐引密契》，掌握徽州聚银庄与九幽盐帮暗账铁证。")
	if has_salt_ledger:
		_append_note_once("mq_qingxi_corpse", "salt_ledger", "行囊已收录《私盐密账残页》，记录程氏别院与提刑司密使抽成分红。")
	if bridge_won:
		_append_note_once("mq_qingxi_corpse", "bridge_won", "已在青溪石拱桥击溃黑面曹与提刑司暗卫伏兵，夺回青溪渡口主动权。")
	if dead_boatman and not has_boatman_log:
		_append_note_once("mq_qingxi_corpse", "dead_boatman_warn", "【渡口无人】青溪老船夫已陨，请寻回其遗落《水路遗册》，方能亲自解缆启航入沧州。")
	elif not dead_boatman:
		_remove_note_if_present("mq_qingxi_corpse", "dead_boatman_warn", "【渡口无人】青溪老船夫已陨，请寻回其遗落《水路遗册》，方能亲自解缆启航入沧州。")
	if has_boatman_log:
		_append_note_once("mq_qingxi_corpse", "boatman_log", "【遗册指津】已研读《青溪老船夫水路遗册》，可于南岸码头乌篷船自行解缆北入沧州九渡。")
	if mq_depart_done:
		_append_note_once("mq_qingxi_corpse", "depart_ready", "青溪渡风波既定，铁证在手，可随时乘乌篷船（或凭遗册自行撑篙）北上沧州九渡。")

	var mq_stage := 0
	var mq_stage_title := "浮尸惊渡"
	var mq_hint := "查验河畔无名浮尸，或前往拱桥与黑面曹交涉"
	if mq_depart_done:
		mq_stage = 4
		mq_stage_title = "青溪事了"
		mq_hint = "序章铁证已齐，按 [M] 启程沧州九渡或赴南岸乌篷船起篙"
	elif mq_climax_done:
		mq_stage = 3
		mq_stage_title = "铁证在手"
		if dead_boatman and not has_boatman_log:
			mq_hint = "搜寻老船夫遗落《水路遗册》，凭图自行解缆北渡"
		elif dead_boatman and has_boatman_log:
			mq_hint = "赴南岸码头乌篷船凭《水路遗册》自行解缆入沧州"
		else:
			mq_hint = "赴南岸码头找青溪老船夫交代起篙，或清剿药铺地下盐窖"
	elif mq_route_done:
		mq_stage = 2
		mq_stage_title = "山雨欲来"
		mq_hint = "登醉月客栈二楼智取/强夺盐引密契，或赴拱桥/地下盐窖迎战"
	elif mq_corpse_done:
		mq_stage = 1
		mq_stage_title = "暗潮初现"
		mq_hint = "步入醉月客栈、药铺或武馆探查破局门路"

	mq["stage_idx"] = mq_stage
	mq["stage_title"] = mq_stage_title
	mq["hud_hint"] = mq_hint
	mq["status"] = STATUS_COMPLETED if mq_depart_done else STATUS_ACTIVE
	_record_transition(changes, mq, mq_prev_stage, mq_prev_status, silent)

	# ── 2. 支线：窗角折扇 · 结交花三爷 ──
	var sq_h: Dictionary = quests["sq_huasanye_ally"] as Dictionary
	var sh_prev_stage := int(sq_h["stage_idx"])
	var sh_prev_status := String(sq_h["status"])
	var hua_found: bool = has_wine_route or has_inn_ledger or has_lockpick_flag or hua_recruited or dead_hua or has_hua_notebook
	_set_objective_done(sq_h, "sq_hua_find", hua_found)
	_set_objective_done(sq_h, "sq_hua_recruit", hua_recruited or has_hua_notebook)

	if has_lockpick_flag:
		_append_note_once("sq_huasanye_ally", "lockpick", "已掌握客栈二楼东厢暗扣机关并获得万能铁丝撬锁器。")
	var hostile_hua := _flag_true(flags, "npc_hostile_huasanye")
	if not hostile_hua or hua_recruited or dead_hua:
		_remove_note_if_present("sq_huasanye_ally", "hua_hostile_warn", "【反目成仇】花三爷已与你反目，常规招揽无望，须击败夺其《花三爷江湖袖珍密录》或平息风波。")
	if not dead_hua:
		_remove_note_if_present("sq_huasanye_ally", "hua_dead_warn", "【人去留痕】花三爷已死于客栈内，请查验其遗落行囊中的《花三爷江湖袖珍密录》以探明暗锁机关。")
	if hua_recruited:
		_append_note_once("sq_huasanye_ally", "recruited", "花三爷正式加入青溪小队（基础巧手 9 / 机变 8，佩初始奇物实机 13 / 13），按 [P] 调配 4 人/替补编队。")
		sq_h["stage_idx"] = 2
		sq_h["stage_title"] = "四侠成阵"
		sq_h["hud_hint"] = "花三爷已入伙（%s · 按 [P] 调整编队）" % ("当前出战中" if hua_active else "醉月客栈休整中")
		sq_h["status"] = STATUS_COMPLETED
	elif dead_hua and has_hua_notebook:
		_append_note_once("sq_huasanye_ally", "hua_will_done", "【遗录寻踪】花三爷已陨，已拾获其《花三爷江湖袖珍密录》与撬锁器，凭手记独行破锁探秘。")
		sq_h["stage_idx"] = 2
		sq_h["stage_title"] = "秘录遗踪"
		sq_h["hud_hint"] = "已凭《花三爷江湖袖珍密录》独行探明暗锁机关"
		sq_h["status"] = STATUS_COMPLETED
	elif dead_hua:
		_append_note_once("sq_huasanye_ally", "hua_dead_warn", "【人去留痕】花三爷已死于客栈内，请查验其遗落行囊中的《花三爷江湖袖珍密录》以探明暗锁机关。")
		sq_h["stage_idx"] = 1
		sq_h["stage_title"] = "遗录待拾"
		sq_h["hud_hint"] = "查验花三爷遗物袋中的《花三爷江湖袖珍密录》寻访机关暗记"
		sq_h["status"] = STATUS_ACTIVE
	elif hostile_hua:
		_append_note_once("sq_huasanye_ally", "hua_hostile_warn", "【反目成仇】花三爷已与你反目，常规招揽无望，须击败夺其《花三爷江湖袖珍密录》或平息风波。")
		sq_h["stage_idx"] = 1
		sq_h["stage_title"] = "反目成仇"
		sq_h["hud_hint"] = "花三爷已与你反目，须击败夺其密录或平息风波"
		sq_h["status"] = STATUS_ACTIVE
	elif hua_found:
		sq_h["stage_idx"] = 1
		sq_h["stage_title"] = "窗角密谈"
		sq_h["hud_hint"] = "于醉月客栈一楼窗角以机变或 25 两碎银邀花三爷入队"
		sq_h["status"] = STATUS_ACTIVE
	else:
		sq_h["stage_idx"] = 0
		sq_h["stage_title"] = "客栈寻侠"
		sq_h["hud_hint"] = "步入醉月客栈一楼窗角，寻访神秘客花三爷"
		sq_h["status"] = STATUS_ACTIVE
	_record_transition(changes, sq_h, sh_prev_stage, sh_prev_status, silent)

	# ── 3. 支线：水门暗渠 · 徽州洗银账 ──
	var sq_c: Dictionary = quests["sq_salt_cellar"] as Dictionary
	var sc_prev_stage := int(sq_c["stage_idx"])
	var sc_prev_status := String(sq_c["status"])
	var has_cellar_entry_tool: bool = has_key_salt or has_key_herb or (has_lockpick_flag and has_lockpick_tool) or cellar_battle_won or has_hua_notebook
	_set_objective_done(sq_c, "sq_cel_lead", cellar_lead)
	_set_objective_done(sq_c, "sq_cel_key", has_cellar_entry_tool)
	_set_objective_done(sq_c, "sq_cel_open", cellar_opened)

	if cellar_lead:
		_append_note_once("sq_salt_cellar", "lead", "已查明青溪药铺地下暗窖直通西码头水门，是盐帮走私与藏账秘道。")
	if has_key_salt:
		_append_note_once("sq_salt_cellar", "key_salt", "行囊已持有《黑面曹的盐窖铁钥》，可免撬锁直开地下私盐秘匣。")
	if has_key_herb:
		_append_note_once("sq_salt_cellar", "key_herb", "行囊已持有《药铺地窖铜钥》，可启开济世药铺后院地窖与药柜。")
	if cellar_battle_won:
		_append_note_once("sq_salt_cellar", "cellar_battle", "已在地下盐窖击溃管事疤面洪、毒师与水门暗哨伏兵，扫清查箱阻力。")
	if cellar_opened:
		_append_note_once("sq_salt_cellar", "opened", "已查获地下盐窖程氏暗账，实证十五年前寒鸦谷官银经由徽州程氏洗白。")
		sq_c["stage_idx"] = 3
		sq_c["stage_title"] = "洗银铁证"
		sq_c["hud_hint"] = "已查获徽州程氏洗银密账（可在行囊研读物证）"
		sq_c["status"] = STATUS_COMPLETED
	elif cellar_lead and has_cellar_entry_tool:
		sq_c["stage_idx"] = 2
		sq_c["stage_title"] = "潜入盐窖"
		sq_c["hud_hint"] = "深入药铺地下盐窖（迎战疤面洪或潜行绕后），开启程氏铁箍密箱"
		sq_c["status"] = STATUS_ACTIVE
	elif cellar_lead or has_cellar_entry_tool:
		sq_c["stage_idx"] = 1
		sq_c["stage_title"] = "顺藤摸瓜"
		sq_c["hud_hint"] = "备齐盐窖钥匙或打探水门暗渠后潜入药铺地窖"
		sq_c["status"] = STATUS_ACTIVE
	else:
		sq_c["stage_idx"] = 0
		sq_c["stage_title"] = "暗渠传闻"
		sq_c["hud_hint"] = "向老船夫或河神古祠打听地下盐窖暗渠"
		sq_c["status"] = STATUS_ACTIVE
	_record_transition(changes, sq_c, sc_prev_stage, sc_prev_status, silent)

	# ── 4. 支线：清风正气 · 疗伤结盟 ──
	var sq_w: Dictionary = quests["sq_wuguan_aid"] as Dictionary
	var sw_prev_stage := int(sq_w["stage_idx"])
	var sw_prev_status := String(sq_w["status"])
	_set_objective_done(sq_w, "sq_wg_meet", wuguan_allied or has_zhou_will)
	if not dead_zhou:
		_remove_note_if_present("sq_wuguan_aid", "zhou_dead_warn", "【人去留痕】馆主周镇山已陨，请查验其遗落行囊中的《绝笔书信》探明武馆暗情。")
	if wuguan_allied:
		_append_note_once("sq_wuguan_aid", "allied", "已助周镇山疏通经脉暗伤，清风武馆正式结盟承诺封锁客栈前街助拳。")
		sq_w["stage_idx"] = 1
		sq_w["stage_title"] = "武馆盟成"
		sq_w["hud_hint"] = "清风武馆已结盟助拳"
		sq_w["status"] = STATUS_COMPLETED
	elif dead_zhou and has_zhou_will:
		_append_note_once("sq_wuguan_aid", "zhou_will_done", "【绝笔遗训】周镇山已陨，已寻获《周镇山绝笔书信》掌握客栈与盐窖布防破绽，独行破局。")
		sq_w["stage_idx"] = 1
		sq_w["stage_title"] = "绝笔遗训"
		sq_w["hud_hint"] = "已获《周镇山绝笔书信》（独行破局结案）"
		sq_w["status"] = STATUS_COMPLETED
	elif dead_zhou:
		_append_note_once("sq_wuguan_aid", "zhou_dead_warn", "【人去留痕】馆主周镇山已陨，请查验其遗落行囊中的《绝笔书信》探明武馆暗情。")
		sq_w["stage_idx"] = 0
		sq_w["stage_title"] = "绝笔待拾"
		sq_w["hud_hint"] = "查验周镇山遗物袋中的《绝笔书信》续查暗线"
		sq_w["status"] = STATUS_ACTIVE
	else:
		sq_w["stage_idx"] = 0
		sq_w["stage_title"] = "登门拜会"
		sq_w["hud_hint"] = "步入清风武馆正堂拜会馆主周镇山"
		sq_w["status"] = STATUS_ACTIVE
	_record_transition(changes, sq_w, sw_prev_stage, sw_prev_status, silent)

	# ── 5. 支线：青溪耳目 · 暗流拼图 ──
	var sq_t: Dictionary = quests["sq_town_whispers"] as Dictionary
	var st_prev_stage := int(sq_t["stage_idx"])
	var st_prev_status := String(sq_t["status"])
	_set_objective_done(sq_t, "sq_wh_tea", tea_clue)
	_set_objective_done(sq_t, "sq_wh_smith", smith_clue)
	_set_objective_done(sq_t, "sq_wh_edict", has_spy_edict)
	_set_objective_done(sq_t, "sq_wh_manifest", has_wharf_manifest)
	var whisper_cnt := (1 if tea_clue else 0) + (1 if smith_clue else 0) + (1 if has_spy_edict else 0) + (1 if has_wharf_manifest else 0)
	if tea_clue:
		_append_note_once("sq_town_whispers", "tea", "听雨茶肆印证北横街徽州程氏别院近日频增佩刀家丁。")
	if smith_clue:
		_append_note_once("sq_town_whispers", "smith", "青溪铁坊赵师傅证实提刑司暗卫曾来配过三把连弩箭匣并打听沈记旧镖局。")
	if has_spy_edict:
		_append_note_once("sq_town_whispers", "edict", "已截获《提刑司绝密手谕》，证实朝廷暗卫意图灭口沈倦与盐帮弃子。")
	if has_wharf_manifest:
		_append_note_once("sq_town_whispers", "manifest", "已截获《漕运黑船货单》，掌握今晚子时青溪水门出货暗号。")

	if whisper_cnt >= 3:
		sq_t["stage_idx"] = 3
		sq_t["stage_title"] = "脉络尽明"
		sq_t["hud_hint"] = "青溪暗流情报已拼齐（已得 %d/4）" % whisper_cnt
		sq_t["status"] = STATUS_COMPLETED
	else:
		sq_t["stage_idx"] = whisper_cnt
		sq_t["stage_title"] = "广布耳目（任集 3 项 · 已得 %d/4）" % whisper_cnt
		sq_t["hud_hint"] = "走访茶肆、铁坊或搜集货单/手谕（任集 3 项 · 已得 %d/4）" % whisper_cnt
		sq_t["status"] = STATUS_ACTIVE
	_record_transition(changes, sq_t, st_prev_stage, st_prev_status, silent)

	# ── 6. 第一章（烟雨画舫渡）动态解锁与 1 主线 + 3 支线同步 ──
	if _should_unlock_ch1(flags, items_db, active_party, reserve_party, containers):
		var newly_unlocked_ch1 := unlock_chapter1_quests(silent)
		_sync_chapter1_quests(flags, items_db, active_party, reserve_party, enemies, containers, changes, silent or newly_unlocked_ch1)
		if newly_unlocked_ch1 and not silent:
			changes.append({
				"quest_id": "mq_ch1_yanyu_plot",
				"title": "烟雨画舫 · 血衣断脉",
				"event": "updated",
				"stage_title": String((quests["mq_ch1_yanyu_plot"] as Dictionary).get("stage_title", "烟雨初泊")),
				"msg": "【新卷宗开启】第一章 · 烟雨画舫渡 4 项江湖卷宗已收录！",
			})

	for ch: Dictionary in changes:
		recent_updates.push_front(ch)
		if recent_updates.size() > 16:
			recent_updates.resize(16)

	return changes


func _should_unlock_ch1(flags: Dictionary, items_db, active_party: Array, reserve_party: Array, containers: Array) -> bool:
	if _ch1_unlocked:
		return true
	if _is_unit_in_list(active_party, "yinjiuniang") or _is_unit_in_list(reserve_party, "yinjiuniang"):
		return true
	for flg_k in flags.keys():
		var ks: String = String(flg_k)
		if not _flag_true(flags, ks):
			continue
		if (
			ks.begins_with("ch1_")
			or ks.begins_with("enc_win_yanyu_")
			or ks.begins_with("yanyu_")
			or ks.begins_with("yinjiuniang_")
			or ks in [
				"npc_dead_liu_ruyan", "npc_dead_hu_banxian",
				"npc_dead_liqi_assassin", "npc_dead_liqi_assassin_npc",
				"npc_dead_yan_tieyi", "npc_dead_yan_tieyi_npc",
				"npc_dead_yinjiuniang", "npc_dead_yinjiuniang_npc",
				"npc_hostile_yinjiuniang", "npc_hostile_yinjiuniang_npc",
			]
		):
			return true
	for ch1_it: String in [
		"clue_blood_contract", "clue_cheng_pawn_ticket", "clue_duanmai_rubbing_1",
		"clue_mohist_sluice_map", "clue_liu_letter", "clue_hu_ledger",
		"clue_liqi_token", "clue_yan_edict", "clue_yin_dagger_notes",
		"key_pawnshop_vault", "key_watergate_sluice",
	]:
		if _has_item(items_db, ch1_it):
			return true
	for ch1_cid: String in ["ch1_pawn_vault", "ch1_boat_2f_chest", "ch1_watergate_box"]:
		if _is_container_opened_or_looted(containers, ch1_cid):
			return true
	return false


func _is_enemy_defeated(enemies: Array, uid: String) -> bool:
	for e in enemies:
		if e != null and is_instance_valid(e) and String(e.unit_id) == uid:
			return not bool(e.alive)
	return false


func _sync_chapter1_quests(flags: Dictionary, items_db, active_party: Array, reserve_party: Array, enemies: Array, containers: Array, changes: Array[Dictionary], silent: bool) -> void:
	var has_blood_contract := _has_item(items_db, "clue_blood_contract")
	var has_pawn_ticket := _has_item(items_db, "clue_cheng_pawn_ticket")
	var has_duanmai := _has_item(items_db, "clue_duanmai_rubbing_1")
	var has_sluice_map := _has_item(items_db, "clue_mohist_sluice_map")
	var has_liu_letter := _has_item(items_db, "clue_liu_letter")
	var has_hu_ledger := _has_item(items_db, "clue_hu_ledger")
	var has_liqi_token := _has_item(items_db, "clue_liqi_token")
	var has_yan_edict := _has_item(items_db, "clue_yan_edict")
	var has_yin_notes := _has_item(items_db, "clue_yin_dagger_notes")
	var has_pawn_key := _has_item(items_db, "key_pawnshop_vault")
	var has_wg_key := _has_item(items_db, "key_watergate_sluice")

	var dead_liu := _flag_true(flags, "npc_dead_liu_ruyan")
	var dead_hu := _flag_true(flags, "npc_dead_hu_banxian")
	var dead_liqi := _flag_true(flags, "npc_dead_liqi_assassin") or _flag_true(flags, "npc_dead_liqi_assassin_npc") or _is_enemy_defeated(enemies, "liqi_assassin")
	var dead_yan := _flag_true(flags, "npc_dead_yan_tieyi") or _flag_true(flags, "npc_dead_yan_tieyi_npc") or _is_enemy_defeated(enemies, "yan_tieyi")
	var dead_yin := _flag_true(flags, "npc_dead_yinjiuniang_npc") or _flag_true(flags, "npc_dead_yinjiuniang")
	var hostile_yin := _flag_true(flags, "npc_hostile_yinjiuniang_npc") or _flag_true(flags, "npc_hostile_yinjiuniang")

	var ch1_arrived := _flag_true(flags, "ch1_yanyu_arrived") or _flag_true(flags, "ch1_unlocked")
	var ch1_liu_allied := _flag_true(flags, "ch1_liu_allied")
	var ch1_contract_burned := _flag_true(flags, "ch1_contract_burned")
	var ch1_boat_lead := _flag_true(flags, "ch1_boat_lead")
	var ch1_pawn_lead := _flag_true(flags, "ch1_pawn_lead")
	var ch1_pawn_deal := _flag_true(flags, "ch1_pawn_deal")
	var ch1_pawn_exposed := _flag_true(flags, "ch1_pawn_exposed")
	var ch1_watergate_flooded := _flag_true(flags, "ch1_watergate_flooded")
	var ch1_yan_truce := _flag_true(flags, "ch1_yan_truce")
	var ch1_duanmai_flag := _flag_true(flags, "ch1_duanmai_found")
	var ch1_boat_won := _flag_true(flags, "enc_win_yanyu_boat") or _flag_true(flags, "yanyu_boat_battle_won") or dead_liqi
	var ch1_watergate_won := _flag_true(flags, "enc_win_yanyu_watergate") or _flag_true(flags, "yanyu_watergate_battle_won") or dead_yan

	var yin_active := _is_unit_in_list(active_party, "yinjiuniang")
	var yin_reserve := _is_unit_in_list(reserve_party, "yinjiuniang")
	var yin_recruited := _flag_true(flags, "yinjiuniang_recruited") or yin_active or yin_reserve

	var pawn_vault_opened := _is_container_opened_or_looted(containers, "ch1_pawn_vault")
	var boat_chest_opened := _is_container_opened_or_looted(containers, "ch1_boat_2f_chest")

	# ── 第一章主线：烟雨画舫 · 血衣断脉 ──
	var mq1: Dictionary = quests["mq_ch1_yanyu_plot"] as Dictionary
	var m1_prev_stage := int(mq1["stage_idx"])
	var m1_prev_status := String(mq1["status"])

	var m1_arrive_done: bool = ch1_arrived or ch1_liu_allied or ch1_boat_lead or ch1_pawn_lead or has_blood_contract or has_liu_letter or has_hu_ledger or ch1_boat_won or ch1_watergate_won
	var m1_boat_done: bool = ch1_boat_won or has_liqi_token
	var m1_rubbing_done: bool = has_duanmai or ch1_duanmai_flag or (boat_chest_opened and ch1_boat_won)
	var m1_sluice_done: bool = ch1_watergate_flooded or ch1_watergate_won or ch1_yan_truce or (dead_yan and has_yan_edict)
	var m1_all_done: bool = m1_boat_done and m1_rubbing_done and m1_sluice_done

	_set_objective_done(mq1, "ch1_mq_arrive", m1_arrive_done)
	_set_objective_done(mq1, "ch1_mq_boat", m1_boat_done)
	_set_objective_done(mq1, "ch1_mq_rubbing", m1_rubbing_done)
	_set_objective_done(mq1, "ch1_mq_sluice", m1_sluice_done)

	if ch1_liu_allied:
		_append_note_once("mq_ch1_yanyu_plot", "liu_allied", "已识破花魁柳如烟苦衷，约定上听月画舫二楼离间血刃厉七。")
	if dead_liu and not has_liu_letter:
		_append_note_once("mq_ch1_yanyu_plot", "dead_liu_warn", "【人去留痕】花魁柳如烟已亡，请查验其遗物袋中的《柳如烟血泪密笺》续查画舫暗线。")
	elif not dead_liu:
		_remove_note_if_present("mq_ch1_yanyu_plot", "dead_liu_warn", "【人去留痕】花魁柳如烟已亡，请查验其遗物袋中的《柳如烟血泪密笺》续查画舫暗线。")
	if has_liu_letter:
		_append_note_once("mq_ch1_yanyu_plot", "liu_letter", "【密笺循踪】自《柳如烟血泪密笺》获知血衣楼与盐帮在画舫二楼交易残拓的内情。")
	if ch1_contract_burned:
		_append_note_once("mq_ch1_yanyu_plot", "contract_burned", "已当众焚毁《血衣楼卖身生死契》，血衣楼震怒而画舫暗桩军心动摇。")
	if ch1_boat_won:
		_append_note_once("mq_ch1_yanyu_plot", "boat_won", "已在听月画舫击溃血刃厉七与血衣楼伏兵，夺下运河中心船楼。")
	if has_liqi_token:
		_append_note_once("mq_ch1_yanyu_plot", "liqi_token", "【铁令坐实】已收缴《血刃厉七执事铁令》，坐实血衣楼受雇劫银灭口。")
	if has_duanmai or ch1_duanmai_flag:
		_append_note_once("mq_ch1_yanyu_plot", "duanmai", "已夺得《断脉图谱·初卷残拓》，残页暗藏墨家八门银库机括密文。")
	if ch1_watergate_flooded:
		_append_note_once("mq_ch1_yanyu_plot", "flooded", "已启动前朝墨家九渡总闸泄洪，冲溃闸房布防并打通北上沧州航道。")
	if ch1_watergate_won:
		_append_note_once("mq_ch1_yanyu_plot", "wg_won", "已在九渡总闸房击溃严铁衣与盐帮铁卫，掌控运河南闸。")
	if ch1_yan_truce:
		_append_note_once("mq_ch1_yanyu_plot", "yan_truce", "已与严铁衣达成水闸放行密约，运河航道暗中敞开。")
	if dead_yan and not has_yan_edict and not ch1_watergate_flooded:
		_append_note_once("mq_ch1_yanyu_plot", "dead_yan_warn", "【人去留痕】严铁衣已伏诛，请拾取其《严铁衣提刑密札》或亲自拉动总闸泄洪扳手开道。")
	elif not dead_yan:
		_remove_note_if_present("mq_ch1_yanyu_plot", "dead_yan_warn", "【人去留痕】严铁衣已伏诛，请拾取其《严铁衣提刑密札》或亲自拉动总闸泄洪扳手开道。")

	var m1_stage := 0
	var m1_stage_title := "烟雨初泊"
	var m1_hint := "探查烟雨西水街、无影当行与听月花魁大画舫"
	if m1_all_done:
		m1_stage = 4
		m1_stage_title = "九渡通航"
		m1_hint = "血衣暗桩已破、断脉残拓在手且九渡水闸通航，烟雨画舫渡主线完结"
	elif m1_boat_done and m1_rubbing_done:
		m1_stage = 3
		m1_stage_title = "断脉在手"
		m1_hint = "前往南岸九渡总闸房，泄洪破阵或解决严铁衣打通运河航道"
	elif m1_boat_done or m1_rubbing_done:
		m1_stage = 2
		m1_stage_title = "血刃破局"
		m1_hint = "确保取得二楼绣阁密匣《断脉图谱残拓》并赴九渡总闸开道"
	elif m1_arrive_done:
		m1_stage = 1
		m1_stage_title = "暗潮入舫"
		m1_hint = "登听月花魁大画舫会柳如烟与血刃厉七，或先探无影当行暗格"

	mq1["stage_idx"] = m1_stage
	mq1["stage_title"] = m1_stage_title
	mq1["hud_hint"] = m1_hint
	mq1["status"] = STATUS_COMPLETED if m1_all_done else STATUS_ACTIVE
	_record_transition(changes, mq1, m1_prev_stage, m1_prev_status, silent)

	# ── 第一章支线 1：血衣断契 · 收服殷九娘 ──
	var sq_y: Dictionary = quests["sq_ch1_yinjiuniang"] as Dictionary
	var sy_prev_stage := int(sq_y["stage_idx"])
	var sy_prev_status := String(sq_y["status"])
	var yin_met: bool = ch1_pawn_lead or has_blood_contract or ch1_contract_burned or yin_recruited or dead_yin or has_yin_notes or ch1_boat_won
	_set_objective_done(sq_y, "ch1_yin_meet", yin_met)
	_set_objective_done(sq_y, "ch1_yin_resolve", yin_recruited or (dead_yin and has_yin_notes))

	if not hostile_yin or yin_recruited or dead_yin:
		_remove_note_if_present("sq_ch1_yinjiuniang", "yin_hostile_warn", "【反目警戒】殷九娘已与你拔刃反目，须击败夺其《殷九娘影刃暗杀手记》独行。")
	if not dead_yin:
		_remove_note_if_present("sq_ch1_yinjiuniang", "yin_dead_warn", "【人去留痕】殷九娘已陨，请查验其遗物袋中的《殷九娘影刃暗杀手记》补全暗杀线索。")
	if has_blood_contract:
		_append_note_once("sq_ch1_yinjiuniang", "got_contract", "已自无影当行暗格夺得《血衣楼卖身生死契》，可当面焚毁招揽殷九娘。")
	if yin_recruited:
		_append_note_once("sq_ch1_yinjiuniang", "recruited", "殷九娘正式加入小队（巧手 7 / 内察 7 · 影刃追魂），按 [P] 调配 5 人出战与醉月客栈替补。")
		sq_y["stage_idx"] = 2
		sq_y["stage_title"] = "影刃入伙"
		sq_y["hud_hint"] = "殷九娘已入队（%s · 按 [P] 调整 5 人编队）" % ("当前出战中" if yin_active else "醉月客栈休整中")
		sq_y["status"] = STATUS_COMPLETED
	elif dead_yin and has_yin_notes:
		_append_note_once("sq_ch1_yinjiuniang", "yin_will_done", "【遗记循踪】殷九娘已陨，已拾获《殷九娘影刃暗杀手记》，掌握血衣楼暗桩要害。")
		sq_y["stage_idx"] = 2
		sq_y["stage_title"] = "影刃遗记"
		sq_y["hud_hint"] = "已凭《殷九娘影刃暗杀手记》独行结案"
		sq_y["status"] = STATUS_COMPLETED
	elif dead_yin:
		_append_note_once("sq_ch1_yinjiuniang", "yin_dead_warn", "【人去留痕】殷九娘已陨，请查验其遗物袋中的《殷九娘影刃暗杀手记》补全暗杀线索。")
		sq_y["stage_idx"] = 1
		sq_y["stage_title"] = "遗记待拾"
		sq_y["hud_hint"] = "拾取殷九娘遗物袋中的《殷九娘影刃暗杀手记》"
		sq_y["status"] = STATUS_ACTIVE
	elif hostile_yin:
		_append_note_once("sq_ch1_yinjiuniang", "yin_hostile_warn", "【反目警戒】殷九娘已与你拔刃反目，须击败夺其《殷九娘影刃暗杀手记》独行。")
		sq_y["stage_idx"] = 1
		sq_y["stage_title"] = "反目警戒"
		sq_y["hud_hint"] = "殷九娘已与你反目，须击败夺其《影刃暗杀手记》或平息风波"
		sq_y["status"] = STATUS_ACTIVE
	elif yin_met:
		sq_y["stage_idx"] = 1
		sq_y["stage_title"] = "断契招揽"
		sq_y["hud_hint"] = "焚毁生死契、以【威势7/机变6】或斩杀血刃厉七后邀殷九娘入队"
		sq_y["status"] = STATUS_ACTIVE
	else:
		sq_y["stage_idx"] = 0
		sq_y["stage_title"] = "雨廊寻影"
		sq_y["hud_hint"] = "于烟雨西水街红灯连廊寻访血衣楼叛出刺客殷九娘"
		sq_y["status"] = STATUS_ACTIVE
	_record_transition(changes, sq_y, sy_prev_stage, sy_prev_status, silent)

	# ── 第一章支线 2：墨家铁闸 · 九渡泄洪 ──
	var sq_wg: Dictionary = quests["sq_ch1_watergate_lock"] as Dictionary
	var swg_prev_stage := int(sq_wg["stage_idx"])
	var swg_prev_status := String(sq_wg["status"])
	var wg_clue_ok: bool = has_sluice_map or has_wg_key or ch1_watergate_flooded or ch1_watergate_won or has_yan_edict
	var wg_open_ok: bool = ch1_watergate_flooded or ch1_watergate_won or ch1_yan_truce or (dead_yan and has_yan_edict)
	_set_objective_done(sq_wg, "ch1_wg_clue", wg_clue_ok)
	_set_objective_done(sq_wg, "ch1_wg_open", wg_open_ok)

	if has_sluice_map:
		_append_note_once("sq_ch1_watergate_lock", "sluice_map", "已取得《墨家九渡水闸机关图》，可直启总闸泄洪破敌。")
	if has_wg_key:
		_append_note_once("sq_ch1_watergate_lock", "wg_key", "已持有《九渡水闸机括铜钥》，可直接拧脱墨家铁闸主锁。")
	if wg_open_ok:
		if ch1_watergate_flooded:
			_append_note_once("sq_ch1_watergate_lock", "done_flood", "墨家九渡总闸轰然升起泄洪破敌，沧州北上水路全面贯通。")
			sq_wg["stage_title"] = "泄洪通江"
			sq_wg["hud_hint"] = "九渡总闸已泄洪开启，运河航道畅通无阻"
		elif ch1_yan_truce:
			_append_note_once("sq_ch1_watergate_lock", "done_truce", "已与严铁衣达成放行密约，顺利通过九渡水闸封锁。")
			sq_wg["stage_title"] = "密约放行"
			sq_wg["hud_hint"] = "已与严铁衣达成放行密约，航道畅通"
		else:
			_append_note_once("sq_ch1_watergate_lock", "done_force", "已击溃严铁衣与闸房守军，强行夺下九渡总闸控制权。")
			sq_wg["stage_title"] = "夺闸破封"
			sq_wg["hud_hint"] = "已击溃闸房守军夺下九渡总闸（可顺手拉动手动扳手泄洪）"
		sq_wg["stage_idx"] = 2
		sq_wg["status"] = STATUS_COMPLETED
	elif wg_clue_ok:
		sq_wg["stage_idx"] = 1
		sq_wg["stage_title"] = "机括已明"
		sq_wg["hud_hint"] = "操作九渡总闸墨家齿轮泄洪破敌，或直面严铁衣交涉开战"
		sq_wg["status"] = STATUS_ACTIVE
	else:
		sq_wg["stage_idx"] = 0
		sq_wg["stage_title"] = "铁闸锁江"
		sq_wg["hud_hint"] = "前往南岸九渡总闸房查探墨家铁柜、齿轮机括与严铁衣"
		sq_wg["status"] = STATUS_ACTIVE
	_record_transition(changes, sq_wg, swg_prev_stage, swg_prev_status, silent)

	# ── 第一章支线 3：无影黑票 · 程氏洗银 ──
	var sq_p: Dictionary = quests["sq_ch1_pawnshop_ledger"] as Dictionary
	var sp_prev_stage := int(sq_p["stage_idx"])
	var sp_prev_status := String(sq_p["status"])
	var pawn_inspected: bool = has_pawn_ticket or pawn_vault_opened or has_hu_ledger or ch1_pawn_lead or has_pawn_key
	var pawn_done: bool = ch1_pawn_deal or ch1_pawn_exposed or (dead_hu and has_hu_ledger) or (has_pawn_ticket and has_hu_ledger)
	_set_objective_done(sq_p, "ch1_pawn_inspect", pawn_inspected)
	_set_objective_done(sq_p, "ch1_pawn_verdict", pawn_done)

	if not dead_hu:
		_remove_note_if_present("sq_ch1_pawnshop_ledger", "hu_dead_warn", "【人去留痕】胡半仙已伏诛，请搜刮其遗物中的《胡半仙典当密账》与暗格铜匙独行结案。")
	if has_pawn_ticket:
		_append_note_once("sq_ch1_pawnshop_ledger", "pawn_ticket", "已夺取《徽州程氏黑银当票》，坐实程氏借黑当铺洗白寒鸦官银。")
	if pawn_done:
		if ch1_pawn_exposed:
			_append_note_once("sq_ch1_pawnshop_ledger", "exposed", "已当众曝光并捣毁程氏洗银黑票，程氏重创而青崖正道与提刑清流俱增好感。")
			sq_p["stage_title"] = "毁票公诸"
			sq_p["hud_hint"] = "已曝光无影当行程氏洗银黑票（可在 [J] 七方势力查看声望变动）"
		elif ch1_pawn_deal:
			_append_note_once("sq_ch1_pawnshop_ledger", "deal", "已借黑票勒索胡半仙分赃得银并换取程氏人情，正道盟则心生芥蒂。")
			sq_p["stage_title"] = "黑票分赃"
			sq_p["hud_hint"] = "已与胡半仙私下分赃交易（程氏友善、青崖剑派降好感）"
		else:
			_append_note_once("sq_ch1_pawnshop_ledger", "hu_will_done", "【密账独结】胡半仙已伏诛，已自其遗物收缴《胡半仙典当密账》坐实程氏洗银罪证。")
			sq_p["stage_title"] = "密账独结"
			sq_p["hud_hint"] = "已凭《胡半仙典当密账》独行结案"
		sq_p["stage_idx"] = 2
		sq_p["status"] = STATUS_COMPLETED
	elif dead_hu:
		_append_note_once("sq_ch1_pawnshop_ledger", "hu_dead_warn", "【人去留痕】胡半仙已伏诛，请搜刮其遗物中的《胡半仙典当密账》与暗格铜匙独行结案。")
		sq_p["stage_idx"] = 1
		sq_p["stage_title"] = "密账待拾"
		sq_p["hud_hint"] = "拾取胡半仙遗物袋中的《胡半仙典当密账》与暗格铜匙"
		sq_p["status"] = STATUS_ACTIVE
	elif pawn_inspected:
		sq_p["stage_idx"] = 1
		sq_p["stage_title"] = "暗格现踪"
		sq_p["hud_hint"] = "开启当铺暗格铁匣或以【见识6】向胡半仙拆穿程氏黑票并做出抉择"
		sq_p["status"] = STATUS_ACTIVE
	else:
		sq_p["stage_idx"] = 0
		sq_p["stage_title"] = "暗桩当行"
		sq_p["hud_hint"] = "步入西水街「无影当行」探查掌柜胡半仙与后堂暗格铁匣"
		sq_p["status"] = STATUS_ACTIVE
	_record_transition(changes, sq_p, sp_prev_stage, sp_prev_status, silent)


func _set_objective_done(q: Dictionary, oid: String, done: bool) -> void:
	var objs: Array = q.get("objectives", []) as Array
	for ob_v in objs:
		if ob_v is Dictionary and String((ob_v as Dictionary).get("id", "")) == oid:
			(ob_v as Dictionary)["done"] = done
			return


func _record_transition(changes: Array[Dictionary], q: Dictionary, prev_stage: int, prev_status: String, silent: bool) -> void:
	if silent:
		return
	var cur_stage := int(q["stage_idx"])
	var cur_status := String(q["status"])
	if cur_status == STATUS_COMPLETED and prev_status != STATUS_COMPLETED:
		changes.append({
			"quest_id": String(q["id"]),
			"title": String(q["title"]),
			"event": "completed",
			"stage_title": String(q["stage_title"]),
			"msg": "【卷宗结案】%s — %s" % [String(q["title"]), String(q["stage_title"])],
		})
	elif cur_stage != prev_stage or cur_status != prev_status:
		var verb := "卷宗更新" if cur_stage > prev_stage else "卷宗变动"
		changes.append({
			"quest_id": String(q["id"]),
			"title": String(q["title"]),
			"event": "updated",
			"stage_title": String(q["stage_title"]),
			"msg": "【%s】%s → %s" % [verb, String(q["title"]), String(q["stage_title"])],
		})


func get_tracked_summary() -> Dictionary:
	var q: Dictionary = quests.get(tracked_quest_id, {}) as Dictionary
	if q.is_empty() and not quest_order.is_empty():
		tracked_quest_id = quest_order[0]
		q = quests[tracked_quest_id] as Dictionary
	var objs: Array = q.get("objectives", []) as Array
	var done_n := 0
	for ob_v in objs:
		if ob_v is Dictionary and bool((ob_v as Dictionary).get("done", false)):
			done_n += 1
	var counts := get_counts()
	var kind_cn := "主线" if String(q.get("kind", KIND_SIDE)) == KIND_MAIN else "支线"
	return {
		"quest_id": String(q.get("id", "")),
		"kind_cn": kind_cn,
		"title": String(q.get("title", "青溪夜尸")),
		"stage_title": String(q.get("stage_title", "")),
		"hud_hint": String(q.get("hud_hint", "")),
		"completed": String(q.get("status", STATUS_ACTIVE)) == STATUS_COMPLETED,
		"obj_done": done_n,
		"obj_total": objs.size(),
		"active_count": int(counts["active"]),
		"completed_count": int(counts["completed"]),
	}


func serialize_state() -> Dictionary:
	var rec_out: Array = []
	for u_v in recent_updates:
		if u_v is Dictionary:
			rec_out.append((u_v as Dictionary).duplicate(true))
	var entries_by_q: Dictionary = {}
	for qid in quest_order:
		var q: Dictionary = quests[qid] as Dictionary
		entries_by_q[qid] = (q.get("entries", []) as Array).duplicate(true)
	return {
		"tracked_quest_id": tracked_quest_id,
		"ch1_unlocked": _ch1_unlocked,
		"recorded_notes": _recorded_notes.duplicate(true),
		"recent_updates": rec_out,
		"entries_by_quest": entries_by_q,
	}


func deserialize_state(data: Dictionary) -> void:
	reset()
	if data.is_empty():
		return
	var need_ch1: bool = bool(data.get("ch1_unlocked", false))
	var trk := String(data.get("tracked_quest_id", "mq_qingxi_corpse"))
	if trk.begins_with("mq_ch1_") or trk.begins_with("sq_ch1_"):
		need_ch1 = true
	var ebq = data.get("entries_by_quest", {})
	if ebq is Dictionary:
		for qk in (ebq as Dictionary).keys():
			var qks := String(qk)
			if qks.begins_with("mq_ch1_") or qks.begins_with("sq_ch1_"):
				need_ch1 = true
				break
	if need_ch1:
		unlock_chapter1_quests(true)
	if quests.has(trk):
		tracked_quest_id = trk
	var rn = data.get("recorded_notes", {})
	if rn is Dictionary:
		_recorded_notes = (rn as Dictionary).duplicate(true)
	var ru = data.get("recent_updates", [])
	if ru is Array:
		recent_updates.clear()
		for item_v in ru:
			if item_v is Dictionary:
				recent_updates.append((item_v as Dictionary).duplicate(true))
	if ebq is Dictionary:
		for qid in (ebq as Dictionary).keys():
			if quests.has(qid) and (ebq as Dictionary)[qid] is Array:
				(quests[qid] as Dictionary)["entries"] = ((ebq as Dictionary)[qid] as Array).duplicate(true)
	_initialized = true

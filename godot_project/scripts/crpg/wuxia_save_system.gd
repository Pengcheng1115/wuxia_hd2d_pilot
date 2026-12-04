extends RefCounted
class_name WuxiaSaveSystem

## 《青溪寒刃》M6-5 最小 JSON 存读档与原子容灾引擎
## - 严格遵循纯数据 JSON 契约（零 Node / Resource / var_to_str），内置整数版本号与前向兼容校验
## - 原子写入（先写 .tmp -> 关文件 -> 旧档备份 .bak -> 重命名就位），损坏自动回退 .bak
## - 支持 5 个标准槽位：autosave（自动纪档）、quicksave（F5/F9 快存）、slot_1..3（手动槽）

const SAVE_VERSION: int = 2
const SLOT_IDS: Array[String] = ["autosave", "quicksave", "slot_1", "slot_2", "slot_3"]
const SLOT_TITLES: Dictionary = {
	"autosave": "自动纪档",
	"quicksave": "快速纪档 [F5/F9]",
	"slot_1": "江湖纪档 · 甲",
	"slot_2": "江湖纪档 · 乙",
	"slot_3": "江湖纪档 · 丙",
}


static func get_slot_path(slot_id: String, base_dir: String = "user://") -> String:
	var clean_id := slot_id.strip_edges().to_lower()
	if not (clean_id in SLOT_IDS):
		clean_id = "slot_1"
	var dir_p := base_dir
	if not dir_p.ends_with("/") and not dir_p.ends_with("\\"):
		dir_p += "/"
	return "%sqingxi_save_%s.json" % [dir_p, clean_id]


static func get_slot_title(slot_id: String) -> String:
	return String(SLOT_TITLES.get(slot_id, slot_id))


static func _abs_path(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


static func save_atomic(path: String, data: Dictionary) -> Dictionary:
	var abs_p := _abs_path(path)
	var parent_dir := abs_p.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var payload: Dictionary = data.duplicate(true)
	payload["version"] = SAVE_VERSION
	if not payload.has("saved_at") or String(payload.get("saved_at", "")).is_empty():
		payload["saved_at"] = Time.get_datetime_string_from_system(false, true)

	var json_str := JSON.stringify(payload, "  ")
	var tmp_p := abs_p + ".tmp"
	var bak_p := abs_p + ".bak"

	var f := FileAccess.open(tmp_p, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "err": FileAccess.get_open_error(), "msg": "无法创建临时存档文件（错误码 %d）。" % FileAccess.get_open_error()}
	var wrote := f.store_string(json_str)
	f.close()
	if not wrote:
		return {"ok": false, "err": ERR_FILE_CANT_WRITE, "msg": "写入存档数据失败，请检查磁盘空间。"}

	if FileAccess.file_exists(abs_p):
		if FileAccess.file_exists(bak_p):
			DirAccess.remove_absolute(bak_p)
		var bak_err := DirAccess.rename_absolute(abs_p, bak_p)
		if bak_err != OK:
			return {"ok": false, "err": bak_err, "msg": "备份旧存档失败（错误码 %d）。" % bak_err}

	var ren_err := DirAccess.rename_absolute(tmp_p, abs_p)
	if ren_err != OK:
		# Attempt rollback from .bak if final move failed
		if not FileAccess.file_exists(abs_p) and FileAccess.file_exists(bak_p):
			DirAccess.rename_absolute(bak_p, abs_p)
		return {"ok": false, "err": ren_err, "msg": "提交原子存档失败（错误码 %d）。" % ren_err}

	return {
		"ok": true,
		"err": OK,
		"path": path,
		"abs_path": abs_p,
		"saved_at": String(payload["saved_at"]),
		"msg": "存档已安全写入。",
	}


static func _parse_json_file(abs_p: String) -> Dictionary:
	if not FileAccess.file_exists(abs_p):
		return {"ok": false, "missing": true}
	var raw := FileAccess.get_file_as_string(abs_p)
	if raw.strip_edges().is_empty():
		return {"ok": false, "corrupt": true, "reason": "存档内容为空"}
	var j := JSON.new()
	var perr := j.parse(raw)
	if perr != OK or not (j.data is Dictionary):
		return {"ok": false, "corrupt": true, "reason": "JSON 解析失败（第 %d 行：%s）" % [j.get_error_line(), j.get_error_message()]}
	var d: Dictionary = j.data as Dictionary
	if not d.has("version"):
		return {"ok": false, "corrupt": true, "reason": "缺少存档版本号字段"}
	return {"ok": true, "data": d}


static func _migrate_if_needed(data: Dictionary) -> Dictionary:
	var v: int = int(data.get("version", 1))
	if v > SAVE_VERSION:
		return {"ok": false, "too_new": true, "version": v, "msg": "该存档来自更新版本（v%d > 当前 v%d），已拒绝读取以防损坏。" % [v, SAVE_VERSION]}
	if v < 1:
		return {"ok": false, "corrupt": true, "msg": "存档版本号异常（v%d）。" % v}
	if v == 1:
		# v1 -> v2 additive migration: backfill 7-faction state & active world node
		if not data.has("factions") or not (data["factions"] is Dictionary):
			data["factions"] = {}
		if not data.has("active_world_node") or String(data.get("active_world_node", "")).is_empty():
			data["active_world_node"] = "qingxi_town"
		if data.has("world") and data["world"] is Dictionary:
			var w: Dictionary = data["world"] as Dictionary
			if not w.has("active_world_node") or String(w.get("active_world_node", "")).is_empty():
				w["active_world_node"] = String(data["active_world_node"])
	else:
		# Defensive v2 backfill if optional fields were omitted
		if not data.has("factions") or not (data["factions"] is Dictionary):
			data["factions"] = {}
		if not data.has("active_world_node") or String(data.get("active_world_node", "")).is_empty():
			var w_node := ""
			if data.has("world") and data["world"] is Dictionary:
				w_node = String((data["world"] as Dictionary).get("active_world_node", ""))
			data["active_world_node"] = w_node if not w_node.is_empty() else "qingxi_town"
	data["version"] = SAVE_VERSION
	return {"ok": true, "data": data}


static func load_safe(path: String) -> Dictionary:
	var abs_p := _abs_path(path)
	var bak_p := abs_p + ".bak"
	var last_err := "未找到可读取的存档文件。"

	for cand_idx in range(2):
		var cur_p := abs_p if cand_idx == 0 else bak_p
		var parsed := _parse_json_file(cur_p)
		if not bool(parsed.get("ok", false)):
			if bool(parsed.get("corrupt", false)):
				last_err = String(parsed.get("reason", "存档损坏"))
			continue
		var mig := _migrate_if_needed(parsed["data"] as Dictionary)
		if not bool(mig.get("ok", false)):
			if bool(mig.get("too_new", false)):
				return mig
			last_err = String(mig.get("msg", "存档版本校验失败"))
			continue
		var d: Dictionary = mig["data"] as Dictionary
		if (
			not d.has("flags") or not (d["flags"] is Dictionary)
			or not d.has("party") or not (d["party"] is Array) or (d["party"] as Array).is_empty()
			or not d.has("world") or not (d["world"] is Dictionary)
		):
			last_err = "存档核心字段缺失（flags / party / world 无效或小队为空）"
			continue
		return {
			"ok": true,
			"used_backup": cand_idx == 1,
			"data": d,
			"msg": "主存档损坏，已自动自 .bak 备份无损恢复！" if cand_idx == 1 else "存档校验通过。",
		}

	return {"ok": false, "msg": last_err}


static func list_slots(base_dir: String = "user://") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid in SLOT_IDS:
		var p := get_slot_path(sid, base_dir)
		var abs_p := _abs_path(p)
		var exists := FileAccess.file_exists(abs_p) or FileAccess.file_exists(abs_p + ".bak")
		var entry := {
			"slot_id": sid,
			"title": get_slot_title(sid),
			"path": p,
			"exists": false,
			"saved_at": "",
			"location": "空槽位",
			"quest_stage": "",
			"party_count": 0,
			"reserve_count": 0,
			"silver": 0,
			"dusk": false,
			"used_backup": false,
			"error": "",
		}
		if exists:
			var lr := load_safe(p)
			if bool(lr.get("ok", false)):
				var d: Dictionary = lr["data"] as Dictionary
				var sm: Dictionary = d.get("summary", {}) as Dictionary
				entry["exists"] = true
				entry["saved_at"] = String(d.get("saved_at", ""))
				entry["location"] = String(sm.get("location", "青溪渡"))
				entry["quest_stage"] = String(sm.get("quest_stage", "浮尸惊渡"))
				entry["party_count"] = int(sm.get("party_count", (d.get("party", []) as Array).size()))
				entry["reserve_count"] = int(sm.get("reserve_count", (d.get("reserve_party", []) as Array).size()))
				entry["silver"] = int(sm.get("silver", int((d.get("items_db", {}) as Dictionary).get("silver", 0))))
				entry["dusk"] = bool(sm.get("dusk", bool((d.get("world", {}) as Dictionary).get("dusk_mode", false))))
				entry["used_backup"] = bool(lr.get("used_backup", false))
			else:
				entry["error"] = String(lr.get("msg", "存档损坏"))
		out.append(entry)
	return out


static func delete_slot(slot_id: String, base_dir: String = "user://") -> bool:
	var abs_p := _abs_path(get_slot_path(slot_id, base_dir))
	var removed := false
	for p in [abs_p, abs_p + ".bak", abs_p + ".tmp"]:
		if FileAccess.file_exists(p):
			if DirAccess.remove_absolute(p) == OK:
				removed = true
	return removed

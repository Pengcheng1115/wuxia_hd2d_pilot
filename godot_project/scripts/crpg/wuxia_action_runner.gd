extends RefCounted
class_name WuxiaActionRunner

## Generic JSON-driven dialogue/story action interpreter.
## Supports conditional guards (if_flag, if_not_flag, if_any_flags, if_all_flags,
## if_flag_count_gte, once_flag) and all core CRPG story operations:
##   set_flag, clear_flag, inc_counter, add_item, remove_item, add_silver,
##   remove_silver, start_encounter, show_cg, recruit_companion, move_npc,
##   remove_npc, spawn_trigger, world_travel, unlock_map_node, complete_map_node,
##   unlock_container, log, autosave.

const SUPPORTED_OPS: Array[String] = [
	"set_flag",
	"clear_flag",
	"inc_counter",
	"add_item",
	"remove_item",
	"add_silver",
	"remove_silver",
	"start_encounter",
	"show_cg",
	"recruit_companion",
	"move_npc",
	"remove_npc",
	"spawn_trigger",
	"world_travel",
	"unlock_map_node",
	"complete_map_node",
	"unlock_container",
	"log",
	"autosave",
]

const HARDCODED_ACTION_NAMES: Array[String] = [
	"close",
	"start_battle",
	"start_battle_ambush",
	"start_battle_shaken",
	"start_inn_2f_battle",
	"start_cellar_battle",
	"start_cellar_battle_shaken",
	"start_yanyu_boat_battle",
	"start_yanyu_boat_battle_shaken",
	"start_yanyu_watergate_battle",
	"start_yanyu_watergate_battle_shaken",
	"trigger_watergate_flood",
	"resolve_pawn_deal",
	"resolve_pawn_exposed",
	"show_cg_opening",
	"show_cg_flashback",
	"show_cg_departure",
	"show_cg_ch1_arrival",
	"travel_to_yanyu",
	"travel_to_qingxi",
	"recruit_huasanye",
	"recruit_huasanye_paid",
	"recruit_yinjiuniang",
	"camp_rejoin_huasanye",
	"camp_rejoin_yinjiuniang",
	"camp_rejoin_active",
	"open_party_roster",
]


static func _flag_true(flags: Dictionary, key: String) -> bool:
	var v: Variant = flags.get(key, false)
	if v is bool:
		return v
	if v is int:
		return int(v) != 0
	if v is float:
		return not is_zero_approx(float(v))
	if v is String:
		return not String(v).is_empty()
	return false


static func _passes_guards(flags: Dictionary, step: Dictionary) -> bool:
	var if_f := String(step.get("if_flag", ""))
	if if_f != "" and not _flag_true(flags, if_f):
		return false
	var if_nf := String(step.get("if_not_flag", ""))
	if if_nf != "" and _flag_true(flags, if_nf):
		return false
	var once_f := String(step.get("once_flag", ""))
	if once_f != "" and _flag_true(flags, once_f):
		return false
	var any_v = step.get("if_any_flags", null)
	if any_v is Array and not (any_v as Array).is_empty():
		var ok_any := false
		for fv in (any_v as Array):
			if _flag_true(flags, String(fv)):
				ok_any = true
				break
		if not ok_any:
			return false
	var all_v = step.get("if_all_flags", null)
	if all_v is Array and not (all_v as Array).is_empty():
		for fv in (all_v as Array):
			if not _flag_true(flags, String(fv)):
				return false
	var cnt_v = step.get("if_flag_count_gte", null)
	if cnt_v is Dictionary:
		var cnt_d: Dictionary = cnt_v as Dictionary
		var fl_list = cnt_d.get("flags", [])
		var min_n := int(cnt_d.get("min", 1))
		var hit_n := 0
		if fl_list is Array:
			for fv in (fl_list as Array):
				if _flag_true(flags, String(fv)):
					hit_n += 1
		if hit_n < min_n:
			return false
	return true


static func is_combat_action_steps(steps: Variant) -> bool:
	if not (steps is Array):
		return false
	for st_v in (steps as Array):
		if st_v is Dictionary and String((st_v as Dictionary).get("op", "")) == "start_encounter":
			return true
	return false


static func validate_action_defs(action_defs: Dictionary, reserved_names: Array = []) -> Dictionary:
	var errors: Array[String] = []
	var action_count := 0
	var step_count := 0
	var reserved_set: Dictionary = {}
	for hn in HARDCODED_ACTION_NAMES:
		reserved_set[hn] = true
	for rn in reserved_names:
		reserved_set[String(rn)] = true
	for act_k in action_defs.keys():
		var act_name := String(act_k)
		if reserved_set.has(act_name):
			errors.append("%s: collides with hardcoded action name" % act_name)
			continue
		var steps_v = action_defs[act_k]
		if not (steps_v is Array):
			errors.append("%s: steps must be an Array" % act_name)
			continue
		action_count += 1
		var steps_arr: Array = steps_v as Array
		if steps_arr.is_empty():
			errors.append("%s: empty steps array" % act_name)
			continue
		for idx in range(steps_arr.size()):
			var st_v = steps_arr[idx]
			if not (st_v is Dictionary):
				errors.append("%s[%d]: step must be a Dictionary" % [act_name, idx])
				continue
			var op := String((st_v as Dictionary).get("op", ""))
			if not (op in SUPPORTED_OPS):
				errors.append("%s[%d]: unsupported op '%s'" % [act_name, idx, op])
			step_count += 1
	return {
		"ok": errors.is_empty(),
		"action_count": action_count,
		"step_count": step_count,
		"errors": errors,
	}


static func execute_steps(scene, steps: Array) -> Dictionary:
	var executed := 0
	var skipped := 0
	var errors: Array[String] = []
	var did_travel := false
	var flags: Dictionary = scene._flags

	for st_v in steps:
		if not (st_v is Dictionary):
			errors.append("non-dictionary step ignored")
			continue
		var step: Dictionary = st_v as Dictionary
		if not _passes_guards(flags, step):
			skipped += 1
			continue

		var op := String(step.get("op", ""))
		var once_f := String(step.get("once_flag", ""))
		var step_ok := true

		match op:
			"set_flag":
				var fk := String(step.get("flag", ""))
				if not fk.is_empty():
					flags[fk] = bool(step.get("value", true))
				else:
					step_ok = false
			"clear_flag":
				var cfk := String(step.get("flag", ""))
				if not cfk.is_empty():
					flags.erase(cfk)
				else:
					step_ok = false
			"inc_counter":
				var ck := String(step.get("key", step.get("flag", "")))
				var delta := int(step.get("delta", step.get("amount", 1)))
				if not ck.is_empty():
					flags[ck] = int(flags.get(ck, 0)) + delta
				else:
					step_ok = false
			"add_item":
				var iid := String(step.get("item_id", ""))
				var qty := maxi(1, int(step.get("qty", 1)))
				var unique_only := bool(step.get("unique", false))
				var stolen := bool(step.get("stolen", false))
				if scene._items_db != null and not iid.is_empty():
					if scene._items_db.has_method("has_item_def") and not scene._items_db.has_item_def(iid):
						step_ok = false
						errors.append("add_item '%s' failed: unknown item_id" % iid)
					else:
						var cur_cnt: int = int(scene._items_db.count_item(iid))
						if not unique_only or cur_cnt < qty:
							var add_q := (qty - cur_cnt) if unique_only else qty
							scene._items_db.add_item(iid, maxi(1, add_q), stolen)
				else:
					step_ok = false
			"remove_item":
				var riid := String(step.get("item_id", ""))
				var rqty := maxi(1, int(step.get("qty", 1)))
				if scene._items_db != null and not riid.is_empty():
					if int(scene._items_db.count_item(riid)) > 0:
						scene._items_db.remove_item(riid, rqty, false)
				else:
					step_ok = false
			"add_silver":
				var amt := int(step.get("amount", 0))
				if scene._items_db != null:
					scene._items_db.silver = maxi(0, int(scene._items_db.silver) + amt)
				else:
					step_ok = false
			"remove_silver":
				var ramt := maxi(0, int(step.get("amount", 0)))
				if scene._items_db != null:
					scene._items_db.silver = maxi(0, int(scene._items_db.silver) - ramt)
				else:
					step_ok = false
			"start_encounter":
				var enc_id := String(step.get("encounter_id", ""))
				var mode := String(step.get("mode", "normal"))
				var rem_v = step.get("remove_enemies", [])
				var rem_list: Array = rem_v if (rem_v is Array) else []
				if enc_id == "bridge":
					scene._enter_battle(mode, null, [], Vector3(-9999.0, 0.0, 0.0), "bridge")
				elif not enc_id.is_empty():
					var er: Dictionary = scene.start_named_encounter(enc_id, mode, null, rem_list)
					if not bool(er.get("ok", false)):
						step_ok = false
						errors.append("start_encounter '%s' failed: %s" % [enc_id, String(er.get("reason", ""))])
				else:
					step_ok = false
			"show_cg":
				var cg_k := String(step.get("cg_key", ""))
				if not cg_k.is_empty():
					scene._open_story_cg_by_key(cg_k)
				else:
					step_ok = false
			"recruit_companion":
				var cid := String(step.get("companion_id", ""))
				var cost := maxi(0, int(step.get("cost_silver", 0)))
				if not cid.is_empty():
					var rr: Dictionary = scene.recruit_companion(cid, cost)
					if not bool(rr.get("ok", false)):
						step_ok = false
						errors.append("recruit_companion '%s' failed: %s" % [cid, String(rr.get("reason", ""))])
				else:
					step_ok = false
			"move_npc":
				var ids: Array[String] = []
				var single_id := String(step.get("npc_id", ""))
				if not single_id.is_empty():
					ids.append(single_id)
				var multi_v = step.get("npc_ids", null)
				if multi_v is Array:
					for mv in (multi_v as Array):
						var ms := String(mv)
						if not ms.is_empty() and not (ms in ids):
							ids.append(ms)
				for nid in ids:
					scene.apply_data_move_npc(nid, step)
			"remove_npc":
				var rnid := String(step.get("npc_id", ""))
				var mark_dead := bool(step.get("mark_dead", false))
				if not rnid.is_empty():
					scene.apply_data_remove_npc(rnid, mark_dead)
				else:
					step_ok = false
			"spawn_trigger":
				scene.apply_data_spawn_trigger(step)
			"world_travel":
				var node_id := String(step.get("node_id", ""))
				var node_name := String(step.get("node_name", node_id))
				var adv_dusk := bool(step.get("advance_dusk", false))
				if not node_id.is_empty():
					scene._on_world_map_travel(node_id, node_name, adv_dusk)
					did_travel = true
				else:
					step_ok = false
			"unlock_map_node":
				var unid := String(step.get("node_id", ""))
				if not unid.is_empty():
					flags["map_unlocked_%s" % unid] = true
					if scene._world_map_ui != null and scene._world_map_ui.has_method("unlock_node"):
						scene._world_map_ui.unlock_node(unid)
				else:
					step_ok = false
			"complete_map_node":
				var cnid := String(step.get("node_id", ""))
				if not cnid.is_empty():
					flags["map_completed_%s" % cnid] = true
					if scene._world_map_ui != null and scene._world_map_ui.has_method("mark_node_completed"):
						scene._world_map_ui.mark_node_completed(cnid)
				else:
					step_ok = false
			"unlock_container":
				var cnt_id := String(step.get("container_id", ""))
				if not cnt_id.is_empty():
					flags["unlocked_container_%s" % cnt_id] = true
					if scene._stealth_sys != null and scene._stealth_sys.containers is Array:
						for c_v in scene._stealth_sys.containers:
							if c_v is Dictionary and String((c_v as Dictionary).get("id", "")) == cnt_id:
								(c_v as Dictionary)["locked"] = false
				else:
					step_ok = false
			"log":
				var msg := String(step.get("text", ""))
				if not msg.is_empty():
					scene._on_crpg_log_message(msg)
			"autosave":
				var reason := String(step.get("reason", "剧情推进"))
				scene.trigger_autosave(reason)
			_:
				step_ok = false
				errors.append("unsupported op: %s" % op)

		if step_ok:
			if not once_f.is_empty():
				flags[once_f] = true
			executed += 1

	return {
		"ok": errors.is_empty(),
		"executed": executed,
		"skipped": skipped,
		"did_travel": did_travel,
		"errors": errors,
	}

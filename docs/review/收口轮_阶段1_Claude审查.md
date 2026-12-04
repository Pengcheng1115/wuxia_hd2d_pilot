# 收口轮 · 阶段 1 独立审查（Claude）

> 2026-12-04。只读静态审查，未启动 Godot、未跑测试。对照：`docs/handoff/给Antigravity_收口轮_20261204.md` 阶段 1、`docs/剧本_第二章_徽州.md` 第 4 节、`docs/分幕细纲_v1.md` 序章补丁。

## 总结

- **结论：阶段 1 可以放行，不影响继续做阶段 2；但第二章接进游戏之前，必须先修下面 2 个 P1。** 现有序章、第一章的硬编码路径没有被改坏，序章 3 处补丁、大地图 8 节点、任务栏、对白去系统腔都到位，检定门槛和数值逐条核对无误改。
- **最严重的 3 个问题**：
  1. **数据化动作产生的状态不进存档**：大地图解锁/完成、动态触发点、NPC 移动/移除、宝箱解锁，读档后全部丢失。第二章接入后，「完成两章解锁风陵驿」读档即失效，会卡死主线。
  2. **测试 T2 按现有代码应当失败**：测试开了 `_capture_mode`，而 `trigger_autosave` 在捕获模式下直接跳过，`save_ok` 不可能为真。请贴出实际运行输出。
  3. **数据引擎没有「NPC 死亡时执行动作」的钩子**：剧本第 4.4 节的死亡掉落、第 4.6 节的洗银铁证计数、第 4.3 节的道具→标记镜像，目前都表达不了，只能继续写硬编码。

---

## 一、代码审查

### P1-1 数据化动作产生的状态不进存档、读档后不恢复
- **位置**：`scripts/crpg/wuxia_action_runner.gd:211-266`（`move_npc` / `remove_npc` / `spawn_trigger` / `unlock_map_node` / `complete_map_node` / `unlock_container`）；`scripts/crpg/qingxi_crpg_scene.gd:2043-2131`（`apply_data_*`）；`qingxi_crpg_scene.gd:370-371`（大地图初始化固定为两个节点）。
- **现状**：这些操作要么只改运行时对象（`_npc_runtime_overrides`、`_dynamic_triggers`、`_world_map_ui._unlocked_nodes`、容器 `locked`），要么只写了一个标记（`npc_removed_*`、`map_unlocked_*`、`map_completed_*`、`unlocked_container_*`）。`apply_save_data` 只恢复 `_flags`，没有任何地方读这些标记把状态重新应用回去；大地图解锁列表也不在存档里。
- **出错情景**（第二章接入后）：
  - 完成第二、三章 → `ch2_finish` 解锁风陵驿 → 存档 → 读档：大地图只剩青溪渡、画舫渡两个可去节点，**第五章无法进入**。
  - 程万金被押走（`remove_npc`）→ 读档后他又站在书房里；他的对话所有选项都带 `requires_not_flag: ch2_cheng_resolved`，会打开一个**没有任何选项的对话框**。
  - 二叔后园假山触发点（`spawn_trigger`）读档后消失，这段剧情再也触发不了。
- **修法**：在 `apply_save_data` 末尾加一个 `_reapply_data_driven_state()`：遍历 `_flags`，按前缀重放 `map_unlocked_*` / `map_completed_*` → 世界地图，`npc_removed_*` → 隐藏并移出 `_town_npcs`，`unlocked_container_*` → 解锁容器；`_npc_runtime_overrides` 和 `_dynamic_triggers` 直接序列化进存档再恢复。补一条测试：执行这六类操作 → 存档 → 新场景读档 → 断言状态仍在。

### P1-2 测试 T2 按现有代码应当失败
- **位置**：`tests/test_stage1_polish.gd:75`（`s._capture_mode = true`）、`:124`（`autosave` 步骤）、`:139`（断言自动存档文件存在）；`qingxi_crpg_scene.gd` 中 `trigger_autosave` 首行 `if _in_battle or _capture_mode ...: return {"skipped": true}`。
- **出错情景**：开局先清空了临时存档目录，捕获模式下自动存档被跳过，`save_ok` 恒为 false，T2 整体 FAIL。
- **修法**：先确认测试实际输出。若确实失败：T2 改为断言 `trigger_autosave` 返回 `skipped`，或在这一步临时关掉 `_capture_mode` 再调用。另外，交付报告里的测试结果请附**原始输出**（`STAGE1_POLISH_SUMMARY` 那一行）。

### P1-3 数据引擎缺「NPC 死亡」和「道具入包」两个钩子
- **位置**：`wuxia_action_runner.gd` 整体；`crpg_ch2_huizhou.json` 的 `action_defs`。
- **现状**：19 个第二章动作都能用现有 op 表达（逐条对照见下表），但剧本第 4.3 节（道具→标记镜像，例如拿到总账时设 `has_ch2_ledger`、`ch2_ningjing_revealed`）、第 4.4 节（`npc_dead_bao_qi` 掉 `key_juyin_vault` 等）、第 4.6 节（`evidence_laundering` 计数）都不是对话动作触发的，现在的数据引擎没有入口。
- **修法**：在章节 JSON 里加两个可选字段，由场景统一处理：
  - `on_item_acquired: { "<item_id>": [steps...] }`（在现有道具镜像函数里调用）；
  - `on_npc_dead: { "<npc_id>": [steps...] }`（在击杀和 `remove_npc mark_dead` 时调用）。
  - 再加一个 `inc_counter` 操作（`{"op":"inc_counter","key":"evidence_laundering","once_flag":"..."}`），用于铁证计数。

### 19 个第二章动作逐条对照

| 动作 | 结论 | 说明 |
|---|---|---|
| `ch2_give_invite` | ✔ | 唯一道具 + 标记 |
| `ch2_enter_banquet` | ✔ | CG 带 `once_flag`；三名 NPC 的 `pos` 仍为 null，接地图时补 |
| `ch2_enter_search` | ✔ 基本 | 只移除了褚怀山；剧本要求「宾客散去」，接地图时把前厅宾客 NPC 一起移除 |
| `ch2_unlock_vault_backdoor` | ✔ | 依赖 P1-1 才能跨读档保留 |
| `ch2_vault_lure` | ⚠ P2 | 只移走了鲍七，设了 `ch2_vault_guard_a_lured` 但没有任何地方读它。若调走后玩家仍触发金库战，鲍七和守卫甲都会出现。修法：`start_ch2_vault_battle` 加一步，`if_flag: ch2_vault_lured` 时 `remove_enemies: [bao_qi, vault_guard_a]` |
| `ch2_baicao_resolve` | ✔ | 揭穿路线不给解方，与剧本一致 |
| `ch2_uncle_resolve` | ✔ | 触发点同受 P1-1 影响 |
| `ch2_give_cheng_pass` | ✔ | |
| `ch2_cheng_resolve` | ✔ | 800 两带 `once_flag`，不会重复发；暗杀分支设死亡标记、给钥匙、开暗柜 |
| `ch2_finish` | ✔ | 「三章完成两章」判断写对了；第三、四章的完成动作也要带同样的判断，否则先做第二章时永远解锁不了 |
| `show_cg_ch2_banquet` / `show_cg_ch2_arrival` | ✔ | |
| 7 个 `start_ch2_*` 战斗 | ✔ | 金库夜袭版正确移除 `vault_guard_a` |
| 白鸦回合插入（`encounter_round_events`） | ✔ | 第 3 回合移除伍长、不算玩家击杀、关对话后从当前单位续回合（`qingxi_crpg_scene.gd:5738-5750`），逻辑正确 |

### P2（不阻塞，顺手修）
- **P2-1 未知动作静默忽略**：`qingxi_crpg_scene.gd:2136` 之后，动作名既不在 `action_defs` 也不在硬编码分支里时，什么都不做、不报错。JSON 里拼错一个动作名会悄悄失效。建议末尾加 `push_warning` + 写入门禁日志。
- **P2-2 数据动作会无声覆盖同名硬编码动作**：`qingxi_crpg_scene.gd:2136-2142` 先查 `_action_defs`，命中就 `return`。目前序章/第一章 JSON 都没有 `action_defs`，所以没有冲突；但以后若有人在数据里定义了 `start_battle` 之类的名字，会悄悄替换掉原逻辑。建议 `validate_action_defs` 增加「与硬编码动作名重名即报错」。
- **P2-3 `once_flag` 在遭遇战启动失败时仍会被置位**：`wuxia_action_runner.gd:183-195`，`start_named_encounter` 返回失败只写入 `errors`，`step_ok` 仍为 true，`once_flag` 照样写入，之后再也不会重试。建议失败时把 `step_ok` 设为 false。
- **P2-4 任务栏切换只覆盖「追踪的是序章主线」这一种情况**：`wuxia_quest_log.gd:160`。玩家若手动追踪了序章支线，进入第一章后仍显示序章任务。建议改成：解锁第一章时，若当前追踪的任务属于序章且未完成，就切到第一章主线。
- **P2-5 测试 T1 只校验语法**：`test_stage1_polish.gd:98-107` 只检查 op 名合法，没有执行任何一个第二章动作。建议挑 `ch2_cheng_resolve`（三个分支）和 `ch2_finish`（两章/三章两种情况）实际执行并断言结果。
- **P2-6 T3 的「惊愕」断言偏弱**：`:178-182` 只要任一敌人架势低于满值就算通过，不能区分 shaken 和普通开战。建议对比同一遭遇战 normal 和 shaken 的首回合 AP 或架势。
- **P2-7 注释过期**：`crpg_world_map_ui.gd:5`、`:522` 仍写「15 箱庭」。

### 任务栏 bug 的结论（可信）
反重力的处理：问题出在截图流程（直接把队伍传送到画舫渡拍图，没设第一章标记），不是实际游玩的 bug。证据：
- 正常游玩时，走进画舫渡或从大地图赶路都会设 `ch1_yanyu_arrived` 并刷新任务（`qingxi_crpg_scene.gd:1964`、`:7745-7747`），`_should_unlock_ch1` 认所有 `ch1_` 前缀标记，`unlock_chapter1_quests` 会把追踪切到第一章主线。
- 截图脚本 `wuxia_gate_runner.gd:2003-2007` 已补上标记，并新增 `ch1_quest_tracked_ok` 断言；T7 也覆盖了大地图赶路这条路径。
- 结论可信，唯一遗漏见 P2-4。

---

## 二、对白审查（序章 + 第一章）

**已到位**：
- 「按 Alt」「无需推门切图」「按 [C]」「按 P」等操作说明已全部移出对白正文。
- 【…】标签已去掉感叹号和「彻底 / 100% / 暴涨」。
- 序章 3 处补丁都在：标题改为「序章 · …」；地窖账本只写朱笔「东南」；浮尸的「沈记」衣领。
- 所有检定门槛与旧版逐条一致，没有误改数值。
- 浮尸选项里「放倒沈家三百精锐」改成「放倒沈家镖师」，这一改反而和圣经（一百二十余口）对上了，保留。

**仍需改的句子**（按影响排序）：

| # | 节点 · 选项 | 原句 | 建议改为 | 原因 |
|---|---|---|---|---|
| 1 | `qian_suanpan_talk` · 1 | 「拿去！拿去！原来桥下那具尸首真是你们灭的口。」 | 「拿去！拿去！人是我毒的，可药是他们给的——」 | **和正史冲突**：圣经 3.1 定的是钱算盘亲手下寒蝉散灭口鲁三，他不可能说「原来是你们」 |
| 2 | `corpse_case` · 1 | 「……冷声道：『……』苏半夏顺手翻开死者衣领……」 | 「……冷声道：『……』她翻开死者衣领，内衬上绣着褪色的『沈记』二字：『这人跑过沈家的镖。』」 | 一句里「苏半夏」出现两次，读着重复 |
| 3 | `huasanye_talk` · 1 | 「单打独斗哪有咱们四个人唱对台戏热闹？」 | 「单打独斗哪有四个人搭台唱戏热闹？」 | 「唱对台戏」意思是互相作对，用反了 |
| 4 | `huasanye_talk` · 1 | 「顺手再赠你两枚万能铁丝撬锁器。」 | 「这两根铁丝送你，开锁用。」 | 「万能」是现代说法 |
| 5 | `hu_banxian_talk` · 1（选项文本） | 「逼其交出百两封口银」 | 「逼其交出封口银」 | 结果实际给 80 两，选项写「百两」对不上 |
| 6 | `story_cgs.departure` · 说明 | 「（同行同伴花三爷隐入船舱押货守证），直指沧州九渡七方势力的滔天暗潮。」 | 「沈倦带着苏半夏、陆青霜上了乌篷船。雾里离岸，往北，去沧州九渡。」 | 括号是系统腔，且没招募花三爷时也会显示；「滔天暗潮」形容词堆砌 |
| 7 | `liu_ruyan_talk` · 2 | 【生死契已毁：……解锁殷九娘直招与厉七动摇】 | 【生死契已毁：血衣楼声望下降，青崖剑派赞许；殷九娘和厉七很快都会知道这件事】 | 「解锁」「直招」是系统用语 |
| 8 | `ch1_solo_boat_altar` · 1 | 「……纵使画舫众人皆已伏诛，此间线索仍已掌握。」 | 「……人都死了，账还在。」 | 说给玩家听的元叙述 |
| 9 | `ch1_solo_boat_altar` · 1（标签） | 【听月画舫线索已明：请开启北侧绣阁密匣或拾取厉七遗物】 | 【线索：北侧绣阁密匣 · 厉七遗物】 | 「请……」是操作指引口吻 |
| 10 | `huasanye_camp_talk` · 正文 | 「三爷茶也喝够了，随时能跟你出战摸箱撬锁！」 | 「三爷茶喝够了。要开锁，叫我。」 | 「出战」是 UI 用语 |
| 11 | `yinjiuniang_camp_talk` · 1 | 【归队出战】收匕起身，编入当前出战小队 | 【归队】叫她一起走 | 同上，选项文本也去掉「编入当前出战小队」这类菜单说明；同类还有 `reserve_companion_talk` 1/2、`huasanye_camp_talk` 1/2 |
| 12 | `master_zhou_talk` · 1 | 「陆青霜一眼点出……苏半夏三针下去……」 | 保持原句，但在选项上加 `requires_flag: party_active_subanxia`，或改写成不点名的版本 | 两人不在出战队里时，这句仍然点名她们（新引擎已支持 `party_active_*`，可以直接用） |
| 13 | `qian_suanpan_talk` · 3、`bridge_confront` · 2 | 「陆青霜剑锋指喉」「陆青霜长剑半出鞘三寸」 | 同上，加 `party_active_luqingshuang`，或改为不点名的「剑锋指喉」 | 同 12 |
| 14 | `bridge_confront` · 4 | 「青溪渡的醉月客栈、清风武馆、药铺与地下盐窖俱在镇中，布好局再来算账。」 | 「你按刀退开。客栈、武馆、药铺都还没去，先把局布好。」 | 残留的导览腔 |
| 15 | `yan_tieyi_talk` · 正文 | 「身披锦衣玄铁甲的严铁衣按刀立于铁闸绞盘前，沉声喝道」 | 「严铁衣按刀站在绞盘前」 | 圣经要求短句、少形容词；第一章正文普遍偏长，这句可作改写样例 |

**另外注意**：第一章对白大量写「夜雨」「雨幕」（柳如烟、殷九娘、开场 CG），阶段 2 的烟雨定稿之后，画舫渡默认天气必须是雨夜，否则文字和画面继续对不上。

---

## 三、本次未覆盖
- `crpg_unit.gd` 的改动没有找到与阶段 1 六条直接相关的内容，未细看。
- 未运行任何测试，也没看到测试的实际输出（见 P1-2）。
- 大地图底图上是否还残留已删除地点的手绘标签，需要实机看一眼。

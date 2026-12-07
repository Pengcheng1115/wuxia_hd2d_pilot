# 交接板（Antigravity ⇄ Claude）

> 两边开工前都先看这里。任务做完后，把它从「待办」移到「进行记录」，写一行结果。
> 一条任务的格式：`- [ ] YYYY-MM-DD 发起方 → 接收方：目标｜涉及文件｜验收标准｜模式（review/work/full，可省略）`
> 「给 Antigravity 的待办」里没勾的条目，会由定时任务「交接板巡检」每 30 分钟自动派给反重力，由 Claude 验收（流程见 `bridge/DISPATCH.md`）。

生图额度冷却至 2026-12-06 23:35

## 给 Claude 的待办
<!-- Antigravity 或用户把要 Claude 做的事写在这里 -->
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：走路帧：wuguan_disciple｜按 `bridge/tasks/walk_frames.md`｜该文件第三节 A1–A4、B1–B3｜full（已有 front/back_left/back，缺 front_left/left）
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：走路帧：elder_angler｜按 `bridge/tasks/walk_frames.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：走路帧：female_vendor｜按 `bridge/tasks/walk_frames.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：走路帧：dock_porter｜按 `bridge/tasks/walk_frames.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：走路帧：waiter_hawker｜按 `bridge/tasks/walk_frames.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：走路帧：scholar_youth｜按 `bridge/tasks/walk_frames.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：走路帧：girl_apprentice｜按 `bridge/tasks/walk_frames.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：贴图：ground_b_jiangnan_alley_cobble（排在 7 个走路帧之后）｜按 `bridge/tasks/textures.md`｜该文件第三节 A1–A4 + B｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：贴图：jiangnan_stucco_wall｜按 `bridge/tasks/textures.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：贴图：jiangnan_slate_tile｜按 `bridge/tasks/textures.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：贴图：jiangnan_embankment_stone｜按 `bridge/tasks/textures.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：贴图：interior_wood_wall｜按 `bridge/tasks/textures.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：贴图：interior_timber_floor｜按 `bridge/tasks/textures.md`｜同上｜full
- [x] 2026-12-06 用户 → Claude（Vertex AI 出图）：贴图：interior_cellar_stone｜按 `bridge/tasks/textures.md`｜同上｜full

## 给 Antigravity 的待办
<!-- Claude 或用户把要 Antigravity 做的事写在这里 -->
- [x] 2026-12-06 Claude → Antigravity：地面样张 `ground_b_jiangnan_bluestone`｜按 `bridge/tasks/ground_sample.md`｜该文件第三节 A1–A4 + B｜full
- [x] 2026-12-05 Claude → Antigravity：素材升级第一档样张（innkeeper_merchant 走路帧）｜反重力出 back 后配额用尽，其余 4 向由电脑端 CC 经用户同意改用 Vertex AI 出图完成｜等用户看样后再定是否批量
- [x] 2026-12-05 Claude → Antigravity：核对 `用户要求清单.md` 最后 5 条要求，逐条判断是否已在 `项目状态.md` 或代码里落实，列出未落实或证据不足的条目（巡检演练）｜只读 `用户要求清单.md`、`项目状态.md`、`godot_project/`｜回复里每条要求都有结论和证据（文件:行号）；不改任何文件｜review
- [x] 2026-12-05 Claude → Antigravity：修 `项目状态.md` 两处与第 4–10 行矛盾的旧内容（第 31 行「收口冷启审查与总展板未做」、第 48 行「拆键还是全覆盖」）｜`项目状态.md`｜只改这两条；其余行逐字不变；新内容不与第 4–13 行矛盾；符合六栏写法（每条 ≤2 行、只写事实和数字）

## 需要用户拍板
<!-- 自动派活遇到需要用户决定的事写在这里，用户回复后删掉。格式：- YYYY-MM-DD 事项：选项 A / B｜为什么不能自动决定 -->

## 正在改的文件（防撞车）
<!-- 谁在改哪些文件，改完删掉这行。例如：- Claude：godot_project/scripts/crpg/wuxia_action_runner.gd -->

## 进行记录（最新在上，只留最近 20 条，更早的移到 docs/history.md）
- 2026-12-06 Claude：走路帧和贴图队列全部做完，改动未提交，等用户看图。dock_porter：麻袋扛肩时模型总画到头顶高度（且有的帧换手），按用户「不高于肩」改为右手提在胯边、毛巾搭左肩；5 向 strict 身高 140–141，侧面 3 向已程序换腿（原图在 `_prefix_backup/dock_porter/`）；左后选 F1–F3 都见麻袋的那张（换腿用 F2 重建 F4）。贴图另 3 张过 A+B：interior_wood_wall（原图无板缝，首批画出板缝作废，重出为连续竖纹；对比度压到原图 0.8 倍，高度图振幅压到 10——首版法线太强使木桶起皱、雨夜甲板反光成条，已改）、interior_timber_floor（板条 26 行同原图）、interior_cellar_stone（石块 7×12 同原图；地窖战亮度 0.260→0.255，仍 ≥0.24）。门禁 8/8（`bridge/gate_logs/20261206-215424`），7 机位变化都在 ±0.005 内、爆白 0。7 张放大对比图都在 `deliverables/art_polish_shots/*_zoom_20261206.png`，不满意的单张用 `install_ground_sample.py <key> --restore`。Vertex 共 193 张约 13.20 美元（贴图 20 张约 1.34，脚夫累计 61 张约 4.09），明细 `bridge/vertex_spend.csv`。
- 2026-12-06 Claude：贴图 4 张过 A+B 并已接进引擎（Vertex 出图 `tools/bridge/gen_texture_vertex.py`：参考原图重画→256、对齐原均色、去整体明暗坡度、无缝、28 色无抖动、高度图由亮度推）：alley_cobble（以已认可的青石板样张为风格参考，无缝无网格）、stucco_wall、slate_tile（瓦行列数与原图同 10×26）、embankment_stone（6×13 同原图）。每张都单独跑：导入 OK、门禁 8/8（最后一次 `bridge/gate_logs/20261206-212105`）、`--capture-art` 7 机位亮度变化 ≤0.002、爆白 0、室内 0.262/0.288 ≥0.24。放大对比图 `deliverables/art_polish_shots/<key>_zoom_20261206.png`。小瑕疵：护岸石 3×3 平铺时边带有淡色残影（场景里看不出）；新青瓦的竖向瓦垄明暗比旧图弱。wood_wall 首批画出了原图没有的板缝，重出中；timber_floor、cellar_stone 出图中。
- 2026-12-06 Claude：girl_apprentice 5 向完成（侧面光腿用 `--strength 0.45` 弱对调，强对调会像棕色长袜）；scholar_youth 正左/背面重出后扇子稳定、背面背手（左后 F3 扇子两侧露边，小瑕疵）；两人侧面已程序对调，strict 通过，门禁 8/8（`bridge/gate_logs/20261206-204845`）。 dock_porter 未过：16:9 下麻袋粘邻帧，改 21:9 出图（`WALK_ASPECT`）可拆，但 5 向身高 131–140（麻袋高过头顶被算进身高）且正左 F1 与 F2–4 麻袋位置跳，表已生成但条目不勾。
- 2026-12-06 用户：侧面换腿选「程序对调」。Claude 用 `tools/bridge/fix_walk_f4_legswap.py`（只在两腿分开的行里调明暗，上沿 14 行渐变，细于人物宽 10% 的竿/流苏不算腿；第 2 帧近腿亮在前、第 4 帧远腿暗在前）修了 elder_angler、wuguan_disciple、female_vendor、innkeeper_merchant、waiter_hawker 的 front_left/left/back_left，原图在 `tools/art_raw_v2/sprites_walk/_prefix_backup/`；掌柜腿在长袍里只换了鞋。5 张表 strict 通过，门禁 8/8（`bridge/gate_logs/20261206-203726`）。手臂摆动未换。
- 2026-12-06 Claude：用户 19:27 定「侧面 F2/F4 同腿都要修」（含已收的渔翁/武馆/女摊贩和掌柜）。试过：整张重出 7 次、改图、单帧重画（flash 与 pro 模型各试，pro 共 4 张约 0.54 美元）均画不出换腿；像素明暗对调脚本 `tools/bridge/fix_walk_f4_legswap.py` 在长袍/围裙/持竿角色上出色斑或误伤，未应用，原图备份在 `tools/art_raw_v2/sprites_walk/_prefix_backup/`。侧面换腿待用户定修法。 另：waiter_hawker 5 向完成（B1 身高 131、B2 朝向/蒸笼对、门禁 8/8 `bridge/gate_logs/20261206-202851`，侧面 A3 同上待修）；scholar_youth 正左扇子跳、背面扇子闪，重出中；dock_porter 正面/正左麻袋粘连邻帧，重出中。
- 2026-12-06 Claude：female_vendor 5 向完成（Vertex 出 18 张选 5；front 首轮篮子压到邻帧拆不开，提示词加「帧间留 30px 空隙」后重出）；B1 strict 通过（身高 129）、B2 目检朝向/篮子同手、B3 门禁 8/8（`bridge/gate_logs/20261206-193446`）。
- 2026-12-06 Claude：wuguan_disciple 补齐 front_left/left（Vertex 出 8 张选 2，left 首帧略偏 3/4）；沿用反重力的 front/back_left/back；B1 strict 通过（身高 134）、B2 目检 8 行朝向对、站姿由战斗架势改为放松、B3 门禁 8/8（`bridge/gate_logs/20261206-190901`）。
- 2026-12-06 Claude：用户把出图改为 Vertex AI（gemini-3.1-flash-image），剩余队列从反重力移到 Claude；新增 `tools/bridge/gen_walk_vertex.py`（出图+改图，每张记入 `bridge/vertex_spend.csv`）。elder_angler 5 向完成：出 32 张（含 6 张改图试验，约 2.14 美元），选 5 张，back_left 由朝右上候选逐帧镜像；B1 strict 通过（8 行身高 131–132）、B2 目检朝向/帽/竿稳定、B3 门禁 8/8（`bridge/gate_logs/20261206-185904`）。侧向 F2/F4 腿相近（与已通过的掌柜样张同），模型和改图都纠不过来，交用户定是否放宽 A3。
- 2026-12-06 巡检（Claude 验收）：wuguan_disciple 的 front/back_left/back 目检 A1–A4 通过（4 帧分离、洋红底、正常走路无举拳、朝向对、服饰同参考）；front_left、left 首轮 3 张备选均不合格（left 朝右、步态不交替），打回 1 次补图即 429，冷却改到 23:35。条目保持未勾，B1–B3 待 5 向到齐再做；git status 与派活前一致，未动 godot_project/。回复 `bridge/replies/20261206-182345_agy_full.md`、`20261206-183346_agy_full.md`。
- 2026-12-06 Antigravity：走路帧 `wuguan_disciple` 首轮 5 向各出 3 张备选，已存并通过 A1–A4 3 向至 `tools/art_raw_v2/sprites_walk/wuguan_disciple/{front,back_left,back}.png`（1376×768 RGB）；次轮补出 `front_left`、`left` 各出 0 张新备选即触发 `RESOURCE_EXHAUSTED` 429（`4h47m40s` 后重置，约 `23:25`），此 2 向仍缺，待办保持未勾。
- 2026-12-06 用户：地面样张「保留」。Claude 排上其余 7 张贴图（`bridge/tasks/textures.md`，按 ta_lock 统一 256×256，排在走路帧之后）；`install_ground_sample.py` 改为沿用原图材质代码和基础粗糙度，可通用于木/灰泥/石。
- 2026-12-06 Claude 验收：走路帧 wuguan_disciple 只出了 front 就 429（约 4h05m 后重置）；front 第 3 帧举拳高抬膝（参考图是战斗架势，被照抄了），A3 不过，已移到 `tools/art_raw_v2/sprites_walk/_rejected/`，条目保持未勾。另修正：`tools/bridge/make_walk_refs.py` 按 `panel_policies.json` 的 flip 摆正参考朝向（wuguan/elder/scholar/waiter 的左前、左原图朝右），7 人参考已重切；`walk_frames.md` 加「只照外观不照姿势」。
- 2026-12-06 Antigravity：走路帧 `wuguan_disciple` 仅完成 `front`（出 1 张备选并选定，已存 `tools/art_raw_v2/sprites_walk/wuguan_disciple/front.png`，1376×768 RGB，4 帧分离、高 696–701px 差 0.71%）；`front_left`、`left`、`back_left`、`back` 各出 0 张（首轮尝试均触发 `RESOURCE_EXHAUSTED` 429，约 `4h4m49s` 后重置），仍缺此 4 向，待办保持未勾。
- 2026-12-06 Claude 验收：地面样张通过并接进引擎。首版画成整套石板+砖缝，与着色器程序砖缝冲突（`wuxia_world_relief.gdshader:298-362`），改说明后重做为无缝石面细节（首版留底 `*_slab_v1_*`）；第二版超时未存盘，续聊存盘。接入：原三件套备份到 `tools/art_raw_v2/textures/_backup_original/`，`tools/bridge/install_ground_sample.py` 生成法线/rough；无头导入 OK，门禁 8/8；GPU `--capture-art` 7 机位亮度变化 0.000–0.001、爆白 0，室外画面 28–32% 像素变化（贴图生效）。等用户看图。
- 2026-12-06 Antigravity：按 `bridge/tasks/ground_sample.md` 第〇节修正重做无石缝连续青石表面样张 `ground_b_jiangnan_bluestone` 并落盘第三轮精修版（`tools/art_raw_v2/textures/ground_b_jiangnan_bluestone_{albedo,height,tile2x2_preview}.png`），256×256 无缝（四边 MAE LR=3.54 / TB=3.32）、28 色无抖动暖灰橄榄调（均值 RGB `[104.20, 99.88, 91.70]`，亮度 `0.3931` 差 `-0.08%`，`std=0.0339` 高于基准 `0.0305`）、高度 `125..185` 无连续深线；冷启复验 A2–A4 及 2×2 十字接缝通过、A1 尚余数处短凿痕与中低频斑团微弱 2×2 重复提示（接继指令直接保存本版），未改 `godot_project/`，待 Claude 验收并接进引擎跑 B 项。
- 2026-12-06 Antigravity：完成地面样张 `ground_b_jiangnan_bluestone`（`tools/art_raw_v2/textures/ground_b_jiangnan_bluestone_{albedo,height,tile2x2_preview}.png`），256×256 无缝（四边 MAE LR=0.64 / TB=0.70）、28 色无抖动平涂、均值亮度 0.3925（与基准 0.3934 差 -0.22%）、高度图与石缝 1:1 对齐；冷启独立复验 A1–A4 全通过，未改 `godot_project/`，待 Claude 接进引擎并跑 B 验收。
- 2026-12-05 电脑端 CC：素材样张接入。front/front_left/left/back_left 用 Vertex AI（gemini-3.1-flash-image，共 12 张）出图，侧向图逐帧镜像成朝左；`tools/build_wuxia_8dir_sprites.py` 加 `--walk-dir`（每行按站立帧定缩放、逐帧身高夹在 +2/−4 px），重建 `innkeeper_merchant_sheet*.png`（朝向检查 strict 通过，8 行身高 134–135）。7 套测试 0 FAIL；未提交，等用户看样。
- 2026-12-05 电脑端 CC 验收：素材样张首轮 back 通过（已转 png 存入 `tools/art_raw_v2/sprites_walk/innkeeper_merchant/back.png`），front/front_left/left/back_left 不过（照抄 5 人转身图、朝向漂移），生图配额 429 中断；已切好单姿势参考 `tools/art_raw_v2/sprites_walk/_refs/`，git status 与派活前一致。回复 `bridge/replies/20261205-210412_agy_work.md`。
- 2026-12-05 Antigravity：尝试生成 `innkeeper_merchant` 5 向 4 帧走路样张（共出 14 张 `.jpg` 备选存 `brain/2dcdd0b0-dc57-4a63-b474-de506ba37252/`）；`back` 有 1 张 4 帧同向达标（`innkeeper_merchant_back_walk_v2_cand2_1796476039603.jpg`），其余 4 向返工时触发 `generate_image` HTTP 429 配额耗尽（约 4h56m 后重置），且 `work` 模式无复制转 PNG 手段，未写入 `tools/art_raw_v2/sprites_walk/innkeeper_merchant/*.png`。
- 2026-12-05 巡检（Claude 验收）：Antigravity 核对 `用户要求清单.md` 第 48–52 条，结论 48/51/52 部分落实、49/50 证据不足（`docs/` 不在只读范围）；另指出室外夜战无专项曝光门禁（`wuxia_gate_runner.gd:2481`）。验收：git status 与派活前快照一致、两文件哈希未变，抽查 7 处引用属实；首轮因调用 MCP 被拒无产出，打回 1 次。回复 `bridge/replies/20261205-203946_agy_review.md`。
- 2026-12-05 Antigravity：核查 `收口轮_交接板.png` 与 `deliverables/closeout_review_20261204/` 后修正 `项目状态.md` 第 31、48 行（第 31 行改为终版总展板未做并附依据，第 48 行改为指向第 12 行遗留 P2 各项）。
- 2026-12-05 Claude：搭好桥（`tools/bridge/ask_claude.ps1`、`.agents/rules/claude_bridge.md`、`.agents/workflows/ask-claude.md`、本交接板）。

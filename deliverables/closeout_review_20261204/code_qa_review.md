# 《青溪寒刃》收口轮 · 地面方案 B 落地：冷启独立代码 / QA / 需求审查

- 审查日期：2026-12-04
- 审查方式：全程只读；只跑无头 Godot，串行执行；没有读 `项目状态.md` 和 `docs/history.md` 来取结论
- 本轮改动的认定方法：把 `deliverables/backup_stage2_pre_groundB_20261204/` 和当前文件逐一 diff，对贴图做 sha256，对改前改后的同机位截图做像素对比
- 我复跑的原始输出：`deliverables/closeout_review_20261204/code_qa_logs/`（含 summary.txt、静检、编译、6 套回归日志，以及 4 张证据裁切图）

---

## 结论

**VERDICT: FAIL**（0 条 P0、2 条 P1。其中 1 条是本轮引入，另 1 条是既有问题，被本轮放大）

**gate_ok: true**（我亲自复跑的静检、编译和 6 套回归全部通过，见第 4 节）

判 FAIL 的主要原因：本轮把 `qingxi_pbr/` 里的 7 组共享贴图全量替换，同时把着色器默认值改成 `2`。这样做的实际影响不止地面，还改到了**全部建筑的屋顶、墙裙、台基、门槛、窗台**（这些部件走的是剖切材质，当初的预览没有覆盖到）。所以现在的成品和用户拍板时看到的方案 B 预览不一致，而这一点在交付中没有说明、也没有给出对比证据。代码本身没有崩溃，门禁也全绿。修复成本不高，见 P1-1 的建议修法。

---

## 1. 本轮 diff 概要（已核实）

| 文件 | 改动 | 核实结果 |
|---|---|---|
| `shaders/r34_wuxia/wuxia_world_relief.gdshader:27` | `ground_style_mode` 默认值 `0 → 2` | 属实 |
| 同上 `:369-374` | 画舫渡（`in_yanyu`）碎石带在 `lx < -38` 处乘 0.76，到 `-33` 渐隐 | 属实 |
| 同上 `:482, :497-500, :523` | 烟雨积水处，在 `x≥110` 且 `\|z\|≤3.9` 的范围加琥珀色 EMISSION，并抬高 spec | 属实 |
| `scripts/crpg/wuxia_yanyu_chunk_builder.gd:184-185` | 删除 `YanyuMossPatches_MM`、`YanyuPlazaStoneRunners_MM` | 属实。`curb_bm` 在 :112/:118 仍在使用，没有悬空变量；全工程（含 tests 和存档代码）已无引用 |
| `scripts/crpg/wuxia_gate_runner.gd:2369-2374` | `_stage2_set_ground_mode` 固定读取 `qingxi_pbr/` | 属实 |
| `assets/textures/qingxi_pbr/` | 21 张 PNG（7 组 × 3）替换为 256px | sha256 与备份的 `stage2_preview_b` **21/21 一致**；rough 通道的 alpha 标志（200/128/255）与旧版一致 |
| `.import` / `.godot/imported` | 重新导入 | 21 个 `.import` 的 `source_md5` 与现有 PNG **全部一致**，dest `.ctex` 都在，参数和旧导入一致（lossless、无 mipmap） |
| `stage2_preview_a/`、`stage2_preview_b/` | 已删除 | 目录已不存在，`.tscn/.tres/.gd/.gdshader` 中没有残留引用；残留情况见 P2-6 |
| `qingxi_crpg_scene.gd` | 无改动（与备份 diff 一致） | — |

---

## 2. P0

无。

---

## 3. P1

### P1-1【本轮引入】全量替换共享贴图改到了建筑屋顶、墙裙、台基、门槛，成品与用户拍板的 B 预览不一致，且没有披露

**位置**
- `assets/textures/qingxi_pbr/jiangnan_{slate_tile,embankment_stone,plinth_curb,...}`
- `scripts/crpg/wuxia_chinese_building_kit.gd:1863`（`roof_tex` 默认 `jiangnan_slate_tile`）
- `wuxia_qingxi_blueprint.gd` 和 `wuxia_yanyu_blueprint.gd` 中 19 栋建筑的 `roof_tex`
- `wall_tex: jiangnan_embankment_stone`
- `wuxia_material_batcher.gd:242`（`get_cutaway_group_mat` 的结果存在 `group_mats` 里，**不在** `_mat_cache` 里）

**问题**
- 这 7 个贴图键并不只用于地面：
  - `jiangnan_slate_tile` 在 `CC0_TEXTURE_SOURCES.md` 里本来就登记为「江南小青瓦黛瓦**屋顶**」。
  - `embankment_stone` 和 `plinth_curb` 用在墙体、墙裙、屋脊、窗台、门槛、石碑面、拱桥、盐窖墙等处（grep 出 60 多处调用）。
- 预览用的 `_stage2_set_ground_mode` 只替换了 `_batcher._mat_cache` 里的材质。剖切建筑外壳走 `get_cutaway_group_mat`，用的是 `group_mats`，预览时**没有被替换**，仍然显示旧的 1024 贴图。
- 全量替换后，这些部件第一次换成了 B 贴图。用户看到的对比板里没有这个效果。

**证据**（同机位、同光照，右半画面差值为 0.000，可以排除光照漂移；裁切图在 `code_qa_logs/`）
- `roof_pair.png`：画舫渡当铺屋顶的亮度 **0.147 → 0.126（−14.1%）**，瓦面细节明显变平。
- `well_pair_full.png`：门槛台阶从斑驳花岗岩变成灰色分块条石；墙根台基带从深色碎石苔带变成蓝灰块石。
- 雨夜对比中，左侧屋顶亮度 −6.8%。
- 比较的两张图：
  - 改前：`backup_.../prev_gate_reports/stage2_compare_before/gredo_2_yanyu_street_dry_optB.png`
  - 改后：`deliverables/stage2_groundB_final/gredo_2_yanyu_street_dry_final.png`

**影响**
- 这违反了「先审后装」和拍板边界（rubric 第三节第 5 条）。
- 它也属于共享组件改动外溢到老地图和建筑（rubric 第三节第 3 条）。
- 两个城镇的全部屋顶、墙基都受影响。

**建议修法**（二选一）
- (a) 补拍建筑特写的旧版和新版对比（屋顶、墙裙、门槛、盐窖墙、拱桥），向用户披露，由用户确认。
- (b) 把地面专用贴图拆成新的键（例如 `ground_b_*`），只让地面网格引用；屋顶、墙体的键恢复旧版，或者另做降采。

同时要修正汇报口径：「qingxi_pbr 全量替换」实际影响的是全部建筑外壳，不只是地面。

### P1-2【既有问题，本轮没有修复，也无法归因】GPU 门禁没有任何曝光断言，当前成品镜头里有多张违反 ta_lock 双向曝光红线

**位置**
- `scripts/crpg/wuxia_gate_runner.gd:1925-1947`（`all_m6_ok`）
- 同文件 `:2317-2338`（`all_ch1_ok`）

两处都只检查 FPS、Mesh 数量和功能布尔值。`_measure_shot_exposure`（:2484）只在 stage2 对比门禁里使用。

**证据**（我按 rubric 口径对当前 `m6_shots` 和 `ch1_shots` 逐张计算的结果）

| 镜头 | mean_luma | 门槛 |
|---|---|---|
| `ch1_04_flower_boat_2f_cutaway` | **0.150** | 低于全局 0.16 |
| `ch1_03_flower_boat_1f_cutaway` | 0.178 | 低于室内 0.24 |
| `ch1_06_watergate_hall_cutaway` | 0.187 | 低于室内 0.24 |
| `m6_07_inn2f_battle_encounter` | 0.197 | 低于室内 0.24 |
| `m6_08_cellar_battle_encounter` | **0.095**（dark_ratio 0.216，接近 0.25 上限） | 低于全局 0.16 |
| `ch1_10` / `ch1_10b` 战斗 | 0.124 / 0.132 | 低于全局 0.16 |

- ROI 过曝全部低于 1.5%，这一项合规。
- 本轮把盐窖墙（`embankment_stone`）和墙裙（`plinth_curb`）换成了 B 贴图，可能影响盐窖的亮度。但改动前的 m6 和 ch1 截图已经被覆盖，备份里没有留存，所以**无法做同机位归因**。

**建议修法**
- 在 `run_m6_capture_gate` 和 `run_ch1_capture_gate` 中，对每张非 UI 模态的镜头调用 `_measure_shot_exposure`，按「室外 ≥0.16、室内 ≥0.24、dark_ratio <0.25、ROI >0.96 的比例 <1.5%」断言，并计入 `all_*_ok`。
- 以后备份时把上一版门禁截图一起留存。

---

## 4. 亲自复跑门禁（串行、无头，Godot 4.7.2 console）

| 步骤 | 结果 | 用时 |
|---|---|---|
| `check_godot_project.py godot_project` | `Summary: 0 errors, 0 warnings in 674 files checked`，exit 0 | — |
| `check_scripts_compile.gd` | `scripts checked: 38, broken: 0`，exit 0 | 2s |
| test_stage1_polish | 11 PASS / 0 FAIL，exit 0 | 12s |
| test_ch2_ch3_dryrun | 4 PASS / 0 FAIL，exit 0 | 13s |
| test_m55_crpg_regression | 17 PASS / 0 FAIL，exit 0 | 9s |
| test_m6_quest_party | 12 PASS / 0 FAIL，exit 0 | 10s |
| test_m6_complete | 12 PASS / 0 FAIL，exit 0 | 19s |
| test_ch1_yanyu | 16 PASS / 0 FAIL，exit 0 | 15s |

正则扫描 `SCRIPT ERROR|ERROR:|leaked|resources still in use|ObjectDB`：**0 命中**。

唯一一条 WARNING 是 test_stage1_polish 故意构造的未知动作 `totally_nonexistent_action_xyz`，属于测试设计的预期输出，不是问题。

我的结果和作者 `raw_logs/test_*.log` 中的计数一致。

**说明**：无头模式用的是 dummy 渲染器，**不会编译 .gdshader**。所以这 6 套回归对本轮着色器改动没有任何覆盖（见 P2-8）。着色器能否编译，只能靠 GPU 日志佐证：`gpu_m6_final.log` 和 `gpu_ch1_final.log` 里没有 shader 错误，也没有泄漏行。

### GPU 门禁审读（我不能跑 GPU，以下基于原始日志和报告）

| 指标 | 本轮前（prev_gate_reports） | 本轮后 | 判定 |
|---|---|---|---|
| ch1 explore_avg_fps | 102.0（12-04 14:32） | 166.6 / 167.8（两次运行） | 不低于本轮前 ✓ |
| M6 explore_avg_fps | 109.0（**12-03 00:29**，基线偏旧） | 186.7 / 185.7（两次运行） | ✓ |
| Mesh 峰值 | 900（watergate） | 900 | < 950 ✓ |
| ch1 draw_calls / primitives | 444 / 167886 | 442 / 167772 | −2 draw，与删除 2 个 MultiMesh 吻合 ✓ |
| mesh_after_encounters（M6） | 707 | 721 / 723 | 波动 +14～16，属于 VFX 时序抖动，没有超限 |

**FPS 从约 105 涨到约 170–186，这个读数基本可信。** 理由如下：
1. 两次独立运行的结果相差在 1% 以内。
2. draw call 和图元几乎不变，变化的只有贴图分辨率。而全工程贴图**都没有生成 mipmap**（`mipmaps/generate=false`，54/54 个 `.import` 都是这样）。1024² 贴图在远处缩小采样时会严重打满纹理缓存，换成 256² 后带宽降到约 1/16，在笔记本 RTX 3060 上带来大幅提升是合理的。
3. 有一个中间数据点佐证：13:58 的 `stage2_compare_metrics.json._perf_rain_optB_fps = 144.7`。那次是同一画舫渡街，只有 batcher 材质换成了 256px，剖切外壳还是 1024。本轮把剖切外壳也换成 256px 后升到 168，趋势一致。

**测法的局限**（既有问题，见 P2-1）：
- 只统计 120 帧的平均值，没有 p95/最大帧，无法发现尖峰。
- capture 模式下 `_physics_process` 整体被跳过（`qingxi_crpg_scene.gd:7833-7834`），CPU 侧的游戏逻辑成本没有计入，绝对值偏乐观。
- M6 的基线是两天前测的。

由于前后测法相同，相对比较仍然成立。另外，ch1 的测速段落在画舫渡街，此时 `_snap_seamless_at` 已经激活烟雨（:8920-8924），所以「雨雾下的性能」确实被覆盖了。

---

## 5. P2

1. **【既有】FPS 测法偏乐观**：
   - 只看均值，没有 p95/max，违反 rubric「严禁静默丢弃极端卡顿帧」。
   - capture 模式跳过 `_physics_process`（`qingxi_crpg_scene.gd:7834`）。
   - 位置：`wuxia_gate_runner.gd:1673-1688`、`:2024-2043`。
   - 建议：记录 frame_ms 的 p95、max，并断言 max 低于某个上限；测速段临时允许执行 physics。
2. **【本轮上线】`ground_style_mode=2` 默认对所有使用该着色器的材质生效**：分区逻辑（主路条石、广场 45° 方砖、路缘石、碎石带、0.76m 网格）**没有 y 高度限制，也没有逐材质的开关**（`wuxia_world_relief.gdshader:166-241`），只要是「石材标志 alpha=200 且朝上」的面都会套用。
   - 本轮受影响的实例：
     - 盐窖地面 `interior_cellar_stone`，y=−3.4，世界 X[−42,−20]：x∈[−25.6,−20] 段会被判成南北主路条石，x≈−25.68 处会出现一条路缘石带，其余部分是 0.76m 网格。
     - `interior_timber_floor` 的深色木桌面和摊位（`wuxia_npc_life.gd:64`、`wuxia_stealth_thievery.gd:1765`）也会被铺上石砖纹。
   - 目前截图里看不出明显问题（乘法叠加、对比度低），但这是公共着色器的隐性影响面。
   - 建议：着色器默认值回到 0，只在 `get_world_mat` 对地面键显式设为 2；或者在着色器里加 `abs(v_world_pos.y - 地面高度) < 0.35` 的门控。
3. **【本轮引入】暖反光不区分昼夜，也不跟灯笼位置挂钩**（`:497-500, :523`）：
   - 烟雨天气在画舫渡**白天也启用**（`_apply_yanyu_default_rain_weather`），这条琥珀色 EMISSION 在白天雨景同样存在。
   - 它覆盖整条东西主街，不只是「左侧」。
   - 实测效果：雨夜街面亮度 +10～12.5%，R−B 略偏暖，没有过曝。需求要求「补强」，这一点已满足。
   - 建议：乘以 `rain_dusk` 或昼夜混合系数，并按灯笼距离衰减，或者改用 uniform 传入灯笼位置。
4. **【本轮引入】水井角压暗的范围偏大**（`:371-374`）：作用于 `lx < −38` 的全部碎石带，包括西巷整条和南北墙根，不只是井角。实测屏幕亮度 −10.1%～−11.5%，落在 10–15% 的要求范围内 ✓。建议加 lz 范围约束。
5. **【本轮引入】对比门禁的标签现在会误导**：`run_ground_redo_compare_gate`（:2713 起）、`run_stage2_compare_gate`（:2542）、`run_rain_waterb_confirm_gate` 仍然输出 `*_old / *_optA / *_optB`，但三种模式现在读的都是 B 贴图，「old」实际上是「B 贴图 + 旧着色路径」。而且输出会**覆盖** `deliverables/stage2_compare/` 里用户拍板依据的原图。`_stage2_set_ground_mode` 里对已删除 MultiMesh 的 `find_child` 也成了死代码（:2393-2398）。代码中没有任何提示，只在项目状态文档里提过。
   - 建议：在函数开头 `push_warning` 并直接返回，或改写到新目录、改用新标签。
6. **【本轮引入】预览目录的残留**：
   - `.godot/imported` 中有 **42 个孤儿 `.ctex`/`.md5`**（两个预览目录 × 21 张）。
   - `tools/build_stage2_ground_previews.py:18-19` 仍会往已删除的 `stage2_preview_a/b` 写入，再运行会把目录重新建回 `res://`。
   - 这两项都不影响运行。
7. **【本轮引入】备份不完整**：
   - 只备份了旧地面贴图的 PNG，没有备份对应的 `.import`；回滚时需要重新导入，uid 也会变。
   - 没有备份改动前的 `m6_shots` / `ch1_shots`，导致 P1-2 无法归因。
   - `SHA256SUMS.txt` 把自身也列了进去，`sha256sum -c` 必定 1 项 FAILED（其余 109 项 OK）。
8. **【既有，本轮更突出】本轮改动没有自动化覆盖**：6 套回归都是无头运行，不编译着色器，也没有任何断言检查「`YanyuMossPatches_MM` 已不存在」「默认 `ground_style_mode`」「地面截图的曝光」。建议在 ch1 GPU 门禁里加：MM 节点不存在的断言，以及 gredo 三机位的曝光断言。
9. **【既有】全工程贴图都没有 mipmap**（54/54 个 `qingxi_pbr` 的 `.import`）：着色器 `textureLod(rough_tex, uv, 5.0)` 取标志位，以及 `filter_linear_mipmap_anisotropic` 都形同虚设，远景会闪烁。这也是 FPS 大幅波动的根因。剩下的 1024px 贴图（interior_*、stucco、pillar、`r33_relief/*`）仍然在付这个成本。
10. **【本轮落地，属设计层面】TA 锁定的像素密度没有达标**：ta_lock 锁定世界 PPU 为 48～64 px/m。B 贴图是 256px，配合 `world_tile_m` 1.2～3.4 m，实际是 **75～213 px/m**，多数在 107～142 px/m，约为锁定值的 2 倍。比旧版的 512 px/m 已经好很多，但仍未达标。建议由 TA 拍板：要么放宽锁定值，要么把地面铺贴尺寸调到 4～5 m。
11. **【既有】原收口任务书要求的「66 张 1024px 共享贴图降采」只完成了 21 张**：其余 1024px 贴图仍在，包括 interior_*、stucco、crimson_pillar、forged_iron、carpet，以及 `r33_relief` 的 1024 系列。本轮用户只要求替换为方案 B，所以不算本轮遗漏，但需要列入后续。
12. **【既有】`qingxi_pbr/CC0_TEXTURE_SOURCES.md` 的溯源已过期**：其中仍写 7 组贴图为「Poly Haven 1024×1024」，现在实际是 256px 程序生成或降采的 B 版本（`tools/build_stage2_ground_previews.py`）。建议更新溯源和许可说明。
13. **【既有】死代码**：`qingxi_interiors.gd`、`qingxi_craft_dressing.gd` 都引用了 `wuxia_world_relief`，但全工程没有加载它们（没有 `load`、`preload`，也没有 `class_name` 被使用）。如果以后启用，它们的材质会直接吃到 mode 2，而且 `qingxi_interiors` 的客栈原点 X=200 会落进 `in_yanyu` 分区。建议删除，或标注废弃。
14. **【既有】运行期代码里有较多 `_capture_mode` 分支**：例如 `_physics_process` 整段跳过（:7834）、`_unhandled_input` 跳过（:6860）、战斗站位强制重定位（:3890）。这些不是 `if not _testing` 型的假通过，但会让 GPU 门禁的行为偏离真实游玩。本轮没有新增。

---

## 6. 反放水核查结论

| 项 | 结论 |
|---|---|
| `if not _testing` 跳运行期分支 | 6 套测试和 3 个门禁里都没有发现。`_capture_mode` 分支是既有问题（P2-14），本轮没有新增 |
| 瞬移冒充行走 | FPS 测速段使用 `_step_exploration_movement` → `move_and_slide`，是真实行走 ✓。`_snap_seamless_at` 和 `party[i].position =` 只用于摆拍和单元测试的初始布置，没有被当作「行走」验收 |
| 宽松断言 / 吞错误 | 测试的退出码都和 `_failed` 绑定（`quit(0 if _failed==0 else 1)`）✓。没有 `or true` 或 `--quit-after`。门禁缺少曝光断言（P1-2），FPS 只看均值（P2-1） |
| `--capture-ground-compare` 在预览目录删除后的行为 | 能运行，但会输出名不副实的 old/optA/optB，还会覆盖用户拍板用的证据图，代码内没有任何提示（P2-5） |
| 原始日志真实性 | `raw_logs/gpu_m6.log` 与 `gpu_m6_final.log`、`gpu_ch1*.log`、`gpu_ground*.log` 是不同的两次运行（报告数值有微小差异），不是复制品 ✓。`m6_shots/gpu_m6_final.log` 与 `raw_logs/gpu_m6_final.log` 的 md5 一致 ✓ |

---

## 7. 需求逐条核对表

| # | 要求（来源） | 状态 | 依据 |
|---|---|---|---|
| 1 | 选地面方案 B（用户 12-04 晚） | ✓ | 21/21 张与 `preview_b` 的 sha256 一致；默认 mode=2 |
| 2 | 先备份 | 部分完成 | 有备份和 SHA 清单；但缺 `.import`、缺改前门禁截图，SUMS 把自身列入（P2-7） |
| 3 | 全量替换 `qingxi_pbr/` 并启用 B | 有偏差 | 替换和启用都已完成，但外溢到建筑屋顶和墙体，没有披露（**P1-1**） |
| 4 | 画舫渡水井角碎石压暗 10–15% | ✓（范围偏大） | 实测 −10.1%～−11.5%（P2-4） |
| 5 | 烟雨夜景左侧主街湿面暖反光补强 | ✓（附带白天也生效） | 街面亮度 +10～12.5%，偏暖，0% 过曝（P2-3） |
| 6 | 清理两个预览目录 | ✓（有残留） | 目录已删，0 处引用；剩 42 个孤儿 `.ctex`，生成脚本仍指向旧目录（P2-6） |
| 7 | 跑 6 套回归 | ✓ | 我复跑 6/6 全部通过，0 错误、0 泄漏 |
| 8 | 跑 GPU 门禁（m6 + ch1） | ✓（门禁偏弱） | 日志和报告都通过；缺曝光断言（P1-2） |
| 9 | 性能不低于本轮前（雨雾下降 ≤10%） | ✓ | ch1 102→167.8，M6 109→185.7；读数可信度见第 4 节 |
| 10 | Mesh < 950 | ✓ | 峰值 900 |
| 11 | 简短汇报 | 不在本审查范围 | — |
| R1 | 存档兼容 | ✓ | 本轮没有改存档代码；删除的 MM 不在存档里；m6_complete 和 ch1 的存读档用例通过 |
| R2 | 不改数值和检定门槛 | ✓ | 只改了 3 个代码文件和贴图，`data/` 没有改动 |
| R3 | 不做第二章内容 | ✓ | `test_ch2_ch3_dryrun` D0 隔离通过 |
| R4 | 活跃 `.gdshader` ≤ 15 | ✓（正好 15） | 磁盘上共 19 个；主入口 `qingxi_crpg_m0.tscn` 链路引用 15 个；`godray`、`ground_macro`、`post_grade`、`water` 只被旧场景 `qingxi_town` / `wuxia_pilot` 引用。本轮没有新增 |
| R5 | ta_lock 世界 PPU 48–64 px/m | ✗（设计层面） | 实际 75–213 px/m（P2-10） |
| R6 | ta_lock 双向曝光 | ✗（既有） | P1-2 |
| R7 | 先审后装 / 拍板边界 | ✗ | P1-1 |

---

```json
{
  "verdict": "FAIL",
  "gate_ok": true,
  "p0": [],
  "p1": [
    {"id": "P1-1", "introduced": "本轮引入", "file": "assets/textures/qingxi_pbr/jiangnan_{slate_tile,embankment_stone,plinth_curb}*; scripts/crpg/wuxia_chinese_building_kit.gd:1863; scripts/crpg/wuxia_material_batcher.gd:242", "issue": "全量替换共享贴图键外溢到所有建筑屋顶、墙裙、台基、门槛（剖切材质在预览时没有被替换），成品与用户拍板的 B 预览不一致（同机位屋顶亮度 -14.1%，门槛和台基纹样改变），未披露", "fix": "补拍建筑特写旧版/新版对比交用户确认；或把地面贴图拆成独立键，屋顶和墙体键恢复旧版"},
    {"id": "P1-2", "introduced": "既有（本轮未修，无法归因）", "file": "scripts/crpg/wuxia_gate_runner.gd:1925-1947,2317-2338", "issue": "M6/ch1 GPU 门禁没有曝光断言；当前 ch1_04=0.150、m6_08=0.095、多张室内镜头 <0.24，违反 ta_lock 双向曝光", "fix": "门禁对非模态镜头调用 _measure_shot_exposure 并计入 all_*_ok；备份时保留上一版截图"}
  ],
  "p2": [
    {"id": "P2-1", "introduced": "既有", "file": "wuxia_gate_runner.gd:1673-1688,2024-2043; qingxi_crpg_scene.gd:7834", "issue": "FPS 只看 120 帧均值，没有 p95/max；capture 模式跳过 _physics_process"},
    {"id": "P2-2", "introduced": "本轮上线", "file": "wuxia_world_relief.gdshader:27,166-241", "issue": "mode=2 默认对全部石材朝上面生效，没有 y 门控或逐材质开关（盐窖 y=-3.4 地面、桌面也被铺路纹）"},
    {"id": "P2-3", "introduced": "本轮引入", "file": "wuxia_world_relief.gdshader:497-500,523", "issue": "暖反光白天雨景也生效，覆盖整条街，与灯笼位置无关"},
    {"id": "P2-4", "introduced": "本轮引入", "file": "wuxia_world_relief.gdshader:371-374", "issue": "井角压暗作用于 lx<-38 的全部碎石带（实测 -10~-11.5%，达标但范围偏大）"},
    {"id": "P2-5", "introduced": "本轮引入", "file": "wuxia_gate_runner.gd:2369-2398,2542,2713", "issue": "对比门禁标签 old/optA/optB 名不副实，并会覆盖拍板证据图；含死代码"},
    {"id": "P2-6", "introduced": "本轮引入", "file": ".godot/imported; tools/build_stage2_ground_previews.py:18-19", "issue": "42 个孤儿 ctex；生成脚本仍写入已删除的预览目录"},
    {"id": "P2-7", "introduced": "本轮引入", "file": "deliverables/backup_stage2_pre_groundB_20261204/", "issue": "备份缺 .import 和改前门禁截图；SHA256SUMS 把自身列入"},
    {"id": "P2-8", "introduced": "既有", "file": "godot_project/tests/*", "issue": "无头回归不编译着色器，本轮改动没有自动化断言覆盖"},
    {"id": "P2-9", "introduced": "既有", "file": "assets/textures/qingxi_pbr/*.import", "issue": "全工程没有 mipmap；textureLod 标志位与各向异性过滤失效，远景闪烁"},
    {"id": "P2-10", "introduced": "本轮落地", "file": "ta_lock.md vs world_tile_m", "issue": "B 贴图像素密度 75-213 px/m，超出锁定的 48-64"},
    {"id": "P2-11", "introduced": "既有", "file": "assets/textures/qingxi_pbr, r33_relief", "issue": "原任务书 66 张 1024px 降采只完成 21 张"},
    {"id": "P2-12", "introduced": "既有", "file": "qingxi_pbr/CC0_TEXTURE_SOURCES.md", "issue": "溯源文档仍写 Poly Haven 1024，已过期"},
    {"id": "P2-13", "introduced": "既有", "file": "scripts/crpg/qingxi_interiors.gd; qingxi_craft_dressing.gd", "issue": "未被加载的死代码引用 relief 着色器，若启用会吃到 mode 2"},
    {"id": "P2-14", "introduced": "既有", "file": "qingxi_crpg_scene.gd:3890,6860,7834", "issue": "运行期 _capture_mode 分支让门禁行为偏离真实游玩"}
  ]
}
```

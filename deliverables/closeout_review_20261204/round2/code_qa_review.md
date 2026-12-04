# 《青溪寒刃》收口轮 Round 2 · 冷启动独立代码 / QA / 需求审查

- 审查日期：2026-12-04
- 审查范围：本轮「拆槽位 + 亮度」改动。改动范围通过对比 `deliverables/backup_round2_pre_split_20261204/` 与当前工程得到，没有使用作者的自述材料。
- 本人复跑日志：`round2/code_qa_logs/`。包括 check_project、compile、6 套测试，以及一份只读曝光探针 `expo_probe.gd`/`.log`。所有 Godot 进程都是无头模式，串行执行。

---

## 0. 结论

**VERDICT：FAIL**（0 条 P0、3 条 P1，3 条都是本轮引入；另有 12 条 P2）

**gate_ok：false**
- 机械复跑全部通过：check_project 0 错 0 警告；compile 38 个脚本 0 broken；6 套测试共 72 PASS / 0 FAIL，正则扫描无命中。
- GPU 报告按它自己的口径也全部通过：m6 136.9 FPS，ch1 146.9 FPS，Mesh 峰值 902。
- 但新曝光门禁把画舫战（ch1_10、ch1_10b）归为「室外」。代码本身把这场战斗当作室内剖切处理。按室内口径（0.24），这两张只有 0.192 / 0.196，不达标。所以「夜战已修到下限以上」这个结论不成立（见 P1-3）。

本轮的主体工作是做对了的：
- 21 张旧贴图与 legacy 备份逐字节一致；
- 方案 B 改为独立的 `ground_b_*` 贴图键；
- 着色器默认值恢复为 0；
- 青溪广场左下的直缝已修掉；
- 稳态下室内和地窖的亮度都达标；
- 备份完整。

判 FAIL 的原因有三条：
1. 曝光改用了相机乘数，并且做了慢插值，导致进出地窖时出现约 0.5 秒的爆白闪烁或黑屏。capture 模式会直接跳到目标值，所以门禁看不到这个问题（P1-1）。
2. 地窖顶板这块地面同时充当西大街和码头地面，但它走的是剖切材质，没有接上铺装材质。结果在序章主线区域出现了 B 与旧贴图之间的硬直缝（P1-2）。
3. 曝光门禁把画舫室内战归为室外（P1-3）。

---

## 1. 复跑结果（原始日志在 `round2/code_qa_logs/`）

| 项 | 结果 | 正则 `SCRIPT ERROR\|ERROR:\|leaked\|resources still in use\|ObjectDB` |
|---|---|---|
| check_godot_project.py | Summary: 0 errors, 0 warnings in 680 files，exit=0 | 0 |
| check_scripts_compile.gd | scripts checked: 38, broken: 0，exit=0 | 0 |
| test_stage1_polish | 11 PASS / 0 FAIL，exit=0，12s | 0（2 条 WARNING 是测试刻意构造的未知动作，属预期） |
| test_ch2_ch3_dryrun | 4 / 0，exit=0，15s | 0 |
| test_m55_crpg_regression | 17 / 0，exit=0，9s | 0 |
| test_m6_quest_party | 12 / 0，exit=0，11s | 0 |
| test_m6_complete | 12 / 0，exit=0，20s | 0 |
| test_ch1_yanyu | 16 / 0，exit=0，15s | 0 |
| expo_probe（本人写的只读探针，`--fixed-fps 60`） | 见 P1-1 | 0 |

### GPU 门禁审读

GPU 门禁未亲自复跑，审读的是 `round2/raw_logs/gpu_*.log` 和三份 json。

| 指标 | 改前（backup shots_*） | 改后 | 要求 | 判定 |
|---|---|---|---|---|
| m6 explore_avg_fps | 185.7 | **136.9** | ≥100 且 ≥98.1（109×90%） | ✓（比改前降 26%，见 P2-9） |
| ch1 explore_avg_fps | 167.8 | **146.9** | ≥100 且 ≥91.8（102×90%） | ✓（降 12%） |
| Mesh 峰值 | 900 | 902（watergate） | <950 | ✓ |
| draw_calls | 442 | 444 | — | 多出的 2 个来自铺装材质和旧材质拆成两个批次键，合理 |
| exposure_floor_ok | 无此断言 | m6 11/11、ch1 11/11 通过 | — | 口径有问题，见 P1-3 |

GPU 日志中没有 ERROR、WARNING 或泄漏行，但日志没有记录进程退出码（见 P2-3）。

我用独立的 numpy 脚本复算了全部 36 张 m6/ch1 截图。复算的 mean_luma、dark_ratio、ROI 爆白比例与 json 逐项一致，说明报告数值没有被篡改。

---

## 2. P0

无。

---

## 3. P1

### P1-1【本轮引入】情境曝光用慢插值的相机乘数，进出地窖时整屏爆白或黑屏约 0.5–1 秒；capture 模式直接跳值，门禁看不到这个问题

- **位置**：
  - `scripts/crpg/qingxi_crpg_scene.gd:126-131`：常量 `CTX_EXPOSURE_CELLAR := 6.2`；
  - `qingxi_crpg_scene.gd:984-993`：`_update_context_exposure`，以 `lerpf(..., delta*4.0)` 慢插值，并在 `if _capture_mode:` 分支直接跳到目标值；
  - `qingxi_crpg_scene.gd:8072-8073`：地窖楼层一翻转就在同一帧调用 `_apply_lighting_mood`，灯光瞬间切换。
- **问题**：地窖需要 6.2 倍曝光，地面只需要 1.0–1.35 倍（室内）。场景灯光是在一帧内切换的，而曝光乘数要按时间常数约 0.25 秒慢慢追上去：
  - 出地窖：前几帧是以约 6 倍曝光渲染日光室外或药铺一楼，整屏发白；
  - 进地窖：前几帧只有应有亮度的约 22%，接近全黑，然后再慢慢亮起来。
  - 在 capture 模式下 `_ctx_exposure_mult = tgt` 直接到位，所以 GPU 门禁只能拍到稳态，永远拍不到这段过渡。这属于 rubric 第三节第 2 条所说的「测试分叉」。
- **证据**：`code_qa_logs/expo_probe.log`。这是正常游玩路径（`capture_mode=false`），60 FPS 下逐帧记录的 exposure_multiplier：
  ```
  ENTER_CELLAR: 1.35 1.67 1.97 2.25 2.52 2.76 2.99 3.21 3.41 3.59 ... 5.87（40 帧后仍未到 6.2）
  EXIT_TO_PLAZA: 5.85 5.53 5.23 4.95 4.68 4.44 4.21 3.99 3.79 3.61 ... 1.33   | floor=1 cellar_light=false sun=2.0
  ```
  出地窖第 1–10 帧，日光（sun=2.0）同时乘了 5.9→3.6 倍曝光。参照改前测得的地窖原始亮度 mean 0.093（乘数 1.0），进地窖前约 10 帧接近死黑。
- **修法**（任选其一，推荐 a）：
  - a. 把地窖的亮度补偿做进 `_apply_lighting_mood` 的地窖分支，即调高 ambient、火把能量或 `tonemap_exposure`。这样亮度和灯光在同一帧切换，相机乘数只保留给室内 ib 渐变（ib 本身已经被剖切系统平滑过，不需要再插值）。
  - b. 保留乘数，但在 `_apply_lighting_mood`、`start_named_encounter`、`_exit_battle_clean` 结尾直接执行 `_ctx_exposure_mult = _context_exposure_target()`，在离散状态切换时跳值，只在 ib 连续变化时插值。同时删掉 `_capture_mode` 分支，让门禁与实际游玩走同一条路径。
  - c. 新增一条无头测试：模拟进出地窖、战斗开始和结束，断言相邻帧之间（乘数 × 场景照度）的变化不超过 1.25 倍。

### P1-2【本轮引入】盐窖顶板这块地面就是西大街和码头一带的路面，但走的是剖切材质，没有接铺装 B，主线区域出现 B 与旧贴图的硬直缝

- **位置**：
  - `scripts/crpg/wuxia_chinese_building_kit.gd:2715-2718`：`_add_cut_box(..., "cellar_ceiling", ..., "jiangnan_alley_cobble", ...)` 经 `get_cutaway_group_mat` 走 `wuxia_cutaway_wall.gdshader`，没有 `ground_style_mode`；
  - `scripts/crpg/wuxia_qingxi_chunk_builder.gd:300-303`：注释写明西大街在 Z[+17..+35] 段「because cellar_ceiling provides it」，铺装路面在这一段是空缺的。
- **问题**：本轮把 `jiangnan_alley_cobble` 恢复成 1024px 旧贴图后：
  - 顶板覆盖的区域（X[-32.1..-8.3]，Z[16.8..28.4]）现在是旧写实卵石；
  - 紧邻的西大街和广场是 B 加 mode 2 条石；
  - 两者之间形成笔直的材质断层。这块区域在序章主线（老渡夫尸体 / 码头遗物）的取景内。
  - 改前顶板用的也是 B 的贴图（同一个键），观感基本连续，所以这是本轮引入的回归，也命中 rubric 一票否决第 4 条「刀切笔直地砖缝」。
- **证据**：
  - m6_09b 改前改后对比：改前左下是与路面同色的 B 平铺，改后是旧卵石，与上方 B 路面之间有直线分界。左右对比裁切图见 `code_qa_logs/crop_09b.png`（左为改前，右为改后），也可以直接用 `deliverables/m6_shots/m6_09b_*.png` 与 `backup_round2_pre_split_20261204/shots_m6_shots/m6_09b_*.png` 的左半部分自行比对。
  - m6_09a 码头同一区域情况相同（`code_qa_logs/crop_09a.png`）。
  - 曝光复算脚本 `code_qa_logs/expo_measure.py`；地窖和画舫战的改前改后对比 `code_qa_logs/pair_m6_08_*.png`、`pair_ch1_10_*.png`。
- **修法**：
  1. 让顶板的贴图键在铺装段改用 `ground_b_jiangnan_alley_cobble`。
  2. 只换贴图还不够：剖切着色器没有条石分区图案，所以要么给 `wuxia_cutaway_wall.gdshader` 补一条铺装分支（注意活跃着色器已经 15 支、到了上限，不能新增文件），要么把顶板改成用 `get_paved_ground_mat` 的世界材质，并由剖切系统用 visible 开关来隐藏。
  3. 补拍「西大街 z≈17 / z≈28 + 码头」同机位对比图。

### P1-3【本轮引入】新曝光门禁把画舫室内战归为「室外」，按项目自身口径应为室内，实测 0.192 / 0.196 不到 0.24

- **位置**：`scripts/crpg/wuxia_gate_runner.gd:2479-2480`（`EXPOSURE_EXTERIOR_SHOTS` 中含 `"ch1_10_"`、`"ch1_10b_"`）。
- **问题**：
  - `yanyu_boat_ambush` 开战时锁定剖切 `bid = "yanyu_flower_boat"`、`fl_tag = 1`（`qingxi_crpg_scene.gd:3473-3475`）；
  - 代码自己把它列为 `is_indoor_enc`（`qingxi_crpg_scene.gd:3775`）；
  - 同一艘画舫一楼的探索镜头 ch1_03 被门禁归为室内（0.24）；
  - `CTX_EXPOSURE_CUTAWAY` 也把 `yanyu_flower_boat` 当室内处理。
  - 只有战斗截图被注释「室外（含夜景、水上夜战）」归到 0.16 档。这样恰好能通过，属于口径放水。用户原话要求「夜战……修到项目下限以上」。
- **证据**：`ch1_gate_report.json` 的 per_shot 中，ch1_10 为 0.192、ch1_10b 为 0.196（本人复算一致）；画面就是画舫一楼的剖切室内（红毯、楼梯）。
- **修法**：
  - 把 ch1_10、ch1_10b 归入室内清单；把 `CTX_EXPOSURE_BATTLE["yanyu_boat_ambush"]` 提到约 2.8–3.0，或者补画舫战局部灯光，再复测 ROI 爆白比例是否仍小于 1.5%。
  - 如果 TA 坚持认为甲板战属于半室外，应在 `ta_lock.md` 写明分类规则并请用户拍板，而不是只在门禁注释里定。

---

## 4. P2

| ID | 归属 | 位置 | 问题 | 修法 |
|---|---|---|---|---|
| P2-1 | 本轮引入 | `wuxia_material_batcher.gd:161-166` | `get_paved_ground_mat` 在找不到 `ground_b_*` 时回退到 `b_key = tex_key`，直接改写 `get_world_mat` 缓存中的共享旧材质（把 mode 设为 2，并打上 paved meta）。烟雨的 `mat_coping_legacy`（`wuxia_yanyu_chunk_builder.gd:82`）参数与铺装材质完全相同，一旦触发回退就会被一起污染。当前贴图齐全，所以不会触发，属于潜在隐患 | 铺装材质用独立缓存键（例如 `"P|"+key`），或者对缓存结果执行 `duplicate()` 后单独缓存，并写入独立的 `META_MAT_KEY`，避免与旧材质合批 |
| P2-2 | 本轮引入（分类待定） | `wuxia_chinese_building_kit.gd:2596`（武馆南院 mat_yard）；`wuxia_qingxi_chunk_builder.gd:393/410`（桥面与桥头引道）、`633`（亭台地坪）、`656-657`（水门登岸台）；`wuxia_yanyu_chunk_builder.gd:195`（烟雨桥） | 这些青石地坪上一版是 B，本轮回到了旧贴图。用户点名恢复的只有「草地、屋顶、墙根、侧边石台」，院落、桥头引道和登岸台算不算「铺装地面」并不明确。gredo_1 中桥头引道与 B 广场相接处可以看到材质差 | 列一张清单请用户确认归类；属于铺装的改走 `get_paved_ground_mat` |
| P2-3 | 本轮引入（函数是新加的） | `wuxia_gate_runner.gd:2483-2505` | `_exposure_floor_check` 有四点不足：① 扫描整个输出目录，不校验应拍清单是否齐全，也不校验文件 mtime，旧截图会被当成新截图计入；② 没有覆盖地窖探索、拱桥夜战和状态过渡；③ GPU 日志没有落盘退出码；④ ROI 沿用固定的中心框，不是 ta_lock 要求的「角色 / 道具 ROI」（这一点是既有问题） | 断言每张预期截图都存在且是本次运行生成的；补拍地窖探索和拱桥夜战；日志末尾写入 `exit=`；ROI 改为按角色屏幕包围盒取样 |
| P2-4 | 本轮引入 | `qingxi_crpg_scene.gd:128-129` | 地窖用 6.2 倍相机曝光把 mean 从 0.093 拉到 0.268。所有自发光、火焰 VFX 和 Glow 也会同比例放大，画面观感从「火把暗窖」变成了「整屋通亮的库房」，风格上需要视觉审查判断 | 同 P1-1 修法 a：用地窖灯光组本身来补亮度 |
| P2-5 | 本轮引入 | `wuxia_gate_runner.gd:2541-2547`、`2658-2664`（`quit(2); return` 之后还保留了 100 多行死代码）；`2745-2776`（单元素的 `tags_3`、`for gm in [0]`）；命令行参数仍叫 `--capture-ground-compare` | 停用的门禁留有不可达代码，GDScript 会报 UNREACHABLE_CODE 警告；参数名仍与实际功能不符 | 删除死代码；把参数改名为 `--capture-ground-final`，旧名保留为别名并打 deprecation 提示 |
| P2-6 | 本轮引入 | `tests/` | 新行为没有任何无头测试覆盖：铺装 / 旧材质隔离（旧材质应为 mode 0、铺装应为 mode 2、贴图键互不相同），以及各情境的曝光目标表 | 在 test_stage1_polish 或 m55 中各加一条断言 |
| P2-7 | 本轮 | `用户要求清单.md` | 本轮用户原话「只铺地面，亮度一起修……」没有追加进去（与备份逐字节相同） | 按「只增不删」规则追加 |
| P2-8 | 既有（上一轮清理预览目录时遗留） | `.godot/imported/` | 有 42 个孤儿 ctex：7 组 21 张贴图各有 2 个旧路径哈希，时间戳均为 16:26。本轮新增的 6 张和恢复的 21 张 ctex，md5 与源图全部一致，没有陈旧项 | 下次导入前清理这批孤儿文件，导出包不会受影响 |
| P2-9 | 既有 / 本轮放大 | GPU 门禁 | FPS 相比改前：m6 降 26%（185.7→136.9），ch1 降 12%。仍高于阈值，推测主要来自恢复的 1024px 无 mipmap 旧贴图。门禁只统计平均 FPS，没有 1% low 或尖峰帧 | 门禁加 p99 帧时间；考虑给旧贴图开 mipmap |
| P2-10 | 既有 | 全部 GPU 截图 | 截图分辨率是 1920×1055，不是 1080p（窗口被标题栏或任务栏挤占） | 抓拍时用无边框或全屏的 1920×1080 |
| P2-11 | 本轮 | `assets/textures/qingxi_pbr/qingxi_pbr_manifest.json` | 清单里没有登记 `ground_b_*` 这 6 张贴图 | 补登 |
| P2-12 | 本轮引入（轻微） | `wuxia_world_relief.gdshader:194-207` | 桥头广场内着色器画出的路缘线在 \|x\|=25.86，广场外南北街的路缘线在 \|x\|=25.68，两者在 z≈13.6 和 z≈-11.6 处有 0.18m 的错位 | 交给视觉审查核实，必要时对齐到 25.68 或做渐变 |

---

## 5. 上轮 5 项问题核实

| # | 上轮问题 | 本轮核实 | 结论 |
|---|---|---|---|
| 1 | 7 组共享贴图键被草地、屋顶、墙裙、台基、门槛共用，地面替换误伤这些部件 | `qingxi_pbr/` 中 21 张 `jiangnan_*` 贴图的 sha256 与 `backup_stage2_pre_groundB_20261204/qingxi_pbr_legacy_ground/` **21/21 一致**。B 贴图迁到独立键 `ground_b_jiangnan_{bluestone,alley_cobble}{,_normal,_rough}`，6 张与上一版 B（`qingxi_pbr_B_current`）逐字节相同。屋顶、剖切 group_mats、墙裙台基都回到旧贴图键。另外，6 个新 .import 的 uid 与全工程 638 个 uid（.import、.uid、tscn/tres）零冲突；21 个旧 .import 与改前一致，uid 保留 | **已解决**。铺装归类有遗漏，见 P1-2 和 P2-2 |
| 2 | 着色器 `ground_style_mode` 默认值改为 2，作用到所有朝上的石材面（含盐窖地面、桌面） | 默认值恢复为 0；只有带 `paved_ground` meta 的材质会被设为 2（batcher 和门盒都是如此）；`qingxi_interiors.gd:18`、`qingxi_craft_dressing.gd:17` 自建的 world_relief 材质回到 0。全工程没有其他地方设置 ground_style_mode，也没有 tres/tscn 写这个参数 | **已解决**。回退路径的污染隐患见 P2-1 |
| 3 | m6/ch1 GPU 门禁没有曝光断言；室内、夜战、地窖低于下限 | `_exposure_floor_check` 已接入 `all_m6_ok` 和 `all_ch1_ok`，并决定退出码。排除的是 UI 模态截图（m6_01/04/09/09a/10/11、ch1_07/08/09）和全屏 CG（m6_12、ch1_11），我逐张看过，排除合理。改前改后：m6_08 地窖 0.093→0.268，m6_07 0.195→0.289，m6_13b 0.166→0.278，ch1_04 0.151→0.296，ch1_03 0.178→0.302，ch1_06 0.188→0.251，ch1_10 0.123→0.192，ROI 爆白最高 0.78% | **部分解决**。稳态室内和地窖达标；画舫夜战按室内口径不达标（P1-3）；过渡闪烁（P1-1）；门禁健壮性见 P2-3 |
| 4 | `--capture-ground-compare` 名不副实，并会覆盖 `deliverables/stage2_compare/` 中用户拍板用的原图 | 输出改到 `deliverables/stage2_groundB_final/`，只拍 final 三张，指标写入 `ground_final_metrics.json`。另两个旧对比门禁改为 `push_warning` + `quit(2)` 停用。`stage2_compare/` 内全部文件的时间戳都 ≤16:26，本轮没有覆盖 | **基本解决**。参数名仍叫 compare，且留有死代码（P2-5） |
| 5 | 备份缺 .import 和改前截图 | `backup_round2_pre_split_20261204/` 含 `qingxi_pbr_B_current`（21 png + 21 .import）、`shots_m6_shots`、`shots_ch1_shots`（含 gate_report.json）、scripts、shaders、scenes、tests、project.godot 和两份 md。`sha256sum -c SHA256SUMS.txt` 202/202 全部 OK | **已解决** |

另外，本轮实际改动的文件与清单一致：备份之后只有 6 个代码或着色器文件和 `qingxi_pbr/` 下的贴图有变动，`data/`、存档系统、场景文件都没有改。

---

## 6. 需求逐条对齐

| # | 需求（用户本轮原话拆解及历史红线） | 状态 | 依据 |
|---|---|---|---|
| 1 | 拆槽位 | ✓ | 有独立键 `ground_b_*`，并新增 `get_paved_ground_mat` |
| 2 | 方案 B 只用于铺装地面 | △ | 主路、街巷、广场 ✓（paved 材质只用在地面板，没有误用到非地面部件）；盐窖顶板这段西大街和码头路面漏接（**P1-2**）；院落、桥头引道等待用户确认归类（P2-2） |
| 3 | 草地、屋顶、墙根、侧边石台恢复原样 | ✓ | sha256 21/21 一致；剖切材质回到旧键；烟雨运河压顶石单独走 legacy 材质 |
| 4 | 修掉青溪广场左下的直缝 | ✓ | 广场盒延伸到 ±26.0，广场内不再画南北街窄带；gredo_1 中 optB 与 final 的局部对比显示纵向冷色窄带已经消失（细小错位见 P2-12） |
| 5 | 室内、夜战、地窖亮度修到项目下限以上 | ✗ | 稳态室内和地窖 ✓；画舫夜战按室内口径不达标（**P1-3**）；进出地窖有爆白或黑屏（**P1-1**） |
| 6 | 改前先备份 | ✓ | 备份完整，SHA 校验全部通过 |
| 7 | 改完重跑全部测试 | ✓ | 6 套测试 + 2 个 GPU 门禁 + ground-final；本人无头复跑全部通过 |
| 8 | 一轮独立审查 | ✓ | 即本报告 |
| R1 | 存档兼容 | ✓ | 存档和数据都没有改动；`_ctx_exposure_mult` 是派生量，不需要存档 |
| R2 | 数值和检定门槛不改 | ✓ | `data/` 没有变化 |
| R3 | 活跃 .gdshader ≤15 | ✓（已到上限） | 工程里有 19 个文件，其中 4 个只被旧版 pilot/town 场景引用；CRPG 主链路活跃 15 个；本轮没有新增 |
| R4 | 不做第二章内容 | ✓ | 没有相关改动 |
| R5 | 用户原话追加到 `用户要求清单.md` | ✗ | P2-7 |
| R6 | ta_lock 双向曝光 | △ | 见第 5 行 |
| R7 | 反放水（不允许测试分叉） | ✗ | capture 模式跳值（P1-1），门禁分类放水（P1-3） |
| R8 | 串行运行 GPU，不并发 | ✓ | 本人只跑无头进程，并且串行 |

---

## 7. JSON

```json
{"verdict":"FAIL","gate_ok":false,"p0":[],"p1":[{"id":"P1-1","introduced":"本轮引入","file":"godot_project/scripts/crpg/qingxi_crpg_scene.gd:126-131,984-993,8072-8073","issue":"情境曝光改用相机 exposure_multiplier，并以 delta*4 慢插值；地窖 6.2 倍而地面 1.0~1.35 倍，灯光在同一帧切换，导致出地窖约 0.5~1 秒整屏爆白（前 10 帧乘数 5.9→3.6）、进地窖接近黑屏；capture 模式直接跳值，门禁看不到","evidence":"round2/code_qa_logs/expo_probe.log","fix":"把地窖补偿做进 _apply_lighting_mood 的地窖灯光组；或在离散状态切换时直接跳值、删掉 _capture_mode 分支；补无头过渡断言"},{"id":"P1-2","introduced":"本轮引入","file":"godot_project/scripts/crpg/wuxia_chinese_building_kit.gd:2715-2718; wuxia_qingxi_chunk_builder.gd:300-303","issue":"盐窖顶板（cellar_ceiling）就是西大街 Z17~28 段和码头一带的路面，但走剖切材质，使用恢复后的 1024px 旧 alley_cobble，与相邻的 B 铺装形成笔直材质断层（序章主线区域）","evidence":"m6_09b、m6_09a 改前改后对比","fix":"顶板改用 ground_b_ 贴图键，并让剖切着色器支持铺装图案，或者改用 paved 世界材质并用 visible 开关隐藏；补拍同机位图"},{"id":"P1-3","introduced":"本轮引入","file":"godot_project/scripts/crpg/wuxia_gate_runner.gd:2479-2480","issue":"曝光门禁把 ch1_10、ch1_10b（yanyu_boat_ambush，锁定 yanyu_flower_boat 一楼剖切，代码中 is_indoor_enc=true）归为室外 0.16 档；按室内 0.24 档应为 0.192/0.196，不达标，属于口径放水","evidence":"ch1_gate_report.json per_shot；qingxi_crpg_scene.gd:3473-3475,3775","fix":"归入室内清单，把 boat_ambush 曝光调到约 2.8~3.0 或补局部灯光并复测爆白；如要归为半室外，需写进 ta_lock 并由用户拍板"}],"p2":[{"id":"P2-1","introduced":"本轮引入","file":"wuxia_material_batcher.gd:161-166","issue":"缺少 ground_b 贴图时回退路径会改写共享的旧缓存材质（烟雨压顶石参数相同，会一起被污染）"},{"id":"P2-2","introduced":"本轮引入","file":"wuxia_chinese_building_kit.gd:2596; wuxia_qingxi_chunk_builder.gd:393,410,633,656-657; wuxia_yanyu_chunk_builder.gd:195","issue":"院落、桥面与引道、亭台、登岸台从 B 回到旧贴图，是否属于铺装需要用户确认"},{"id":"P2-3","introduced":"本轮引入","file":"wuxia_gate_runner.gd:2483-2505","issue":"曝光门禁不校验应拍清单和文件 mtime；没有覆盖地窖探索、拱桥夜战和过渡；GPU 日志没有退出码；ROI 是固定中心框"},{"id":"P2-4","introduced":"本轮引入","file":"qingxi_crpg_scene.gd:128-129","issue":"6.2 倍相机曝光把自发光、VFX、Glow 一起放大，地窖失去火把暗窖的氛围"},{"id":"P2-5","introduced":"本轮引入","file":"wuxia_gate_runner.gd:2541-2547,2658-2664,2745-2776","issue":"停用的门禁在 quit/return 之后留有死代码；--capture-ground-compare 名称与功能不符"},{"id":"P2-6","introduced":"本轮引入","file":"tests/","issue":"铺装/旧材质隔离和情境曝光表都没有无头测试"},{"id":"P2-7","introduced":"本轮","file":"用户要求清单.md","issue":"本轮用户原话没有追加"},{"id":"P2-8","introduced":"既有","file":".godot/imported/","issue":"有 42 个孤儿 ctex（旧预览路径哈希）"},{"id":"P2-9","introduced":"既有/本轮放大","file":"GPU 门禁","issue":"FPS 比改前降 26%（m6）、12%（ch1），仍达标；门禁只看平均值，没有 1% low"},{"id":"P2-10","introduced":"既有","file":"GPU 截图","issue":"分辨率是 1920x1055，不是 1080p"},{"id":"P2-11","introduced":"本轮","file":"assets/textures/qingxi_pbr/qingxi_pbr_manifest.json","issue":"没有登记 ground_b_* 贴图"},{"id":"P2-12","introduced":"本轮引入","file":"wuxia_world_relief.gdshader:194-207","issue":"广场内路缘线 |x|=25.86 与街道路缘线 25.68 在广场南北端有 0.18m 错位"}]}
```

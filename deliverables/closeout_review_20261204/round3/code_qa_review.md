# 《青溪寒刃》收口轮 Round 3 · 冷启动独立代码 / QA / 需求审查

- 审查日期：2026-12-04
- 审查范围：
  - `git diff`（工作区 vs HEAD）：只有 `qingxi_crpg_scene.gd`（+42/-6）、36 张门禁截图和两份 gate_report.json。
  - 另外三个文件的本轮改动已经进了 HEAD：`wuxia_qingxi_chunk_builder.gd`、`wuxia_material_batcher.gd`、`wuxia_gate_runner.gd`。这部分通过对比 `deliverables/backup_round2_pre_split_20261204/` 与当前工程补齐（这份对比也包含 round2 的改动）。
  - 没有读作者自述（`项目状态.md`、`docs/history.md`）。
- 复跑日志：`round3/code_qa_logs/`。所有 Godot 进程都是无头模式、串行执行，与 GPU 无关。
- 自写只读探针：`round3/code_qa_logs/r3_probe.gd`，日志 `r3_probe.log`，运行参数 `--headless --fixed-fps 60`，走非 capture 的正常游玩路径。

---

## 0. 结论

**VERDICT：PASS（有条件）**：0 条 P0、0 条 P1、10 条 P2。其中 P2-1 建议本轮顺手修掉，只需改一行。

**gate_ok：true**
- 机械复跑全部通过：
  - check_project：0 errors / 0 warnings，共 680 个文件；
  - compile：38 个脚本，0 broken；
  - 6 套测试共 **72 PASS / 0 FAIL**，6 个 exit=0；
  - 按 `SCRIPT ERROR|ERROR:|leaked|resources still in use|ObjectDB` 扫描，命中 0 条。
- GPU 报告（审读，未复跑）：
  - m6 FPS 151.6、ch1 FPS 153.8，均 ≥100，且分别高于基线的 90%（98.1 / 91.8）；
  - Mesh 峰值 905，<950；
  - 曝光 22/22 通过。

round2 的 3 条代码 P1 和 3 条视觉 P1 都已解决，但还有残留：
- 曝光所谓「同帧切换」实际上**晚一帧**：进出地窖各有 1 帧乘数与灯光不匹配（P2-1）；
- 地窖火把补光是否会穿过地表照亮地面层，还缺 GPU 证据（P2-2）；
- 门禁口径还有 1 张截图归错了类（m6_02），但它的数值在两种口径下都达标，不构成放水（P2-4）。

---

## 1. 复跑结果（`round3/code_qa_logs/`）

| 项 | 结果 | 正则命中 |
|---|---|---|
| check_godot_project.py | Summary: 0 errors, 0 warnings in 680 files，exit=0 | 0 |
| check_scripts_compile.gd | scripts checked: 38, broken: 0，exit=0 | 0 |
| test_stage1_polish | 11 / 0，exit=0 | 0（唯一一条 WARNING 是测试刻意构造的未知动作） |
| test_ch2_ch3_dryrun | 4 / 0，exit=0 | 0 |
| test_m55_crpg_regression | 17 / 0，exit=0 | 0 |
| test_m6_quest_party | 12 / 0，exit=0 | 0 |
| test_m6_complete | 12 / 0，exit=0 | 0 |
| test_ch1_yanyu | 16 / 0，exit=0 | 0 |
| r3_probe（自写只读探针） | exit=0，结果见第 4 节 | 0 |

### GPU 门禁审读

审读的是 `round3/raw_logs/gpu_*.log` 和三份 json。`C:\...\scratch\wuxia_hd2d_pilot` 是指向 `E:\Antigravity_Projects\wuxia_hd2d_pilot` 的 JUNCTION，所以日志里的 E: 路径就是本工程。

| 指标 | 值 | 要求 | 判定 |
|---|---|---|---|
| m6 explore_avg_fps | 151.6（HEAD 为 155.2） | ≥100 且 ≥98.1 | ✓ |
| ch1 explore_avg_fps | 153.8（HEAD 为 147.1） | ≥100 且 ≥91.8 | ✓ |
| Mesh | m6 峰值 762（cellar live）；ch1 峰值 905（watergate） | <950 | ✓（本轮覆盖层新增 3 个独立网格，在预算内） |
| draw_calls | 444 | — | 与 round2 持平 |
| exposure | m6 11/11、ch1 11/11，fails=[] | 室内 ≥0.24 / 室外 ≥0.16 / dark<0.25 / ROI<1.5% | ✓（口径见第 5 节） |
| ground_final_metrics | gredo_1 0.363、gredo_2 0.272、gredo_3 0.204 | ≥0.16 | ✓ |
| 时间戳 | 场景脚本最后修改于 21:17:38，m6 截图 21:19:49 起，ch1 21:20:13 起，ground 21:20:36 起 | 截图须晚于代码 | ✓ |
| 日志 | 没有 ERROR、WARNING 或泄漏行；**仍未写退出码** | — | 见 P2-6（既有） |

`deliverables/stage2_compare/` 中用户拍板用的原图，时间戳都 ≤16:27，本轮没有被覆盖。

---

## 2. P0

无。

## 3. P1

无。

---

## 4. P2

### P2-1【本轮引入】曝光乘数的更新排在剖切和灯光状态翻转之前，进出地窖各有 1 帧「灯光已切换、乘数还是旧值」

- **位置**：
  - `godot_project/scripts/crpg/qingxi_crpg_scene.gd:8031`：`_process` 开头调用 `_update_context_exposure(delta)`；
  - `qingxi_crpg_scene.gd:8113-8117`：同一个 `_process` 稍后才更新 `_active_cutaway_floor` 并调用 `_apply_lighting_mood`；
  - `qingxi_crpg_scene.gd:1030-1037` 的注释写的是「与灯光切换同帧生效」，与实际不符。
- **证据**：`r3_probe.log`。`process_frame` 时采样到的就是上一帧实际渲染所用的状态。
  ```
  B_ENTER_CELLAR f00 mult=1.00 fl=-1 cel_light=true ... <<MISMATCH   (地窖灯光 × 1.0，约为应有亮度的一半，一帧偏暗)
                 f01 mult=2.00 ...（之后稳定）
  E_EXIT_TO_PLAZA f00 mult=2.00 fl=1 cel_light=false sun=0.50 amb=0.52 <<MISMATCH (地面灯光 × 2.0，一帧闪亮)
                 f01 mult=1.00 ...
  ```
- **对比 round2**：round2 是 6.2 倍乘数、0.5–1 秒的慢插值；现在只剩 1 帧、2 倍的偏差，问题已大幅收敛，所以降为 P2。但「同帧」的说法不成立，进出地窖时仍可能看到一次闪烁。
- **修法**（一行）：在 `_apply_lighting_mood` 末尾（地窖分支 `return` 之前也要加），或在 `_process` 的剖切块之后（8122 行附近），再调用一次 `_update_context_exposure(0.0)`。同时补一条无头断言：任意帧都满足 `cellar_light == (mult == CTX_EXPOSURE_CELLAR)`。

### P2-2【本轮引入】地窖火把补光是无阴影点光源，距地表只有 1.3 m、范围 11 m，可能穿过地表照亮地面层几何；门禁没有地窖探索镜头，无法排除

- **位置**：`qingxi_crpg_scene.gd:975-1000`（`CELLAR_FILL_POINTS` 的 y=-1.3，`omni_range=11`，`shadow_enabled=false`，`light_cull_mask=1`）。
- **证据**：
  - 探针统计：补光开启时，范围 9 m 内有 11 个可见的 layer-1 几何体顶部高于 y=0.3，包括 `Batch_*` 和 `CutBatch_wall_W_3/S_1`。
  - 这些几何体朝向光源的竖直面理论上会被点亮，例如码头的货箱和篓筐、药铺残留的墙裙、西大街对面的立面。地表板是朝上的面，N·L<0，所以不受影响。
  - 地面层墙体在地窖模式下会被剖切压低，因此实际穿帮的程度需要看 GPU 图。
  - m6_08 是战斗镜头，取景基本落在窖内，看不出这个问题。
- **修法**：补拍一张「地窖探索」GPU 截图，取景包含窖口四周的地表，作为门禁项。如果确认漏光：
  - 把补光改为 `omni_range` 约 7 加 `distance_fade`；
  - 或者把补光点下移到 y≈-2.0；
  - 或者给地面层道具加 layer 位，让 `cull_mask` 把它们排除。

### P2-3【本轮引入】`CellarRoadOverlay` 用全局 `_active_cutaway_floor` 控制显隐，与顶板自身的 cut_ratio 不同源；状态切换时有约 3 帧的贴图跳变

- **位置**：`qingxi_crpg_scene.gd:1003-1012`；`wuxia_cutaway_system.gd:471-478`（顶板以 0.22/1.4≈0.16 s 的速度按高度切开）。
- **证据**：`r3_probe.log`。
  - B 段：覆盖层在 f00 就已隐藏，而顶板的 `ceil_cut` 还在从 0.11 往 1.00 走。顶板厚度只有 0.36 m，切面扫过它大约需要 3 帧，这几帧里西大街这一段会先露出旧卵石，然后才被剖开。
  - E 段：覆盖层在 f00 就恢复显示，压在还没长回来的顶板上方，属于直接弹出。
  - 这两种情况都只有几帧，影响很小。
- **其他边界**：
  - 场景冷启后，覆盖层要等到 `process_frames % 30 == 0` 的那一帧才会被缓存。如果开局的前 0.5 秒内就读入地窖档，覆盖层会在窖口上方悬浮最多 30 帧。
  - 如果有别的建筑先成为 active（因为 extra_cut），会出现「人在窖内，但 floor≠-1」的情况，覆盖层就会盖在已切开的窖口上。这条风险与地窖灯光共用同一个判定，属于既有风险；按当前建筑布局（客栈和武馆离窖口都超过 25 m），我判断实际不会触发。
- **Z-fighting**：
  - 覆盖层路面顶面 y=0.07，顶板顶面 y=0.00，相距 7 cm，没有 Z-fighting；
  - 与西大街第一段在 z∈[16.8,17.0] 有 0.2 m 共面重叠，但两者是同一个世界空间材质，着色结果相同，看不出来；
  - 压边石与原有 [13.6,16.8]、[35.4,40.6] 段首尾相接，没有重叠。
- **修法**：
  - 让覆盖层直接跟随 apothecary 的 `cellar_ceiling.cut_ratio`：大于 0.3 时隐藏，小于 0.3 时显示；或者把覆盖层的 MeshInstance 加入 `cellar_ceiling` 组的 meshes，由剖切系统统一处理；
  - 在 `_ready` 的地图构建完成后立即查找并缓存一次覆盖层。

### P2-4【既有，本轮未修全】曝光门禁仍有一张截图归错类：m6_02（醉月客栈一楼剖切室内对话）在室外清单里

- **位置**：`godot_project/scripts/crpg/wuxia_gate_runner.gd:2481`（`EXPOSURE_EXTERIOR_SHOTS` 中含 `"m6_02_"`）。
- **证据**：画面是客栈室内（柜台、楼梯、屏风），实测 mean 0.323，按室内 0.24 口径同样达标，所以**不构成放水**，只是口径错误。
- **修法**：把 `m6_02_` 移到室内清单。另外这张图右侧有约三分之一被对话羊皮纸 UI 占据，会抬高 mean，建议 ROI 排除 UI 面板。

### P2-5【本轮引入，轻微】进出画舫战时曝光乘数一帧内从 2.1 跳到 3.4（约 1.6 倍），灯光不变

- **位置**：`qingxi_crpg_scene.gd:129`、`1018-1019`。
- **说明**：这是开战和脱战时的离散切换，通常伴随镜头和 UI 转场，不算闪烁，但亮度会突然变化。客栈二楼战是 1.35 跳到 1.7，情况类似。
- **修法**：可以接受。如果要更平滑，可以在开战时把画舫战的局部灯光提上来，用灯光代替乘数补亮。

### P2-6【既有】门禁健壮性

- **位置**：`wuxia_gate_runner.gd:2484-2508`。
- **问题**：
  - 不校验应拍清单是否齐全，也不校验 mtime；
  - 没有地窖探索、拱桥夜战和状态过渡的镜头（与 P2-1、P2-2 有关）；
  - GPU 日志没有写退出码；
  - ROI 是固定的中心框。

### P2-7【既有】停用的两个对比门禁在 `quit(2); return` 之后仍留有 100 多行不可达代码

- **位置**：`wuxia_gate_runner.gd:2543-2548`、`2660-2665`。
- **问题**：除死代码外，命令行参数仍叫 `--capture-ground-compare`（`qingxi_crpg_scene.gd:347`），实际只拍终版图，名不副实。
- **修法**：删除死代码；参数改名为 `--capture-ground-final`，旧名保留为别名。

### P2-8【既有 / 待用户归类】码头卵石场地仍用旧 1024px 写实卵石

- **位置**：`wuxia_chinese_building_kit.gd:2715-2718`。
- **说明**：盐窖顶板东段 X[-18..-8.3]、Z[16.8..28.4] 是码头卵石场地，仍用旧的 1024px 写实卵石。现在它与 B 路面之间隔着 x=-17.8 的压边石，已经不是刀切直缝了（见 m6_09b）。但按 ta_lock 的像素密度锁，这仍然是写实贴图与像素精灵同框，是否算「铺装地面」需要用户拍板。这一条与 round2 的 P2-2 是同一类问题。

### P2-9【本轮引入】新增行为都没有无头测试覆盖

- **涉及行为**：补光显隐、覆盖层显隐、曝光目标表、压边石。
- **修法**：把 r3_probe 的 B、E、F、G、H、I 段改写成断言，加入 test_m6_complete。

### P2-10【本轮】`用户要求清单.md` 没有追加本轮用户原话

- **现状**：round2 的用户原话（「只铺地面，亮度一起修……」）已经追加（round2 的 P2-7 已修）。但本轮（round3 修复 round2 问题）如果用户有新的原话，清单里没有看到对应条目。
- **修法**：如果有，按「只增不删」规则补上。

---

## 5. round2 问题逐项核实

| # | round2 问题 | 本轮核实 | 结论 |
|---|---|---|---|
| P1-1 | 进出地窖曝光闪烁（乘数按 delta 慢插值，灯光一帧切换）；capture 模式与游玩路径不一致 | 插值已删除；`_capture_mode` 分支已删除，游玩和门禁走同一路径（探针 `capture_mode=false` 的结果与门禁一致）；地窖乘数从 6.2 降到 2.0，亮度改由只照 layer 1 的补光提供。残留：乘数更新晚一帧，进出地窖各有 1 帧 1.0 倍或 2.0 倍的失配（P2-1） | **基本解决**，残留 P2-1 |
| P1-2 | 盐窖顶板（剖切材质、旧卵石）与西大街方案 B 路面形成直缝 | 新增 `CellarRoadOverlay`（`wuxia_qingxi_chunk_builder.gd:302-312`）：B 路面 8×18.2 m，加两条压边石，共 3 个独立网格，不投影，无碰撞。在窖外显示，进窖（floor -1）时隐藏。探针确认：读档、开战脱战、切图、回窖等各状态下，覆盖层显隐都正确，没有残留。m6_09b 中西大街这一段现在是 B 路面，与东侧码头旧卵石之间有压边石隔开。残留：几帧的切换跳变（P2-3）；码头卵石的归类（P2-8） | **已解决** |
| P1-3 | 曝光门禁把画舫战 ch1_10/10b 归为室外 0.16 | 已移入 `EXPOSURE_INTERIOR_SHOTS`（`wuxia_gate_runner.gd:2480`），实测 0.257 / 0.258 ≥0.24，dark 0.014 / 0.017，ROI 0.0 / 0.01% | **已解决**（另有 m6_02 归类错误，但两种口径都达标，见 P2-4） |
| 视觉 P1 | 地窖战人物被洗白 | 环境光、主光、辅光恢复原值（0.62 / 0.54 / 0.32，与备份一致）；补光的 `light_cull_mask=1`，精灵 `SpriteQuad`、`SpriteXRay`、`ContactShadowSoleCore` 都只在 layer 2。探针在补光范围内查到 11 个单位子网格，**全部不在 layer 1**；精灵着色器是受光的（有 `light()`），因此确实不会吃到补光。m6_08 中各角色 RGB 均值恢复为有色相（花三爷 (0.28,0.28,0.22)，沈倦 (0.38,0.27,0.15)），没有鬼影。新旧对比图见 `round3/critic_crops/v1_*` | **已解决** |
| 视觉 P1 | 地窖战宝箱爆白 | 宝箱 ROI（1160–1400×560–740）pct(>0.96)=**0.00%**（round2 为 2.24%），p99 为 0.923 | **已解决** |
| 视觉 P1 | m6_00 左下草池东侧没有路缘石 | 新增 x=±26.2 的广场外缘压边石（`wuxia_qingxi_chunk_builder.gd:365-374`），在 \|z\|≤4.3 处给中轴大道留出通行口。m6_00 左下草池的北侧和东侧都已有压边石（对比 round2 的 `m6_00_LL_new_2x.png`）。压边石是 `with_col=false`，**没有碰撞，不挡路**；与原有 26.2 段首尾相接 | **已解决** |
| P2 | `get_paved_ground_mat` 缺 B 贴图时改写共享旧材质 | `wuxia_material_batcher.gd:161-165` 在缺图时直接 `return get_world_mat(tex_key, ...)`，不再设置 mode 或 meta | **已解决** |
| P2 | `--capture-ground-compare` 名不副实，会覆盖原图 | 输出目录改为 `stage2_groundB_final/`，只拍 final；`stage2_compare/` 未被覆盖。但参数名没改，死代码还在（P2-7） | **部分解决**（不再覆盖原图） |
| P2 | 本轮用户原话没有追加到 `用户要求清单.md` | round2 原话已追加到第 52 行 | **已解决**（本轮的见 P2-10） |

### 重点审查项的结论

- **补光什么时候创建、什么时候显隐**：
  - 第一次进入地窖时，由 `_apply_lighting_mood` 惰性创建，挂在场景根下；之后只切换 visible。
  - 所有改变地窖状态的路径都会调用 `_apply_lighting_mood`：探索剖切更新（8116）、snap（9005）、读档（9731 / 9755）、跨图切换（8079）、门禁调用。
  - 探针覆盖的场景：进窖、出窖、读窖档、读地面档、地窖开战、脱战、切到烟雨、从窖内直接 snap 到烟雨。**在所有这些场景中，补光和覆盖层的显隐都与 floor 一致，没有残留。**
  - 补光节点随场景一起释放，没有泄漏（6 套测试泄漏扫描为 0）。
- **剖切室内过渡是否平滑**：室内乘数 = `lerp(1, k_in, ib)`，而 ib 来自剖切 cut_ratio 的 0.22 秒缓动，所以过渡是连续的。只是 ib 也晚一帧，属于亚帧级误差，可以忽略。
- **网格预算**：覆盖层只增加 3 个网格；m6 峰值 762、ch1 峰值 905，都 <950。

---

## 6. 曝光门禁口径（是否放水）

- 室内清单：ch1_03/04/05/06/10/10b/10c，m6_05/07/08/13b，共 11 张，下限 0.24；
- 室外清单：ch1_00/01/02/07b，m6_00/02/03/06/06b/09b/13a，共 11 张，下限 0.16；
- 排除：UI 模态截图和全屏 CG 不计入，这一点合理。

逐张核对：
- **m6_02 实为室内**（P2-4），实测 0.323，在两种口径下都达标；
- 其余归类正确；
- 画舫战已经按室内口径计算。

室内最低的几张余量都不大：ch1_06 0.251、ch1_10c 0.254、ch1_10 0.257、m6_08 0.258，但全部达标。

**结论：没有放水，但仍有一处口径瑕疵，另外缺过渡帧和地窖探索镜头（P2-6）。**

---

## 7. 需求核对

| # | 需求 / 红线 | 状态 | 依据 |
|---|---|---|---|
| 1 | 修掉 round2 的 3 条代码 P1 和 3 条视觉 P1 | ✓ | 见第 5 节 |
| 2 | 方案 B 只铺在铺装地面上；草地、屋顶、墙根、侧边石台保持原样 | ✓ | 覆盖层用的是 paved 材质，压边石用 `get_world_mat("jiangnan_plinth_curb")` 的旧材质，没有新的误用；码头卵石的归类待定（P2-8） |
| 3 | 室内、夜战、地窖亮度达到下限 | ✓ | 22/22 达标；过渡帧见 P2-1 |
| R1 | 存档兼容 | ✓ | `wuxia_save_system.gd` 与备份一致；新增状态都是派生量，不写进存档；探针中窖内档和地面档互相读取都 ok=true |
| R2 | 不改数值和检定 | ✓ | `git diff` 中 `data/` 没有变化；战斗、AI、物品脚本与备份一致 |
| R3 | 活跃 .gdshader ≤15 | ✓ | 工程中共有 19 个文件（与备份相同，没有新增），CRPG 主链路活跃 15 个；本轮没有改着色器 |
| R4 | 不做第二章 | ✓ | 没有相关改动；ch2/ch3 只有干跑测试 |
| R5 | 用户原话追加到 `用户要求清单.md` | △ | round2 的已追加；本轮的见 P2-10 |
| R6 | 反测试分叉 | ✓ | capture 模式的分支已删除 |
| R7 | 串行、无头 | ✓ | 本人只跑无头进程，并且串行 |

---

## 8. JSON

```json
{"verdict":"PASS","gate_ok":true,"p0":[],"p1":[],"p2":[{"id":"P2-1","introduced":"本轮引入","file":"godot_project/scripts/crpg/qingxi_crpg_scene.gd:8031,8113-8117,1030-1037","issue":"_update_context_exposure 在 _process 开头执行，早于剖切和灯光状态翻转；进窖首帧是地窖灯光×1.0（偏暗），出窖首帧是地面灯光×2.0（闪亮），不是注释里说的同帧切换","evidence":"round3/code_qa_logs/r3_probe.log 中 B 段 f00、E 段 f00 的 MISMATCH","fix":"在 _apply_lighting_mood 末尾（两个分支都要）或剖切块之后再调用一次 _update_context_exposure(0.0)，并补无头断言"},{"id":"P2-2","introduced":"本轮引入","file":"godot_project/scripts/crpg/qingxi_crpg_scene.gd:975-1000","issue":"地窖补光是无阴影 omni，y=-1.3、range=11，可能穿过地表照亮地面层的竖直面；门禁没有地窖探索镜头，无法排除","evidence":"r3_probe.log 段 C：补光 9m 内有 11 个可见的 layer-1 地表几何体","fix":"补拍地窖探索 GPU 图；如确认漏光，缩小 range 或加 distance_fade、下移光源，或用 layer 排除地面层道具"},{"id":"P2-3","introduced":"本轮引入","file":"godot_project/scripts/crpg/qingxi_crpg_scene.gd:1003-1012","issue":"CellarRoadOverlay 按全局 floor 瞬时显隐，而顶板按 cut_ratio 约 0.16s 切开，进出窖时有约 3 帧旧卵石露出或覆盖层弹出；冷启时最多 30 帧未缓存","evidence":"r3_probe.log 中 B、E 段的 overlay 与 ceil_cut 序列","fix":"显隐改为跟随 cellar_ceiling 的 cut_ratio，或把覆盖层并入该剖切组；建图后立即缓存"},{"id":"P2-4","introduced":"既有（本轮未修全）","file":"godot_project/scripts/crpg/wuxia_gate_runner.gd:2481","issue":"m6_02（客栈一楼室内对话）归在室外清单；实测 0.323，两种口径都达标，不构成放水","fix":"移入室内清单，ROI 排除 UI 面板"},{"id":"P2-5","introduced":"本轮引入（轻微）","file":"godot_project/scripts/crpg/qingxi_crpg_scene.gd:129,1018-1019","issue":"开战和脱战时乘数一帧跳变（画舫 2.1↔3.4，客栈二楼 1.35↔1.7），灯光不变","fix":"可以接受；或改用局部灯光补亮"},{"id":"P2-6","introduced":"既有","file":"godot_project/scripts/crpg/wuxia_gate_runner.gd:2484-2508","issue":"不校验应拍清单和 mtime；缺地窖探索、拱桥夜战和过渡镜头；GPU 日志无退出码；ROI 是固定中心框"},{"id":"P2-7","introduced":"既有","file":"godot_project/scripts/crpg/wuxia_gate_runner.gd:2543-2548,2660-2665; qingxi_crpg_scene.gd:347","issue":"停用的门禁留有不可达死代码；--capture-ground-compare 名不副实"},{"id":"P2-8","introduced":"既有/待用户归类","file":"godot_project/scripts/crpg/wuxia_chinese_building_kit.gd:2715-2718","issue":"码头卵石场地（顶板东段）仍是 1024px 旧写实卵石，已用压边石与 B 路面隔开，不是直缝，但是否属于铺装需用户拍板"},{"id":"P2-9","introduced":"本轮引入","file":"godot_project/tests/","issue":"补光、覆盖层显隐、曝光目标表、压边石都没有无头测试"},{"id":"P2-10","introduced":"本轮","file":"用户要求清单.md","issue":"round2 原话已追加，本轮如有新的用户原话还没有追加"}]}
```

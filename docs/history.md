# 历史里程碑记录

## 2026-12-03：M7 第一章「烟雨画舫渡 · 运河水街」首轮功能与 9 道门禁达成
- 完成 `440m × 220m` 双镇同气候无缝流式拼接（Chunk(1,0) 烟雨画舫渡、7 处 360° 剖切建筑、12 位水街 NPC）。
- 完成七方势力声望网、第一章主支线、第 5 位同伴殷九娘、听月画舫与九渡总闸 2 场遭遇战及 0 软锁机制。
- 完成 10 件第一章美术（5 位新角色 8 向精灵、4 位新 NPC 立绘与第一章 CG）及活跃着色器压回 `15 <= 15`、硬件 `CameraAttributesPractical` 真景深切换。
- 当轮实测：`ch1 = 113.2 FPS`、`m6 = 109.0 FPS`、`test_ch1_yanyu 16/16`、`0` 报错。

## 2026-12-04 14:35：收口轮阶段 1（代码收口）+ 水面 B 全量替换 + 画舫渡默认烟雨 A
- 新增 `wuxia_action_runner.gd` 通用 JSON 动作解释器并在 `crpg_ch2_huizhou.json` 写入 19 个第二章 `action_defs`（未接入实机）；对话/战斗扩展 `requires_flag_2`、`party_active_*` 与战斗第 N 回合插对话；修复第一章任务栏自动切追踪 `mq_ch1_yanyu_plot`；完成序章 3 处正史补丁与大地图缩减至 8 节点。
- `wuxia_water_emerald.gdshader` 全量切换为方案 B（水墨青澜）；画舫渡室外默认天气切换为烟雨 A（清润细雨），室内剖切自动收雨，产出 `stage2_水面B_烟雨A_确认板.png`。
- 当轮实测：`check_godot_project 0 errors/0 warnings`、`check_scripts_compile 37/37`、5 套单测全绿、1080p `ch1_gate_report` `explore_avg_fps = 102.0 FPS`（降 9.9% <= 10%）、`mesh = 886/900 < 950`。

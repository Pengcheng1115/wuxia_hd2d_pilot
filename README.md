# 青溪寒刃 · Qingxi Cold Blade

**一款用 Godot 4.7.2 制作的 HD-2D 武侠 CRPG（开发中）。**
An in-development HD-2D wuxia CRPG built in Godot 4.7.2: pixel sprites with normal maps in hand-built 3D Chinese water towns, on-the-spot turn-based AP combat, and a branching faction story.

![第一章：画舫水战](deliverables/ch1_shots/ch1_10_flower_boat_water_combat.png)

## 这是什么

江南「沧州九渡」，漕运盐道暗流涌动。十五年前，沈家镖局押运的赈灾官银在寒鸦谷一夜失踪，镖局满门被屠。如今青溪渡拱桥下浮起一具带着沈家旧镖牌的无名尸——幸存的沈家遗孤沈倦，以验尸、跑暗镖为生，被重新卷进这桩旧案。

- **写实冷峻的江湖悬案**：古龙、金庸式的灰色江湖，没有纯粹的正邪。
- **四方势力因果网**：正道、盐帮、朝廷、独狼四条路线，关键 NPC 可杀、可救、可出卖；人死了会留下物证，主线不会卡死。
- **原地回合制 + AP 行动点**：在探索地图上直接开打，不切场景，配合水面、雨夜、拱桥等地形交互。
- **数值检定 + 队友补位**：对话、勘察、潜入由队内最擅长的人接手，不靠读档凹骰子。
- **8 位跨阵营同伴**：有底线的活人队友，可以说服、压服、隐瞒，也可能反目。
- **无缝大地图与大室内**：220m × 220m 的水乡箱庭，客栈、画舫、地下盐窖都在原地无缝进出，没有推门黑屏。

## 截图（实机画面）

| | |
|---|---|
| ![烟雨西街灯笼](deliverables/ch1_shots/ch1_01_yanyu_west_street_lanterns.png) | ![烟雨运河画舫](deliverables/ch1_shots/ch1_02_yanyu_canal_flower_boat.png) |
| 烟雨西街，夜里的灯笼与湿地面 | 运河上的听月画舫 |
| ![画舫二楼剖切](deliverables/ch1_shots/ch1_04_flower_boat_2f_cutaway.png) | ![招募对话](deliverables/ch1_shots/ch1_07b_yinjiuniang_recruit_dialogue.png) |
| 画舫二楼，原地剖切的室内 | 同伴招募对话 |
| ![水闸厅洪水战](deliverables/ch1_shots/ch1_10c_watergate_flood_combat.png) | ![世界地图与势力](deliverables/ch1_shots/ch1_09_world_map_dual_towns_factions.png) |
| 水闸厅洪水战 | 水墨大地图与势力分布 |

## 目前进度

- **已完成**：序章「青溪渡」与第一章「烟雨」可试玩，含探索、对话检定、同伴招募、回合制战斗、任务日志、水墨大地图和存档读档。
- **已写好**：第二章「徽州」与第三章「断剑庄」的剧本和数据，已经能在测试里完整跑通，还没接入正式流程。
- **目标**：9 张大箱庭，主线加关键支线约 20 小时。

## 运行

1. 安装 [Godot 4.7.2](https://godotengine.org/)（Forward+ 渲染）。
2. 用 Godot 打开 `godot_project/project.godot`。
3. 或在 Windows 上双击根目录的 `启动青溪寒刃_第一章试玩.bat`（先把文件里的 Godot 路径改成你本机的安装位置）。

## 目录

| 路径 | 内容 |
|---|---|
| `godot_project/` | 游戏工程：场景、脚本、着色器、数据、无头测试 |
| `docs/` | 整体规划、故事圣经、分幕细纲、各章剧本 |
| `deliverables/` | 实机截图与各轮验收展板 |
| `tools/` | 美术管线与截图、对比板生成脚本 |

## 怎么做的

一个人加 AI 协作开发：Claude Code 和 Gemini（Antigravity）负责写代码、做审查和跑测试，AI 生图配合 Blender 清洗生成美术资产，每轮改动都要过自动化测试和实机截图验收。

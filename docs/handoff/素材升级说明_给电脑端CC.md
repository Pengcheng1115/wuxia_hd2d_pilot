# 青溪寒刃 素材升级说明（给电脑端 Claude Code，指挥 Antigravity 出图）

分支：`claude/art-polish-cellar-post`（第十二轮提交 ee82c48 之后）。只在这个分支上改，不碰 main，不开 PR。
仓库在电脑上：`E:\Antigravity_Projects\wuxia_hd2d_pilot`，先 `git pull`。

## 0. 为什么换素材

十一轮调参后，GPU 打分停在 7.3–7.4。剩下的差距主要来自素材，不在光照参数：

- 人物的 4 帧走路是程序扭出来的（`tools/build_wuxia_8dir_sprites.py` 的 `_synth_walk_*`），不是画的，所以走起来像在滑。
- 人物在画面里只有大约 60–90 像素高，脸和衣纹糊成一团。
- 地面、墙面贴图有“AI 感”（用户原话）：纹理过于均匀、过度锐化、颜色太干净。
- 道具贴图大多是 256² 的通用材质，近看发虚。

## 1. 总规矩（每一项都适用）

1. **先试一张，再批量。** 每类先做 1 个样（人物用 `innkeeper_merchant`，地面用 `ground_b_jiangnan_bluestone`，道具用 `market_stall`），接进引擎，跑 GPU 截图，和第十一轮对比，用户点头后再批量。
2. **风格统一：江南雨天武侠 HD-2D 像素风。**
   - 人物：手绘像素风，约 3.2 头身，1 像素深墨色外描边（不是纯黑，用 #2a2420 左右），平涂加 2–3 阶赛璐璐明暗，光从左上方来。
   - 色板：低饱和，墨绿、青灰、赭石、旧红、米白为主。不要荧光色，不要大面积纯白（>0.92 亮度）或纯黑。
   - 禁止的“AI 感”：塑料高光、过度锐化、柔焦景深、每块石头都一样、图里出现文字或水印、背景渐变。
3. **原图一律留底。** Antigravity 出的原图存进 `tools/art_raw_v2/<类别>/`，文件名写清楚，不要覆盖旧的 `tools/prologue_raw/`。旧素材留着随时可以回退。
4. **每批做完都要：** 跑构建脚本 → 跑 6 套回归（ch1、ch2_ch3、m55、m6_complete、m6_quest、stage1，全部 0 FAIL）→ 按第十一轮同样的 8 个机位截图 → 和第十一轮并排对比 → 打分。
5. 提交用 `git -c user.name="Claude" -c user.email="noreply@anthropic.com" commit`，推到同一分支。

## 2. 优先级一：人物精灵（收益最大）

### 2.1 现状（不要改动的接口）

| 项 | 现在的规格 |
|---|---|
| 成品表 | `godot_project/assets/sprites/wuxia_8dir/<arch>_sheet.png`，512×1280，4 列 × 8 行，每格 128×160 |
| 配套 | 同名 `_sheet_normal.png`、`_sheet_orm.png`，清单 `wuxia_8dir_manifest.json` |
| 行 | 0 正面，1 左前，2 左，3 左后，4 背面，5 右后（镜像 3），6 右（镜像 2），7 右前（镜像 1） |
| 列 | 0 站立，1 迈步 A，2 过渡，3 迈步 B |
| 脚底线 | 每格 y=155（SOLE_Y），所有帧脚底都要落在这条线上 |
| 原始图 | `tools/prologue_raw/sprites_5view/<arch>.png`，1376×768，洋红 #FF00FF 底，一张 5 个姿势（正、左前、左、左后、背） |
| 引擎 | `crpg_unit.gd` 按 128:160 比例算面片，shader 参数 hframes=4、vframes=8。只要保持 4×8 和 128:160，引擎代码不用改 |
| 主角表 | `sprites/wuxia_hero_sheet.png`、`wuxia_luqingshuang_sheet.png`、`wuxia_subanxia_sheet.png` 是 512×640（4×4），带 json（sole_y 152，pixel_size 0.01328）。行顺序先读 json 和 `crpg_unit.gd` 确认，保持不变 |

### 2.2 要 Antigravity 画什么

每个角色 5 张图，一张一个方向，每张横排 4 帧走路：

- 方向：正面、左前 45°、左侧 90°、左后 135°、背面（右侧三个方向由脚本镜像，不用画）
- 4 帧：站立 / 左脚在前着地 / 双腿交错经过 / 右脚在前着地
- 画布：1376×768（和现有原图一样），洋红 #FF00FF 纯色底；角色身上有洋红色时改用 #00FF00 绿底（脚本会自动识别）
- 4 个人物等高、等间距排开，互不接触，人物高约 600 像素，脚底在同一水平线
- 把该角色现有的 `tools/prologue_raw/sprites_5view/<arch>.png` 作为参考图一起给 Antigravity，衣服、配色、发型、道具必须和参考一致
- 存放：`tools/art_raw_v2/sprites_walk/<arch>/front.png`、`front_left.png`、`left.png`、`back_left.png`、`back.png`

提示词模板（英文给出图模型，`{}` 换成角色描述）：

```
Pixel art game sprite sheet, HD-2D wuxia RPG, Jiangnan China. One character: {外貌和服装，照参考图写}.
Exactly 4 frames in one horizontal row, same character, same size, evenly spaced, not touching:
idle standing, left foot forward contact, legs passing, right foot forward contact.
View: {front view / front-left 3/4 view facing left / left side profile / back-left 3/4 view / back view}.
About 3.2 heads tall, 1-pixel dark brown ink outline, flat cel shading with 2-3 tones, light from upper left,
muted earthy palette, crisp hand-placed pixels. Feet of all 4 frames on the same baseline.
Solid flat #FF00FF magenta background, no shadow, no ground, no text, no gradient, no glow, no blur.
Match the attached reference character exactly in costume, colors and hairstyle.
```

### 2.3 CC 要改的构建脚本

在 `tools/build_wuxia_8dir_sprites.py` 加一个走路帧导入模式（例如 `--walk-dir tools/art_raw_v2/sprites_walk`）：

1. 对每个方向的图：沿用现有的抠底（`_strip_chroma_auto`）和切人物（照 `_extract_2d_five_poses` 的做法，改成切 4 个）。
2. 4 帧用**同一个缩放系数**（按站立帧算 body_h），送进现有的 `_extract_scaled_cell`，保证脚底在 SOLE_Y=155、身高不跳。
3. 方向 → 行：正面→0，左前→1，左→2，左后→3，背面→4；5、6、7 照旧由 1、2、3 镜像。
4. 帧 → 列：站立→0，左脚前→1，经过→2，右脚前→3。
5. 有新原图的角色跳过 `_synth_walk_cardinal` 和 `_synth_walk_side_diag`；没有新原图的角色走老流程，不受影响。
6. 量化色数沿用现有的头部 40 色、身体 72 色，再加现有的墨线描边。
7. 法线图和 ORM 图照旧由脚本生成，不用 Antigravity 画。
8. 运行：`python tools/build_wuxia_8dir_sprites.py --only innkeeper_merchant --walk-dir tools/art_raw_v2/sprites_walk`

### 2.4 验收（每个角色）

- 8 行朝向正确：在游戏里让角色朝 8 个方向走一圈，没有倒着走（月球漫步），左右没反
- 4 帧脚底都在 y=155，逐帧身高差 ≤2 像素
- 走路循环不闪：头发、武器、帽子位置帧间不跳
- 颜色和老表接近：主色相差不大，不能突然变亮变灰
- GPU 截图里，人物和地面的接触阴影还在、人物暖色比例不低于第十一轮（男孩 R/B 约 2.06 以上）

### 2.5 角色先后顺序

场上出现最多的先做：

1. 第一批（8 个）：`wuguan_disciple`、`elder_angler`、`female_vendor`、`dock_porter`、`innkeeper_merchant`、`waiter_hawker`、`scholar_youth`、`girl_apprentice`
2. 第二批：`salt_bandit`、`waiter_xiaoer`、`innkeeper_sun`、`apothecary_chen`、`master_zhou`、`huasanye`、`qian_suanpan`、`boatman_wu`
3. 主角三张表（hero、luqingshuang、subanxia）：放第二批之后，因为是 4×4 布局，要另外确认行顺序
4. 其余 10 个最后做

### 2.6 关于人物“放大”

**先不放大格子。** 128×160 的格子里，人物现在大约 136 像素高，在游戏画面里只有 60–90 像素，瓶颈在镜头距离，不在格子大小。把格子放大到 256×320 也只会被缩小显示，糊的问题解决不了，还会让显存翻 4 倍。
真正要清晰，靠的是手画的干净像素（这次的走路帧）和更少的颜色。如果第一批做完后用户仍觉得人物太小，再单独讨论把 `crpg_unit.gd` 的 quad_h（现在 2.42×scale）调大 10–15%，那是一行代码的事，不用重画。

## 3. 优先级二：地面和墙面贴图

### 3.1 规格

| 贴图 | 路径 | 尺寸 | 用在哪 |
|---|---|---|---|
| `ground_b_jiangnan_bluestone` | `godot_project/assets/textures/qingxi_pbr/` | 256×256 | 广场、主街青石板 |
| `ground_b_jiangnan_alley_cobble` | 同上 | 256×256 | 巷子卵石 |
| `jiangnan_stucco_wall` | 同上 | 1024×1024 | 白粉墙 |
| `jiangnan_slate_tile` | 同上 | 1024×1024 | 屋顶青瓦 |
| `jiangnan_embankment_stone` | 同上 | 1024×1024 | 河岸条石 |
| `interior_wood_wall` | 同上 | 1024×1024 | 室内木墙 |
| `interior_timber_floor` | 同上 | 1024×1024 | 室内木地板 |
| `interior_cellar_stone` | 同上 | 1024×1024 | 地窖石墙地面 |

每张贴图在引擎里是三件套：`<key>.png`（颜色）、`<key>_normal.png`（法线）、`<key>_rough.png`（RGBA 打包）。
`_rough.png` 的通道约定不能变：R=粗糙度，G=高度，B=环境光遮蔽，A=材质代码（石头 200，碎石泥土 128，其他 255）。
引擎读取在 `godot_project/scripts/crpg/wuxia_material_batcher.gd` 的 `_resolve_pbr_tex(key, suffix)`。文件名不变就自动生效，不用改代码。

### 3.2 要 Antigravity 画什么

每张贴图只要两样：

- 颜色图（albedo）：按上表尺寸，**四边无缝平铺**，不带光照方向（不要画阴影高光，光由引擎打）
- 高度图（height）：同尺寸灰度图，白高黑低，石缝最黑

存放：`tools/art_raw_v2/textures/<key>_albedo.png`、`<key>_height.png`。

法线和 `_rough.png` 由 CC 用 `tools/build_stage2_ground_previews.py` 里的 `height_to_normal` 和 `pack_rough_rgba` 生成，不要让 Antigravity 画法线。

提示词模板：

```
Seamless tileable top-down texture, {描述，例如 worn Jiangnan bluestone paving slabs, irregular rectangles, mossy joints}.
Flat even lighting, no shadows, no highlights, no perspective. Muted natural colors, slight color variation
between stones, some stones darker and stained, a few chipped edges. Not too uniform, not over-sharpened,
no plastic look, no text. Square, {256 / 1024} px.
```

地面 256² 那两张是“真像素”风格（画面里一个贴图像素就是一个屏幕像素块），要求：

- 色数控制在 24–32 色，不抖动
- 石板大小不一，相邻石板亮度差 5–12%
- 缝隙 2–3 像素宽、颜色是深灰绿，不是黑线

### 3.3 再加两张贴花图（新素材）

广场磨损和雨水污渍现在是程序噪声做的，肉眼几乎看不出。换成手画贴花：

- `qingxi_pbr/decal_ground_wear_atlas.png`：512×512，2×2 格，四种：车辙磨亮、门口踩黑、积泥、青苔斑。透明底 PNG，边缘羽化。
- `qingxi_pbr/decal_wet_stain_atlas.png`：512×512，2×2 格，四种雨渍水印，透明底。

这两张需要 CC 在 `shaders/r34_wuxia/wuxia_world_relief.gdshader` 里加采样（替换现在 `ground_wear` 那段的 gw_xz 噪声），先只在广场打开，验收通过再推广。这一步比换贴图改动大，放在优先级二的最后。

### 3.4 验收

- 无缝：贴图 2×2 平铺，看不到接缝
- 亮度：换完后各场景平均亮度变化在 ±0.01 以内（雨街约 0.324、夜景约 0.204、地窖约 0.24），否则调颜色图整体亮度，别动 shader
- 6 套回归全过
- GPU 截图里地面“AI 感”是否下降，由用户判断

## 4. 优先级三：道具

### 4.1 规格

道具模型在 `godot_project/assets/models/props/`（GLB），贴图在 `godot_project/assets/textures/props/`，现在大多 256×256。

先换屏幕上最显眼的 6 个：

| 道具 | 现有贴图 | 新尺寸 |
|---|---|---|
| 集市摊位（market_stall）的布棚 | `cloth_crimson.png`、`cloth_indigo.png` | 512×512 |
| 货箱（cargo_crates） | `wood_crate_planks.png` | 512×512 |
| 酒坛（wine_jar） | `clay_jar.png` | 512×512 |
| 酒旗（wine_banner） | `banner_wine_cal.png` | 512×1024（竖） |
| 码头栈桥（wharf_pier） | `wood_aged_oak.png` | 512×512 |
| 药柜（herb_rack） | `herb_cabinet_drawers.png` | 512×512 |

### 4.2 要 Antigravity 画什么

- 和地面一样，只要颜色图 + 高度图，无缝（酒旗不要求无缝）
- 文件名不变，尺寸改成上表，法线和 rough 由脚本生成
- 酒旗上的“酒”字：画成书法字可以，但必须是一个清楚的“酒”字，不能是乱码笔画
- 存放：`tools/art_raw_v2/props/<名字>_albedo.png`、`_height.png`

### 4.3 接进引擎

文件名不变时直接覆盖即可。如果 GLB 里材质的 UV 是按 256 贴图做的密度，换成 512 不影响 UV，只是更清楚。改完在 Godot 里重新导入（删 `.import` 缓存或打开编辑器一次）。

### 4.4 验收

- 道具在 GPU 截图里近看不糊，远看颜色不跳
- 帧率不掉（m6 和 ch1 都在 110 以上，测之前关掉 Wallpaper Engine 和其他占显卡的程序）

## 5. 建议的执行顺序

1. 拉分支，读这份说明
2. 人物样张：`innkeeper_merchant` 5 张走路图 → 改构建脚本 → 出表 → 游戏里走一圈 → GPU 截图 → 给用户看
3. 用户认可后做第一批 7 个人物
4. 地面样张：`ground_b_jiangnan_bluestone` → 截图 → 给用户看
5. 认可后做其余地面墙面
6. 道具 6 个
7. 贴花（改 shader，最后做）

每一步做完都把截图对比和分数报告给用户；哪一步分数没涨，先停下来讨论，不要硬往下做。

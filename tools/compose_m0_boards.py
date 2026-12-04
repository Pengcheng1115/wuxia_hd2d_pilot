#!/usr/bin/env python3
"""Compose M0 Vegetation Before/After Board + M0 Full CRPG Live GPU Showcase Board."""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT_BRUSH = ROOT / "godot_project/assets/fonts/MaShanZheng-Regular.ttf"
FONT_MED = ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Medium.ttf"
FONT_REG = ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Regular.ttf"


def compose_m0_boards() -> None:
    m0 = ROOT / "deliverables/m0_shots"
    old = ROOT / "deliverables/town_shots"
    tt = ROOT / "deliverables/turntables"

    f_title = ImageFont.truetype(str(FONT_BRUSH), 46)
    f_sub = ImageFont.truetype(str(FONT_MED), 20)
    f_cap = ImageFont.truetype(str(FONT_MED), 22)
    f_sm = ImageFont.truetype(str(FONT_REG), 16)

    # 1. Vegetation Upgrade Before vs After + 3 New Tree Turntables
    W, H = 2040, 1460
    c = Image.new("RGB", (W, H), (24, 24, 26))
    d = ImageDraw.Draw(c)
    d.rectangle([0, 0, W, 94], fill=(16, 16, 18))
    d.text((30, 18), "青溪寒刃 M0 植被彻底翻新 实机前后对比与三套新树种验收板", font=f_title, fill=(244, 232, 202))

    # Top row: Before vs After (2 large 16:9 panels)
    top_panels = [
        ("改造前：单图 AI 3D 实心团块树（垂柳/竹丛偏绿棉球）", old / "town_01_morning_overview.png"),
        ("改造后：Blender 苍劲树干 + 手绘国画透明叶卡 + 风吹 Shader", m0 / "m0_01_foliage_v2_overview.png"),
    ]
    pw, ph = 970, 546
    for idx, (cap, p) in enumerate(top_panels):
        x0 = 32 + idx * (pw + 36)
        y0 = 116
        d.rounded_rectangle([x0 - 4, y0 - 4, x0 + pw + 4, y0 + ph + 44], radius=8, fill=(34, 34, 38), outline=(194, 164, 110), width=2)
        if p.exists():
            im = Image.open(p).convert("RGB").resize((pw, ph), Image.Resampling.LANCZOS)
            c.paste(im, (x0, y0))
        d.text((x0 + 12, y0 + ph + 8), cap, font=f_cap, fill=(242, 232, 206))

    # Bottom row: 3 Blender Tree Turntables + 1 In-Game Close-up
    bot_panels = [
        ("新江南垂柳 V2（弧形垂丝叶卡）", tt / "wuxia_willow_v2_preview.png"),
        ("新翠竹苔石丛 V2（分节竹竿+透明竹叶）", tt / "wuxia_bamboo_v2_preview.png"),
        ("新迎客古松太湖石 V2（云片松针）", tt / "wuxia_pine_rock_v2_preview.png"),
        ("青溪渡实机近景（垂柳/古松/拱桥）", m0 / "m0_02_foliage_v2_willow_closeup.png"),
    ]
    bw, bh = 470, 470
    for idx, (cap, p) in enumerate(bot_panels):
        x0 = 32 + idx * (bw + 32)
        y0 = 746
        d.rounded_rectangle([x0 - 4, y0 - 4, x0 + bw + 4, y0 + bh + 44], radius=8, fill=(34, 34, 38), outline=(168, 144, 102), width=2)
        if p.exists():
            im = Image.open(p).convert("RGB")
            # Center-crop 16:9 closeup to square or fit cleanly
            im.thumbnail((bw, bh), Image.Resampling.LANCZOS)
            ix = x0 + (bw - im.width) // 2
            iy = y0 + (bh - im.height) // 2
            c.paste(im, (ix, iy))
        d.text((x0 + 8, y0 + bh + 10), cap, font=f_sub, fill=(232, 224, 202))

    d.text((34, H - 36), "技术路线：Blender 5.2.1 程序化苍劲树干分枝 + Google Flow 0点数国画透明叶卡（带边缘扩色防白边）+ Godot 顶点色风吹 Shader", font=f_sm, fill=(182, 186, 178))
    out1 = ROOT / "M0_植被翻新_前后对比板.png"
    c.save(out1, quality=94)

    # 2. Full M0 CRPG Live GPU Showcase Board (3x2)
    W2, H2 = 2460, 1140
    c2 = Image.new("RGB", (W2, H2), (22, 22, 25))
    d2 = ImageDraw.Draw(c2)
    d2.rectangle([0, 0, W2, 86], fill=(15, 15, 18))
    d2.text((30, 16), "青溪寒刃 M0 HD-2D 武侠 CRPG 全系统实机验收总板", font=f_title, fill=(244, 232, 204))

    shots = [
        ("1. 青溪渡外景重构（低饱和青石/粉墙院墙/宋风远山）", m0 / "m0_01_foliage_v2_overview.png"),
        ("2. 码头木栈、老船夫、翻新浮尸与平滑水纹近景", m0 / "m0_02_foliage_v2_willow_closeup.png"),
        ("3. 零漂移8向3人小队 + 推门/线索 Alt 显影", m0 / "m0_03_crpg_alt_party_explore.png"),
        ("4. 黑面曹实装工笔NPC立绘 + 宣纸检定对话卷轴", m0 / "m0_04_crpg_dialogue_check.png"),
        ("5. M 键交互式《沧州九渡》水墨大地图（十五要地）", m0 / "m0_05_world_map_interactive.png"),
        ("6. 原地回合AP战（全独立8向精灵/柔墨火舌/柔化水花）", m0 / "m0_06_inplace_ap_combat.png"),
    ]
    sw, sh = 776, 436
    for idx, (cap, p) in enumerate(shots):
        r, col = divmod(idx, 3)
        x0 = 32 + col * (sw + 34)
        y0 = 108 + r * (sh + 68)
        d2.rounded_rectangle([x0 - 3, y0 - 3, x0 + sw + 3, y0 + sh + 42], radius=8, fill=(32, 32, 36), outline=(192, 162, 108), width=2)
        if p.exists():
            im = Image.open(p).convert("RGB").resize((sw, sh), Image.Resampling.LANCZOS)
            c2.paste(im, (x0, y0))
        d2.text((x0 + 10, y0 + sh + 8), cap, font=f_sub, fill=(240, 230, 204))

    out2 = ROOT / "M0_CRPG全系统_实机验收总板.png"
    c2.save(out2, quality=94)

    # 3. Four Playable Cutaway Interiors + Interior Dialogue & Story CG Showcase Board (3x2)
    W4, H4 = 2460, 1140
    c4 = Image.new("RGB", (W4, H4), (20, 20, 24))
    d4 = ImageDraw.Draw(c4)
    d4.rectangle([0, 0, W4, 86], fill=(14, 14, 18))
    d4.text((30, 16), "青溪寒刃 序章四处可推门3D室内、室内密谈与水墨画卷实机验收板", font=f_title, fill=(244, 232, 204))
    int_shots = [
        ("1. 醉月客栈 · 一楼大堂（孙掌柜/店小二/花三爷/后厨楼梯）", m0 / "m0_07_interior_inn_1f.png"),
        ("2. 醉月客栈 · 二楼东厢房（钱算盘/提刑司暗卫/盐引书案）", m0 / "m0_08_interior_inn_2f.png"),
        ("3. 清风武馆 · 正堂演武厅（周镇山/清风正气匾/双兵器架）", m0 / "m0_09_interior_wuguan.png"),
        ("4. 青溪酒肆药铺 & 地下盐窖（陈老掌柜/百子药柜/私盐巨缸）", m0 / "m0_10_interior_shop_cellar.png"),
        ("5. 室内实机密谈：花三爷立绘 + 巧手代检分支", m0 / "m0_11_interior_dialogue_huasanye.png"),
        ("6. 序章 16:9 工笔水墨剧情 CG 展演（青溪夜尸 · 按 G 切换）", m0 / "m0_12_story_cg_opening.png"),
    ]
    for idx, (cap, p) in enumerate(int_shots):
        r, col = divmod(idx, 3)
        x0 = 32 + col * (sw + 34)
        y0 = 108 + r * (sh + 68)
        d4.rounded_rectangle([x0 - 3, y0 - 3, x0 + sw + 3, y0 + sh + 42], radius=8, fill=(32, 32, 36), outline=(206, 172, 108), width=2)
        if p.exists():
            im = Image.open(p).convert("RGB").resize((sw, sh), Image.Resampling.LANCZOS)
            c4.paste(im, (x0, y0))
        d4.text((x0 + 10, y0 + sh + 8), cap, font=f_sub, fill=(240, 230, 204))
    out4 = ROOT / "M1_四处可进室内_实机验收展板.png"
    c4.save(out4, quality=94)

    # 4. Prologue Complete 2D Art Showcase Board (9 New NPC Busts + 13 Chars 8-Dir Strip + 3 Story CGs)
    W5, H5 = 2460, 1620
    c5 = Image.new("RGB", (W5, H5), (22, 21, 20))
    d5 = ImageDraw.Draw(c5)
    d5.rectangle([0, 0, W5, 86], fill=(14, 14, 16))
    d5.text((30, 16), "青溪寒刃 序章全美术资产总展板（9位新NPC立绘 + 13人8向像素精灵 + 3张水墨剧情CG）", font=f_title, fill=(244, 232, 204))

    # Row 1: All 9 new Prologue NPC bust portraits
    port_dir = ROOT / "godot_project/assets/characters/portraits"
    npcs = [
        ("boss_cao", "黑面曹"), ("salt_bandit", "盐帮刀手"), ("spy_archer", "提刑司暗卫"),
        ("qian_suanpan", "钱算盘"), ("master_zhou", "周镇山"), ("innkeeper_sun", "孙掌柜"),
        ("waiter_xiaoer", "店小二"), ("apothecary_chen", "陈老掌柜"), ("boatman_wu", "老船夫"),
    ]
    nw, nh = 242, 304
    for i, (cid, nm) in enumerate(npcs):
        x0 = 32 + i * (nw + 27)
        y0 = 110
        d5.rounded_rectangle([x0 - 3, y0 - 3, x0 + nw + 3, y0 + nh + 36], radius=6, fill=(44, 40, 34), outline=(196, 164, 102), width=2)
        bp = port_dir / f"{cid}_bust.png"
        if bp.exists():
            im = Image.open(bp).convert("RGBA").resize((nw, nh), Image.Resampling.LANCZOS)
            c5.paste(im, (x0, y0), im)
        d5.text((x0 + 12, y0 + nh + 6), nm, font=f_sub, fill=(242, 232, 204))

    # Row 2: 13-character 8-direction HD-2D pixel sprite lineup (front/side/back + walk frames)
    spr_dir = ROOT / "godot_project/assets/sprites/wuxia_8dir"
    all_13 = [
        ("shenjuan", "沈倦"), ("subanxia", "苏半夏"), ("luqingshuang", "陆青霜"), ("huasanye", "花三爷"),
        ("boss_cao", "黑面曹"), ("salt_bandit", "盐帮刀手"), ("spy_archer", "提刑司暗卫"), ("qian_suanpan", "钱算盘"),
        ("master_zhou", "周镇山"), ("innkeeper_sun", "孙掌柜"), ("waiter_xiaoer", "店小二"),
        ("apothecary_chen", "陈老掌柜"), ("boatman_wu", "老船夫"),
    ]
    d5.text((34, 470), "全部 13 位序章角色 零漂移 8 向 HD-2D 像素精灵（每角色展示 正面 / 左侧走姿 / 背面 / 右侧，配体法线与 ORM）", font=f_cap, fill=(234, 214, 166))
    cw5, ch5 = 174, 420
    for i, (cid, nm) in enumerate(all_13):
        x0 = 30 + i * (cw5 + 11)
        y0 = 510
        d5.rounded_rectangle([x0 - 2, y0 - 2, x0 + cw5 + 2, y0 + ch5 + 34], radius=6, fill=(36, 36, 40), outline=(150, 132, 96), width=1)
        sp = spr_dir / f"{cid}_sheet.png"
        if sp.exists():
            sh_im = Image.open(sp).convert("RGBA")
            # Extract 4 representative cells: R0C0 (Front), R2C1 (Left stride), R4C0 (Back), R6C3 (Right stride)
            picks = [(0, 0), (2, 1), (4, 0), (6, 3)]
            for pi, (rr, cc) in enumerate(picks):
                cell = sh_im.crop((cc * 128, rr * 160, (cc + 1) * 128, (rr + 1) * 160)).resize((84, 105), Image.Resampling.NEAREST)
                px = x0 + 3 + (pi % 2) * 85
                py = y0 + 6 + (pi // 2) * 204
                c5.paste(cell, (px, py), cell)
            # Also show compact mid-row diagonal FL (R1C0) & BL (R3C0)
            for pi, (rr, cc) in enumerate(((1, 0), (3, 0))):
                cell = sh_im.crop((cc * 128, rr * 160, (cc + 1) * 128, (rr + 1) * 160)).resize((84, 105), Image.Resampling.NEAREST)
                c5.paste(cell, (x0 + 3 + pi * 85, y0 + 108), cell)
            for pi, (rr, cc) in enumerate(((5, 0), (7, 0))):
                cell = sh_im.crop((cc * 128, rr * 160, (cc + 1) * 128, (rr + 1) * 160)).resize((84, 105), Image.Resampling.NEAREST)
                c5.paste(cell, (x0 + 3 + pi * 85, y0 + 312), cell)
        d5.text((x0 + 10, y0 + ch5 + 6), nm, font=f_sub, fill=(238, 228, 202))

    # Row 3: 3 Prologue 16:9 Gongbi Story CGs
    cg_dir = ROOT / "godot_project/assets/cg"
    cgs = [
        ("序章 CG 01 · 青溪夜尸（晨雾拱桥验尸）", cg_dir / "cg_prologue_01_corpse_mist.png"),
        ("序章 CG 02 · 寒鸦谷火海（十五年前旧案回忆）", cg_dir / "cg_prologue_02_hanya_fire.png"),
        ("序章 CG 03 · 夜雨入沧州（三人乘乌篷启程）", cg_dir / "cg_prologue_03_night_boat.png"),
    ]
    d5.text((34, 984), "序章 3 张 16:9 工笔水墨剧情 CG（游戏内按 G 键或触发剧情随时展演）", font=f_cap, fill=(234, 214, 166))
    gw, gh = 776, 436
    for i, (cap, p) in enumerate(cgs):
        x0 = 32 + i * (gw + 34)
        y0 = 1026
        d5.rounded_rectangle([x0 - 3, y0 - 3, x0 + gw + 3, y0 + gh + 40], radius=8, fill=(32, 32, 36), outline=(212, 178, 108), width=2)
        if p.exists():
            im = Image.open(p).convert("RGB").resize((gw, gh), Image.Resampling.LANCZOS)
            c5.paste(im, (x0, y0))
        d5.text((x0 + 12, y0 + gh + 8), cap, font=f_sub, fill=(242, 232, 206))
    d5.text((34, H5 - 40), "全 18 位角色半身立绘（9 主角企划 + 9 序章 NPC）· 13 位序章角色 8 向零漂移像素精灵 · 3 张序章水墨剧情 CG · 全部已实机接入 Godot 4.7.2", font=f_sm, fill=(184, 188, 180))
    out5 = ROOT / "M1_序章全美术_立绘精灵CG总展板.png"
    c5.save(out5, quality=94)

    # 5. Before vs After Craft Overhaul Comparison Board (2x3)
    v1 = ROOT / "deliverables/m0_shots_v1_backup"
    out3 = ROOT / "M0_晨风镇工艺精修_前后对比板.png"
    if v1.exists():
        W3, H3 = 2200, 1520
        c3 = Image.new("RGB", (W3, H3), (20, 20, 23))
        d3 = ImageDraw.Draw(c3)
        d3.rectangle([0, 0, W3, 86], fill=(14, 14, 17))
        d3.text((30, 16), "青溪寒刃 外景质感、NPC立绘与8向实机战斗 前后对比验收板", font=f_title, fill=(244, 232, 204))
        pairs = [
            ("旧版外景：亮黄砖广场 + 荧光绿草坪 + 发白石桥 + 孤立建筑", v1 / "m0_01_foliage_v2_overview.png",
             "新版外景：低饱和江南青石 + 粉墙黛瓦院墙 + 风化青石桥 + 宋风远山", m0 / "m0_01_foliage_v2_overview.png"),
            ("旧版对话：无NPC立绘（全用主角占位）+ 白底生硬剪裁", v1 / "m0_04_crpg_dialogue_check.png",
             "新版对话：全9位序章NPC专属工笔立绘（图示黑面曹）+ 宣纸长卷", m0 / "m0_04_crpg_dialogue_check.png"),
            ("旧版战斗：全敌复用主角换色 + 生硬白水圈 + 橙光溢出", v1 / "m0_06_inplace_ap_combat.png",
             "新版战斗：全独立8向精灵（黑面曹/刀手/暗卫）+ 柔化水花与立体火舌", m0 / "m0_06_inplace_ap_combat.png"),
        ]
        cw, ch = 1040, 412
        for r, (c_old, p_old, c_new, p_new) in enumerate(pairs):
            y0 = 106 + r * (ch + 62)
            for col, (cap, p, brd) in enumerate(((c_old, p_old, (140, 110, 96)), (c_new, p_new, (212, 178, 104)))):
                x0 = 36 + col * (cw + 48)
                d3.rounded_rectangle([x0 - 3, y0 - 3, x0 + cw + 3, y0 + ch + 38], radius=8, fill=(30, 30, 34), outline=brd, width=2)
                if p.exists():
                    im = Image.open(p).convert("RGB").resize((cw, ch), Image.Resampling.LANCZOS)
                    c3.paste(im, (x0, y0))
                d3.text((x0 + 10, y0 + ch + 6), cap, font=f_sub, fill=(240, 232, 208))
        c3.save(out3, quality=94)
        print("M0_BOARDS_OK:", out1, out2, out3, out4, out5)
    else:
        print("M0_BOARDS_OK:", out1, out2, out4, out5)


if __name__ == "__main__":
    compose_m0_boards()

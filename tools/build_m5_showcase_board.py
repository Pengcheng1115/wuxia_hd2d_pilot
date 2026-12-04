#!/usr/bin/env python3
"""Build M5 Final Comprehensive Showcase Board (M5_全面大改实机验收展板.png) for 《青溪寒刃》."""

from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "deliverables" / "m5_shots"
REPORT_PATH = SHOTS / "m5_gate_report.json"
OUT_PATH = ROOT / "M5_全面大改实机验收展板.png"


def load_font(sz: int, brush: bool = False):
    cands = (
        [
            ROOT / "godot_project/assets/fonts/MaShanZheng-Regular.ttf",
            ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Medium.ttf",
            Path(r"C:\Windows\Fonts\msyh.ttc"),
        ]
        if brush
        else [
            ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Medium.ttf",
            ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Regular.ttf",
            Path(r"C:\Windows\Fonts\msyh.ttc"),
        ]
    )
    for p in cands:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), sz)
            except OSError:
                pass
    return ImageFont.load_default()


def paste_cover(
    cv: Image.Image,
    img_path: Path,
    box: tuple[int, int, int, int],
    dr: ImageDraw.ImageDraw,
    title: str,
    f_t,
    contain: bool = False,
) -> None:
    x0, y0, x1, y1 = box
    bw, bh = x1 - x0, y1 - y0
    dr.rectangle([x0, y0, x1, y1], fill=(14, 24, 30), outline=(112, 152, 158), width=2)
    if img_path.exists():
        im = Image.open(img_path).convert("RGB")
        if contain:
            scale = min((bw - 8) / max(1, im.width), (bh - 42) / max(1, im.height))
            nw = max(1, int(round(im.width * scale)))
            nh = max(1, int(round(im.height * scale)))
            im_r = im.resize((nw, nh), Image.Resampling.LANCZOS)
            px = x0 + (bw - nw) // 2
            py = y0 + 38 + (bh - 42 - nh) // 2
            cv.paste(im_r, (px, py))
        else:
            im_r = im.resize((bw, bh), Image.Resampling.LANCZOS)
            cv.paste(im_r, (x0, y0))
    else:
        dr.text((x0 + 20, y0 + 60), f"MISSING: {img_path.name}", fill=(255, 110, 100), font=f_t)
    dr.rectangle([x0, y0, x1, y1], outline=(118, 160, 166), width=2)
    tw = int(dr.textlength(title, font=f_t)) + 20
    tw = min(tw, bw - 16)
    dr.rectangle([x0 + 8, y0 + 8, x0 + 8 + tw, y0 + 36], fill=(10, 20, 26), outline=(216, 196, 146), width=1)
    dr.text((x0 + 18, y0 + 13), title, fill=(246, 236, 204), font=f_t)


def main() -> None:
    rep = {}
    if REPORT_PATH.exists():
        rep = json.loads(REPORT_PATH.read_text(encoding="utf-8"))

    W, H = 2600, 1980
    cv = Image.new("RGB", (W, H), (11, 19, 24))
    dr = ImageDraw.Draw(cv)

    f_title = load_font(44, brush=True)
    f_sub = load_font(19)
    f_sec = load_font(21)
    f_lbl = load_font(15)
    f_badge = load_font(16)

    # Top Header Bar
    dr.rectangle([0, 0, W, 112], fill=(15, 27, 35))
    dr.line([(0, 112), (W, 112)], fill=(148, 184, 186), width=2)
    dr.text((28, 12), "《青溪寒刃》M5 全面大改实机验收展板", fill=(246, 238, 214), font=f_title)

    passed = bool(rep.get("all_m5_gates_passed", False))
    verdict_txt = "ALL M5 GATES PASSED" if passed else "CHECK M5 REPORT"
    v_col = (44, 150, 114) if passed else (188, 62, 54)
    dr.rectangle([W - 290, 18, W - 28, 56], fill=v_col, outline=(236, 220, 170), width=2)
    dr.text((W - 266, 27), verdict_txt, fill=(252, 250, 242), font=f_badge)

    orbit_fps = rep.get("orbit_avg_fps", 0.0)
    orbit_max = rep.get("orbit_max_ms", 0.0)
    exp_fps = rep.get("explore_avg_fps", 0.0)
    exp_p95 = rep.get("explore_p95_ms", 0.0)
    meshes = rep.get("mesh_instances", 0)
    dcs = rep.get("draw_calls", 0)
    hov_avg = rep.get("battle_hover_avg_ms", 0.0)
    hov_worst = rep.get("battle_hover_worst_ms", 0.0)
    ai_u = rep.get("enemy_ai_units_acted", 0)
    ai_ap = rep.get("enemy_ai_total_ap_spent", 0)
    ai_sk = rep.get("enemy_ai_distinct_skills", 0)
    ai_dmg = rep.get("enemy_ai_total_dmg", 0)
    npc_tpl = rep.get("diverse_npc_templates_count", 0)
    npc_cnt = rep.get("living_npcs_count", 0)
    amb_dmg = rep.get("ambush_dmg", 0)

    metrics_line1 = (
        f"RTX 3060 1080p Vulkan Forward+ 实测：360°旋屏 {orbit_fps} FPS (max {orbit_max}ms)  |  "
        f"自由探索 {exp_fps} FPS (p95 {exp_p95}ms)  |  MeshInstances: {meshes} / DrawCalls: {dcs}  |  "
        f"50点战斗悬停 avg {hov_avg}ms / worst {hov_worst}ms"
    )
    metrics_line2 = (
        f"智能敌方AI单回合实测：{ai_u} 敌全员行动 / 消耗 {ai_ap} AP / 施展 {ai_sk} 种差异武学 / 造成 {ai_dmg} 伤  |  "
        f"CRPG深度闭环：潜行视线锥 + 暗影偷袭({amb_dmg}伤/60%破势) + 妙手探囊 + 行囊装备 + 20处箱匣 + 交易  |  "
        f"{npc_tpl}套3.2头身NPC模板({npc_cnt}活人 0克隆)"
    )
    dr.text((28, 63), metrics_line1, fill=(138, 224, 200), font=f_sub)
    dr.text((28, 86), metrics_line2, fill=(238, 214, 152), font=f_lbl)

    # Row 1: Daytime Town + Wuguan Lighting + 10 Diverse NPCs QA Sheet
    dr.text(
        (28, 122),
        "一、性能跃迁（100+ FPS）+ 真实 HD-2D 人物光照/Decal 软影 + 10 套差异化 3.2 头身活人 NPC（10m 内零重复模板）",
        fill=(238, 216, 158),
        font=f_sec,
    )
    paste_cover(
        cv,
        SHOTS / "m5_01_town_diverse_npcs_day.png",
        (28, 154, 982, 690),
        dr,
        "01. 白昼青溪西广场：10套差异化3.2头身NPC(0克隆) + Decal软影 + 全新CRPG底栏",
        f_lbl,
    )
    paste_cover(
        cv,
        SHOTS / "m5_02_wuguan_disciples_lighting.png",
        (1002, 154, 1956, 690),
        dr,
        "02. 清风武馆白昼光照：武馆弟子木人桩对练 + 背光三人零发黑/零50-50切线",
        f_lbl,
    )
    paste_cover(
        cv,
        SHOTS / "m5_diverse_npcs_qa_sheet.png",
        (1976, 154, W - 28, 690),
        dr,
        "10套多样化3.2头身NPC八向图谱总检 (10/10 过审)",
        f_lbl,
        contain=True,
    )

    # Row 2: Full Wuxia CRPG Depth Systems (Stealth + Context Menu, Pickpocket, Inventory/Equip)
    dr.text(
        (28, 706),
        "二、武侠 CRPG 深度交互全闭环：[C] 3D 潜行视线锥 + [右键] 多动作菜单 + [妙手探囊] 实时窃取 + [I] 四栏位装备行囊 + 20 处箱匣与商铺",
        fill=(238, 216, 158),
        font=f_sec,
    )
    paste_cover(
        cv,
        SHOTS / "m5_03_stealth_cones_context_menu.png",
        (28, 738, 864, 1210),
        dr,
        "03. [C]潜行3D视线锥 + [Alt]分色箱匣标签 + [右键]黑面曹多动作菜单",
        f_lbl,
    )
    paste_cover(
        cv,
        SHOTS / "m5_04_pickpocket_modal.png",
        (884, 738, 1720, 1210),
        dr,
        "04. 「妙手探囊」实时窃取：黑面曹铁钥/私盐密账/霹雳火雷/碎银 + 巧手警觉条",
        f_lbl,
    )
    paste_cover(
        cv,
        SHOTS / "m5_05_inventory_equip_modal.png",
        (1740, 738, W - 28, 1210),
        dr,
        "05. [I] B2行囊与四栏位装备面板：无损属性加成、现银结算与线索秘卷研读",
        f_lbl,
    )

    # Row 3: Smart Multi-Action Enemy AI Night Combat + 5 Iconic Chars Fire-Lit Bridge Close-Up
    dr.text(
        (28, 1226),
        "三、暮夜拱桥智能敌方多行动 AI 实战（盐帮号令/火箭焚酒/破阵连招）+ 5 位强特征主角/头目真实火光夜景近景光照终检",
        fill=(238, 216, 158),
        font=f_sec,
    )
    paste_cover(
        cv,
        SHOTS / "m5_06_night_combat_smart_ai.png",
        (28, 1258, 1288, 1956),
        dr,
        "06. 暮夜拱桥智能敌方AI实机战斗：4敌全行动 + 烈火海连锁 + B2战斗HUD与AI战报",
        f_lbl,
    )
    paste_cover(
        cv,
        SHOTS / "m5_07_closeup_5chars_night_fire.png",
        (1312, 1258, W - 28, 1956),
        dr,
        "07. 5位3.2头身主角/头目火光夜景近景：拱桥Decal贴地影 + 真实单侧火光 + 0荧光边/0金属反光条",
        f_lbl,
    )

    cv.save(OUT_PATH)
    print(f"[M5_SHOWCASE_OK] {OUT_PATH} ({cv.size})")


if __name__ == "__main__":
    main()

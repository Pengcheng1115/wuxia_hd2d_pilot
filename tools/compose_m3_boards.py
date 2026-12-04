#!/usr/bin/env python3
"""Compose M3 Before/After (M2 vs M3) visual showcase boards for 《青溪寒刃》."""

from __future__ import annotations

import json
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\wuxia_hd2d_pilot")
M2_DIR = ROOT / "deliverables" / "m2_shots"
M3_DIR = ROOT / "deliverables" / "m3_shots"
FONT_BRUSH = ROOT / "godot_project" / "assets" / "fonts" / "MaShanZheng-Regular.ttf"
FONT_BODY = ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf"


def load_font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    if path.exists():
        return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def build_before_after_board(
    title: str,
    subtitle: str,
    pairs: list[tuple[Path, str, Path, str]],
    out_path: Path,
    cell_w: int = 920,
    cell_h: int = 518,
) -> None:
    pad = 28
    gap_x = 24
    gap_y = 22
    header_h = 114
    label_h = 44
    rows = len(pairs)
    board_w = pad * 2 + cell_w * 2 + gap_x
    board_h = header_h + pad + rows * (cell_h + label_h) + (rows - 1) * gap_y + pad

    canvas = Image.new("RGB", (board_w, board_h), (16, 17, 19))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(FONT_BRUSH, 46)
    f_sub = load_font(FONT_BODY, 21)
    f_lbl = load_font(FONT_BODY, 21)
    f_badge = load_font(FONT_BODY, 18)

    draw.rectangle([0, 0, board_w, header_h], fill=(23, 22, 20))
    draw.line([0, header_h - 3, board_w, header_h - 3], fill=(184, 152, 92), width=3)
    draw.text((pad, 14), title, fill=(246, 234, 198), font=f_title)
    draw.text((pad, 72), subtitle, fill=(192, 188, 172), font=f_sub)

    for r, (p_old, cap_old, p_new, cap_new) in enumerate(pairs):
        y0 = header_h + pad + r * (cell_h + label_h + gap_y)
        for col, (p, cap, is_new) in enumerate([(p_old, cap_old, False), (p_new, cap_new, True)]):
            x0 = pad + col * (cell_w + gap_x)
            border_col = (196, 162, 96) if is_new else (96, 92, 86)
            draw.rectangle([x0 - 2, y0 - 2, x0 + cell_w + 2, y0 + cell_h + label_h + 2], outline=border_col, width=2)
            if p.exists():
                img = Image.open(p).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
                canvas.paste(img, (x0, y0))
            else:
                draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=(42, 24, 24))
                draw.text((x0 + 24, y0 + 24), f"MISSING: {p.name}", fill=(255, 128, 128), font=f_lbl)

            # Corner badge
            badge_txt = "M3 升级后" if is_new else "M2 优化前"
            badge_bg = (146, 46, 36) if is_new else (58, 56, 54)
            bw = 112
            draw.rectangle([x0 + 12, y0 + 12, x0 + 12 + bw, y0 + 42], fill=badge_bg, outline=(220, 196, 138) if is_new else (130, 126, 118), width=1)
            draw.text((x0 + 24, y0 + 16), badge_txt, fill=(248, 240, 218), font=f_badge)

            draw.rectangle([x0, y0 + cell_h, x0 + cell_w, y0 + cell_h + label_h], fill=(24, 23, 21))
            draw.text((x0 + 14, y0 + cell_h + 9), cap, fill=(242, 230, 198) if is_new else (188, 184, 174), font=f_lbl)

    canvas.save(out_path, quality=94)
    print("SAVED_BOARD:", out_path)


def build_grid_board(title: str, subtitle: str, items: list[tuple[Path, str]], out_path: Path, cols: int = 3, cell_w: int = 920, cell_h: int = 518) -> None:
    pad = 28
    gap = 20
    header_h = 114
    label_h = 44
    rows = (len(items) + cols - 1) // cols
    board_w = pad * 2 + cols * cell_w + (cols - 1) * gap
    board_h = header_h + pad + rows * (cell_h + label_h) + (rows - 1) * gap + pad

    canvas = Image.new("RGB", (board_w, board_h), (16, 17, 19))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(FONT_BRUSH, 46)
    f_sub = load_font(FONT_BODY, 21)
    f_lbl = load_font(FONT_BODY, 20)

    draw.rectangle([0, 0, board_w, header_h], fill=(23, 22, 20))
    draw.line([0, header_h - 3, board_w, header_h - 3], fill=(184, 152, 92), width=3)
    draw.text((pad, 14), title, fill=(246, 234, 198), font=f_title)
    draw.text((pad, 72), subtitle, fill=(192, 188, 172), font=f_sub)

    for idx, (p, caption) in enumerate(items):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_w + gap)
        y0 = header_h + pad + r * (cell_h + label_h + gap)
        draw.rectangle([x0 - 2, y0 - 2, x0 + cell_w + 2, y0 + cell_h + label_h + 2], outline=(168, 138, 84), width=2)
        if p.exists():
            img = Image.open(p).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
            canvas.paste(img, (x0, y0))
        else:
            draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=(42, 24, 24))
            draw.text((x0 + 24, y0 + 24), f"MISSING: {p.name}", fill=(255, 128, 128), font=f_lbl)
        draw.rectangle([x0, y0 + cell_h, x0 + cell_w, y0 + cell_h + label_h], fill=(24, 23, 21))
        draw.text((x0 + 14, y0 + cell_h + 10), caption, fill=(240, 228, 196), font=f_lbl)

    canvas.save(out_path, quality=94)
    print("SAVED_BOARD:", out_path)


def main() -> None:
    rep_path = M3_DIR / "m3_gate_report.json"
    sub_stats = "1024px Poly Haven CC0 真扫描 PBR 贴图 + R6 级材质/剖切/精灵着色器 + 原地 AP 战斗 VFX/动作/机位重构"
    if rep_path.exists():
        rep = json.loads(rep_path.read_text(encoding="utf-8"))
        sub_stats = (
            f"1080p RTX 3060 实机 | 平均 {rep.get('avg_fps')} FPS (1% Low {rep.get('low_1pct_fps')} FPS) | "
            f"DC {int(rep.get('draw_calls', 0))} | 无缝室内 {rep.get('cutaway_buildings_verified')}/{rep.get('cutaway_buildings_total')} | "
            f"黑屏淡出={rep.get('max_screen_fade')} | 0 重叠"
        )

    pairs = [
        (
            M2_DIR / "m2_15_inplace_ap_combat.png",
            "旧版 M2 战斗：机位过远、右桥死黑、白丝带与简笔画火苗、全员木桩站姿",
            M3_DIR / "m3_15_inplace_ap_combat.png",
            "新版 M3 战斗：近景移轴、月火打光、崩山掌气浪、焦土火海与动作破势",
        ),
        (
            M2_DIR / "m2_02_west_plaza_bridge.png",
            "旧版 M2 西岸广场与石桥：512px 程序青石板平铺、无路缘过渡、果冻水面",
            M3_DIR / "m3_02_west_plaza_bridge.png",
            "新版 M3 西岸广场与石桥：1K Poly Haven 青石法线粗糙度、石条路缘与芦苇野花、波光翡翠青溪",
        ),
        (
            M2_DIR / "m2_04_inn_exterior_approach.png",
            "旧版 M2 醉月客栈外观：平面粉墙、光滑纯红方柱、波纹铁皮青瓦",
            M3_DIR / "m3_04_inn_exterior_approach.png",
            "新版 M3 醉月客栈外观：斑驳灰泥粉墙、朱漆木纹柱+柱础石、立体金框匾额、垂脊青瓦与石门槛",
        ),
        (
            M2_DIR / "m2_05_inn_1f_seamless_cutaway.png",
            "旧版 M2 客栈 1F 无缝剖切：薄纸片空心墙、家具悬空、门框地板一刀切",
            M3_DIR / "m3_05_inn_1f_seamless_cutaway.png",
            "新版 M3 客栈 1F 无缝剖切：R6 同款厚实暗石墙芯封边、家具接触影接地、织锦地毯与青石门槛",
        ),
    ]
    build_before_after_board(
        "《青溪寒刃》M3 - 材质光影与原地战斗 M2 前后对比总展板",
        sub_stats,
        pairs,
        ROOT / "M3_材质与战斗大改_M2前后对比总展板.png",
    )

    detail_items = [
        (M3_DIR / "m3_15_inplace_ap_combat.png", "1. 崩山推掌冲击波 + 烈酒燃火海（黑烟/火星/焦土/动态照亮石桥水面）"),
        (M3_DIR / "m3_15c_combat_execute_slash.png", "2. 水墨飞白剑弧与寒鸦处决交叉斩特写 + 破势跪姿 + R6 零畸变精灵"),
        (M3_DIR / "m3_03_wharf_boats_watergate.png", "3. 西岸码头、乌篷船、垂直苔石驳岸与锻铁水门（内灯补光）"),
        (M3_DIR / "m3_08_wuguan_courtyard_hall.png", "4. 清风大武馆演武大院与正堂（1K 打磨青石砖 + 蓝靛织毯 + 立体牌匾）"),
        (M3_DIR / "m3_10_underground_cellar_seamless.png", "5. 地下私盐暗窖（粗砌湿石盐霜 + 缝隙封堵 + 暖灯石壁高光）"),
        (M3_DIR / "m3_01_town_220m_aerial.png", "6. 220m×220m 青溪渡全景鸟瞰（水体波光 + 植被生态 + 青绿远山）"),
    ]
    build_grid_board(
        "《青溪寒刃》M3 - 全场景 PBR 材质与战斗演出实机细节总览",
        sub_stats,
        detail_items,
        ROOT / "M3_全场景材质与战斗实机细节展板.png",
        cols=3,
    )


if __name__ == "__main__":
    main()

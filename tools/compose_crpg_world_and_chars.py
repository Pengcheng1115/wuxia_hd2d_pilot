#!/usr/bin/env python3
"""Compose annotated CJK World Map + Character Model & Portrait Boards for 《青溪寒刃》.

Usage:
  python tools/compose_crpg_world_and_chars.py --world-map <path> --chars <id=path> [...]
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT_DIR = ROOT / "godot_project" / "assets" / "fonts"
FONT_CALLIGRAPHY = FONT_DIR / "MaShanZheng-Regular.ttf"
FONT_BODY_MED = FONT_DIR / "LXGWWenKaiGB-Medium.ttf"
FONT_BODY_REG = FONT_DIR / "LXGWWenKaiGB-Regular.ttf"

WORLD_MAP_DATA = ROOT / "godot_project" / "data" / "world_map_nodes.json"
WORLD_MAP_ASSET_DIR = ROOT / "godot_project" / "assets" / "world_map"
CHAR_MODEL_DIR = ROOT / "godot_project" / "assets" / "characters" / "models"
CHAR_PORTRAIT_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"

CHAR_META: Dict[str, Dict[str, str]] = {
    "shenjuan": {
        "name": "沈倦",
        "role": "主角 · 青溪渡灰道仵作/散镖",
        "faction": "无门无派（自由站队）",
        "school": "直刀/断脉奇学",
        "skills": "验尸内察 · 全系可修",
        "accent": "#2f4e6b",
    },
    "subanxia": {
        "name": "苏半夏",
        "role": "同伴 · 药王谷叛出毒医",
        "faction": "中立偏善（药王谷旧徒）",
        "school": "歧黄毒医 / 银针渡穴",
        "skills": "见识 · 辨毒验尸",
        "accent": "#3c735b",
    },
    "luqingshuang": {
        "name": "陆青霜",
        "role": "同伴 · 断剑庄弃徒女剑客",
        "faction": "正道守序（可转向冷酷复仇）",
        "school": "追风连击剑",
        "skills": "内察 · 威势",
        "accent": "#39527a",
    },
    "huasanye": {
        "name": "花三爷",
        "role": "同伴 · 江南神偷百晓生",
        "faction": "灰道实用（独狼最佳拍档）",
        "school": "千机暗器 / 灭灯潜行",
        "skills": "巧手 · 机变",
        "accent": "#6e3d56",
    },
    "tiewujiu": {
        "name": "铁无咎",
        "role": "同伴 · 沈家断臂重刀旧部",
        "faction": "正道刚烈（死忠主角/恨朝廷）",
        "school": "重岳霸体刀 / 机括臂",
        "skills": "威势 · 筋骨破阵",
        "accent": "#7a4e2c",
    },
    "yinjiuniang": {
        "name": "殷九娘",
        "role": "同伴 · 血衣楼失势女刺客",
        "faction": "邪道冷酷（可救赎洗白）",
        "school": "暗影寒毒短刃",
        "skills": "巧手 · 内察",
        "accent": "#7a2636",
    },
    "xiaolinchuan": {
        "name": "萧临川",
        "role": "同伴 · 提刑司年轻千户",
        "faction": "朝廷清流（铁血肃贪）",
        "school": "官家破甲长枪",
        "skills": "威势 · 见识",
        "accent": "#852d25",
    },
    "kongwen": {
        "name": "空闻疯僧",
        "role": "同伴 · 少林逐出醉拳武痴",
        "faction": "混沌中立（全阵营兼容）",
        "school": "太极卸力酒拳",
        "skills": "内察 · 奇门破招",
        "accent": "#8c652a",
    },
    "baiya": {
        "name": "白鸦",
        "role": "隐藏同伴 · 寒鸦谷镜像死士",
        "faction": "暗黑/独狼隐藏线",
        "school": "断脉奇门双刃",
        "skills": "暗杀 · 全系拆招",
        "accent": "#2d3038",
    },
}


def load_font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size=size)


def hex_to_rgb(h: str) -> Tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def draw_dashed_line(
    draw: ImageDraw.ImageDraw,
    p0: Tuple[float, float],
    p1: Tuple[float, float],
    color: Tuple[int, int, int, int],
    width: int = 3,
    dash: float = 12.0,
    gap: float = 8.0,
) -> None:
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    dist = math.hypot(dx, dy)
    if dist < 1:
        return
    ux, uy = dx / dist, dy / dist
    cur = 0.0
    while cur < dist:
        end = min(cur + dash, dist)
        draw.line(
            [
                (p0[0] + ux * cur, p0[1] + uy * cur),
                (p0[0] + ux * end, p0[1] + uy * end),
            ],
            fill=color,
            width=width,
        )
        cur += dash + gap


def render_annotated_world_map(raw_path: Path) -> Tuple[Path, Path]:
    WORLD_MAP_ASSET_DIR.mkdir(parents=True, exist_ok=True)
    raw_dest = WORLD_MAP_ASSET_DIR / "world_map_cangzhou_raw.png"
    if raw_path.resolve() != raw_dest.resolve():
        shutil.copy2(raw_path, raw_dest)

    with WORLD_MAP_DATA.open("r", encoding="utf-8") as f:
        data = json.load(f)

    base = Image.open(raw_dest).convert("RGBA")
    # Normalize canvas to 1920x1080 for crisp vector typography
    target_w, target_h = 1920, 1080
    if base.size != (target_w, target_h):
        base = base.resize((target_w, target_h), Image.Resampling.LANCZOS)

    overlay = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    # Subtle dark ink vignette frame + warm gold inner border
    draw.rectangle([14, 14, target_w - 15, target_h - 15], outline=(214, 188, 134, 190), width=3)
    draw.rectangle([22, 22, target_w - 23, target_h - 23], outline=(42, 34, 28, 170), width=2)

    nodes_by_id = {n["id"]: n for n in data["nodes"]}
    drawn_edges = set()
    for n in data["nodes"]:
        p0 = (n["norm_x"] * target_w, n["norm_y"] * target_h)
        for nb_id in n.get("roads", []):
            key = tuple(sorted((n["id"], nb_id)))
            if key in drawn_edges or nb_id not in nodes_by_id:
                continue
            drawn_edges.add(key)
            nb = nodes_by_id[nb_id]
            p1 = (nb["norm_x"] * target_w, nb["norm_y"] * target_h)
            draw_dashed_line(draw, p0, p1, (48, 36, 26, 175), width=4, dash=14, gap=9)
            draw_dashed_line(draw, p0, p1, (236, 220, 184, 140), width=2, dash=14, gap=9)

    f_title = load_font(FONT_CALLIGRAPHY, 54)
    f_sub = load_font(FONT_BODY_MED, 20)
    f_node = load_font(FONT_BODY_MED, 21)
    f_tag = load_font(FONT_BODY_REG, 15)
    f_num = load_font(FONT_BODY_MED, 17)

    # Title plaque at top-left (x:36, y:34) — dynamically fits title + subtitle cleanly
    tbox = draw.textbbox((0, 0), data["title"], font=f_title)
    sbox = draw.textbbox((0, 0), data["subtitle"], font=f_sub)
    plaque_w = max(tbox[2] - tbox[0], sbox[2] - sbox[0]) + 48
    plaque_box = [36, 34, 36 + plaque_w, 140]
    draw.rounded_rectangle(plaque_box, radius=10, fill=(24, 21, 18, 210), outline=(206, 174, 114, 230), width=2)
    draw.text((56, 42), data["title"], font=f_title, fill=(244, 232, 202, 255))
    draw.text((58, 104), data["subtitle"], font=f_sub, fill=(208, 190, 152, 240))

    # Draw each of the 15 scene pins + crisp ink-paper labels
    for n in data["nodes"]:
        cx = int(n["norm_x"] * target_w)
        cy = int(n["norm_y"] * target_h)
        r, g, b = hex_to_rgb(n["color"])

        # Outer halo & seal circle
        draw.ellipse([cx - 19, cy - 19, cx + 19, cy + 19], fill=(244, 235, 212, 235), outline=(40, 30, 22, 255), width=2)
        draw.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=(r, g, b, 255))
        num_str = str(n["index"])
        nbbox = draw.textbbox((0, 0), num_str, font=f_num)
        nw, nh = nbbox[2] - nbbox[0], nbbox[3] - nbbox[1]
        draw.text((cx - nw / 2, cy - nh / 2 - 2), num_str, font=f_num, fill=(252, 246, 232, 255))

        # Label pill positioned by per-node label_pos hint to keep painted landmarks unobstructed
        title_txt = n["name"]
        sub_txt = f"{n['faction']} · {n['interiors']}室内"
        tb = draw.textbbox((0, 0), title_txt, font=f_node)
        sb = draw.textbbox((0, 0), sub_txt, font=f_tag)
        pw = max(tb[2] - tb[0], sb[2] - sb[0]) + 22
        ph = 50
        lpos = n.get("label_pos", "below")
        if lpos == "above":
            lx = cx - pw // 2
            ly = cy - 23 - ph
        elif lpos == "left":
            lx = cx - 25 - pw
            ly = cy - ph // 2
        elif lpos == "right":
            lx = cx + 25
            ly = cy - ph // 2
        else:
            lx = cx - pw // 2
            ly = cy + 23
        lx = max(36, min(target_w - pw - 36, lx))
        ly = max(36, min(target_h - ph - 96, ly))

        draw.rounded_rectangle(
            [lx, ly, lx + pw, ly + ph],
            radius=6,
            fill=(245, 238, 221, 228),
            outline=(r, g, b, 240),
            width=2,
        )
        draw.text((lx + 11, ly + 4), title_txt, font=f_node, fill=(28, 22, 18, 255))
        draw.text((lx + 11, ly + 28), sub_txt, font=f_tag, fill=(84, 68, 54, 255))

    # Legend bar at bottom-left
    leg_box = [36, target_h - 84, 980, target_h - 34]
    draw.rounded_rectangle(leg_box, radius=8, fill=(24, 21, 18, 210), outline=(206, 174, 114, 195), width=1)
    draw.text(
        (54, target_h - 70),
        "图例：编号 1~15 为可探索大箱庭（共 42 处推门独立室内） | 虚线为水陆驿道（赶路触发时辰推进与随机江湖事件）",
        font=f_tag,
        fill=(236, 224, 196, 245),
    )

    out = Image.alpha_composite(base, overlay).convert("RGB")
    annotated_dest = ROOT / "世界地图_沧州九渡_15箱庭规划图.png"
    out.save(annotated_dest, quality=95)
    return raw_dest, annotated_dest


def crop_dialogue_portrait(sheet_path: Path, out_path: Path) -> None:
    """Crop the front-view upper body (left half, top 56%) from a front+back turnaround sheet."""
    im = Image.open(sheet_path).convert("RGBA")
    w, h = im.size
    # Front view sits in the left half
    crop_box = (int(w * 0.04), int(h * 0.02), int(w * 0.50), int(h * 0.58))
    portrait = im.crop(crop_box)
    portrait.thumbnail((640, 768), Image.Resampling.LANCZOS)
    portrait.save(out_path)


def compose_character_board(char_files: List[Tuple[str, Path]], out_path: Path, board_title: str) -> None:
    CHAR_MODEL_DIR.mkdir(parents=True, exist_ok=True)
    CHAR_PORTRAIT_DIR.mkdir(parents=True, exist_ok=True)

    saved_items = []
    for cid, src in char_files:
        model_dest = CHAR_MODEL_DIR / f"{cid}_model_sheet.png"
        if src.resolve() != model_dest.resolve():
            shutil.copy2(src, model_dest)
        portrait_dest = CHAR_PORTRAIT_DIR / f"{cid}_portrait.png"
        crop_dialogue_portrait(model_dest, portrait_dest)
        saved_items.append((cid, model_dest))

    n = len(saved_items)
    cols = 3 if n >= 5 else max(1, min(3, n))
    rows = math.ceil(n / cols)
    card_w, card_h = 680, 620
    pad = 28
    header_h = 112
    canvas_w = pad + cols * (card_w + pad)
    canvas_h = header_h + pad + rows * (card_h + pad)

    canvas = Image.new("RGB", (canvas_w, canvas_h), (242, 236, 223))
    draw = ImageDraw.Draw(canvas)

    # Dark ink header banner
    draw.rectangle([0, 0, canvas_w, header_h], fill=(28, 25, 22))
    draw.line([(0, header_h - 2), (canvas_w, header_h - 2)], fill=(198, 166, 108), width=3)

    f_title = load_font(FONT_CALLIGRAPHY, 52)
    f_sub = load_font(FONT_BODY_REG, 20)
    f_cname = load_font(FONT_CALLIGRAPHY, 38)
    f_meta = load_font(FONT_BODY_MED, 18)
    f_small = load_font(FONT_BODY_REG, 16)

    draw.text((34, 18), board_title, font=f_title, fill=(244, 232, 204))
    draw.text(
        (36, 76),
        "正反全身造型标准设定稿（支持直接裁切高清 CRPG 对话立绘 + 生成 HD-2D 像素法线精灵 + 3D 建模参考）",
        font=f_sub,
        fill=(206, 189, 156),
    )

    for idx, (cid, mpath) in enumerate(saved_items):
        r_idx = idx // cols
        c_idx = idx % cols
        x0 = pad + c_idx * (card_w + pad)
        y0 = header_h + pad + r_idx * (card_h + pad)
        meta = CHAR_META.get(
            cid,
            {"name": cid, "role": "", "faction": "", "school": "", "skills": "", "accent": "#4a4a4a"},
        )
        acc = hex_to_rgb(meta["accent"])

        # Card container
        draw.rounded_rectangle([x0, y0, x0 + card_w, y0 + card_h], radius=10, fill=(255, 255, 255), outline=acc, width=3)

        # Fit model turnaround into upper area
        im = Image.open(mpath).convert("RGB")
        img_box_w, img_box_h = card_w - 20, 456
        im.thumbnail((img_box_w, img_box_h), Image.Resampling.LANCZOS)
        ix = x0 + (card_w - im.width) // 2
        iy = y0 + 10 + (img_box_h - im.height) // 2
        canvas.paste(im, (ix, iy))

        # Lower info strip
        strip_y = y0 + 474
        draw.rectangle([x0 + 2, strip_y, x0 + card_w - 2, y0 + card_h - 2], fill=(247, 241, 229))
        draw.line([(x0 + 12, strip_y), (x0 + card_w - 12, strip_y)], fill=acc, width=2)

        draw.text((x0 + 20, strip_y + 10), meta["name"], font=f_cname, fill=(28, 22, 18))
        draw.text((x0 + 170, strip_y + 20), meta["role"], font=f_meta, fill=acc)
        draw.text((x0 + 20, strip_y + 62), f"阵营：{meta['faction']}", font=f_small, fill=(60, 50, 42))
        draw.text((x0 + 20, strip_y + 88), f"流派：{meta['school']}   |   核心技艺：{meta['skills']}", font=f_small, fill=(60, 50, 42))

    canvas.save(out_path, quality=94)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--world-map", type=str, default="")
    ap.add_argument("--chars", nargs="*", default=[])
    ap.add_argument("--board-out", type=str, default="主要人物模型_设定总展板.png")
    ap.add_argument("--board-title", type=str, default="《青溪寒刃》核心人物模型设定总展板")
    args = ap.parse_args()

    summary: Dict[str, object] = {}
    if args.world_map:
        raw_p, ann_p = render_annotated_world_map(Path(args.world_map))
        summary["world_map_raw"] = str(raw_p)
        summary["world_map_annotated"] = str(ann_p)

    if args.chars:
        pairs: List[Tuple[str, Path]] = []
        for item in args.chars:
            cid, pstr = item.split("=", 1)
            pairs.append((cid.strip(), Path(pstr.strip())))
        out_p = ROOT / args.board_out
        compose_character_board(pairs, out_p, args.board_title)
        summary["char_board"] = str(out_p)
        summary["char_count"] = len(pairs)

    print(json.dumps(summary, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

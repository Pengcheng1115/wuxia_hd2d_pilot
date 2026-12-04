#!/usr/bin/env python3
"""Compose the Wuxia HD-2D Pilot 2D-vs-3D Visual Recognition Board.

Layout:
  - Top banner: Title + GPU / FPS / Face budget summary
  - Hero panoramic shot: Godot 4.7.2 HD-2D Qingxi Crossing diorama overview (1920x1080 scaled)
  - 4 rows (wuxia_inn, wuxia_pavilion, wuxia_paifang, wuxia_pine_rock) x 4 columns:
      Col 1: 2D Google Flow Reference Concept
      Col 2: Blender Cleaned 3D Front 3/4
      Col 3: Blender Cleaned 3D Side 90 deg
      Col 4: Godot 4.7.2 HD-2D Live Scene Closeup
"""

from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
REFS_DIR = ROOT / "refs"
TT_DIR = ROOT / "deliverables" / "turntables"
GODOT_DIR = ROOT / "deliverables" / "godot_shots"
BLENDER_REPORT = ROOT / "deliverables" / "blender_clean_report.json"
GODOT_REPORT = GODOT_DIR / "godot_capture_report.json"
OUT_BOARD = ROOT / "Wuxia_Pilot_2D_vs_3D_验收展板.png"

ITEMS = [
    ("wuxia_inn", "1. 双层飞檐客栈 (wuxia_inn)"),
    ("wuxia_pavilion", "2. 重檐古风凉亭 (wuxia_pavilion)"),
    ("wuxia_paifang", "3. 古石木雕牌坊 (wuxia_paifang)"),
    ("wuxia_pine_rock", "4. 迎客古松太湖石 (wuxia_pine_rock)"),
]


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        r"C:\Windows\Fonts\msyhbd.ttc",
        r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\simhei.ttf",
    ]
    for p in candidates:
        if Path(p).exists():
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def fit_box(img: Image.Image, w: int, h: int, bg=(242, 240, 234)) -> Image.Image:
    im = img.convert("RGB")
    iw, ih = im.size
    scale = min(w / iw, h / ih)
    nw, nh = max(1, int(iw * scale)), max(1, int(ih * scale))
    resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (w, h), bg)
    canvas.paste(resized, ((w - nw) // 2, (h - nh) // 2))
    return canvas


def find_ref(stem: str) -> Path | None:
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        p = REFS_DIR / f"{stem}{ext}"
        if p.exists():
            return p
    return None


def main() -> None:
    b_map = {}
    if BLENDER_REPORT.exists():
        for row in json.loads(BLENDER_REPORT.read_text(encoding="utf-8")):
            b_map[row["name"]] = row
    g_rep = json.loads(GODOT_REPORT.read_text(encoding="utf-8")) if GODOT_REPORT.exists() else {}

    W = 1920
    PAD = 28
    HERO_H = 660
    CELL_W = (W - PAD * 5) // 4
    CELL_H = 340
    ROW_H = CELL_H + 46
    TOP_H = 88
    H = TOP_H + HERO_H + 56 + ROW_H * 4 + PAD

    board = Image.new("RGB", (W, H), (24, 27, 30))
    draw = ImageDraw.Draw(board)
    f_title = load_font(30)
    f_sub = load_font(18)
    f_head = load_font(19)
    f_row = load_font(18)

    fps_str = f"Godot 4.7.2 1080p 均帧: {g_rep.get('avg_fps', '?')} FPS | DrawCalls: {g_rep.get('draw_calls', '?')} | Primitives: {g_rep.get('primitives', '?')}"
    draw.text((PAD, 16), "HD-2D 武侠 3D 管线验证展板：Google Flow -> Colab Hunyuan3D-2.1 -> Blender 5.2.1 -> Godot 4.7.2", fill=(244, 236, 214), font=f_title)
    draw.text((PAD, 54), fps_str, fill=(176, 206, 198), font=f_sub)

    hero_path = GODOT_DIR / "shot_overview.png"
    if hero_path.exists():
        hero = fit_box(Image.open(hero_path), W - PAD * 2, HERO_H, bg=(18, 22, 24))
        board.paste(hero, (PAD, TOP_H))
        draw.rectangle([PAD, TOP_H, W - PAD, TOP_H + HERO_H], outline=(90, 108, 102), width=2)

    col_titles = [
        "1. Google Flow 2D 概念图",
        "2. Blender 清洗 3D 正面 3/4",
        "3. Blender 清洗 3D 侧面 90°",
        "4. Godot HD-2D 实机近景",
    ]
    y_head = TOP_H + HERO_H + 16
    for ci, ct in enumerate(col_titles):
        cx = PAD + ci * (CELL_W + PAD)
        draw.text((cx + 4, y_head), ct, fill=(238, 214, 152), font=f_head)

    y_cur = y_head + 36
    for stem, label in ITEMS:
        info = b_map.get(stem, {})
        meta = f"{label}   |   面数: {info.get('raw_tris', '?')} -> {info.get('final_tris', '?')} tris   |   实机尺寸(m): {info.get('dims_m', '?')}"
        draw.text((PAD, y_cur), meta, fill=(228, 234, 230), font=f_row)
        y_img = y_cur + 28
        paths = [
            find_ref(stem),
            TT_DIR / f"{stem}_front.png",
            TT_DIR / f"{stem}_side.png",
            GODOT_DIR / f"shot_{stem}.png",
        ]
        for ci, p in enumerate(paths):
            cx = PAD + ci * (CELL_W + PAD)
            if p and p.exists():
                tile = fit_box(Image.open(p), CELL_W, CELL_H, bg=(36, 40, 44))
            else:
                tile = Image.new("RGB", (CELL_W, CELL_H), (48, 36, 36))
                d2 = ImageDraw.Draw(tile)
                d2.text((20, CELL_H // 2 - 10), f"MISSING: {p.name if p else stem}", fill=(240, 160, 160), font=f_sub)
            board.paste(tile, (cx, y_img))
            draw.rectangle([cx, y_img, cx + CELL_W, y_img + CELL_H], outline=(76, 84, 88), width=2)
        y_cur += ROW_H

    board.save(OUT_BOARD)
    print(f"SAVED BOARD: {OUT_BOARD} ({board.size[0]}x{board.size[1]})")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Compose two deliverables for Qingxi Crossing (青溪渡) Wuxia HD-2D Town:
  1. `青溪渡_HD2D武侠小镇_实机验收展板.png` — 6-panel 1080p live scene showcase (Morning + Dusk + 4 closeups)
  2. `Wuxia_New8_2D_vs_3D_模块验货板.png` — 8 newly generated Wuxia modules side-by-side (2D Concept | 3D Front | 3D Side)
"""

from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
REFS_DIR = ROOT / "refs"
TT_DIR = ROOT / "deliverables" / "turntables"
TOWN_DIR = ROOT / "deliverables" / "town_shots"
BLENDER_REPORT = ROOT / "deliverables" / "blender_clean_report.json"
TOWN_REPORT = TOWN_DIR / "town_capture_report.json"

OUT_TOWN_BOARD = ROOT / "青溪渡_HD2D武侠小镇_实机验收展板.png"
OUT_MODS_BOARD = ROOT / "Wuxia_New8_2D_vs_3D_模块验货板.png"

NEW8 = [
    ("wuxia_bridge", "5. 雕花石拱桥 (wuxia_bridge)"),
    ("wuxia_wuguan", "6. 清风武馆门楼 (wuxia_wuguan)"),
    ("wuxia_house_a", "7. 江南马头墙茶楼 (wuxia_house_a)"),
    ("wuxia_shop", "8. 江湖酒肆药铺 (wuxia_shop)"),
    ("wuxia_bamboo_clump", "9. 翠竹苔石丛 (wuxia_bamboo_clump)"),
    ("wuxia_willow", "10. 江南岸边垂柳 (wuxia_willow)"),
    ("wuxia_lantern_post", "11. 古风宫灯柱 (wuxia_lantern_post)"),
    ("wuxia_dock_boat", "12. 江南乌篷小舟 (wuxia_dock_boat)"),
]


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in (
        r"C:\Users\82362\.gemini\antigravity\scratch\wuxia_hd2d_pilot\godot_project\assets\fonts\LXGWWenKaiGB-Medium.ttf",
        r"C:\Windows\Fonts\msyhbd.ttc",
        r"C:\Windows\Fonts\msyh.ttc",
    ):
        if Path(p).exists():
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def fit_box(img: Image.Image, w: int, h: int, bg=(22, 26, 28)) -> Image.Image:
    im = img.convert("RGB")
    iw, ih = im.size
    scale = min(w / iw, h / ih)
    nw, nh = max(1, int(iw * scale)), max(1, int(ih * scale))
    resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (w, h), bg)
    canvas.paste(resized, ((w - nw) // 2, (h - nh) // 2))
    return canvas


def build_town_board() -> None:
    rep = json.loads(TOWN_REPORT.read_text(encoding="utf-8")) if TOWN_REPORT.exists() else {}
    W = 1920
    PAD = 24
    TOP_H = 88
    CW = (W - PAD * 3) // 2
    CH = int(CW * 9 / 16)
    H = TOP_H + (CH + 38) * 3 + PAD

    board = Image.new("RGB", (W, H), (20, 23, 25))
    draw = ImageDraw.Draw(board)
    f_title = load_font(30)
    f_sub = load_font(18)
    f_cap = load_font(19)

    draw.text((PAD, 14), "青溪渡 · HD-2D 武侠水乡小镇实机验收展板（12 件 2048 法线 PBR 中式模块 + 双光影）", fill=(244, 234, 210), font=f_title)
    perf = (
        f"RTX 3060 1080p 均帧: {rep.get('avg_fps', '?')} FPS | 1% Low: {rep.get('low_1pct_fps', '?')} FPS | "
        f"DrawCalls: {rep.get('draw_calls', '?')} | Primitives: {rep.get('primitives', '?')}"
    )
    draw.text((PAD, 54), perf, fill=(168, 208, 198), font=f_sub)

    panels = [
        ("town_01_morning_overview.png", "1. 晨雾清溪 · 全镇主视角（暖金日光 + 体积晨雾 + 移轴）"),
        ("town_02_dusk_lanterns_overview.png", "2. 暮色华灯 · 按 V 一键切换江湖夜景（宫灯烛火 + 冷暖对比）"),
        ("town_03_bridge_pavilion_creek.png", "3. 雕花石拱桥 · 翡翠深水清溪 · 东岸重檐听泉凉亭与翠竹垂柳"),
        ("town_04_market_inn_wuguan.png", "4. 商业主街 · 醉月楼客栈 · 清风武馆高台 · 迎客松太湖石"),
        ("town_05_paifang_shop_hero.png", "5. 南门石牌坊 · 酒肆药铺 · 马头墙茶舍 · HD-2D 侠客实机"),
        ("town_06_dusk_ferry_boat.png", "6. 暮色渡口 · 乌篷小舟 · 垂柳与红宫灯水影"),
    ]

    for idx, (fname, caption) in enumerate(panels):
        r, c = divmod(idx, 2)
        x = PAD + c * (CW + PAD)
        y = TOP_H + r * (CH + 38)
        draw.text((x + 4, y), caption, fill=(234, 214, 162), font=f_cap)
        p = TOWN_DIR / fname
        if p.exists():
            tile = fit_box(Image.open(p), CW, CH)
        else:
            tile = Image.new("RGB", (CW, CH), (48, 34, 34))
        board.paste(tile, (x, y + 28))
        draw.rectangle([x, y + 28, x + CW, y + 28 + CH], outline=(82, 96, 92), width=2)

    board.save(OUT_TOWN_BOARD)
    print(f"SAVED TOWN BOARD: {OUT_TOWN_BOARD} ({board.size[0]}x{board.size[1]})")


def build_mods_board() -> None:
    b_map = {}
    if BLENDER_REPORT.exists():
        for row in json.loads(BLENDER_REPORT.read_text(encoding="utf-8")):
            b_map[row["name"]] = row

    # 4 rows x 2 blocks (each block = 3 tiles: 2D Concept | 3D Front | 3D Side)
    W = 1920
    PAD = 20
    TOP_H = 74
    TILE = 285
    BLOCK_W = TILE * 3 + 12
    ROW_H = TILE + 44
    H = TOP_H + ROW_H * 4 + PAD

    board = Image.new("RGB", (W, H), (22, 25, 28))
    draw = ImageDraw.Draw(board)
    f_title = load_font(28)
    f_lbl = load_font(17)
    draw.text((PAD, 16), "新增 8 件中式武侠 3D 模块验货板（每组：2D Flow 概念图 | Blender 2048 法线正面 | 90° 侧面）", fill=(244, 234, 210), font=f_title)

    for idx, (stem, label) in enumerate(NEW8):
        r = idx % 4
        col_blk = idx // 4
        bx = PAD + col_blk * (BLOCK_W + 44)
        by = TOP_H + r * ROW_H
        info = b_map.get(stem, {})
        meta = f"{label} | {info.get('final_tris', '?')} tris | {info.get('dims_m', '?')}m"
        draw.text((bx, by), meta, fill=(224, 232, 226), font=f_lbl)
        paths = [
            REFS_DIR / f"{stem}.png",
            TT_DIR / f"{stem}_front.png",
            TT_DIR / f"{stem}_side.png",
        ]
        for ti, p in enumerate(paths):
            tx = bx + ti * (TILE + 6)
            ty = by + 26
            if p.exists():
                tile = fit_box(Image.open(p), TILE, TILE, bg=(232, 234, 236))
            else:
                tile = Image.new("RGB", (TILE, TILE), (52, 36, 36))
            board.paste(tile, (tx, ty))
            draw.rectangle([tx, ty, tx + TILE, ty + TILE], outline=(84, 92, 96), width=2)

    board.save(OUT_MODS_BOARD)
    print(f"SAVED MODS BOARD: {OUT_MODS_BOARD} ({board.size[0]}x{board.size[1]})")


if __name__ == "__main__":
    build_town_board()
    build_mods_board()

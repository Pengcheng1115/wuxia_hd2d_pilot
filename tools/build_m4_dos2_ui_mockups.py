#!/usr/bin/env python3
"""M4-A Tactile Engraved DOS2-Grade Wuxia CRPG UI Proposals (B1 & B2) + Comparison Board.

Builds two genuinely distinct, 100% original tactile artifact-craft UI proposals rooted in
PengCheng's preferred cool ink-celadon/jade palette (NO flat modern webpage frosted glass,
NO neon glow, NO missing party column):
  - Proposal B1 · 青铜嵌玉战盘 (Heavy Cast-Bronze Bevels, Cloud Rivets, Recessed Jade Sockets, Classic DOS2 Gravitas)
  - Proposal B2 · 玄铁冰裂玉匣 (Compact Forged-Iron + Crackle Celadon, Higher Viewport Openness, Sharp Blade Craft)

Both include the full 5-zone Divinity: Original Sin 2 tactical layout:
  1. Left permanent chainable party column (chain clasps + HP/Poise/Qi tri-bars + status badges)
  2. Top-center portrait turn-order ribbon (round badge, next-round divider, mini HP/Poise per card)
  3. Top-center hover Target Examine Plate (exact HP/Poise, status tags, elemental/knockback weakness tip)
  4. Bottom-center sculpted command deck (hero bust + passive badge + 6 AP orbs with amber pre-spend preview
     + meridian Qi bar + 8 recessed action slots [4 martial + 4 tactical] + sculpted End Turn seal)
  5. Bottom-right collapsible multi-line combat log scroll + floating world-space pre-cast prediction card!
"""

from __future__ import annotations

import json
import math
import random
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS_DIR = ROOT / "godot_project" / "assets" / "fonts"
PORTRAITS_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"
M3_UI_DIR = ROOT / "deliverables" / "m3_ui_proposals"
M4_DIR = ROOT / "deliverables" / "m4_shots"
OUT_DIR = ROOT / "deliverables" / "m4_ui_proposals"
TOKENS_PATH = ROOT / "godot_project" / "data" / "m4_ui_theme_tokens.json"
ROOT_COMPARE_PATH = ROOT / "M4_DOS2实体器物风UI设计方案对比展板.png"

FONT_BRUSH = FONTS_DIR / "MaShanZheng-Regular.ttf"
FONT_MED = FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"
FONT_REG = FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"
FONT_NUM = FONTS_DIR / "Bitter-Bold.ttf"

PLATE_COMBAT_NOHUD = M4_DIR / "m4_04_combat_nohud_base.png"
PLATE_EXPLORE_NOHUD = M4_DIR / "m4_01_explore_nohud_base.png"
PLATE_LIVE_PATH = M4_DIR / "m4_02_dos2_live_path_examine.png"
PLATE_OLD_B = M3_UI_DIR / "design_B_combat.png"
COORDS_JSON = M4_DIR / "m4_combat_unit_screen_coords.json"

THEME_TOKENS: Dict[str, Any] = {
    "schema_version": "wuxia_m4_dos2_ui_tokens_v1",
    "project_title_zh": "青溪寒刃",
    "fonts": {
        "brush_title": "res://assets/fonts/MaShanZheng-Regular.ttf",
        "ui_medium": "res://assets/fonts/LXGWWenKaiGB-Medium.ttf",
        "ui_regular": "res://assets/fonts/LXGWWenKaiGB-Regular.ttf",
        "num_bold": "res://assets/fonts/Bitter-Bold.ttf",
    },
    "design_B1": {
        "id": "design_B1",
        "name_zh": "青铜嵌玉战盘",
        "subtitle_zh": "厚重铸青铜斜角包边、云纹铆钉、凹槽嵌玉技能格与完整五区 DOS2 战术台",
        "colors": {
            "base_dark": "#0C1518F2",
            "plate_mid": "#132226F4",
            "socket_bg": "#081012F6",
            "bronze_hi": "#BFA878",
            "bronze_mid": "#7F7354",
            "bronze_dark": "#333328",
            "jade_edge": "#4E8E87",
            "jade_lit": "#3CC69F",
            "jade_hi": "#9DF5DB",
            "ap_preview": "#F2AA3A",
            "ap_preview_hi": "#FFE7A6",
            "qi_cyan": "#3E9EC4",
            "hp_ally": "#36B882",
            "hp_enemy": "#C9443A",
            "poise_gold": "#EBC258",
            "poise_break": "#F26135",
            "crimson_seal": "#9A2F27",
            "crimson_hi": "#D95145",
            "ink_primary": "#EFF3EC",
            "ink_secondary": "#B2C4BE",
            "ink_muted": "#728783",
        },
    },
    "design_B2": {
        "id": "design_B2",
        "name_zh": "玄铁冰裂玉匣",
        "subtitle_zh": "冷锻玄铁双嵌银线、冰裂青瓷肌理、紧致 8 格玉匣低屏占（留出 84%+ 战棋视野）",
        "colors": {
            "base_dark": "#0B1318EE",
            "plate_mid": "#111F26F0",
            "socket_bg": "#070E12F4",
            "iron_hi": "#8FB2B5",
            "iron_mid": "#4E6E74",
            "iron_dark": "#1E3036",
            "silver_gold": "#D4C295",
            "jade_lit": "#42CFA8",
            "jade_hi": "#A8F7E1",
            "ap_preview": "#F2AE3C",
            "ap_preview_hi": "#FFEBA8",
            "qi_cyan": "#47B2D9",
            "hp_ally": "#39C28D",
            "hp_enemy": "#CF4840",
            "poise_gold": "#F0CE6E",
            "poise_break": "#F7693E",
            "crimson_seal": "#8E2D2A",
            "crimson_hi": "#D65048",
            "ink_primary": "#EEF5F4",
            "ink_secondary": "#A5C0C2",
            "ink_muted": "#678287",
        },
    },
}

ALL_TEXT_TRACKER: Dict[str, List[str]] = {"brush": [], "body": [], "num": []}


def hex_rgba(h: str, alpha: Optional[int] = None) -> Tuple[int, int, int, int]:
    s = h.lstrip("#")
    r, g, b = int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)
    a = (int(s[6:8], 16) if len(s) == 8 else 255) if alpha is None else alpha
    return (r, g, b, a)


def load_font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size)


def draw_txt(
    draw: ImageDraw.ImageDraw,
    xy: Tuple[float, float],
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: Tuple[int, int, int, int],
    bucket: str = "body",
    anchor: Optional[str] = None,
    shadow: bool = True,
) -> None:
    ALL_TEXT_TRACKER[bucket].append(text)
    if shadow:
        draw.text((xy[0] + 1, xy[1] + 2), text, font=font, fill=(4, 7, 9, 225), anchor=anchor)
    draw.text(xy, text, font=font, fill=fill, anchor=anchor)


def verify_fonts_zero_missing() -> Dict[str, Any]:
    report: Dict[str, Any] = {}
    for key, fpath in [("brush", FONT_BRUSH), ("body", FONT_MED), ("num", FONT_NUM)]:
        tt = TTFont(str(fpath))
        cmap = set()
        for t in tt["cmap"].tables:
            if t.isUnicode():
                cmap.update(t.cmap.keys())
        chars = sorted({ch for s in ALL_TEXT_TRACKER[key] for ch in s if not ch.isspace()})
        missing = [ch for ch in chars if ord(ch) not in cmap]
        report[key] = {"font": fpath.name, "unique_chars": len(chars), "missing": missing}
    return report


def load_plate_1080p(path: Path) -> Tuple[Image.Image, Tuple[int, int]]:
    im = Image.open(path).convert("RGBA")
    orig_sz = im.size
    if orig_sz != (1920, 1080):
        src_w, src_h = orig_sz
        scale = max(1920.0 / src_w, 1080.0 / src_h)
        nw, nh = int(round(src_w * scale)), int(round(src_h * scale))
        im = im.resize((nw, nh), Image.Resampling.LANCZOS)
        left = (nw - 1920) // 2
        top = (nh - 1080) // 2
        im = im.crop((left, top, left + 1920, top + 1080))
    return im, orig_sz


def load_avatar(char_id: str, size: Tuple[int, int]) -> Image.Image:
    p = PORTRAITS_DIR / f"{char_id}_avatar.png"
    if not p.exists():
        p = PORTRAITS_DIR / f"{char_id}_bust.png"
    if p.exists():
        im = Image.open(p).convert("RGBA")
        w, h = im.size
        side = min(w, h)
        left = (w - side) // 2
        top = max(0, int((h - side) * 0.14))
        im = im.crop((left, top, left + side, top + side)).resize(size, Image.Resampling.LANCZOS)
        return im
    return Image.new("RGBA", size, (36, 48, 52, 255))


def chamfer_poly(x0: int, y0: int, x1: int, y1: int, c: int) -> List[Tuple[int, int]]:
    return [
        (x0 + c, y0), (x1 - c, y0),
        (x1, y0 + c), (x1, y1 - c),
        (x1 - c, y1), (x0 + c, y1),
        (x0, y1 - c), (x0, y0 + c),
    ]


def draw_crackle_texture(ov: Image.Image, box: Tuple[int, int, int, int], seed: int, col: Tuple[int, int, int, int], density: int = 16) -> None:
    """Subtle Song-dynasty Ge-ware ice-crackle / patinated bronze micro-grain inside panel."""
    x0, y0, x1, y1 = box
    w, h = max(4, x1 - x0), max(4, y1 - y0)
    rng = random.Random(seed)
    d = ImageDraw.Draw(ov)
    for _ in range(density):
        px = rng.randint(x0 + 8, max(x0 + 9, x1 - 8))
        py = rng.randint(y0 + 8, max(y0 + 9, y1 - 8))
        pts = [(px, py)]
        for _seg in range(3):
            px = max(x0 + 4, min(x1 - 4, px + rng.randint(-28, 28)))
            py = max(y0 + 4, min(y1 - 4, py + rng.randint(-18, 18)))
            pts.append((px, py))
        d.line(pts, fill=col, width=1)


def draw_bronze_panel_B1(
    canvas: Image.Image,
    box: Tuple[int, int, int, int],
    tok: Dict[str, str],
    chamfer: int = 10,
    rivets: bool = True,
    accent_override: Optional[Tuple[int, int, int, int]] = None,
    crackle: bool = True,
) -> None:
    """B1 Heavy Cast-Bronze & Patina-Jade Beveled Artifact Panel (classic DOS2 physical weight!)."""
    x0, y0, x1, y1 = box
    ov = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    sh_poly = chamfer_poly(x0 + 3, y0 + 5, x1 + 3, y1 + 6, chamfer)
    d.polygon(sh_poly, fill=(2, 4, 6, 155))

    outer_poly = chamfer_poly(x0, y0, x1, y1, chamfer)
    d.polygon(outer_poly, fill=hex_rgba(tok["base_dark"]))

    top_h = max(12, int((y1 - y0) * 0.44))
    d.rectangle([x0 + 4, y0 + 4, x1 - 4, min(y1 - 4, y0 + top_h)], fill=(28, 48, 52, 42))
    # Subtle patina grain kept ultra-quiet so ZERO lines ever distract across text!
    if crackle and (y1 - y0) >= 64:
        draw_crackle_texture(ov, (x0 + 8, y0 + 8, x1 - 8, y1 - 8), seed=(x0 * 31 + y0 * 17), col=(110, 148, 140, 11), density=max(4, (x1 - x0) // 90))

    # 3. 3D Sculpted Bevel Frame (bright top-left catchlight + dark bottom-right groove)
    b_hi = accent_override if accent_override else hex_rgba(tok["bronze_hi"])
    b_mid = hex_rgba(tok["bronze_mid"])
    b_dk = hex_rgba(tok["bronze_dark"])
    d.line(outer_poly + [outer_poly[0]], fill=b_mid, width=3)
    # Top highlight bevel + left catchlight
    d.line([(x0 + chamfer, y0 + 1), (x1 - chamfer, y0 + 1)], fill=b_hi, width=2)
    d.line([(x0 + 1, y0 + chamfer), (x0 + 1, y1 - chamfer)], fill=(b_hi[0], b_hi[1], b_hi[2], 185), width=2)
    # Bottom-right deep bronze shadow rim
    d.line([(x0 + chamfer, y1 - 1), (x1 - chamfer, y1 - 1)], fill=b_dk, width=2)
    d.line([(x1 - 1, y0 + chamfer), (x1 - 1, y1 - chamfer)], fill=b_dk, width=2)

    # 4. Recessed inner carved jade-groove channel
    ipoly = chamfer_poly(x0 + 5, y0 + 5, x1 - 5, y1 - 5, max(4, chamfer - 3))
    d.line(ipoly + [ipoly[0]], fill=hex_rgba(tok["jade_edge"], 145), width=1)
    ipoly2 = chamfer_poly(x0 + 6, y0 + 6, x1 - 6, y1 - 6, max(3, chamfer - 4))
    d.line(ipoly2 + [ipoly2[0]], fill=(4, 8, 10, 200), width=1)

    # 5. Engraved Corner Cloud-Brackets + Cast Bronze Rivets
    if rivets and (x1 - x0) >= 120 and (y1 - y0) >= 48:
        bl = 16
        for cx, cy, dx, dy in [
            (x0 + 4, y0 + 4, 1, 1),
            (x1 - 4, y0 + 4, -1, 1),
            (x0 + 4, y1 - 4, 1, -1),
            (x1 - 4, y1 - 4, -1, -1),
        ]:
            d.line([(cx + dx * 4, cy), (cx + dx * bl, cy)], fill=b_hi, width=2)
            d.line([(cx, cy + dy * 4), (cx, cy + dy * bl)], fill=b_hi, width=2)
            # Corner bronze stud rivet
            rx, ry = cx + dx * 6, cy + dy * 6
            d.ellipse([rx - 3, ry - 3, rx + 3, ry + 3], fill=b_mid, outline=b_dk, width=1)
            d.point((rx - 1, ry - 1), fill=(246, 232, 192, 240))

    canvas.alpha_composite(ov)


def draw_iron_panel_B2(
    canvas: Image.Image,
    box: Tuple[int, int, int, int],
    tok: Dict[str, str],
    chamfer: int = 9,
    accent_override: Optional[Tuple[int, int, int, int]] = None,
    crackle: bool = True,
) -> None:
    """B2 Forged-Iron & Ice-Crackle Celadon Artifact Case (sleeker, lower screen footprint, zero text clutter)."""
    x0, y0, x1, y1 = box
    ov = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    d.polygon(chamfer_poly(x0 + 2, y0 + 4, x1 + 2, y1 + 4, chamfer), fill=(2, 5, 7, 145))

    poly = chamfer_poly(x0, y0, x1, y1, chamfer)
    d.polygon(poly, fill=hex_rgba(tok["base_dark"]))
    # Restrict ice-crackle texture strictly to decorative side/frame strips so center text is 100% crisp!
    if crackle and (y1 - y0) >= 60 and (x1 - x0) >= 160:
        draw_crackle_texture(ov, (x0 + 5, y0 + 5, x0 + 28, y1 - 5), seed=(x0 * 19 + y0 * 41), col=(142, 192, 196, 20), density=3)
        draw_crackle_texture(ov, (x1 - 28, y0 + 5, x1 - 5, y1 - 5), seed=(x1 * 13 + y0 * 29), col=(142, 192, 196, 20), density=3)

    # Forged iron bevel rim + silver-gold inlaid hairline
    rim = accent_override if accent_override else hex_rgba(tok["iron_hi"])
    d.line(poly + [poly[0]], fill=hex_rgba(tok["iron_mid"]), width=2)
    d.line([(x0 + chamfer, y0), (x1 - chamfer, y0)], fill=rim, width=2)
    d.line([(x0 + chamfer + 14, y0 + 3), (x1 - chamfer - 14, y0 + 3)], fill=hex_rgba(tok["silver_gold"], 190), width=1)
    # Recessed dark inner trough
    ip = chamfer_poly(x0 + 4, y0 + 4, x1 - 4, y1 - 4, max(3, chamfer - 3))
    d.line(ip + [ip[0]], fill=(6, 12, 16, 210), width=1)

    # Minimal sword-guard corner ticks (no bulky rivets — crisp & compact!)
    if (x1 - x0) >= 110 and (y1 - y0) >= 42:
        for cx, cy, dx, dy in [(x0 + 3, y0 + 3, 1, 1), (x1 - 3, y0 + 3, -1, 1), (x0 + 3, y1 - 3, 1, -1), (x1 - 3, y1 - 3, -1, -1)]:
            d.line([(cx + dx * 3, cy + dy * 1), (cx + dx * 12, cy + dy * 1)], fill=hex_rgba(tok["silver_gold"], 210), width=1)

    canvas.alpha_composite(ov)


def draw_recessed_socket(
    draw: ImageDraw.ImageDraw,
    box: Tuple[int, int, int, int],
    bg: Tuple[int, int, int, int],
    rim_col: Tuple[int, int, int, int],
    selected: bool = False,
    chamfer: int = 5,
) -> None:
    """Carved recessed socket (sunken shadow top/left, bright catchlight bottom/right)."""
    x0, y0, x1, y1 = box
    poly = chamfer_poly(x0, y0, x1, y1, chamfer)
    draw.polygon(poly, fill=bg)
    # Sunken shadow along top/left interior
    draw.line([(x0 + chamfer, y0 + 1), (x1 - chamfer, y0 + 1)], fill=(2, 4, 5, 220), width=2)
    draw.line([(x0 + 1, y0 + chamfer), (x0 + 1, y1 - chamfer)], fill=(2, 4, 5, 200), width=2)
    # Catchlight along bottom/right edge
    draw.line([(x0 + chamfer, y1 - 1), (x1 - chamfer, y1 - 1)], fill=(rim_col[0], rim_col[1], rim_col[2], 140), width=1)
    draw.line(poly + [poly[0]], fill=rim_col, width=2 if selected else 1)
    if selected:
        # Top center jade-gold clasp diamond
        mx = (x0 + x1) // 2
        draw.polygon([(mx, y0 - 4), (mx + 6, y0 + 1), (mx, y0 + 6), (mx - 6, y0 + 1)], fill=rim_col, outline=(255, 248, 220, 255))


def render_wuxia_icon(kind: str, size: int, primary: Tuple[int, int, int, int], accent: Tuple[int, int, int, int]) -> Image.Image:
    """2x supersampled bespoke martial & tactical DOS2 action icons (all 8 slots!)."""
    ss = size * 2
    im = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = ss // 2, ss // 2
    r = int(ss * 0.37)

    # Subtle carved medallion backing
    d.ellipse([cx - r - 6, cy - r - 6, cx + r + 6, cy + r + 6], fill=(10, 18, 22, 110), outline=(primary[0], primary[1], primary[2], 70), width=3)

    if kind == "duanmai_slash":
        d.arc([cx - r, cy - r, cx + r, cy + r], start=210, end=25, fill=accent, width=8)
        d.line([(cx - r + 8, cy + r - 10), (cx + r - 6, cy - r + 6)], fill=primary, width=10)
        d.polygon([(cx + r - 3, cy - r + 3), (cx + r - 24, cy - r + 10), (cx + r - 10, cy - r + 24)], fill=accent)
        d.line([(cx - r + 14, cy + r - 24), (cx - r + 28, cy + r - 10)], fill=(210, 178, 112, 255), width=6)
    elif kind == "qinggong_leap":
        d.arc([cx - r, cy - r // 2, cx + r, cy + r], start=190, end=350, fill=accent, width=6)
        d.arc([cx - r + 10, cy - r // 2 + 16, cx + r - 10, cy + r + 10], start=200, end=340, fill=primary, width=4)
        d.polygon([
            (cx, cy - 10), (cx - r + 6, cy - r + 14), (cx - 10, cy + 4),
            (cx - 18, cy + r - 10), (cx, cy + 8), (cx + 18, cy + r - 10),
            (cx + 10, cy + 4), (cx + r - 6, cy - r + 14),
        ], fill=primary)
    elif kind == "bengshan_palm":
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=accent, width=5)
        d.ellipse([cx - int(r * 0.68), cy - int(r * 0.68), cx + int(r * 0.68), cy + int(r * 0.68)], outline=(accent[0], accent[1], accent[2], 150), width=3)
        d.ellipse([cx - 16, cy - 4, cx + 16, cy + 24], fill=primary)
        for ang_deg, flen in [(-58, 24), (-28, 34), (0, 38), (28, 34), (58, 24)]:
            rad = math.radians(ang_deg - 90)
            d.line([(cx + math.cos(rad) * 14, cy + 4 + math.sin(rad) * 14), (cx + math.cos(rad) * (14 + flen), cy + 4 + math.sin(rad) * (14 + flen))], fill=primary, width=7)
    elif kind == "hanya_execute":
        d.line([(cx - r + 6, cy - r + 6), (cx + r - 6, cy + r - 6)], fill=accent, width=10)
        d.line([(cx + r - 6, cy - r + 6), (cx - r + 6, cy + r - 6)], fill=primary, width=10)
        d.polygon([(cx, cy - r - 2), (cx - 11, cy - 12), (cx, cy - 18), (cx + 11, cy - 12)], fill=accent)
        d.polygon([(cx, cy + r + 2), (cx - 11, cy + 12), (cx, cy + 18), (cx + 11, cy + 12)], fill=primary)
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=(255, 244, 214, 255), outline=accent, width=3)
    elif kind == "wine_flask":
        # Clay gourd / wine jar splashing amber arc
        d.ellipse([cx - 22, cy - 4, cx + 22, cy + 34], fill=primary, outline=accent, width=4)
        d.ellipse([cx - 13, cy - 26, cx + 13, cy + 2], fill=primary, outline=accent, width=4)
        d.rectangle([cx - 7, cy - 34, cx + 7, cy - 22], fill=(214, 174, 108, 255))
        d.arc([cx - 6, cy - 38, cx + 36, cy - 2], start=210, end=350, fill=accent, width=6)
    elif kind == "heal_salve":
        # Jade apothecary bottle + lotus leaf
        d.rounded_rectangle([cx - 18, cy - 10, cx + 18, cy + 30], radius=10, fill=primary, outline=accent, width=4)
        d.rectangle([cx - 9, cy - 26, cx + 9, cy - 8], fill=accent)
        d.line([(cx, cy - 2), (cx, cy + 20)], fill=(10, 26, 22, 255), width=6)
        d.line([(cx - 11, cy + 9), (cx + 11, cy + 9)], fill=(10, 26, 22, 255), width=6)
    elif kind == "guard_qi":
        # Swirling meridian qi & iron stance ring
        d.arc([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], start=25, end=205, fill=primary, width=8)
        d.arc([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], start=205, end=385, fill=accent, width=8)
        d.ellipse([cx - 11, cy - 11, cx + 11, cy + 11], fill=primary, outline=(255, 250, 232, 255), width=3)
    elif kind == "parry_wait":
        # Bronze-jade shield & crossed guard blade
        d.polygon([(cx, cy - r + 2), (cx + r - 8, cy - 8), (cx + r - 14, cy + 18), (cx, cy + r - 2), (cx - r + 14, cy + 18), (cx - r + 8, cy - 8)], fill=(20, 38, 42, 240), outline=primary, width=6)
        d.line([(cx - 16, cy + 12), (cx + 16, cy - 14)], fill=accent, width=7)

    return im.resize((size, size), Image.Resampling.LANCZOS)


def draw_ap_orb(
    draw: ImageDraw.ImageDraw,
    cx: int,
    cy: int,
    radius: int,
    state: str,
    tok: Dict[str, str],
    diamond: bool = False,
) -> None:
    """Sculpted jade AP orb/diamond inside carved metal socket: lit | preview | empty."""
    # Outer socket ring
    if diamond:
        so = [(cx, cy - radius - 3), (cx + radius + 3, cy), (cx, cy + radius + 3), (cx - radius - 3, cy)]
        si = [(cx, cy - radius), (cx + radius, cy), (cx, cy + radius), (cx - radius, cy)]
        draw.polygon(so, fill=(6, 12, 14, 245), outline=(92, 114, 112, 180))
    else:
        draw.ellipse([cx - radius - 3, cy - radius - 3, cx + radius + 3, cy + radius + 3], fill=(6, 11, 13, 245), outline=(120, 108, 80, 210), width=2)

    if state == "lit":
        fill_c = hex_rgba(tok["jade_lit"])
        hi_c = hex_rgba(tok["jade_hi"])
    elif state == "preview":
        fill_c = hex_rgba(tok["ap_preview"])
        hi_c = hex_rgba(tok["ap_preview_hi"])
    else:
        fill_c = (20, 30, 34, 255)
        hi_c = (54, 72, 76, 255)

    if diamond:
        draw.polygon(si, fill=fill_c, outline=hi_c)
        if state != "empty":
            draw.polygon([(cx, cy - radius + 3), (cx + 3, cy - 2), (cx, cy + 1), (cx - 3, cy - 2)], fill=(250, 255, 250, 210))
    else:
        draw.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=fill_c, outline=hi_c, width=2)
        if state != "empty":
            draw.ellipse([cx - radius // 2, cy - radius // 2, cx, cy], fill=(252, 255, 248, 200))


def _load_projected_units(orig_sz: Tuple[int, int]) -> List[Dict[str, Any]]:
    if COORDS_JSON.exists():
        raw = json.loads(COORDS_JSON.read_text(encoding="utf-8"))
        vp_w = float(raw.get("vp_w", orig_sz[0]))
        vp_h = float(raw.get("vp_h", orig_sz[1]))
        scale = max(1920.0 / vp_w, 1080.0 / vp_h)
        nw, nh = vp_w * scale, vp_h * scale
        off_x = (nw - 1920.0) * 0.5
        off_y = (nh - 1080.0) * 0.5
        out: List[Dict[str, Any]] = []
        for u in raw.get("units", []):
            if not u.get("alive", True) or u.get("behind_camera", False):
                continue
            sx = float(u["x"]) * scale - off_x
            sy = float(u["y"]) * scale - off_y
            if sx < 260 or sx > 1880 or sy < 190 or sy > 860:
                continue
            out.append({
                "id": u["id"],
                "name": u.get("short_name", u["name"]),
                "side": u["side"],
                "is_boss": bool(u.get("is_boss", False)),
                "hp": int(u["hp"]),
                "max_hp": int(u["max_hp"]),
                "poise": int(u["poise"]),
                "max_poise": int(u["max_poise"]),
                "broken": bool(u.get("broken", False)),
                "status_tags": str(u.get("status_tags", "")),
                "x": sx,
                "y": sy,
            })
        if out:
            return out
    return []


def draw_overhead_bars(
    img: Image.Image,
    tok: Dict[str, str],
    f_sm: ImageFont.FreeTypeFont,
    orig_sz: Tuple[int, int],
    keepout_rects: List[Tuple[float, float, float, float]],
) -> Dict[str, Tuple[float, float]]:
    """Aligned overhead HP + Poise bars avoiding left party column, top examine plate & prediction pill."""
    units = _load_projected_units(orig_sz)
    d = ImageDraw.Draw(img)
    placed: List[Tuple[float, float, float, float]] = list(keepout_rects)
    centers: Dict[str, Tuple[float, float]] = {}

    units.sort(key=lambda item: float(item["x"]))
    for u in units:
        ux, uy = float(u["x"]), float(u["y"])
        centers[u["id"]] = (ux, uy)
        is_ally = u["side"] == "player"
        is_boss = u["is_boss"]
        bw = 104 if is_boss else 86
        hp_frac = max(0.0, min(1.0, float(u["hp"]) / max(1, u["max_hp"])))
        ps_frac = 0.0 if u["broken"] else max(0.0, min(1.0, float(u["poise"]) / max(1, u["max_poise"])))
        total_w = bw + (52 if u["broken"] else 10)
        total_h = 40

        rx0 = max(255.0, min(1860.0 - total_w, ux - bw * 0.5))
        ry0 = max(190.0, min(830.0 - total_h, uy - total_h))

        for _ in range(14):
            hit = None
            for p in placed:
                if not (rx0 + total_w + 6 < p[0] or rx0 - 6 > p[2] or ry0 + total_h + 6 < p[1] or ry0 - 6 > p[3]):
                    hit = p
                    break
            if hit is None:
                break
            if hit[1] - total_h - 6 >= 188.0:
                ry0 = hit[1] - total_h - 6
            elif hit[2] + 8 + total_w <= 1860.0:
                rx0 = hit[2] + 8
            else:
                ry0 = min(830.0 - total_h, hit[3] + 6)

        placed.append((rx0, ry0, rx0 + total_w, ry0 + total_h))
        bx0, by0 = int(round(rx0)), int(round(ry0 + 22))
        name_txt = u["name"] + (f" [{u['status_tags']}]" if u["status_tags"] else "")
        # Dark translucent ink capsule behind name so roaring fire particles NEVER wash out character names!
        nt_bbox = d.textbbox((0, 0), name_txt, font=f_sm)
        nt_w = (nt_bbox[2] - nt_bbox[0]) + 12
        nx_c = bx0 + bw // 2
        d.rounded_rectangle([nx_c - nt_w // 2, by0 - 21, nx_c + nt_w // 2, by0 - 3], radius=3, fill=(6, 10, 12, 198))
        draw_txt(d, (nx_c, by0 - 12), name_txt, f_sm, hex_rgba(tok["ink_primary"]) if is_ally else (255, 224, 212, 255), "body", anchor="mm")

        bdr = hex_rgba(tok.get("bronze_hi", tok.get("silver_gold", "#BFA878"))) if is_boss else hex_rgba(tok.get("bronze_mid", tok.get("iron_hi", "#7F7354")))
        d.rounded_rectangle([bx0 - 2, by0 - 2, bx0 + bw + 2, by0 + 18], radius=3, fill=(8, 12, 14, 232), outline=bdr, width=1)
        d.rectangle([bx0, by0, bx0 + bw, by0 + 8], fill=(28, 18, 18, 255))
        d.rectangle([bx0, by0, bx0 + int(bw * hp_frac), by0 + 8], fill=hex_rgba(tok["hp_ally"] if is_ally else tok["hp_enemy"]))
        d.rectangle([bx0, by0, bx0 + int(bw * hp_frac), by0 + 2], fill=(255, 255, 255, 62))
        d.rectangle([bx0, by0 + 10, bx0 + bw, by0 + 15], fill=(64, 22, 12, 255) if u["broken"] else (18, 24, 26, 255))
        if ps_frac > 0:
            d.rectangle([bx0, by0 + 10, bx0 + int(bw * ps_frac), by0 + 15], fill=hex_rgba(tok["poise_gold"]))
        if u["broken"]:
            sx0 = bx0 + bw + 6
            d.rounded_rectangle([sx0, by0 - 2, sx0 + 44, by0 + 18], radius=3, fill=hex_rgba(tok["poise_break"]), outline=(255, 232, 174, 255), width=1)
            draw_txt(d, (sx0 + 22, by0 + 8), "破势", f_sm, (255, 248, 234, 255), "body", anchor="mm", shadow=False)
    return centers


def draw_chain_link(d: ImageDraw.ImageDraw, cx: int, y0: int, y1: int, col_hi: Tuple[int, int, int, int], col_dk: Tuple[int, int, int, int]) -> None:
    """DOS2 Iconic Party Chain Clasp connecting linked party portraits!"""
    ym = (y0 + y1) // 2
    d.rounded_rectangle([cx - 5, y0 - 2, cx + 5, ym + 3], radius=3, fill=col_dk, outline=col_hi, width=2)
    d.rounded_rectangle([cx - 5, ym - 3, cx + 5, y1 + 2], radius=3, fill=col_dk, outline=col_hi, width=2)
    d.line([(cx, y0 + 2), (cx, y1 - 2)], fill=(250, 238, 198, 230), width=2)


def draw_left_party_column(
    img: Image.Image,
    style: str,
    tok: Dict[str, str],
    in_battle: bool,
    f_brush: ImageFont.FreeTypeFont,
    f_med: ImageFont.FreeTypeFont,
    f_sm: ImageFont.FreeTypeFont,
    f_num: ImageFont.FreeTypeFont,
) -> None:
    """Zone 1: Permanent Left Chainable Party Column (present in BOTH Combat & Exploration!)."""
    is_b1 = (style == "B1")
    draw_fn = draw_bronze_panel_B1 if is_b1 else draw_iron_panel_B2
    w_col = 238 if is_b1 else 218

    # Top-left Location / Combat Header Crest (crackle disabled behind title text for crisp legibility!)
    title_txt = "青溪渡 - 拱桥夜战" if in_battle else "青溪渡 - 晨雾清溪"
    if is_b1:
        draw_bronze_panel_B1(img, (18, 14, 18 + w_col + 24, 72), tok, chamfer=9, rivets=True, crackle=False)
    else:
        draw_iron_panel_B2(img, (18, 14, 18 + w_col + 18, 66), tok, chamfer=8, crackle=False)
    d = ImageDraw.Draw(img)
    draw_txt(d, (34, 24 if is_b1 else 22), title_txt, f_brush, hex_rgba(tok["ink_primary"]), "brush")

    party = [
        ("shenjuan", "沈倦", 110, 110, 45, 45, 65, True, "高地"),
        ("subanxia", "苏半夏", 90, 90, 35, 35, 55, False, ""),
        ("luqingshuang", "陆青霜", 100, 100, 40, 40, 50, False, "反撩"),
    ]
    y_cur = 84 if is_b1 else 78
    card_h = 78 if is_b1 else 70
    gap = 12 if is_b1 else 10
    accent_hi = hex_rgba(tok["bronze_hi"] if is_b1 else tok["silver_gold"])
    accent_dk = hex_rgba(tok["bronze_dark"] if is_b1 else tok["iron_dark"])

    for idx, (cid, nm, hp, mhp, ps, mps, qi, active, badge) in enumerate(party):
        if idx > 0:
            # Draw visible bronze/iron DOS2 Chain Link strictly BETWEEN portrait cards (never onto bottom latch!)
            draw_chain_link(d, 44, y_cur - gap - 1, y_cur + 1, accent_hi, accent_dk)
        b_ovr = accent_hi if active else hex_rgba(tok["jade_edge" if is_b1 else "iron_mid"], 210)
        if is_b1:
            draw_bronze_panel_B1(img, (18, y_cur, 18 + w_col, y_cur + card_h), tok, chamfer=8, rivets=False, accent_override=b_ovr, crackle=False)
        else:
            draw_iron_panel_B2(img, (18, y_cur, 18 + w_col, y_cur + card_h), tok, chamfer=7, accent_override=b_ovr, crackle=False)
        av_s = 52 if is_b1 else 46
        av_y = y_cur + (card_h - av_s) // 2
        av = load_avatar(cid, (av_s, av_s))
        img.alpha_composite(av, (28, av_y))
        d = ImageDraw.Draw(img)
        d.rectangle([28, av_y, 28 + av_s, av_y + av_s], outline=b_ovr, width=2 if active else 1)
        if badge:
            # Put status badge neatly at bottom-left of portrait thumbnail so top-right HP readout has 100% clear room!
            d.rounded_rectangle([29, av_y + av_s - 15, 29 + 34, av_y + av_s - 1], radius=2, fill=(14, 48, 44, 240), outline=hex_rgba(tok["jade_lit"]), width=1)
            draw_txt(d, (46, av_y + av_s - 8), badge, f_sm, hex_rgba(tok["jade_hi"]), "body", anchor="mm", shadow=False)

        tx = 28 + av_s + 10
        bar_w = (18 + w_col - 16) - tx # Generous 16px right inner margin so numbers NEVER touch right frame!
        draw_txt(d, (tx, y_cur + 9), f"{idx + 1}. {nm}", f_med, accent_hi if active else hex_rgba(tok["ink_primary"]), "body")
        # HP exact readout cleanly aligned on the top row with >= 16px right padding (NEVER riding across HP/Poise bars!)
        draw_txt(d, (tx + bar_w, y_cur + 11), f"{hp}/{mhp}", f_num, hex_rgba(tok["jade_hi"]), "num", anchor="ra", shadow=True)

        # Clean tri-bar stack below top row: HP / Poise / Qi
        by = y_cur + (35 if is_b1 else 32)
        d.rectangle([tx, by, tx + bar_w, by + 9], fill=(24, 16, 16, 255))
        d.rectangle([tx, by, tx + int(bar_w * hp / mhp), by + 9], fill=hex_rgba(tok["hp_ally"]))
        d.rectangle([tx, by, tx + int(bar_w * hp / mhp), by + 2], fill=(255, 255, 255, 65))

        d.rectangle([tx, by + 13, tx + bar_w, by + 19], fill=(20, 24, 24, 255))
        d.rectangle([tx, by + 13, tx + int(bar_w * ps / mps), by + 19], fill=hex_rgba(tok["poise_gold"]))

        d.rectangle([tx, by + 23, tx + bar_w, by + 28], fill=(12, 22, 28, 255))
        d.rectangle([tx, by + 23, tx + int(bar_w * qi / 100.0), by + 28], fill=hex_rgba(tok["qi_cyan"]))

        y_cur += card_h + gap

    # Clean widened Chain/Unchain Split-Party Toggle Latch (NO chain overlap, NO crackle across text, bright contrast!)
    latch_w = 166
    latch_y = y_cur + 2
    if is_b1:
        draw_bronze_panel_B1(img, (18, latch_y, 18 + latch_w, latch_y + 32), tok, chamfer=6, rivets=False, crackle=False)
    else:
        draw_iron_panel_B2(img, (18, latch_y, 18 + latch_w, latch_y + 30), tok, chamfer=6, crackle=False)
    d = ImageDraw.Draw(img)
    # Mini bronze chain icon neatly seated inside left padding (+12px)
    d.rounded_rectangle([28, latch_y + 11, 38, latch_y + 19], radius=3, outline=accent_hi, width=2)
    d.rounded_rectangle([35, latch_y + 11, 45, latch_y + 19], radius=3, outline=accent_hi, width=2)
    draw_txt(d, (54, latch_y + (16 if is_b1 else 15)), "连阵同行 [Tab]", f_sm, (232, 238, 230, 255), "body", anchor="lm", shadow=True)


def draw_top_turn_and_examine(
    img: Image.Image,
    style: str,
    tok: Dict[str, str],
    f_med: ImageFont.FreeTypeFont,
    f_sm: ImageFont.FreeTypeFont,
    f_num: ImageFont.FreeTypeFont,
) -> None:
    """Zones 2 & 3: DOS2 Top-Center Turn-Order Portrait Ribbon + Hover Target Examine Plate!"""
    is_b1 = (style == "B1")
    accent_hi = hex_rgba(tok["bronze_hi"] if is_b1 else tok["silver_gold"])

    # Zone 2: Turn-Order Ribbon
    ribbon_box = (430, 12, 1490, 94) if is_b1 else (466, 12, 1454, 84)
    if is_b1:
        draw_bronze_panel_B1(img, ribbon_box, tok, chamfer=10, rivets=True)
    else:
        draw_iron_panel_B2(img, ribbon_box, tok, chamfer=8)
    d = ImageDraw.Draw(img)

    # Round Counter Plaque
    rx0 = ribbon_box[0] + 14
    ry0 = ribbon_box[1] + 12
    ry1 = ribbon_box[3] - 12
    draw_recessed_socket(d, (rx0, ry0, rx0 + 58, ry1), hex_rgba(tok["socket_bg"]), accent_hi, selected=False, chamfer=4)
    draw_txt(d, (rx0 + 29, ry0 + 14), "回合", f_sm, hex_rgba(tok["ink_muted"]), "body", anchor="mm", shadow=False)
    draw_txt(d, (rx0 + 29, ry1 - 16), "02", f_num, accent_hi, "num", anchor="mm", shadow=False)

    turn_units = [
        ("shenjuan", "沈倦", True, True, 1.0, 1.0, ""),
        ("subanxia", "苏半夏", True, False, 1.0, 1.0, ""),
        ("luqingshuang", "陆青霜", True, False, 1.0, 1.0, ""),
        ("boss_cao", "黑面曹", False, False, 0.85, 0.60, ""),
        ("salt_bandit", "刀手甲", False, False, 0.56, 0.41, "湿"),
        ("salt_bandit", "护院乙", False, False, 0.33, 0.0, "破"),
        ("spy_archer", "暗卫弩", False, False, 1.0, 0.85, ""),
    ]

    cx = rx0 + 70
    for idx, (cid, nm, is_ally, active, hpf, psf, st_ch) in enumerate(turn_units):
        cw = (122 if active else 108) if is_b1 else (112 if active else 98)
        ch = (64 if active else 56) if is_b1 else (56 if active else 48)
        cy = ribbon_box[1] + ((ribbon_box[3] - ribbon_box[1] - ch) // 2)
        bdr = accent_hi if active else (hex_rgba(tok["jade_lit"], 200) if is_ally else hex_rgba(tok["crimson_hi"], 210))
        bg = hex_rgba(tok["plate_mid"]) if active else hex_rgba(tok["socket_bg"])
        draw_recessed_socket(d, (cx, cy, cx + cw, cy + ch), bg, bdr, selected=active, chamfer=5)

        av_s = (42 if active else 36) if is_b1 else (36 if active else 32)
        av_x = cx + 6
        av_y = cy + (ch - av_s) // 2 - 2
        av = load_avatar(cid, (av_s, av_s))
        img.alpha_composite(av, (av_x, av_y))
        d = ImageDraw.Draw(img)
        d.rectangle([av_x, av_y, av_x + av_s, av_y + av_s], outline=bdr, width=1)

        if st_ch:
            # Pin status micro-seal onto top-left corner of portrait frame -> ZERO crowding of character name!
            sc = hex_rgba(tok["poise_break"]) if st_ch == "破" else hex_rgba(tok["qi_cyan"])
            d.rounded_rectangle([av_x - 2, av_y - 2, av_x + 14, av_y + 14], radius=3, fill=sc, outline=(255, 246, 224, 230), width=1)
            draw_txt(d, (av_x + 6, av_y + 6), st_ch, f_sm, (255, 250, 240, 255), "body", anchor="mm", shadow=False)

        tx = cx + av_s + 11
        draw_txt(d, (tx, cy + (10 if is_b1 else 8)), nm, f_med if active else f_sm, accent_hi if active else hex_rgba(tok["ink_primary"]), "body")
        sub_lbl = "行动中" if active else ("友军" if is_ally else "敌阵")
        draw_txt(d, (tx, cy + (30 if is_b1 else 25)), sub_lbl, f_sm, bdr, "body", shadow=False)

        # Miniature HP + Poise strips along bottom of every turn card!
        mb_x0, mb_x1 = cx + 6, cx + cw - 6
        mb_w = mb_x1 - mb_x0
        d.rectangle([mb_x0, cy + ch - 9, mb_x1, cy + ch - 6], fill=(28, 16, 16, 255))
        d.rectangle([mb_x0, cy + ch - 9, mb_x0 + int(mb_w * hpf), cy + ch - 6], fill=hex_rgba(tok["hp_ally"] if is_ally else tok["hp_enemy"]))
        d.rectangle([mb_x0, cy + ch - 5, mb_x1, cy + ch - 3], fill=(20, 22, 24, 255))
        if psf > 0:
            d.rectangle([mb_x0, cy + ch - 5, mb_x0 + int(mb_w * psf), cy + ch - 3], fill=hex_rgba(tok["poise_gold"]))

        cx += cw + (8 if is_b1 else 7)
        if idx == 6:
            pass
        elif idx == 2:
            # Visual faction rhythm divider
            d.line([(cx - 4, ribbon_box[1] + 16), (cx - 4, ribbon_box[3] - 16)], fill=(accent_hi[0], accent_hi[1], accent_hi[2], 95), width=1)

    # Next-Round Right Tag
    nx0 = cx + 2
    if nx0 + 44 <= ribbon_box[2] - 8:
        d.line([(nx0, ribbon_box[1] + 16), (nx0, ribbon_box[3] - 16)], fill=accent_hi, width=1)
        draw_txt(d, (nx0 + 22, (ribbon_box[1] + ribbon_box[3]) // 2), "下轮", f_sm, hex_rgba(tok["ink_muted"]), "body", anchor="mm", shadow=False)

    # Zone 3: DOS2 Signature Top-Center Hover Target Examine Plate (clean dark body, ZERO crackle behind numbers!)
    ex_box = (700, 100, 1220, 178) if is_b1 else (720, 90, 1200, 162)
    if is_b1:
        draw_bronze_panel_B1(img, ex_box, tok, chamfer=8, rivets=False, accent_override=hex_rgba(tok["crimson_hi"]), crackle=False)
    else:
        draw_iron_panel_B2(img, ex_box, tok, chamfer=7, accent_override=hex_rgba(tok["crimson_hi"]), crackle=False)
    d = ImageDraw.Draw(img)
    ex0, ey0, ex1, ey1 = ex_box
    draw_txt(d, (ex0 + 16, ey0 + 10), "盐帮刀手 · 甲", f_med, (255, 226, 214, 255), "body")
    d.rounded_rectangle([ex0 + 124, ey0 + 10, ex0 + 168, ey0 + 27], radius=3, fill=(28, 74, 96, 240), outline=hex_rgba(tok["qi_cyan"]), width=1)
    draw_txt(d, (ex0 + 146, ey0 + 18), "湿身", f_sm, (210, 246, 255, 255), "body", anchor="mm", shadow=False)
    draw_txt(d, (ex1 - 16, ey0 + 11), "气血 48/85  |  架势 14/34", f_sm, hex_rgba(tok["ink_primary"]), "body", anchor="ra")

    bw_e = (ex1 - ex0) - 32
    d.rectangle([ex0 + 16, ey0 + 34, ex0 + 16 + bw_e, ey0 + 42], fill=(32, 16, 16, 255))
    d.rectangle([ex0 + 16, ey0 + 34, ex0 + 16 + int(bw_e * (48.0 / 85.0)), ey0 + 42], fill=hex_rgba(tok["hp_enemy"]))
    d.rectangle([ex0 + 16, ey0 + 45, ex0 + 16 + bw_e, ey0 + 50], fill=(22, 24, 26, 255))
    d.rectangle([ex0 + 16, ey0 + 45, ex0 + 16 + int(bw_e * (14.0 / 34.0)), ey0 + 50], fill=hex_rgba(tok["poise_gold"]))

    draw_txt(d, (ex0 + 16, ey1 - 21), "弱点提示：身负【湿身】寒冰可一击破势；击退 3.8m 将坠溪增伤", f_sm, accent_hi, "body", shadow=False)


def draw_bottom_deck_and_log(
    img: Image.Image,
    style: str,
    tok: Dict[str, str],
    f_brush: ImageFont.FreeTypeFont,
    f_med: ImageFont.FreeTypeFont,
    f_sm: ImageFont.FreeTypeFont,
    f_num: ImageFont.FreeTypeFont,
) -> None:
    """Zones 4 & 5: Tactile 8-Slot DOS2 Command Deck (with AP Pre-Spend) + Bottom-Right Combat Log."""
    is_b1 = (style == "B1")
    accent_hi = hex_rgba(tok["bronze_hi"] if is_b1 else tok["silver_gold"])

    # Zone 4: Main Bottom Command Deck (shifted slightly left of center so bottom-right Combat Log sits cleanly!)
    dock_box = (176, 902, 1524, 1064) if is_b1 else (238, 930, 1496, 1064)
    if is_b1:
        draw_bronze_panel_B1(img, dock_box, tok, chamfer=12, rivets=True)
    else:
        draw_iron_panel_B2(img, dock_box, tok, chamfer=10)
    d = ImageDraw.Draw(img)
    dx0, dy0, dx1, dy1 = dock_box

    # Hero Bust Portrait + Passive Badge
    pw, ph = (92, 114) if is_b1 else (78, 94)
    px, py = dx0 + 18, dy0 + (dy1 - dy0 - ph) // 2
    draw_recessed_socket(d, (px - 3, py - 3, px + pw + 3, py + ph + 3), hex_rgba(tok["socket_bg"]), accent_hi, selected=True, chamfer=6)
    av_h = load_avatar("shenjuan", (pw, ph))
    img.alpha_composite(av_h, (px, py))
    d = ImageDraw.Draw(img)

    # Hero Name + Passive Tag + 6 AP Orbs (with 2 Amber Pre-Spend Preview Orbs!) + Qi Bar
    ix = px + pw + 16
    draw_txt(d, (ix, dy0 + (14 if is_b1 else 10)), "沈倦", f_brush, hex_rgba(tok["ink_primary"]), "brush")
    # Passive pill right beside name
    d.rounded_rectangle([ix + 78, dy0 + (20 if is_b1 else 14), ix + 186, dy0 + (40 if is_b1 else 34)], radius=4, fill=(22, 46, 48, 235), outline=hex_rgba(tok["jade_lit"]), width=1)
    draw_txt(d, (ix + 132, dy0 + (30 if is_b1 else 24)), "天赋 · 验骨拆招", f_sm, hex_rgba(tok["jade_hi"]), "body", anchor="mm", shadow=False)

    # 6 AP Orbs: 3 lit jade, 2 pulsing amber PRE-SPEND (-2 AP for 崩山推掌!), 1 empty
    ap_y = dy0 + (74 if is_b1 else 62)
    draw_txt(d, (ix, ap_y - 9), "气力", f_sm, hex_rgba(tok["ink_secondary"]), "body")
    for i in range(6):
        ox = ix + 44 + i * (25 if is_b1 else 23)
        st = "lit" if i < 3 else ("preview" if i < 5 else "empty")
        draw_ap_orb(d, ox, ap_y, 8 if is_b1 else 7, st, tok, diamond=not is_b1)
    draw_txt(d, (ix + 200 if is_b1 else ix + 188, ap_y - 9), "5/6 (-2)", f_num, hex_rgba(tok["ap_preview_hi"]), "num")

    # Qi Bar
    qi_y = dy0 + (116 if is_b1 else 96)
    draw_txt(d, (ix, qi_y - 3), "真气", f_sm, hex_rgba(tok["ink_secondary"]), "body")
    qw = 148 if is_b1 else 136
    draw_recessed_socket(d, (ix + 38, qi_y, ix + 38 + qw, qi_y + 14), hex_rgba(tok["socket_bg"]), hex_rgba(tok["jade_edge" if is_b1 else "iron_mid"]), chamfer=3)
    d.rectangle([ix + 40, qi_y + 2, ix + 40 + int((qw - 4) * 0.65), qi_y + 12], fill=hex_rgba(tok["qi_cyan"]))
    draw_txt(d, (ix + 44 + qw, qi_y - 2), "65/100", f_num, hex_rgba(tok["qi_cyan"]), "num")

    # Carved Vertical Pillar Separating Stats from 8 Action Slots
    sx = ix + (266 if is_b1 else 248)
    d.line([(sx - 12, dy0 + 16), (sx - 12, dy1 - 16)], fill=accent_hi, width=2)
    d.line([(sx - 10, dy0 + 16), (sx - 10, dy1 - 16)], fill=(6, 10, 12, 220), width=1)

    # 8 Carved Recessed Action Slots: 4 Class Moves [1-4] + Divider + 4 Universal Tactical Slots [5-8]
    slots = [
        ("duanmai_slash", "1", "断脉直斩", "1 AP", False, "", (222, 240, 242, 255), (120, 206, 222, 255)),
        ("qinggong_leap", "2", "惊鸿轻功", "1 AP", False, "", (196, 244, 228, 255), (72, 214, 178, 255)),
        ("bengshan_palm", "3", "崩山推掌", "2 AP", True, "", (255, 236, 186, 255), (242, 172, 68, 255)),
        ("hanya_execute", "4", "寒鸦处决", "3 AP", False, "冷1", (250, 218, 214, 255), (226, 84, 74, 255)),
        ("wine_flask", "5", "掷酒囊", "1 AP", False, "", (246, 224, 174, 255), (224, 146, 56, 255)),
        ("heal_salve", "6", "金疮散", "1 AP", False, "", (188, 246, 214, 255), (66, 204, 138, 255)),
        ("guard_qi", "7", "凝神蓄势", "1 AP", False, "", (184, 234, 246, 255), (74, 188, 224, 255)),
        ("parry_wait", "8", "待机守势", "0 AP", False, "", (214, 228, 226, 255), (176, 198, 194, 255)),
    ]

    sw = 92 if is_b1 else 84
    sh = 114 if is_b1 else 96
    sy = dy0 + (dy1 - dy0 - sh) // 2

    for idx, (kind, hk, title, cost, selected, cd_txt, pcol, acol) in enumerate(slots):
        if idx == 4:
            # Bronze divider between Class Skills [1-4] and Universal Tactical Actions [5-8]
            d.line([(sx + 2, sy + 8), (sx + 2, sy + sh - 8)], fill=accent_hi, width=2)
            sx += 12

        bdr = hex_rgba(tok["ap_preview_hi"]) if selected else (hex_rgba(tok["bronze_mid" if is_b1 else "iron_mid"]))
        bg_s = (26, 48, 52, 246) if selected else hex_rgba(tok["socket_bg"])
        draw_recessed_socket(d, (sx, sy, sx + sw, sy + sh), bg_s, bdr, selected=selected, chamfer=5)

        ic_sz = 48 if is_b1 else 40
        ic_y = sy + (24 if is_b1 else 24)
        ic = render_wuxia_icon(kind, ic_sz, pcol, acol)
        img.alpha_composite(ic, (sx + (sw - ic_sz) // 2, ic_y))
        d = ImageDraw.Draw(img)

        # Hotkey rivet cleanly inset inside top-left corner (+7px, +6px)
        d.rounded_rectangle([sx + 7, sy + 6, sx + 23, sy + 21], radius=3, fill=hex_rgba(tok["ap_preview"]) if selected else (20, 34, 38, 240), outline=bdr, width=1)
        draw_txt(d, (sx + 15, sy + 13), hk, f_num, (14, 18, 18, 255) if selected else hex_rgba(tok["ink_primary"]), "num", anchor="mm", shadow=False)

        # AP cost pill cleanly inset inside top-right chamfer (NEVER clips bevel or touches icon!)
        d.rounded_rectangle([sx + sw - 38, sy + 6, sx + sw - 7, sy + 21], radius=3, fill=(14, 26, 30, 244), outline=(acol[0], acol[1], acol[2], 190), width=1)
        draw_txt(d, (sx + sw - 22, sy + 13), cost.replace(" ", ""), f_sm, acol, "body", anchor="mm", shadow=False)

        if cd_txt:
            d.rectangle([sx + 6, sy + 24, sx + sw - 6, sy + ic_y + ic_sz], fill=(6, 10, 12, 155))
            draw_txt(d, (sx + sw // 2, ic_y + ic_sz // 2), cd_txt, f_med, (255, 194, 130, 255), "body", anchor="mm")

        # Title + crisp tactical category sub-tag in BOTH B1 & B2!
        draw_txt(d, (sx + sw // 2, sy + sh - (25 if is_b1 else 22)), title, f_sm, accent_hi if selected else hex_rgba(tok["ink_primary"]), "body", anchor="mm")
        sub_col = hex_rgba(tok["ap_preview_hi"]) if selected else hex_rgba(tok["ink_muted"])
        sub_txt = "已选定" if selected else ("冷却中" if cd_txt else ("通用" if idx >= 4 else "武学"))
        draw_txt(d, (sx + sw // 2, sy + sh - (10 if is_b1 else 9)), sub_txt, f_sm, sub_col, "body", anchor="mm", shadow=False)

        sx += sw + (7 if is_b1 else 6)

    # Sculpted Bronze-Crimson End Turn Seal Button
    ex0, ex1 = sx + 8, dx1 - 16
    ey0, ey1 = sy, sy + sh
    if is_b1:
        draw_recessed_socket(d, (ex0, ey0, ex1, ey1), hex_rgba(tok["crimson_seal"]), accent_hi, selected=True, chamfer=7)
        d.line(chamfer_poly(ex0 + 5, ey0 + 5, ex1 - 5, ey1 - 5, 4) + [(ex0 + 9, ey0 + 5)], fill=(246, 214, 152, 155), width=1)
        draw_txt(d, ((ex0 + ex1) // 2, ey0 + 44), "结束回合", f_med, (255, 246, 232, 255), "body", anchor="mm")
        draw_txt(d, ((ex0 + ex1) // 2, ey0 + 82), "[Space]", f_num, accent_hi, "num", anchor="mm")
    else:
        # B2 Octagonal Bronze-Seal End Turn Dial
        ecx, ecy = (ex0 + ex1) // 2, (ey0 + ey1) // 2
        er = min((ex1 - ex0) // 2, sh // 2) - 2
        oct_pts = [(ecx + int(er * math.cos(math.radians(a + 22.5))), ecy + int(er * math.sin(math.radians(a + 22.5)))) for a in range(0, 360, 45)]
        d.polygon(oct_pts, fill=hex_rgba(tok["crimson_seal"]))
        d.line(oct_pts + [oct_pts[0]], fill=accent_hi, width=2)
        draw_txt(d, (ecx, ecy - 10), "结束回合", f_med, (255, 246, 232, 255), "body", anchor="mm")
        draw_txt(d, (ecx, ecy + 16), "[Space]", f_num, accent_hi, "num", anchor="mm")

    # Zone 5: Bottom-Right Collapsible Multi-Line Combat Log Scroll (NO floating bar over skills!)
    log_box = (1544, 902, 1902, 1064) if is_b1 else (1516, 922, 1902, 1064)
    if is_b1:
        draw_bronze_panel_B1(img, log_box, tok, chamfer=9, rivets=False)
    else:
        draw_iron_panel_B2(img, log_box, tok, chamfer=8)
    d = ImageDraw.Draw(img)
    lx0, ly0, lx1, ly1 = log_box
    draw_txt(d, (lx0 + 14, ly0 + 10), "战局实录", f_med, accent_hi, "body")
    d.rounded_rectangle([lx1 - 36, ly0 + 10, lx1 - 14, ly0 + 28], radius=3, fill=hex_rgba(tok["socket_bg"]), outline=accent_hi, width=1)
    draw_txt(d, (lx1 - 25, ly0 + 19), "-", f_num, hex_rgba(tok["ink_secondary"]), "num", anchor="mm", shadow=False)
    d.line([(lx0 + 12, ly0 + 34), (lx1 - 12, ly0 + 34)], fill=(accent_hi[0], accent_hi[1], accent_hi[2], 100), width=1)

    logs = [
        ("· 陆青霜【阳炎剑气】引燃烈酒 → 烈火海", (255, 178, 104, 255)),
        ("· 盐帮护院·乙【破势!】失衡跪倒", (255, 134, 102, 255)),
        ("· 沈倦占据拱桥高台（居高临下 +20%）", hex_rgba(tok["jade_hi"])),
        ("· 第 2 回合【沈倦】行动，剩余 5 AP", hex_rgba(tok["ink_secondary"])),
    ]
    ly = ly0 + 42
    for txt, col in logs:
        draw_txt(d, (lx0 + 14, ly), txt, f_sm, col, "body", shadow=False)
        ly += 27 if is_b1 else 23


def draw_world_prediction_pill(
    img: Image.Image,
    style: str,
    tok: Dict[str, str],
    anchor_xy: Tuple[float, float],
    f_med: ImageFont.FreeTypeFont,
    f_sm: ImageFont.FreeTypeFont,
) -> Tuple[float, float, float, float]:
    """DOS2 Floating Pre-Cast Outcome Prediction Pill next to hovered enemy!"""
    is_b1 = (style == "B1")
    # Place prediction pill cleanly right of knockback arc & below Boss Cao with high-opacity dark plate (0 bead bleed!)
    pw, ph = 282, 92
    px0 = int(max(300, min(1570, anchor_xy[0] + 84)))
    py0 = int(max(608, min(778, anchor_xy[1] + 162)))
    box = (px0, py0, px0 + pw, py0 + ph)
    accent = hex_rgba(tok["ap_preview_hi"])
    # High-opacity backing plate ensures bright 3D arc beads behind the card NEVER bleed through text
    ov_bg = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(ov_bg).polygon(chamfer_poly(px0, py0, px0 + pw, py0 + ph, 7), fill=(8, 15, 18, 250))
    img.alpha_composite(ov_bg)
    if is_b1:
        draw_bronze_panel_B1(img, box, tok, chamfer=7, rivets=False, accent_override=accent, crackle=False)
    else:
        draw_iron_panel_B2(img, box, tok, chamfer=6, accent_override=accent, crackle=False)
    d = ImageDraw.Draw(img)
    draw_txt(d, (px0 + 14, py0 + 10), "【崩山推掌】 2 AP · 10真气", f_med, accent, "body")
    draw_txt(d, (px0 + 14, py0 + 36), "预计伤害 24（高地 +20%）· 削势 26", f_sm, hex_rgba(tok["ink_primary"]), "body", shadow=False)
    draw_txt(d, (px0 + 14, py0 + 60), "连锁：击破架势! + 击退坠水(+18伤)", f_sm, hex_rgba(tok["jade_hi"]), "body", shadow=False)
    return (float(px0), float(py0), float(px0 + pw), float(py0 + ph))


def build_combat_proposal(style: str, base_path: Path, out_path: Path) -> None:
    img, orig_sz = load_plate_1080p(base_path)
    tok = THEME_TOKENS[f"design_{style}"]["colors"]
    f_brush = load_font(FONT_BRUSH, 28 if style == "B1" else 26)
    f_med = load_font(FONT_MED, 16)
    f_sm = load_font(FONT_REG, 13)
    f_num = load_font(FONT_NUM, 15)

    # First place prediction pill near guard_bridge (or fallback right-center) so overhead bars avoid it cleanly!
    units = _load_projected_units(orig_sz)
    target_xy = (1110.0, 480.0)
    for u in units:
        if u["id"] == "guard_bridge":
            target_xy = (float(u["x"]), float(u["y"]))
            break

    pred_rect = draw_world_prediction_pill(img, style, tok, target_xy, f_med, f_sm)
    keepouts = [
        (0.0, 0.0, 285.0, 420.0),     # Left permanent party column
        (420.0, 0.0, 1500.0, 190.0),  # Top turn ribbon + examine plate
        pred_rect,                    # World prediction pill
    ]
    draw_overhead_bars(img, tok, f_sm, orig_sz, keepouts)
    draw_left_party_column(img, style, tok, True, f_brush, f_med, f_sm, f_num)
    draw_top_turn_and_examine(img, style, tok, f_med, f_sm, f_num)
    draw_bottom_deck_and_log(img, style, tok, f_brush, f_med, f_sm, f_num)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out_path, quality=95)


def build_explore_proposal(style: str, base_path: Path, out_path: Path) -> None:
    img, _ = load_plate_1080p(base_path)
    tok = THEME_TOKENS[f"design_{style}"]["colors"]
    is_b1 = (style == "B1")
    f_brush = load_font(FONT_BRUSH, 28 if is_b1 else 26)
    f_med = load_font(FONT_MED, 16)
    f_sm = load_font(FONT_REG, 13)
    f_num = load_font(FONT_NUM, 15)

    draw_left_party_column(img, style, tok, False, f_brush, f_med, f_sm, f_num)

    # Top-Right Compact Jianghu Compass / Quest Objective Plaque (keeps 86%+ viewport open!)
    qbox = (1590, 14, 1902, 92) if is_b1 else (1614, 14, 1902, 84)
    if is_b1:
        draw_bronze_panel_B1(img, qbox, tok, chamfer=8, rivets=True)
    else:
        draw_iron_panel_B2(img, qbox, tok, chamfer=7)
    d = ImageDraw.Draw(img)
    accent = hex_rgba(tok["bronze_hi"] if is_b1 else tok["silver_gold"])
    draw_txt(d, (qbox[0] + 16, qbox[1] + 12), "当前案情 · 青溪夜尸", f_med, accent, "body")
    draw_txt(d, (qbox[0] + 16, qbox[1] + 40), "查验河畔浮尸或前往拱桥交涉", f_sm, hex_rgba(tok["ink_secondary"]), "body", shadow=False)

    # Bottom-Right Engraved Exploration Hotkey Bar (solid dark text backing, ZERO crackle crossing hotkeys!)
    hbox = (1106, 1010, 1902, 1062) if is_b1 else (1142, 1016, 1902, 1062)
    if is_b1:
        draw_bronze_panel_B1(img, hbox, tok, chamfer=8, rivets=False, crackle=False)
    else:
        draw_iron_panel_B2(img, hbox, tok, chamfer=7, crackle=False)
    d = ImageDraw.Draw(img)
    draw_txt(d, ((hbox[0] + hbox[2]) // 2, (hbox[1] + hbox[3]) // 2), "WASD 移动  |  Q/E 360度旋屏  |  E 查案  |  Tab 拆队潜行  |  B 开战  |  M 舆图  |  Alt 显影", f_sm, hex_rgba(tok["ink_secondary"]), "body", anchor="mm", shadow=False)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out_path, quality=95)


def build_comparison_board() -> None:
    cw, ch = 920, 518
    pad, gap_x, gap_y = 26, 20, 24
    header_h, lbl_h = 122, 48
    bw = pad * 2 + cw * 3 + gap_x * 2
    bh = header_h + pad + 2 * (ch + lbl_h) + gap_y + pad

    canvas = Image.new("RGB", (bw, bh), (12, 17, 19))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(FONT_BRUSH, 46)
    f_sub = load_font(FONT_MED, 21)
    f_lbl = load_font(FONT_MED, 19)

    draw.rectangle([0, 0, bw, header_h], fill=(16, 24, 27))
    draw.line([0, header_h - 3, bw, header_h - 3], fill=(191, 168, 120), width=3)
    draw_txt(draw, (pad, 14), "《青溪寒刃》M4-A - 实体器物风《神界2》CRPG UI 两版对比展板", f_title, (240, 244, 236, 255), "brush")
    draw_txt(
        draw, (pad, 74),
        "保留墨青冷玉基调、彻底告别扁平网页玻璃感 | 全套 DOS2 五区布局（常驻可锁链小队 / 头像顺位 / 悬停目标检视牌 / 8格雕槽+AP预扣 / 战局实录）",
        f_sub, (176, 198, 194, 255), "body",
    )

    grid = [
        [
            (PLATE_OLD_B, "旧版 M3 方案 B（扁平磨砂网页感、缺左侧小队栏与目标检视牌、仅4招）", (110, 124, 126)),
            (OUT_DIR / "design_B1_combat.png", "新版 B1 - 青铜嵌玉战盘（厚重铸铜斜角铆钉 + 8格嵌玉凹槽 + 经典 DOS2 实体分量）", (191, 168, 120)),
            (OUT_DIR / "design_B2_combat.png", "新版 B2 - 玄铁冰裂玉匣（冷锻玄铁冰裂青瓷 + 紧致低屏占 84%+ 视野 + 八角印纽）", (116, 186, 184)),
        ],
        [
            (PLATE_LIVE_PATH, "M4-A 实机战棋跑测验证（6 大 Bug 已归零：A* 避障寻路 + 借机反击警告 + 悬停检视牌）", (86, 182, 152)),
            (OUT_DIR / "design_B1_explore.png", "新版 B1 探索 HUD（左侧连阵小队铸铜立柱 + 右上案情铜牌）", (191, 168, 120)),
            (OUT_DIR / "design_B2_explore.png", "新版 B2 探索 HUD（玄铁冰裂紧致探索布局 + 极致开阔视野）", (116, 186, 184)),
        ],
    ]

    for r in range(2):
        y0 = header_h + pad + r * (ch + lbl_h + gap_y)
        for c in range(3):
            p, cap, bcol = grid[r][c]
            x0 = pad + c * (cw + gap_x)
            draw.rectangle([x0 - 2, y0 - 2, x0 + cw + 2, y0 + ch + lbl_h + 2], outline=bcol, width=2)
            if p.exists():
                im = Image.open(p).convert("RGB").resize((cw, ch), Image.Resampling.LANCZOS)
                canvas.paste(im, (x0, y0))
            else:
                draw.rectangle([x0, y0, x0 + cw, y0 + ch], fill=(44, 24, 24))
                draw.text((x0 + 24, y0 + 24), f"MISSING: {p.name}", fill=(255, 120, 120), font=f_lbl)
            draw.rectangle([x0, y0 + ch, x0 + cw, y0 + ch + lbl_h], fill=(17, 25, 28))
            draw_txt(draw, (x0 + 14, y0 + ch + 12), cap, f_lbl, (236, 242, 236, 255), "body")

    canvas.save(ROOT_COMPARE_PATH, quality=95)
    print("SAVED_M4_UI_COMPARE:", ROOT_COMPARE_PATH)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if not PLATE_COMBAT_NOHUD.exists() or not PLATE_EXPLORE_NOHUD.exists():
        raise FileNotFoundError(f"Missing M4 base plates: {PLATE_COMBAT_NOHUD} / {PLATE_EXPLORE_NOHUD}")

    build_combat_proposal("B1", PLATE_COMBAT_NOHUD, OUT_DIR / "design_B1_combat.png")
    build_combat_proposal("B2", PLATE_COMBAT_NOHUD, OUT_DIR / "design_B2_combat.png")
    build_explore_proposal("B1", PLATE_EXPLORE_NOHUD, OUT_DIR / "design_B1_explore.png")
    build_explore_proposal("B2", PLATE_EXPLORE_NOHUD, OUT_DIR / "design_B2_explore.png")
    build_comparison_board()

    font_rep = verify_fonts_zero_missing()
    TOKENS_PATH.write_text(json.dumps(THEME_TOKENS, indent=2, ensure_ascii=False), encoding="utf-8")
    (OUT_DIR / "m4_ui_font_audit.json").write_text(json.dumps(font_rep, indent=2, ensure_ascii=False), encoding="utf-8")
    print("M4_UI_FONT_AUDIT:", json.dumps(font_rep, ensure_ascii=False))
    for k, v in font_rep.items():
        if v["missing"]:
            raise RuntimeError(f"Missing glyphs in {k}: {v['missing']}")
    print("ALL_M4_DOS2_UI_MOCKUPS_OK")


if __name__ == "__main__":
    main()

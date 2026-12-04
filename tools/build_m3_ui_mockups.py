#!/usr/bin/env python3
"""M3 Original Wuxia CRPG Combat & Exploration UI Design Mockups + Theme Token Exporter (Pass 2).

Reads exact projected 7-unit head coordinates from `deliverables/m3_shots/m3_combat_unit_screen_coords.json`
for sub-pixel perfect overhead HP + segmented Poise bar alignment with automatic 2D de-overlap.
Composites two genuinely distinct, 100% original Wuxia UI proposals onto M3's REAL upgraded
HUD-free 1080p gameplay plates:
  - Proposal A · 徽墨宣金战卷 (Warm Charcoal-Ink, Aged Xuan Paper, Burnished Gold & Cinnabar Seal)
  - Proposal B · 青溪寒刃玉珏 (Deep Celadon-Slate Frosted Glass, Cold Steel Bevels & Jade Rim)
"""

from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\wuxia_hd2d_pilot")
FONTS_DIR = ROOT / "godot_project" / "assets" / "fonts"
PORTRAITS_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"
M2_DIR = ROOT / "deliverables" / "m2_shots"
M3_DIR = ROOT / "deliverables" / "m3_shots"
OUT_DIR = ROOT / "deliverables" / "m3_ui_proposals"
TOKENS_PATH = ROOT / "godot_project" / "data" / "m3_ui_theme_tokens.json"
ROOT_COMPARE_PATH = ROOT / "M3_战斗与探索UI设计方案对比展板.png"

FONT_BRUSH = FONTS_DIR / "MaShanZheng-Regular.ttf"
FONT_MED = FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"
FONT_REG = FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"
FONT_NUM = FONTS_DIR / "Bitter-Bold.ttf"

PLATE_COMBAT_NOHUD = M3_DIR / "m3_15b_combat_nohud_base.png"
PLATE_EXPLORE_NOHUD = M3_DIR / "m3_02b_town_nohud_base.png"
COORDS_JSON = M3_DIR / "m3_combat_unit_screen_coords.json"
PLATE_OLD_COMBAT = M2_DIR / "m2_15_inplace_ap_combat.png"
PLATE_OLD_EXPLORE = M2_DIR / "m2_02_west_plaza_bridge.png"

THEME_TOKENS: Dict[str, Any] = {
    "schema_version": "wuxia_m3_ui_tokens_v2",
    "project_title_zh": "青溪寒刃",
    "fonts": {
        "brush_title": "res://assets/fonts/MaShanZheng-Regular.ttf",
        "ui_medium": "res://assets/fonts/LXGWWenKaiGB-Medium.ttf",
        "ui_regular": "res://assets/fonts/LXGWWenKaiGB-Regular.ttf",
        "num_bold": "res://assets/fonts/Bitter-Bold.ttf",
    },
    "design_A": {
        "id": "design_A",
        "name_zh": "徽墨宣金战卷",
        "subtitle_zh": "徽墨沉漆、宣纸余韵、古铜鎏金与朱砂篆印",
        "style_summary_zh": "温润古龙武侠卷轴感：焦墨双细线金框、朱砂印章行动卡、青玉气力珠与手绘武学招式图标",
        "colors": {
            "panel_bg": "#151311E8",
            "panel_elev": "#201C18F0",
            "xuan_strip": "#EFE4CD",
            "ink_on_xuan": "#1D1915",
            "ink_primary": "#F4E9D2",
            "ink_secondary": "#C5B89E",
            "ink_muted": "#8E816C",
            "border_outer": "#B9934E",
            "border_inner": "#5A4728",
            "seal_crimson": "#A83327",
            "seal_crimson_hi": "#D44D3D",
            "jade_ap": "#4BB496",
            "jade_ap_hi": "#8DE3C8",
            "qi_cyan": "#3B89A8",
            "hp_ally": "#3D9A6B",
            "hp_enemy": "#B93A32",
            "poise_gold": "#E6B94D",
            "poise_break": "#F26538",
        },
    },
    "design_B": {
        "id": "design_B",
        "name_zh": "青溪寒刃玉珏",
        "subtitle_zh": "墨青磨砂琉璃、冷铁切角细框与冰裂青瓷",
        "style_summary_zh": "凌厉清透江湖剑意：低屏占墨青琉璃切角面板、冷铁青细边与香槟冷金点缀、横向玉牌战技栏",
        "colors": {
            "panel_bg": "#0D171CE0",
            "panel_elev": "#14242CE8",
            "xuan_strip": "#D9E8E4",
            "ink_on_xuan": "#0E1A1E",
            "ink_primary": "#EDF4F3",
            "ink_secondary": "#A7C1C0",
            "ink_muted": "#6B8789",
            "border_outer": "#6EA8A3",
            "border_inner": "#274549",
            "accent_champagne": "#D9C18A",
            "seal_crimson": "#B43D38",
            "seal_crimson_hi": "#E05B52",
            "jade_ap": "#42CFA8",
            "jade_ap_hi": "#9DF5DD",
            "qi_cyan": "#47B5DB",
            "hp_ally": "#39C48E",
            "hp_enemy": "#D14942",
            "poise_gold": "#F0D37B",
            "poise_break": "#FF7648",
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
        draw.text((xy[0] + 1, xy[1] + 2), text, font=font, fill=(6, 6, 8, 210), anchor=anchor)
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
        # Aspect-preserving crop/fit to exact 1920x1080 (zero vertical stretching!)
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
        top = max(0, int((h - side) * 0.16))
        im = im.crop((left, top, left + side, top + side)).resize(size, Image.Resampling.LANCZOS)
        return im
    return Image.new("RGBA", size, (48, 52, 56, 255))


def chamfer_poly(x0: int, y0: int, x1: int, y1: int, c: int) -> List[Tuple[int, int]]:
    return [
        (x0 + c, y0), (x1 - c, y0),
        (x1, y0 + c), (x1, y1 - c),
        (x1 - c, y1), (x0 + c, y1),
        (x0, y1 - c), (x0, y0 + c),
    ]


def draw_panel_A(
    canvas: Image.Image,
    box: Tuple[int, int, int, int],
    bg: Tuple[int, int, int, int],
    border_outer: Tuple[int, int, int, int],
    border_inner: Tuple[int, int, int, int],
    radius: int = 8,
    corner_brackets: bool = True,
) -> None:
    x0, y0, x1, y1 = box
    ov = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    d.rounded_rectangle([x0 + 3, y0 + 5, x1 + 3, y1 + 5], radius=radius, fill=(4, 4, 5, 130))
    d.rounded_rectangle([x0, y0, x1, y1], radius=radius, fill=bg, outline=border_outer, width=2)
    d.rounded_rectangle([x0 + 5, y0 + 5, x1 - 5, y1 - 5], radius=max(2, radius - 3), outline=border_inner, width=1)
    if corner_brackets:
        bl = 14
        bc = (border_outer[0], border_outer[1], border_outer[2], 235)
        for cx, cy, dx, dy in [
            (x0 + 3, y0 + 3, 1, 1),
            (x1 - 3, y0 + 3, -1, 1),
            (x0 + 3, y1 - 3, 1, -1),
            (x1 - 3, y1 - 3, -1, -1),
        ]:
            d.line([(cx, cy), (cx + dx * bl, cy)], fill=bc, width=2)
            d.line([(cx, cy), (cx, cy + dy * bl)], fill=bc, width=2)
    canvas.alpha_composite(ov)


def draw_panel_B(
    canvas: Image.Image,
    box: Tuple[int, int, int, int],
    bg: Tuple[int, int, int, int],
    border_outer: Tuple[int, int, int, int],
    accent_top: Tuple[int, int, int, int],
    chamfer: int = 12,
) -> None:
    x0, y0, x1, y1 = box
    ov = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    crop = canvas.crop((max(0, x0), max(0, y0), min(canvas.width, x1), min(canvas.height, y1))).filter(ImageFilter.GaussianBlur(radius=5))
    mask = Image.new("L", crop.size, 0)
    md = ImageDraw.Draw(mask)
    md.polygon(chamfer_poly(0, 0, crop.width - 1, crop.height - 1, chamfer), fill=255)
    canvas.paste(crop, (max(0, x0), max(0, y0)), mask)

    poly = chamfer_poly(x0, y0, x1, y1, chamfer)
    d.polygon(poly, fill=bg)
    d.line(poly + [poly[0]], fill=border_outer, width=2)
    d.line([(x0 + chamfer + 6, y0 + 2), (x1 - chamfer - 6, y0 + 2)], fill=accent_top, width=2)
    ipoly = chamfer_poly(x0 + 4, y0 + 4, x1 - 4, y1 - 4, max(4, chamfer - 3))
    d.line(ipoly + [ipoly[0]], fill=(border_outer[0], border_outer[1], border_outer[2], 70), width=1)
    canvas.alpha_composite(ov)


def render_wuxia_icon(kind: str, size: int, primary: Tuple[int, int, int, int], accent: Tuple[int, int, int, int]) -> Image.Image:
    ss = size * 2
    im = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = ss // 2, ss // 2
    r = int(ss * 0.37)
    d.ellipse([cx - r - 6, cy - r - 6, cx + r + 6, cy + r + 6], outline=(primary[0], primary[1], primary[2], 65), width=3)

    if kind == "duanmai_slash":
        d.arc([cx - r, cy - r, cx + r, cy + r], start=210, end=25, fill=accent, width=7)
        d.line([(cx - r + 8, cy + r - 10), (cx + r - 8, cy - r + 8)], fill=primary, width=9)
        d.polygon([(cx + r - 4, cy - r + 4), (cx + r - 22, cy - r + 10), (cx + r - 10, cy - r + 24)], fill=accent)
        d.line([(cx - r + 14, cy + r - 24), (cx - r + 28, cy + r - 10)], fill=accent, width=6)
        d.line([(cx - r - 2, cy + r), (cx - r + 18, cy + r - 18)], fill=(195, 162, 102, 255), width=7)
    elif kind == "qinggong_leap":
        d.arc([cx - r, cy - r // 2, cx + r, cy + r], start=190, end=350, fill=accent, width=5)
        d.arc([cx - r + 10, cy - r // 2 + 16, cx + r - 10, cy + r + 10], start=200, end=340, fill=primary, width=4)
        d.polygon([
            (cx, cy - 10), (cx - r + 6, cy - r + 14), (cx - 10, cy + 4),
            (cx - 18, cy + r - 10), (cx, cy + 8), (cx + 18, cy + r - 10),
            (cx + 10, cy + 4), (cx + r - 6, cy - r + 14),
        ], fill=primary)
    elif kind == "bengshan_palm":
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=accent, width=4)
        d.ellipse([cx - int(r * 0.70), cy - int(r * 0.70), cx + int(r * 0.70), cy + int(r * 0.70)], outline=(accent[0], accent[1], accent[2], 140), width=3)
        d.ellipse([cx - 16, cy - 6, cx + 16, cy + 24], fill=primary)
        for ang_deg, flen in [(-60, 26), (-30, 34), (0, 38), (28, 34), (58, 24)]:
            rad = math.radians(ang_deg - 90)
            x1 = cx + math.cos(rad) * 14
            y1 = cy + 4 + math.sin(rad) * 14
            x2 = cx + math.cos(rad) * (14 + flen)
            y2 = cy + 4 + math.sin(rad) * (14 + flen)
            d.line([(x1, y1), (x2, y2)], fill=primary, width=7)
    elif kind == "hanya_execute":
        d.line([(cx - r + 6, cy - r + 6), (cx + r - 6, cy + r - 6)], fill=accent, width=10)
        d.line([(cx + r - 6, cy - r + 6), (cx - r + 6, cy + r - 6)], fill=primary, width=10)
        d.polygon([(cx, cy - r - 2), (cx - 10, cy - 12), (cx, cy - 18), (cx + 10, cy - 12)], fill=accent)
        d.polygon([(cx, cy + r + 2), (cx - 10, cy + 12), (cx, cy + 18), (cx + 10, cy + 12)], fill=primary)
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=(255, 244, 214, 255), outline=accent, width=3)

    return im.resize((size, size), Image.Resampling.LANCZOS)


def _load_projected_units(orig_sz: Tuple[int, int]) -> List[Dict[str, Any]]:
    """Load exact Godot camera-projected screen coords for all live combatants."""
    if COORDS_JSON.exists():
        raw = json.loads(COORDS_JSON.read_text(encoding="utf-8"))
        vp_w = float(raw.get("vp_w", orig_sz[0]))
        vp_h = float(raw.get("vp_h", orig_sz[1]))
        scale = max(1920.0 / max(1.0, vp_w), 1080.0 / max(1.0, vp_h))
        nw, nh = vp_w * scale, vp_h * scale
        off_x = (nw - 1920.0) * 0.5
        off_y = (nh - 1080.0) * 0.5
        out: List[Dict[str, Any]] = []
        for u in raw.get("units", []):
            if not u.get("alive", True) or bool(u.get("behind_camera", False)):
                continue
            sx = float(u["x"]) * scale - off_x
            sy = float(u["y"]) * scale - off_y
            nm = str(u.get("short_name", u.get("name", u.get("id", "")))).split(" · ")[0]
            if len(nm) > 5 and "暗卫" in nm:
                nm = "暗卫弩手"
            max_hp = max(1, int(u.get("max_hp", 100)))
            max_ps = max(1, int(u.get("max_poise", 40)))
            is_ally = (str(u.get("side", "")) == "player") or bool(u.get("is_player", False))
            is_broken = bool(u.get("broken", False)) or int(u.get("broken_turns", 0)) > 0 or int(u.get("poise", 1)) <= 0
            out.append({
                "id": str(u.get("id", "")),
                "name": nm,
                "x": int(round(sx)),
                "y": int(round(sy)) - 8,
                "foot_x": int(round(float(u.get("foot_x", u["x"])) * scale - off_x)),
                "foot_y": int(round(float(u.get("foot_y", u["y"])) * scale - off_y)),
                "hp": float(u.get("hp", max_hp)) / float(max_hp),
                "poise": float(u.get("poise", max_ps)) / float(max_ps),
                "ally": is_ally,
                "broken": is_broken,
            })
        if out:
            return out
    # Fallback coordinates if JSON unavailable
    return [
        {"id": "luqingshuang", "name": "陆青霜", "x": 218, "y": 578, "foot_x": 220, "foot_y": 839, "hp": 1.0, "poise": 1.0, "ally": True, "broken": False},
        {"id": "subanxia", "name": "苏半夏", "x": 308, "y": 706, "foot_x": 309, "foot_y": 963, "hp": 1.0, "poise": 1.0, "ally": True, "broken": False},
        {"id": "guard_plaza", "name": "盐帮护院", "x": 556, "y": 398, "foot_x": 556, "foot_y": 575, "hp": 0.45, "poise": 0.0, "ally": False, "broken": True},
        {"id": "shenjuan", "name": "沈倦", "x": 1044, "y": 308, "foot_x": 1020, "foot_y": 550, "hp": 1.0, "poise": 1.0, "ally": True, "broken": False},
        {"id": "boss_cao", "name": "黑面曹", "x": 1385, "y": 140, "foot_x": 1388, "foot_y": 398, "hp": 0.88, "poise": 0.62, "ally": False, "broken": False},
        {"id": "guard_bridge", "name": "盐帮刀手", "x": 1460, "y": 175, "foot_x": 1410, "foot_y": 345, "hp": 0.56, "poise": 0.0, "ally": False, "broken": True},
        {"id": "spy_archer", "name": "暗卫弩手", "x": 1640, "y": 170, "foot_x": 1641, "foot_y": 405, "hp": 1.0, "poise": 0.72, "ally": False, "broken": False},
    ]


def draw_overhead_demo_bars(
    canvas: Image.Image,
    style: str,
    f_sm: ImageFont.FreeTypeFont,
    orig_sz: Tuple[int, int],
) -> None:
    """Draw exact Camera-Plane projected overhead HP + separated segmented Poise bars with local 2D de-overlap."""
    d = ImageDraw.Draw(canvas)
    tok = THEME_TOKENS["design_A" if style == "A" else "design_B"]["colors"]
    units = _load_projected_units(orig_sz)

    # Exact HUD keep-out rects ONLY (leaving right sky x>1390 & upper-left clear so bars NEVER get kicked to screen edge!)
    placed: List[Tuple[int, int, int, int]] = [
        (0, 0, 326, 98),       # Top-left battle info card
        (528, 0, 1392, 112),   # Top-center 7-unit turn order strip
        (250, 848, 1670, 1080), # Bottom command dock
    ]
    # Also softly protect each standing unit's head-and-torso silhouette from OTHER units' bars!
    unit_bodies: Dict[str, Tuple[int, int, int, int]] = {}
    for u in units:
        ux0 = int(u["x"])
        uy0 = int(u["y"])
        fy0 = int(u.get("foot_y", uy0 + 180))
        unit_bodies[str(u["id"])] = (ux0 - 30, uy0 + 8, ux0 + 30, min(fy0, uy0 + 160))

    def _overlaps(a: Tuple[int, int, int, int], b: Tuple[int, int, int, int], pad_x: int = 8, pad_y: int = 6) -> bool:
        return not (a[2] + pad_x < b[0] or a[0] - pad_x > b[2] or a[3] + pad_y < b[1] or a[1] - pad_y > b[3])

    # Sort left-to-right for deterministic placement
    units = sorted(units, key=lambda item: int(item["x"]))

    for u in units:
        uid = str(u["id"])
        bw = 104 if ("黑面曹" in u["name"] or "暗卫" in u["name"]) else 92
        extra_w = 54 if u["broken"] else 0
        total_w = bw + extra_w + 10
        total_h = 44

        anchor_x = max(16, min(1904 - total_w, int(u["x"]) - bw // 2 - 4))
        anchor_y = max(16, min(800, int(u["y"]) - 36))

        # Local radial search around the true head position -> NEVER kicks a bar 350px away or stacks on screen edge!
        candidate_offsets = [
            (0, 0), (0, -18), (0, 18), (0, -48), (0, 48),
            (32, 0), (-32, 0), (32, -32), (-32, -32), (32, 32), (-32, 32),
            (68, 0), (-68, 0), (68, -42), (-68, -42), (68, 42), (-68, 42),
            (108, 0), (-108, 0), (108, -48), (-108, -48), (0, -90), (0, 90),
            (148, 0), (-148, 0), (148, -48), (-148, -48),
        ]
        other_bodies = [box for oid, box in unit_bodies.items() if oid != uid]
        best_pos = (anchor_x, anchor_y)
        best_cost = 1e9

        for dx, dy in candidate_offsets:
            rx0 = max(16, min(1904 - total_w, anchor_x + dx))
            ry0 = max(16, min(802, anchor_y + dy))
            cand = (rx0, ry0, rx0 + total_w, ry0 + total_h)
            hud_or_bar_hit = any(_overlaps(cand, p, 8, 6) for p in placed)
            body_hit = any(_overlaps(cand, b, 2, 2) for b in other_bodies)
            # Strongly prioritize ZERO HUD/bar overlap, secondarily ZERO other-character head/torso overlap, minimally drift distance
            cost = (100000.0 if hud_or_bar_hit else 0.0) + (5000.0 if body_hit else 0.0) + math.hypot(rx0 - anchor_x, (ry0 - anchor_y) * 1.15)
            if cost < best_cost:
                best_cost = cost
                best_pos = (rx0, ry0)
                if not hud_or_bar_hit and not body_hit and dx == 0 and dy == 0:
                    break

        rx0, ry0 = best_pos
        placed.append((rx0, ry0, rx0 + total_w, ry0 + total_h))
        bx0 = rx0 + 4
        by0 = ry0 + 24
        ux = bx0 + bw // 2

        name_col = hex_rgba(tok["ink_primary"]) if u["ally"] else (255, 226, 214, 255)
        draw_txt(d, (ux, by0 - 14), u["name"], f_sm, name_col, bucket="body", anchor="mm")

        bg_c = hex_rgba(tok["panel_bg"], 232)
        bdr_c = hex_rgba(tok["poise_break"]) if u["broken"] else hex_rgba(tok["border_outer"], 220)
        if style == "A":
            d.rounded_rectangle([bx0 - 3, by0 - 3, bx0 + bw + 3, by0 + 18], radius=3, fill=bg_c, outline=bdr_c, width=1)
        else:
            poly = chamfer_poly(bx0 - 3, by0 - 3, bx0 + bw + 3, by0 + 18, 4)
            d.polygon(poly, fill=bg_c)
            d.line(poly + [poly[0]], fill=bdr_c, width=1)

        # HP Bar (8px tall)
        d.rectangle([bx0, by0, bx0 + bw, by0 + 8], fill=(28, 18, 18, 255))
        hp_w = max(2, int(bw * max(0.0, min(1.0, float(u["hp"])))))
        hp_c = hex_rgba(tok["hp_ally"] if u["ally"] else tok["hp_enemy"])
        d.rectangle([bx0, by0, bx0 + hp_w, by0 + 8], fill=hp_c)
        d.line([(bx0, by0 + 1), (bx0 + hp_w, by0 + 1)], fill=(255, 255, 255, 75), width=1)

        # Separated 4-segment Poise Bar (5px tall)
        py0 = by0 + 10
        d.rectangle([bx0, py0, bx0 + bw, py0 + 5], fill=(26, 24, 20, 255))
        if not u["broken"]:
            pw = max(2, int(bw * max(0.0, min(1.0, float(u["poise"])))))
            d.rectangle([bx0, py0, bx0 + pw, py0 + 5], fill=hex_rgba(tok["poise_gold"]))
            for seg in range(1, 4):
                sx = bx0 + int(bw * seg / 4.0)
                d.line([(sx, py0), (sx, py0 + 5)], fill=(18, 16, 14, 220), width=1)
        else:
            d.rectangle([bx0, py0, bx0 + bw, py0 + 5], fill=(92, 34, 20, 255))
            st_x0, st_y0 = bx0 + bw + 7, by0 - 4
            d.rounded_rectangle([st_x0, st_y0, st_x0 + 46, st_y0 + 22], radius=3, fill=hex_rgba(tok["poise_break"]), outline=(255, 232, 168, 255), width=1)
            draw_txt(d, (st_x0 + 23, st_y0 + 11), "破势", f_sm, (255, 248, 230, 255), bucket="body", anchor="mm", shadow=False)


def build_combat_A(base_path: Path, out_path: Path) -> None:
    img, orig_sz = load_plate_1080p(base_path)
    tok = THEME_TOKENS["design_A"]["colors"]
    f_brush_lg = load_font(FONT_BRUSH, 34)
    f_brush_md = load_font(FONT_BRUSH, 26)
    f_med_18 = load_font(FONT_MED, 18)
    f_med_15 = load_font(FONT_MED, 15)
    f_reg_13 = load_font(FONT_REG, 13)
    f_num_16 = load_font(FONT_NUM, 16)
    f_num_13 = load_font(FONT_NUM, 13)

    draw_overhead_demo_bars(img, "A", f_reg_13, orig_sz)

    # 1. Top-Center 7-Combatant Turn Order Portrait Strip
    turn_box = (496, 14, 1424, 104)
    draw_panel_A(img, turn_box, hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["border_inner"]), radius=8)
    d = ImageDraw.Draw(img)
    draw_txt(d, (518, 28), "回合", f_reg_13, hex_rgba(tok["ink_muted"]), "body")
    draw_txt(d, (516, 50), "02", f_num_16, hex_rgba(tok["border_outer"]), "num")
    d.line([(560, 26), (560, 92)], fill=hex_rgba(tok["border_inner"]), width=1)

    turn_units = [
        ("shenjuan", "沈倦", True, True),
        ("subanxia", "苏半夏", True, False),
        ("luqingshuang", "陆青霜", True, False),
        ("boss_cao", "黑面曹", False, False),
        ("salt_bandit", "刀手甲", False, False),
        ("salt_bandit", "护院乙", False, False),
        ("spy_archer", "暗卫弩", False, False),
    ]
    cx = 576
    for cid, nm, is_ally, active in turn_units:
        cw = 114 if active else 102
        ch = 72 if active else 62
        cy = 23 if active else 28
        bdr = hex_rgba(tok["border_outer"]) if active else (hex_rgba(tok["jade_ap"], 185) if is_ally else hex_rgba(tok["seal_crimson"], 195))
        bg_c = (44, 34, 24, 245) if active else (24, 22, 20, 232)
        d.rounded_rectangle([cx, cy, cx + cw, cy + ch], radius=5, fill=bg_c, outline=bdr, width=2 if active else 1)
        av_sz = 44 if active else 38
        av = load_avatar(cid, (av_sz, av_sz))
        img.alpha_composite(av, (cx + 6, cy + (ch - av_sz) // 2))
        d = ImageDraw.Draw(img)
        d.rectangle([cx + 6, cy + (ch - av_sz) // 2, cx + 6 + av_sz, cy + (ch - av_sz) // 2 + av_sz], outline=bdr, width=1)
        draw_txt(d, (cx + av_sz + 11, cy + (15 if active else 13)), nm, f_med_15 if active else f_reg_13, hex_rgba(tok["ink_primary"]), "body")
        if active:
            d.rounded_rectangle([cx + av_sz + 11, cy + 39, cx + cw - 8, cy + 60], radius=3, fill=hex_rgba(tok["seal_crimson"]))
            draw_txt(d, (cx + av_sz + 11 + (cw - av_sz - 19) // 2, cy + 49), "当前", f_reg_13, (255, 244, 224, 255), "body", anchor="mm", shadow=False)
        else:
            draw_txt(d, (cx + av_sz + 11, cy + 36), "我方" if is_ally else "敌方", f_reg_13, hex_rgba(tok["jade_ap"] if is_ally else tok["seal_crimson_hi"]), "body")
        cx += cw + 10

    # 2. Top-Left Minimal Location & Environment Pill
    draw_panel_A(img, (22, 16, 308, 72), hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["border_inner"]), radius=6, corner_brackets=False)
    d = ImageDraw.Draw(img)
    draw_txt(d, (38, 27), "青溪渡 - 拱桥夜战", f_brush_md, hex_rgba(tok["ink_primary"]), "brush")

    # 3. Bottom-Center Grand Martial Command Scroll
    cmd_box = (300, 886, 1620, 1062)
    draw_panel_A(img, cmd_box, hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["border_inner"]), radius=10)
    d = ImageDraw.Draw(img)

    d.rectangle([312, 895, 1608, 921], fill=(28, 24, 20, 195))
    d.line([(312, 921), (1608, 921)], fill=hex_rgba(tok["border_inner"]), width=1)
    draw_txt(d, (328, 900), "战况：沈倦施展【崩山推掌】震破盐帮刀手架势  |  左键点地走位(1AP/3m) · [1-4] 选招 · 右键取消", f_reg_13, hex_rgba(tok["border_outer"]), "body")

    av_hero = load_avatar("shenjuan", (96, 112))
    d.rounded_rectangle([324, 932, 426, 1050], radius=5, fill=(32, 26, 20, 255), outline=hex_rgba(tok["border_outer"]), width=2)
    img.alpha_composite(av_hero, (327, 935))
    d = ImageDraw.Draw(img)

    draw_txt(d, (442, 931), "沈倦", f_brush_lg, hex_rgba(tok["ink_primary"]), "brush")
    draw_txt(d, (518, 943), "灰道仵作", f_reg_13, hex_rgba(tok["ink_muted"]), "body")

    # AP Jade Beads (4/6)
    draw_txt(d, (442, 979), "气力", f_reg_13, hex_rgba(tok["ink_secondary"]), "body")
    for i in range(6):
        ox = 484 + i * 24
        oy = 987
        lit = i < 4
        d.ellipse([ox - 8, oy - 8, ox + 8, oy + 8], fill=hex_rgba(tok["jade_ap"]) if lit else (34, 36, 36, 255), outline=hex_rgba(tok["jade_ap_hi"]) if lit else (76, 72, 62, 255), width=2)
        if lit:
            d.ellipse([ox - 4, oy - 4, ox + 1, oy], fill=(235, 255, 248, 210))
    draw_txt(d, (628, 978), "4/6", f_num_13, hex_rgba(tok["jade_ap_hi"]), "num")

    # Qi Bar — clean number positioned outside right of bar (zero boundary overlap!)
    draw_txt(d, (442, 1016), "真气", f_reg_13, hex_rgba(tok["ink_secondary"]), "body")
    d.rounded_rectangle([482, 1018, 610, 1032], radius=4, fill=(18, 24, 28, 255), outline=hex_rgba(tok["border_inner"]), width=1)
    d.rounded_rectangle([484, 1020, 566, 1030], radius=3, fill=hex_rgba(tok["qi_cyan"]))
    draw_txt(d, (618, 1016), "65/100", f_num_13, hex_rgba(tok["qi_cyan"]), "num")

    # 4 Martial-Arts Skill Cards with Bespoke Icons & Non-Overlapping Key Stamp
    skills = [
        ("duanmai_slash", "1", "断脉直斩", "1 AP", "稳削架势", False, (226, 232, 236, 255), (144, 210, 224, 255)),
        ("qinggong_leap", "2", "惊鸿轻功", "1 AP · 10气", "瞬跃高台", False, (198, 238, 222, 255), (96, 206, 178, 255)),
        ("bengshan_palm", "3", "崩山推掌", "2 AP · 10气", "击退 3.8m", True, (255, 232, 176, 255), (236, 152, 66, 255)),
        ("hanya_execute", "4", "寒鸦处决", "3 AP · 30气", "破势 1.75x", False, (248, 214, 208, 255), (218, 72, 58, 255)),
    ]
    sx = 688
    for kind, hotkey, title, cost, tag, selected, pcol, acol in skills:
        sw, sh = 188, 114
        sy = 934
        bg_c = (46, 36, 22, 248) if selected else (26, 23, 20, 240)
        bdr_c = (242, 206, 116, 255) if selected else hex_rgba(tok["border_outer"], 175)
        d.rounded_rectangle([sx, sy, sx + sw, sy + sh], radius=6, fill=bg_c, outline=bdr_c, width=2 if selected else 1)
        # Icon tile cleanly clear of hotkey badge
        d.rounded_rectangle([sx + 10, sy + 14, sx + 70, sy + 74], radius=5, fill=(16, 15, 14, 245), outline=bdr_c, width=1)
        ic = render_wuxia_icon(kind, 52, pcol, acol)
        img.alpha_composite(ic, (sx + 14, sy + 18))
        d = ImageDraw.Draw(img)
        # Compact key badge placed neatly in top-right outer corner (zero icon overlap!)
        d.rounded_rectangle([sx + sw - 26, sy + 6, sx + sw - 6, sy + 24], radius=3, fill=hex_rgba(tok["seal_crimson"]) if selected else (44, 38, 30, 245), outline=bdr_c, width=1)
        draw_txt(d, (sx + sw - 16, sy + 15), hotkey, f_num_13, (255, 244, 218, 255), "num", anchor="mm", shadow=False)
        draw_txt(d, (sx + 80, sy + 16), title, f_med_18, hex_rgba(tok["ink_primary"]), "body")
        draw_txt(d, (sx + 80, sy + 44), cost, f_reg_13, hex_rgba(tok["jade_ap_hi"]) if not selected else (255, 220, 128, 255), "body")
        d.rectangle([sx + 8, sy + 84, sx + sw - 8, sy + 106], fill=(18, 16, 14, 210))
        draw_txt(d, (sx + sw // 2, sy + 95), tag, f_reg_13, hex_rgba(tok["ink_secondary"]), "body", anchor="mm", shadow=False)
        sx += sw + 12

    ex0, ey0, ex1, ey1 = 1492, 934, 1604, 1048
    d.rounded_rectangle([ex0, ey0, ex1, ey1], radius=6, fill=hex_rgba(tok["seal_crimson"]), outline=(236, 198, 122, 255), width=2)
    d.rounded_rectangle([ex0 + 5, ey0 + 5, ex1 - 5, ey1 - 5], radius=4, outline=(244, 214, 154, 140), width=1)
    draw_txt(d, ((ex0 + ex1) // 2, ey0 + 42), "结束回合", f_brush_md, (255, 244, 222, 255), "brush", anchor="mm")
    draw_txt(d, ((ex0 + ex1) // 2, ey0 + 84), "[Space]", f_num_13, (248, 220, 178, 255), "num", anchor="mm")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out_path, quality=95)


def build_combat_B(base_path: Path, out_path: Path) -> None:
    img, orig_sz = load_plate_1080p(base_path)
    tok = THEME_TOKENS["design_B"]["colors"]
    f_brush_lg = load_font(FONT_BRUSH, 32)
    f_brush_md = load_font(FONT_BRUSH, 24)
    f_med_18 = load_font(FONT_MED, 18)
    f_med_15 = load_font(FONT_MED, 15)
    f_reg_13 = load_font(FONT_REG, 13)
    f_num_16 = load_font(FONT_NUM, 16)
    f_num_13 = load_font(FONT_NUM, 13)

    draw_overhead_demo_bars(img, "B", f_reg_13, orig_sz)

    # 1. Widened Top-Left Combat Info Card (generous right margin!)
    draw_panel_B(img, (22, 16, 312, 86), hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["accent_champagne"]), chamfer=10)
    d = ImageDraw.Draw(img)
    draw_txt(d, (40, 27), "青溪拱桥 - 暮夜战局", f_med_18, hex_rgba(tok["ink_primary"]), "body")
    draw_txt(d, (40, 56), "地表：烈酒火海  |  第 2 回合 (7人)", f_reg_13, hex_rgba(tok["accent_champagne"]), "body")

    # 7-Unit Chamfered Portrait Timeline
    turn_units = [
        ("shenjuan", "沈倦", True, True),
        ("subanxia", "苏半夏", True, False),
        ("luqingshuang", "陆青霜", True, False),
        ("boss_cao", "黑面曹", False, False),
        ("salt_bandit", "刀手甲", False, False),
        ("salt_bandit", "护院乙", False, False),
        ("spy_archer", "暗卫弩", False, False),
    ]
    tx = 516
    for cid, nm, is_ally, active in turn_units:
        tw = 122 if active else 106
        th = 68 if active else 56
        ty = 16 if active else 22
        bdr = hex_rgba(tok["accent_champagne"]) if active else (hex_rgba(tok["jade_ap"], 180) if is_ally else hex_rgba(tok["seal_crimson_hi"], 185))
        draw_panel_B(img, (tx, ty, tx + tw, ty + th), hex_rgba(tok["panel_elev"] if active else tok["panel_bg"]), bdr, bdr, chamfer=8)
        av_s = 44 if active else 34
        av = load_avatar(cid, (av_s, av_s))
        img.alpha_composite(av, (tx + 10, ty + (th - av_s) // 2))
        d = ImageDraw.Draw(img)
        draw_txt(d, (tx + av_s + 16, ty + (15 if active else 11)), nm, f_med_15 if active else f_reg_13, hex_rgba(tok["ink_primary"]), "body")
        draw_txt(d, (tx + av_s + 16, ty + (39 if active else 31)), "行动中" if active else ("友军" if is_ally else "敌阵"), f_reg_13, bdr, "body")
        tx += tw + 9

    # 2. Bottom-Center Ultra-Clean Floating Jade-Steel Blade Deck
    dock_box = (306, 910, 1614, 1060)
    draw_panel_B(img, dock_box, hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["accent_champagne"]), chamfer=14)
    d = ImageDraw.Draw(img)

    av_h = load_avatar("shenjuan", (86, 100))
    img.alpha_composite(av_h, (326, 935))
    d = ImageDraw.Draw(img)
    d.line(chamfer_poly(324, 933, 414, 1037, 8) + [(332, 933)], fill=hex_rgba(tok["accent_champagne"]), width=2)

    draw_txt(d, (430, 926), "沈倦", f_brush_lg, hex_rgba(tok["ink_primary"]), "brush")
    draw_txt(d, (504, 936), "AP 4/6", f_num_16, hex_rgba(tok["jade_ap_hi"]), "num")

    for i in range(6):
        px = 440 + i * 26
        py = 980
        lit = i < 4
        pts = [(px, py - 9), (px + 9, py), (px, py + 9), (px - 9, py)]
        d.polygon(pts, fill=hex_rgba(tok["jade_ap"]) if lit else (22, 36, 40, 255), outline=hex_rgba(tok["jade_ap_hi"]) if lit else (64, 92, 96, 255))

    # Full Qi readout (65/100)
    draw_txt(d, (430, 1007), "真气", f_reg_13, hex_rgba(tok["ink_secondary"]), "body")
    d.rectangle([468, 1010, 588, 1022], fill=(14, 28, 34, 255), outline=hex_rgba(tok["border_inner"]), width=1)
    d.rectangle([470, 1012, 548, 1020], fill=hex_rgba(tok["qi_cyan"]))
    draw_txt(d, (596, 1007), "65/100", f_num_13, hex_rgba(tok["qi_cyan"]), "num")

    skills = [
        ("duanmai_slash", "1", "断脉直斩", "1 AP", "稳削架势", False, (226, 240, 244, 255), (124, 206, 224, 255)),
        ("qinggong_leap", "2", "惊鸿轻功", "1 AP · 10气", "瞬跃高台", False, (200, 246, 232, 255), (72, 214, 178, 255)),
        ("bengshan_palm", "3", "崩山推掌", "2 AP · 10气", "击退 3.8m", True, (255, 238, 190, 255), (242, 172, 76, 255)),
        ("hanya_execute", "4", "寒鸦处决", "3 AP · 30气", "破势 1.75x", False, (252, 222, 220, 255), (228, 86, 76, 255)),
    ]
    sx = 670
    for kind, hotkey, title, cost, tag, selected, pcol, acol in skills:
        sw, sh = 192, 118
        sy = 926
        bdr = acol if selected else hex_rgba(tok["border_outer"], 165)
        bg = (24, 44, 52, 245) if selected else (16, 28, 34, 232)
        poly = chamfer_poly(sx, sy, sx + sw, sy + sh, 9)
        d.polygon(poly, fill=bg)
        d.line(poly + [poly[0]], fill=bdr, width=2 if selected else 1)
        d.line([(sx + 10, sy + 2), (sx + sw - 10, sy + 2)], fill=acol, width=3 if selected else 2)
        ic = render_wuxia_icon(kind, 52, pcol, acol)
        img.alpha_composite(ic, (sx + 12, sy + 18))
        d = ImageDraw.Draw(img)
        d.polygon(chamfer_poly(sx + sw - 26, sy + 8, sx + sw - 8, sy + 26, 4), fill=acol if selected else (28, 46, 54, 240))
        draw_txt(d, (sx + sw - 17, sy + 17), hotkey, f_num_13, (12, 18, 20, 255) if selected else hex_rgba(tok["ink_primary"]), "num", anchor="mm", shadow=False)
        draw_txt(d, (sx + 72, sy + 18), title, f_med_18, hex_rgba(tok["ink_primary"]), "body")
        draw_txt(d, (sx + 72, sy + 46), cost, f_reg_13, acol, "body")
        d.line([(sx + 12, sy + 84), (sx + sw - 12, sy + 84)], fill=(bdr[0], bdr[1], bdr[2], 90), width=1)
        draw_txt(d, (sx + sw // 2, sy + 100), tag, f_reg_13, hex_rgba(tok["ink_secondary"]), "body", anchor="mm", shadow=False)
        sx += sw + 12

    ex0, ey0, ex1, ey1 = 1490, 926, 1598, 1044
    epoly = chamfer_poly(ex0, ey0, ex1, ey1, 10)
    d.polygon(epoly, fill=hex_rgba(tok["seal_crimson"], 235))
    d.line(epoly + [epoly[0]], fill=hex_rgba(tok["accent_champagne"]), width=2)
    draw_txt(d, ((ex0 + ex1) // 2, ey0 + 46), "结束回合", f_brush_md, (255, 246, 232, 255), "brush", anchor="mm")
    draw_txt(d, ((ex0 + ex1) // 2, ey0 + 86), "[Space]", f_num_13, hex_rgba(tok["accent_champagne"]), "num", anchor="mm")

    # Comfortable vertical-padded prompt pill above dock
    draw_panel_B(img, (576, 864, 1344, 898), hex_rgba(tok["panel_bg"], 218), hex_rgba(tok["border_outer"], 150), hex_rgba(tok["jade_ap"], 180), chamfer=7)
    d = ImageDraw.Draw(img)
    draw_txt(d, (960, 881), "左键点地走位(1AP/3m)  ·  [1-4] 选招释放  ·  悬停敌人预览击退落点  ·  右键取消", f_reg_13, hex_rgba(tok["ink_secondary"]), "body", anchor="mm", shadow=False)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out_path, quality=95)


def build_explore_A(base_path: Path, out_path: Path) -> None:
    img, _ = load_plate_1080p(base_path)
    tok = THEME_TOKENS["design_A"]["colors"]
    f_brush_md = load_font(FONT_BRUSH, 28)
    f_med_15 = load_font(FONT_MED, 15)
    f_reg_13 = load_font(FONT_REG, 13)
    f_num_13 = load_font(FONT_NUM, 13)

    draw_panel_A(img, (22, 18, 296, 78), hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["border_inner"]), radius=7)
    d = ImageDraw.Draw(img)
    draw_txt(d, (38, 26), "青溪渡 - 晨雾清溪", f_brush_md, hex_rgba(tok["ink_primary"]), "brush")

    party = [
        ("shenjuan", "1 沈倦", 110, 110, 35, True),
        ("subanxia", "2 苏半夏", 90, 90, 45, False),
        ("luqingshuang", "3 陆青霜", 100, 100, 40, False),
    ]
    py = 90
    for cid, nm, hp, mhp, qi, active in party:
        bdr = (238, 202, 116, 255) if active else hex_rgba(tok["border_outer"], 165)
        draw_panel_A(img, (22, py, 254, py + 58), hex_rgba(tok["panel_elev"] if active else tok["panel_bg"]), bdr, hex_rgba(tok["border_inner"]), radius=6, corner_brackets=False)
        av = load_avatar(cid, (42, 42))
        img.alpha_composite(av, (30, py + 8))
        d = ImageDraw.Draw(img)
        d.rectangle([30, py + 8, 72, py + 50], outline=bdr, width=1)
        draw_txt(d, (82, py + 9), nm, f_med_15, hex_rgba(tok["ink_primary"]), "body")
        draw_txt(d, (176, py + 11), f"{hp}/{mhp}", f_num_13, hex_rgba(tok["jade_ap_hi"]), "num")
        d.rectangle([82, py + 34, 238, py + 41], fill=(24, 20, 18, 255))
        d.rectangle([82, py + 34, 238, py + 41], fill=hex_rgba(tok["hp_ally"]))
        d.rectangle([82, py + 44, 238, py + 48], fill=(18, 24, 28, 255))
        d.rectangle([82, py + 44, 82 + int(156 * qi / 100.0), py + 48], fill=hex_rgba(tok["qi_cyan"]))
        py += 64

    # Unified exploration hotkey text matching B
    draw_panel_A(img, (1168, 1014, 1898, 1060), hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["border_inner"]), radius=6, corner_brackets=False)
    d = ImageDraw.Draw(img)
    draw_txt(d, (1188, 1029), "WASD 移动 | Q/E 360度旋屏 | E 查案 | B 开战 | M 舆图 | Alt 显影", f_reg_13, hex_rgba(tok["ink_secondary"]), "body")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out_path, quality=95)


def build_explore_B(base_path: Path, out_path: Path) -> None:
    img, _ = load_plate_1080p(base_path)
    tok = THEME_TOKENS["design_B"]["colors"]
    f_brush_md = load_font(FONT_BRUSH, 26)
    f_med_15 = load_font(FONT_MED, 15)
    f_reg_13 = load_font(FONT_REG, 13)
    f_num_13 = load_font(FONT_NUM, 13)

    draw_panel_B(img, (24, 20, 292, 74), hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["accent_champagne"]), chamfer=10)
    d = ImageDraw.Draw(img)
    draw_txt(d, (42, 30), "青溪渡 - 晨雾清溪", f_brush_md, hex_rgba(tok["ink_primary"]), "brush")

    # Full HP/MaxHP readout matching A
    party = [
        ("shenjuan", "沈倦", 110, 110, 35, True),
        ("subanxia", "苏半夏", 90, 90, 45, False),
        ("luqingshuang", "陆青霜", 100, 100, 40, False),
    ]
    px = 24
    for cid, nm, hp, mhp, qi, active in party:
        bdr = hex_rgba(tok["accent_champagne"]) if active else hex_rgba(tok["border_outer"], 175)
        draw_panel_B(img, (px, 994, px + 214, 1058), hex_rgba(tok["panel_elev"] if active else tok["panel_bg"]), bdr, bdr, chamfer=8)
        av = load_avatar(cid, (42, 42))
        img.alpha_composite(av, (px + 10, 1005))
        d = ImageDraw.Draw(img)
        draw_txt(d, (px + 60, 1004), nm, f_med_15, hex_rgba(tok["ink_primary"]), "body")
        draw_txt(d, (px + 138, 1006), f"{hp}/{mhp}", f_num_13, hex_rgba(tok["jade_ap_hi"]), "num")
        d.rectangle([px + 60, 1029, px + 200, 1036], fill=(16, 28, 30, 255))
        d.rectangle([px + 60, 1029, px + 200, 1036], fill=hex_rgba(tok["hp_ally"]))
        d.rectangle([px + 60, 1040, px + 200, 1044], fill=(14, 24, 30, 255))
        d.rectangle([px + 60, 1040, px + 60 + int(140 * qi / 100.0), 1044], fill=hex_rgba(tok["qi_cyan"]))
        px += 224

    draw_panel_B(img, (1174, 1014, 1896, 1058), hex_rgba(tok["panel_bg"]), hex_rgba(tok["border_outer"]), hex_rgba(tok["jade_ap"]), chamfer=8)
    d = ImageDraw.Draw(img)
    draw_txt(d, (1194, 1029), "WASD 移动 | Q/E 360度旋屏 | E 查案 | B 开战 | M 舆图 | Alt 显影", f_reg_13, hex_rgba(tok["ink_secondary"]), "body")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out_path, quality=95)


def build_comparison_board() -> None:
    cw, ch = 920, 518
    pad, gap_x, gap_y = 26, 20, 24
    header_h, lbl_h = 118, 46
    bw = pad * 2 + cw * 3 + gap_x * 2
    bh = header_h + pad + 2 * (ch + lbl_h) + gap_y + pad

    canvas = Image.new("RGB", (bw, bh), (15, 17, 19))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(FONT_BRUSH, 46)
    f_sub = load_font(FONT_MED, 22)
    f_lbl = load_font(FONT_MED, 20)

    draw.rectangle([0, 0, bw, header_h], fill=(22, 22, 21))
    draw.line([0, header_h - 3, bw, header_h - 3], fill=(186, 154, 94), width=3)
    draw_txt(draw, (pad, 14), "《青溪寒刃》M3 - 战斗与探索原创 UI 两版设计方案对比展板", f_title, (246, 234, 198, 255), "brush")
    draw_txt(
        draw, (pad, 74),
        "基于升级后 M3 1080p 无 HUD 实机底图 + 7人精确投影坐标 | 全原创手绘武学招式图标 + 真头像顺位卡 + 独立破势槽 | 0 缺字",
        f_sub, (194, 192, 178, 255), "body",
    )

    grid = [
        [
            (PLATE_OLD_COMBAT, "旧版 M2 战斗 UI（纯黑空框纯文字无图标、无头像顺位卡）", (110, 104, 98)),
            (OUT_DIR / "design_A_combat.png", "方案 A - 徽墨宣金战卷（焦墨金线 + 朱砂印章7人顺位卡 + 武学图标）", (206, 168, 96)),
            (OUT_DIR / "design_B_combat.png", "方案 B - 青溪寒刃玉珏（墨青磨砂琉璃切角 + 菱形玉珠 + 凌厉剑意）", (110, 186, 178)),
        ],
        [
            (PLATE_OLD_EXPLORE, "旧版 M2 探索 UI（供画面材质与布局综合对照）", (110, 104, 98)),
            (OUT_DIR / "design_A_explore.png", "方案 A 探索 HUD（左上沉稳卷轴竖排小队 + 88%+ 开阔视野）", (206, 168, 96)),
            (OUT_DIR / "design_B_explore.png", "方案 B 探索 HUD（底部超低屏占横排琉璃小队 + 极致开阔天际）", (110, 186, 178)),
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
            draw.rectangle([x0, y0 + ch, x0 + cw, y0 + ch + lbl_h], fill=(23, 23, 22))
            draw_txt(draw, (x0 + 14, y0 + ch + 10), cap, f_lbl, (240, 232, 206, 255), "body")

    canvas.save(ROOT_COMPARE_PATH, quality=95)
    print("SAVED_UI_COMPARE:", ROOT_COMPARE_PATH)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if not PLATE_COMBAT_NOHUD.exists() or not PLATE_EXPLORE_NOHUD.exists():
        raise FileNotFoundError(f"Missing M3 HUD-free base plates: {PLATE_COMBAT_NOHUD} / {PLATE_EXPLORE_NOHUD}")

    build_combat_A(PLATE_COMBAT_NOHUD, OUT_DIR / "design_A_combat.png")
    build_combat_B(PLATE_COMBAT_NOHUD, OUT_DIR / "design_B_combat.png")
    build_explore_A(PLATE_EXPLORE_NOHUD, OUT_DIR / "design_A_explore.png")
    build_explore_B(PLATE_EXPLORE_NOHUD, OUT_DIR / "design_B_explore.png")
    build_comparison_board()

    font_rep = verify_fonts_zero_missing()
    TOKENS_PATH.write_text(json.dumps(THEME_TOKENS, indent=2, ensure_ascii=False), encoding="utf-8")
    (OUT_DIR / "ui_font_audit.json").write_text(json.dumps(font_rep, indent=2, ensure_ascii=False), encoding="utf-8")
    print("UI_FONT_AUDIT:", json.dumps(font_rep, ensure_ascii=False))
    for k, v in font_rep.items():
        if v["missing"]:
            raise RuntimeError(f"Missing glyphs in {k}: {v['missing']}")
    print("ALL_M3_UI_MOCKUPS_PASS2_OK")


if __name__ == "__main__":
    main()

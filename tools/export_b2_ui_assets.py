#!/usr/bin/env python3
"""Export all crisp 2x supersampled B2 ('玄铁冰裂玉匣') runtime UI icon PNGs & diamond AP orb assets
directly into `godot_project/assets/ui/b2_icons/` so Godot renders the exact B2 forged-iron & celadon HUD!
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Tuple

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "godot_project" / "assets" / "ui" / "b2_icons"


def render_skill_icon(kind: str, size: int, primary: Tuple[int, int, int, int], accent: Tuple[int, int, int, int]) -> Image.Image:
    ss = size * 2
    im = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = ss // 2, ss // 2
    r = int(ss * 0.38)
    d.ellipse([cx - r - 5, cy - r - 5, cx + r + 5, cy + r + 5], fill=(8, 16, 20, 150), outline=(primary[0], primary[1], primary[2], 95), width=3)

    if kind == "duanmai_slash":
        d.arc([cx - r, cy - r, cx + r, cy + r], start=210, end=25, fill=accent, width=8)
        d.line([(cx - r + 8, cy + r - 10), (cx + r - 6, cy - r + 6)], fill=primary, width=10)
        d.polygon([(cx + r - 3, cy - r + 3), (cx + r - 24, cy - r + 10), (cx + r - 10, cy - r + 24)], fill=accent)
        d.line([(cx - r + 14, cy + r - 24), (cx - r + 28, cy + r - 10)], fill=(214, 182, 118, 255), width=6)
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
    elif kind in ("throw_wine", "tactical_wine_flask"):
        d.ellipse([cx - 22, cy - 4, cx + 22, cy + 34], fill=primary, outline=accent, width=4)
        d.ellipse([cx - 13, cy - 26, cx + 13, cy + 2], fill=primary, outline=accent, width=4)
        d.rectangle([cx - 7, cy - 34, cx + 7, cy - 22], fill=(214, 174, 108, 255))
        d.arc([cx - 6, cy - 38, cx + 36, cy - 2], start=210, end=350, fill=accent, width=6)
    elif kind == "ice_needle":
        for off in (-14, 0, 14):
            d.line([(cx - 24 + off * 0.4, cy + 24 + off * 0.5), (cx + 26 + off * 0.4, cy - 26 + off * 0.5)], fill=primary, width=6 if off == 0 else 4)
        d.polygon([(cx + 30, cy - 30), (cx + 10, cy - 22), (cx + 22, cy - 10)], fill=accent)
        d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], outline=accent, width=3)
    elif kind == "poison_mist":
        for bx, by, br in [(cx - 16, cy + 8, 18), (cx + 16, cy + 10, 16), (cx, cy - 8, 22)]:
            d.ellipse([bx - br, by - br, bx + br, by + br], fill=(primary[0], primary[1], primary[2], 210), outline=accent, width=3)
        d.ellipse([cx - 8, cy - 12, cx + 8, cy + 4], fill=(20, 44, 24, 230))
    elif kind in ("silver_needle_ap", "tactical_heal_salve"):
        d.rounded_rectangle([cx - 18, cy - 10, cx + 18, cy + 30], radius=10, fill=primary, outline=accent, width=4)
        d.rectangle([cx - 9, cy - 26, cx + 9, cy - 8], fill=accent)
        d.line([(cx, cy - 2), (cx, cy + 20)], fill=(10, 26, 22, 255), width=6)
        d.line([(cx - 11, cy + 9), (cx + 11, cy + 9)], fill=(10, 26, 22, 255), width=6)
    elif kind == "wind_thrust":
        for dy in (-14, 0, 14):
            d.line([(cx - 32, cy + dy + 8), (cx + 28, cy + dy - 10)], fill=primary if dy == 0 else accent, width=7 if dy == 0 else 4)
        d.polygon([(cx + 34, cy - 12), (cx + 14, cy - 16), (cx + 18, cy - 2)], fill=primary)
    elif kind == "yang_flame_sword":
        d.polygon([(cx, cy - r - 4), (cx + 24, cy + 6), (cx + 10, cy + r), (cx, cy + 16), (cx - 10, cy + r), (cx - 24, cy + 6)], fill=accent)
        d.line([(cx - 22, cy + 28), (cx + 22, cy - 26)], fill=primary, width=9)
    elif kind == "willow_gust":
        d.arc([cx - r, cy - r, cx + r, cy + r], start=170, end=30, fill=primary, width=7)
        d.arc([cx - r + 14, cy - r + 14, cx + r - 14, cy + r - 14], start=190, end=50, fill=accent, width=6)
        d.polygon([(cx + r - 4, cy - 4), (cx + r - 20, cy - 14), (cx + r - 16, cy + 8)], fill=primary)
    elif kind in ("counter_stance", "parry_wait"):
        d.polygon([(cx, cy - r + 2), (cx + r - 8, cy - 8), (cx + r - 14, cy + 18), (cx, cy + r - 2), (cx - r + 14, cy + 18), (cx - r + 8, cy - 8)], fill=(18, 36, 42, 235), outline=primary, width=6)
        d.line([(cx - 16, cy + 14), (cx + 18, cy - 16)], fill=accent, width=7)
    elif kind == "tactical_guard_qi":
        d.arc([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], start=25, end=205, fill=primary, width=8)
        d.arc([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], start=205, end=385, fill=accent, width=8)
        d.ellipse([cx - 11, cy - 11, cx + 11, cy + 11], fill=primary, outline=(255, 250, 232, 255), width=3)
    elif kind == "fan_dart":
        # Open folding iron fan ribs + flying hidden darts
        d.pieslice([cx - r + 2, cy - r + 14, cx + r - 2, cy + r + 14], start=210, end=330, fill=(32, 46, 52, 235), outline=primary, width=5)
        for ang_deg in (-52, -26, 0, 26, 52):
            rad = math.radians(ang_deg - 90)
            d.line([(cx, cy + 18), (cx + math.cos(rad) * (r - 2), cy + 18 + math.sin(rad) * (r - 2))], fill=accent, width=4)
        for dx, dy in [(-20, -24), (0, -32), (20, -24)]:
            d.polygon([(cx + dx, cy + dy - 10), (cx + dx + 6, cy + dy + 4), (cx + dx - 6, cy + dy + 4)], fill=primary)
    elif kind == "caltrop_snare":
        # Three spiked poison caltrops over toxic ground ring
        d.ellipse([cx - r + 4, cy - 6, cx + r - 4, cy + r - 2], fill=(28, 72, 42, 165), outline=accent, width=4)
        for px, py, sc in [(cx - 18, cy + 8, 13), (cx + 18, cy + 10, 13), (cx, cy - 10, 15)]:
            d.polygon([(px, py - sc), (px + sc, py + sc - 3), (px - sc, py + sc - 3)], fill=primary, outline=(18, 40, 24, 255))
            d.line([(px, py - sc - 4), (px, py + 4)], fill=accent, width=3)
    elif kind == "smoke_vanish":
        # Restrained B2 Jiangnan ink-mist & double-exposure bamboo-hat stealth vanish (zero Pac-Man / zero cartoon star)
        # 1) Soft layered ink-mist plume billowing from bottom-left toward upper-right
        mist = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
        dm = ImageDraw.Draw(mist)
        for bx, by, rx, ry, al in [
            (cx - 20, cy + 20, 26, 16, 130),
            (cx + 12, cy + 22, 24, 15, 115),
            (cx - 2, cy + 12, 30, 18, 125),
            (cx - 22, cy + 2, 20, 14, 95),
            (cx + 20, cy + 4, 20, 14, 90),
            (cx + 4, cy - 8, 22, 16, 75),
        ]:
            dm.ellipse([bx - rx, by - ry, bx + rx, by + ry], fill=(primary[0], primary[1], primary[2], al))
        mist = mist.filter(ImageFilter.GaussianBlur(radius=4.5))
        im = Image.alpha_composite(im, mist)

        # 2) Fading afterimage silhouette offset to bottom-left (true "vanish" motion cue)
        ghost = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
        dg = ImageDraw.Draw(ghost)
        gx, gy = cx - 14, cy + 4
        dg.polygon([(gx, gy - 20), (gx + 22, gy - 7), (gx, gy - 4), (gx - 22, gy - 7)], fill=(accent[0], accent[1], accent[2], 95))
        dg.polygon([(gx - 7, gy - 4), (gx + 7, gy - 4), (gx + 11, gy + 20), (gx - 12, gy + 16)], fill=(accent[0], accent[1], accent[2], 70))
        ghost = ghost.filter(ImageFilter.GaussianBlur(radius=1.2))
        im = Image.alpha_composite(im, ghost)

        # 3) Main slender wuxia bamboo-hat & flowing cloak silhouette emerging at upper-right
        d = ImageDraw.Draw(im)
        hx, hy = cx + 6, cy - 2
        # Sweeping conical bamboo hat with subtle top rim catchlight
        d.polygon(
            [(hx, hy - 26), (hx + 26, hy - 9), (hx + 8, hy - 6), (hx - 8, hy - 6), (hx - 26, hy - 9)],
            fill=(14, 28, 35, 242),
        )
        d.line([(hx - 25, hy - 9), (hx, hy - 26), (hx + 25, hy - 9)], fill=primary, width=3)
        d.line([(hx - 22, hy - 8), (hx + 22, hy - 8)], fill=(accent[0], accent[1], accent[2], 185), width=2)
        # Slender billowing cloak tapering naturally into the smoke cloud below
        d.polygon(
            [(hx - 7, hy - 5), (hx + 8, hy - 5), (hx + 16, hy + 18), (hx + 5, hy + 14), (hx - 2, hy + 24), (hx - 14, hy + 15)],
            fill=(16, 33, 40, 228),
        )
        d.line([(hx + 8, hy - 5), (hx + 16, hy + 18)], fill=(primary[0], primary[1], primary[2], 190), width=2)

        # 4) Foreground soft mist puffs & delicate Song-style curling smoke wisps veiling lower hem
        fg_mist = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
        dfm = ImageDraw.Draw(fg_mist)
        for bx, by, rx, ry, al in [
            (cx - 12, cy + 20, 22, 12, 165),
            (cx + 12, cy + 22, 20, 11, 155),
            (cx + 2, cy + 26, 24, 11, 175),
        ]:
            dfm.ellipse([bx - rx, by - ry, bx + rx, by + ry], fill=(primary[0], primary[1], primary[2], al))
        fg_mist = fg_mist.filter(ImageFilter.GaussianBlur(radius=3.2))
        im = Image.alpha_composite(im, fg_mist)
        d = ImageDraw.Draw(im)
        # Fine wispy smoke curls (thin, organic, no harsh neon stroke)
        d.arc([cx - 32, cy + 6, cx + 8, cy + 36], start=195, end=345, fill=(224, 244, 248, 210), width=3)
        d.arc([cx - 6, cy + 10, cx + 34, cy + 38], start=185, end=330, fill=(accent[0], accent[1], accent[2], 195), width=3)
        d.arc([cx - 34, cy - 12, cx - 2, cy + 16], start=140, end=250, fill=(primary[0], primary[1], primary[2], 150), width=2)
    elif kind == "iron_fan_break":
        # Piercing heavy needle-dart shattering a golden poise ring
        d.arc([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], start=20, end=155, fill=accent, width=6)
        d.arc([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], start=200, end=335, fill=accent, width=6)
        d.line([(cx - r + 6, cy + r - 6), (cx + r - 6, cy - r + 6)], fill=primary, width=9)
        d.polygon([(cx + r - 2, cy - r + 2), (cx + r - 24, cy - r + 8), (cx + r - 8, cy - r + 24)], fill=(255, 242, 196, 255))
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=(255, 236, 170, 240), outline=accent, width=3)

    return im.resize((size, size), Image.Resampling.LANCZOS)


def render_diamond_orb(state: str, size: int = 32) -> Image.Image:
    ss = size * 2
    im = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = ss // 2, ss // 2
    ro = int(ss * 0.44)
    ri = int(ss * 0.34)
    so = [(cx, cy - ro), (cx + ro, cy), (cx, cy + ro), (cx - ro, cy)]
    si = [(cx, cy - ri), (cx + ri, cy), (cx, cy + ri), (cx - ri, cy)]
    d.polygon(so, fill=(7, 13, 16, 245), outline=(126, 162, 164, 210))
    if state == "lit":
        d.polygon(si, fill=(66, 207, 168, 255), outline=(176, 252, 230, 255))
        d.polygon([(cx, cy - ri + 6), (cx + 7, cy - 4), (cx, cy + 2), (cx - 7, cy - 4)], fill=(246, 255, 252, 225))
    elif state == "preview":
        d.polygon(si, fill=(242, 174, 60, 255), outline=(255, 238, 174, 255))
        d.polygon([(cx, cy - ri + 6), (cx + 7, cy - 4), (cx, cy + 2), (cx - 7, cy - 4)], fill=(255, 252, 230, 235))
    else:
        d.polygon(si, fill=(22, 34, 38, 255), outline=(62, 86, 92, 220))
    return im.resize((size, size), Image.Resampling.LANCZOS)


def render_b2_9patch(variant: str, size: int = 96) -> Image.Image:
    """Render 2x-supersampled B2 ('玄铁冰裂玉匣') chamfered 9-patch artifact frame texture.
    Includes forged-iron outer bevel, inlaid silver-gold hairline, geometric L-corner sword-guard
    brackets, recessed inner groove, and subtle Song Ge-ware celadon ice-crackle border strips.
    """
    ss = size * 2
    im = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ch = 14 if variant.startswith("panel") else 10
    x0, y0, x1, y1 = 2, 2, ss - 3, ss - 3

    def poly(ax: int, ay: int, bx: int, by: int, c: int):
        return [
            (ax + c, ay), (bx - c, ay),
            (bx, ay + c), (bx, by - c),
            (bx - c, by), (ax + c, by),
            (ax, by - c), (ax, ay + c),
        ]

    if variant == "panel_gold":
        bg = (12, 23, 28, 242)
        outer = (138, 120, 74, 245)
        hi = (232, 206, 134, 255)
        inlay = (244, 224, 160, 220)
        bracket = (246, 224, 152, 245)
        crackle = (210, 194, 140, 26)
    elif variant == "panel_crimson":
        bg = (106, 30, 27, 246)
        outer = (158, 126, 74, 245)
        hi = (236, 206, 136, 255)
        inlay = (248, 226, 166, 215)
        bracket = (248, 226, 160, 245)
        crackle = (235, 168, 130, 22)
    elif variant == "socket_sel":
        bg = (18, 38, 44, 248)
        outer = (224, 194, 114, 255)
        hi = (252, 234, 168, 255)
        inlay = (72, 214, 178, 210)
        bracket = (252, 236, 172, 255)
        crackle = (110, 220, 198, 24)
    elif variant == "socket":
        bg = (7, 15, 20, 246)
        outer = (68, 102, 110, 235)
        hi = (118, 154, 160, 230)
        inlay = (34, 58, 66, 220)
        bracket = (134, 172, 176, 205)
        crackle = (108, 162, 168, 18)
    else:  # panel_iron (signature B2 玄铁冰裂玉匣)
        bg = (11, 21, 26, 238)
        outer = (78, 110, 118, 242)
        hi = (156, 192, 196, 255)
        inlay = (212, 194, 148, 205)
        bracket = (176, 218, 220, 242)
        crackle = (138, 192, 198, 28)

    # Outer forged-iron body (solid dark matte forged iron — strictly alpha-composited!)
    d.polygon(poly(x0, y0, x1, y1, ch), fill=bg)
    # Subtle top-half cool metallic sheen + ice-crackle veins properly alpha-composited (NEVER overwriting bg alpha!)
    sheen_layer = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sheen_layer)
    ds.polygon(poly(x0 + 4, y0 + 4, x1 - 4, y0 + (y1 - y0) // 2, max(4, ch - 3)), fill=(hi[0], hi[1], hi[2], 16))
    veins = [
        [(12, 34), (24, 48), (18, 68), (28, 86)],
        [(24, 48), (34, 54)],
        [(ss - 14, 38), (ss - 26, 56), (ss - 18, 78), (ss - 28, 96)],
        [(ss - 26, 56), (ss - 34, 62)],
        [(16, ss - 42), (26, ss - 60), (20, ss - 78)],
        [(ss - 16, ss - 46), (ss - 28, ss - 64), (ss - 20, ss - 84)],
    ]
    for pts in veins:
        ds.line(pts, fill=crackle, width=2)
    im = Image.alpha_composite(im, sheen_layer)
    d = ImageDraw.Draw(im)

    # Outer chamfered rim + top catchlight + bottom deep bevel
    op = poly(x0, y0, x1, y1, ch)
    d.line(op + [op[0]], fill=outer, width=4)
    d.line([(x0 + ch, y0 + 1), (x1 - ch, y0 + 1)], fill=hi, width=3)
    d.line([(x0 + 1, y0 + ch), (x0 + 1, y1 - ch)], fill=(hi[0], hi[1], hi[2], 195), width=2)
    d.line([(x0 + ch, y1 - 1), (x1 - ch, y1 - 1)], fill=(6, 12, 16, 235), width=3)
    d.line([(x1 - 1, y0 + ch), (x1 - 1, y1 - ch)], fill=(6, 12, 16, 230), width=2)

    # Inlaid silver-gold hairline along top & bottom rails
    d.line([(x0 + ch + 14, y0 + 7), (x1 - ch - 14, y0 + 7)], fill=inlay, width=2)
    d.line([(x0 + ch + 14, y1 - 7), (x1 - ch - 14, y1 - 7)], fill=(inlay[0], inlay[1], inlay[2], 135), width=1)

    # Recessed dark inner trough
    ip = poly(x0 + 9, y0 + 9, x1 - 9, y1 - 9, max(4, ch - 5))
    d.line(ip + [ip[0]], fill=(4, 9, 12, 230), width=2)
    ip2 = poly(x0 + 11, y0 + 11, x1 - 11, y1 - 11, max(3, ch - 6))
    d.line(ip2 + [ip2[0]], fill=(outer[0], outer[1], outer[2], 120), width=1)

    # Stepped geometric L-corner sword-guard brackets (signature B2 artifact craft!)
    bl = 24 if variant.startswith("panel") else 16
    for cx, cy, dx, dy in [
        (x0 + 7, y0 + 7, 1, 1),
        (x1 - 7, y0 + 7, -1, 1),
        (x0 + 7, y1 - 7, 1, -1),
        (x1 - 7, y1 - 7, -1, -1),
    ]:
        d.line([(cx + dx * 4, cy), (cx + dx * bl, cy)], fill=bracket, width=3)
        d.line([(cx, cy + dy * 4), (cx, cy + dy * bl)], fill=bracket, width=3)
        d.rectangle([cx + dx * 2 - 2, cy + dy * 2 - 2, cx + dx * 2 + 2, cy + dy * 2 + 2], fill=inlay)

    if variant == "socket_sel":
        mx = ss // 2
        d.polygon([(mx, y0 + 1), (mx + 9, y0 + 8), (mx, y0 + 15), (mx - 9, y0 + 8)], fill=hi, outline=(255, 250, 230, 255))

    return im.resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    specs = [
        ("duanmai_slash", (222, 240, 244, 255), (120, 206, 224, 255)),
        ("qinggong_leap", (196, 244, 228, 255), (72, 214, 178, 255)),
        ("bengshan_palm", (255, 236, 186, 255), (242, 172, 68, 255)),
        ("hanya_execute", (250, 218, 214, 255), (226, 84, 74, 255)),
        ("throw_wine", (246, 224, 174, 255), (224, 146, 56, 255)),
        ("ice_needle", (214, 248, 255, 255), (98, 212, 248, 255)),
        ("poison_mist", (142, 236, 134, 255), (86, 198, 92, 255)),
        ("silver_needle_ap", (190, 248, 220, 255), (74, 216, 152, 255)),
        ("wind_thrust", (216, 244, 252, 255), (104, 212, 236, 255)),
        ("yang_flame_sword", (255, 232, 176, 255), (242, 108, 44, 255)),
        ("willow_gust", (196, 246, 228, 255), (76, 214, 178, 255)),
        ("counter_stance", (206, 244, 246, 255), (96, 222, 216, 255)),
        ("tactical_wine_flask", (246, 224, 174, 255), (224, 146, 56, 255)),
        ("tactical_heal_salve", (188, 246, 214, 255), (66, 204, 138, 255)),
        ("tactical_guard_qi", (184, 234, 246, 255), (74, 188, 224, 255)),
        ("parry_wait", (214, 228, 226, 255), (176, 198, 194, 255)),
        ("fan_dart", (244, 226, 178, 255), (218, 166, 74, 255)),
        ("caltrop_snare", (158, 238, 146, 255), (92, 206, 114, 255)),
        ("smoke_vanish", (196, 228, 236, 255), (110, 196, 214, 255)),
        ("iron_fan_break", (252, 224, 162, 255), (238, 134, 62, 255)),
    ]
    for kind, pc, ac in specs:
        render_skill_icon(kind, 64, pc, ac).save(OUT_DIR / f"{kind}.png")
    for st in ("lit", "preview", "empty"):
        render_diamond_orb(st, 32).save(OUT_DIR / f"ap_diamond_{st}.png")
    for nm, sz in (
        ("panel_iron", 96),
        ("panel_gold", 96),
        ("panel_crimson", 96),
        ("socket", 80),
        ("socket_sel", 80),
    ):
        render_b2_9patch(nm, sz).save(OUT_DIR / f"b2_{nm}_9p.png")
    print(f"EXPORTED_B2_UI_ASSETS: {len(specs)} icons + 3 diamond AP orbs + 5 9-patch frames -> {OUT_DIR}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Bake crisp HD-2D polish textures for 《青溪寒刃》:
1. Chroma-key HD-2D drowned courier corpse on reed mat -> godot_project/assets/textures/props/corpse_clue_hd2d.png
2. High-contrast Song-dynasty ink-wash mountain screen painting -> godot_project/assets/textures/props/ink_screen_art.png
3. Crisp 6x8 Chinese apothecary cabinet drawers with brass rings & herbal labels -> godot_project/assets/textures/props/herb_cabinet_drawers.png
4. Traditional rosewood Chinese lattice window mullion grid -> godot_project/assets/textures/props/window_lattice_wood.png
5. Vertical Song calligraphy & bamboo wall scroll -> godot_project/assets/textures/props/calligraphy_scroll.png
6. Tavern wooden wine-menu board (酒水牌) -> godot_project/assets/textures/props/tavern_menu_board.png
7. Soft painterly water-foam splash texture (replaces harsh white bullseye) -> godot_project/assets/textures/props/water_foam_soft.png
8. Soot-dark hearth masonry plaster -> godot_project/assets/textures/props/hearth_soot_plaster.png
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
PROP_TEX = ROOT / "godot_project/assets/textures/props"
FONT_BRUSH = ROOT / "godot_project/assets/fonts/MaShanZheng-Regular.ttf"
FONT_MED = ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Medium.ttf"
CORPSE_SRC = Path(r"C:\Users\82362\.gemini\antigravity\brain\e528ed4c-ec4c-4c8c-b4b5-a3ea834ad5a9\drowned_courier_reed_mat_sprite_1796024742110.jpg")


def chroma_key_corpse() -> None:
    im = Image.open(CORPSE_SRC).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)
    # Magenta background candidate (broad enough for JPEG compression fringe)
    is_mag = (np.minimum(r, b) - g >= 34) & (r >= 135) & (b >= 135)

    # Flood-fill from all 4 borders
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_mag[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_mag[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_mag[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(visited, 0, 255).astype(np.uint8)
    # Remove tiny stray dust islands (< 40 px)
    fg = alpha > 0
    seen = np.zeros((h, w), dtype=bool)
    for sy in range(h):
        for sx in range(w):
            if fg[sy, sx] and not seen[sy, sx]:
                cq = deque([(sy, sx)])
                seen[sy, sx] = True
                comp = [(sy, sx)]
                while cq:
                    cy, cx = cq.popleft()
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            cq.append((ny, nx))
                            comp.append((ny, nx))
                if len(comp) < 40:
                    for cy, cx in comp:
                        alpha[cy, cx] = 0

    # Erode 1px to kill JPEG magenta border + despill remaining magenta cast
    a_img = Image.fromarray(alpha, mode="L").filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.6))
    a_np = np.array(a_img, dtype=np.uint8)
    a_np = np.where(a_np < 96, 0, np.clip((a_np.astype(np.float32) - 96.0) / 140.0 * 255.0, 0, 255).astype(np.uint8))

    rgb = arr.copy()
    # Aggressive magenta despill anywhere min(r,b) > g + 8
    spill = (np.minimum(rgb[:, :, 0].astype(np.int16), rgb[:, :, 2].astype(np.int16)) - rgb[:, :, 1].astype(np.int16)) > 8
    if spill.any():
        cap = rgb[:, :, 1].astype(np.int16) + 4
        rgb[:, :, 0] = np.where(spill, np.minimum(rgb[:, :, 0], cap), rgb[:, :, 0])
        rgb[:, :, 2] = np.where(spill, np.minimum(rgb[:, :, 2], cap), rgb[:, :, 2])

    # Crop tight to foreground with 4% padding and save as crisp 768x512 RGBA
    ys, xs = np.where(a_np > 32)
    y0, y1 = max(0, int(ys.min()) - 12), min(h, int(ys.max()) + 12)
    x0, x1 = max(0, int(xs.min()) - 12), min(w, int(xs.max()) + 12)
    out_im = Image.fromarray(np.dstack([rgb, a_np]), mode="RGBA").crop((x0, y0, x1, y1))
    out_im.thumbnail((768, 512), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (768, 512), (0, 0, 0, 0))
    canvas.paste(out_im, ((768 - out_im.width) // 2, (512 - out_im.height) // 2), out_im)
    canvas.save(PROP_TEX / "corpse_clue_hd2d.png")
    print("CORPSE_HD2D_OK:", (768, 512), "fg_ratio=", round(float((np.array(canvas)[:, :, 3] > 32).mean()), 3))


def bake_ink_screen_art() -> None:
    """High-contrast Song-dynasty ink-wash mountain, mist, pine & boat painting on muted antique silk (NOT washed-out white!)."""
    w, h = 512, 768
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    xn, yn = xx / w, yy / h
    rng = np.random.default_rng(7711)

    # Warm muted antique silk (luminance ~172 so it NEVER blows out under warm indoor lanterns!)
    fiber = rng.normal(0.0, 2.8, (h, w)).astype(np.float32)
    silk_r = np.clip(186.0 - yn * 18.0 + fiber, 130, 210)
    silk_g = np.clip(174.0 - yn * 18.0 + fiber * 0.9, 120, 198)
    silk_b = np.clip(144.0 - yn * 16.0 + fiber * 0.8, 98, 170)
    img = np.dstack([silk_r, silk_g, silk_b])

    # 3 dramatic Song ink-wash mountain layers (crisp dark ink ridges + misty fades!)
    layers = [
        (0.32, 0.11, 4.6, 0.6, [68, 80, 82], 0.72, 0.14),
        (0.50, 0.12, 6.2, 2.4, [38, 48, 50], 0.86, 0.16),
        (0.68, 0.08, 7.8, 4.1, [22, 26, 28], 0.94, 0.18),
    ]
    for base_y, amp, freq, ph, col, strength, mist_span in layers:
        ridge = base_y - amp * (0.5 + 0.5 * np.sin(xn * freq + ph)) - amp * 0.35 * np.cos(xn * freq * 2.3 + ph * 1.4)
        # Sharp dark ink top crest, fading down into valley mist
        depth = yn - ridge
        in_mtn = np.clip(depth * 55.0, 0.0, 1.0)
        mist_fade = np.exp(-np.maximum(depth, 0.0) / mist_span)
        brush = 0.78 + 0.22 * np.sin(xn * 68.0 + yn * 18.0) * np.cos(xn * 29.0)
        w_m = np.clip(in_mtn * (0.35 + 0.65 * mist_fade) * strength * brush, 0.0, 0.95)
        img = img * (1.0 - w_m[..., None]) + np.array(col, dtype=np.float32)[None, None, :] * w_m[..., None]

    # Foreground river water ripples + dark pine branch + solitary ink boat + red seal stamp
    pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), mode="RGB")
    dr = ImageDraw.Draw(pil)
    # Dark ink border mat
    dr.rectangle([10, 10, w - 11, h - 11], outline=(52, 36, 26), width=6)
    # Gnarled foreground ink pine tree on left cliff
    dr.line([(28, 690), (74, 595), (128, 540), (195, 520)], fill=(20, 22, 22), width=12)
    dr.line([(74, 595), (150, 588), (218, 578)], fill=(22, 24, 24), width=8)
    for bx, by, rx, ry in ((140, 515, 58, 16), (196, 514, 48, 14), (170, 566, 56, 15), (96, 558, 44, 14)):
        dr.ellipse([bx - rx, by - ry, bx + rx, by + ry], fill=(24, 34, 30))
    # Solitary fishing boat on misty lower river
    dr.polygon([(310, 668), (402, 668), (384, 682), (326, 682)], fill=(22, 22, 24))
    dr.arc([338, 646, 376, 678], 180, 360, fill=(28, 28, 30), width=5)
    for wy in (688, 698, 712, 724):
        dr.line([(250, wy), (445, wy)], fill=(78, 86, 84), width=2)
    # Cinnabar artist seal + subtle vertical calligraphy in upper right sky
    dr.rectangle([422, 92, 456, 128], fill=(154, 42, 32), outline=(112, 28, 22), width=2)
    f_cal = ImageFont.truetype(str(FONT_BRUSH), 34)
    for i, ch in enumerate("青溪烟雨"):
        dr.text((422, 140 + i * 38), ch, font=f_cal, fill=(34, 32, 30))

    pil.save(PROP_TEX / "ink_screen_art.png")


def bake_herb_cabinet_drawers() -> None:
    """Crisp 6x6 traditional Chinese apothecary drawer front (百子药柜) with carved dark frames, brass ring pulls & herb labels."""
    w, h = 512, 512
    im = Image.new("RGB", (w, h), (44, 26, 18))
    dr = ImageDraw.Draw(im)
    f_lb = ImageFont.truetype(str(FONT_MED), 16)
    herbs = [
        "当归", "茯苓", "甘草", "黄芪", "白芍", "川芎",
        "半夏", "陈皮", "枸杞", "人参", "柴胡", "薄荷",
        "熟地", "桂枝", "桔梗", "杏仁", "连翘", "金银",
        "红花", "丹参", "桃仁", "防风", "羌活", "细辛",
        "田七", "血竭", "冰片", "朱砂", "雄黄", "沉香",
        "醉仙", "断肠", "寒蝉", "灵芝", "雪莲", "龙骨",
    ]
    cols, rows = 6, 6
    pad = 12
    cw = (w - pad * 2) // cols
    ch = (h - pad * 2) // rows
    for r in range(rows):
        for c in range(cols):
            x0 = pad + c * cw + 3
            y0 = pad + r * ch + 3
            x1 = x0 + cw - 6
            y1 = y0 + ch - 6
            # Recessed dark border + warm aged-rosewood drawer face
            dr.rectangle([x0, y0, x1, y1], fill=(86, 54, 34), outline=(28, 16, 10), width=3)
            dr.rectangle([x0 + 4, y0 + 4, x1 - 4, y1 - 4], outline=(116, 78, 48), width=1)
            # Warm antique paper herb label at top-center of each drawer
            lx0, lx1 = x0 + 11, x1 - 11
            ly0, ly1 = y0 + 8, y0 + 30
            dr.rectangle([lx0, ly0, lx1, ly1], fill=(214, 198, 164), outline=(126, 98, 64), width=1)
            txt = herbs[(r * cols + c) % len(herbs)]
            dr.text((lx0 + 8, ly0 + 2), txt, font=f_lb, fill=(32, 24, 18))
            # Polished antique brass pull plate & ring in lower center
            mx, my = (x0 + x1) // 2, y1 - 22
            dr.ellipse([mx - 9, my - 7, mx + 9, my + 7], fill=(176, 138, 58), outline=(92, 68, 26), width=2)
            dr.ellipse([mx - 7, my + 2, mx + 7, my + 14], outline=(218, 182, 86), width=3)
    im.save(PROP_TEX / "herb_cabinet_drawers.png")


def bake_window_lattice() -> None:
    """Traditional Chinese carved dark-rosewood lattice window grid over softly lit antique mulberry paper."""
    sz = 512
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / sz
    rng = np.random.default_rng(4242)
    # Soft warm mulberry paper (gentle daylight gradient, NOT blinding flat yellow!)
    grad = 0.85 + 0.15 * (1.0 - yy)
    fiber = rng.normal(0.0, 4.5, (sz, sz)).astype(np.float32)
    pr = np.clip(198.0 * grad + fiber, 148, 224)
    pg = np.clip(182.0 * grad + fiber * 0.9, 136, 208)
    pb = np.clip(148.0 * grad + fiber * 0.8, 108, 174)
    im = Image.fromarray(np.dstack([pr, pg, pb]).astype(np.uint8), mode="RGB")
    dr = ImageDraw.Draw(im)
    wood_dark = (42, 26, 18)
    wood_hi = (72, 46, 30)
    # Outer frame & central mullion stiles
    dr.rectangle([0, 0, sz - 1, sz - 1], outline=wood_dark, width=22)
    for x in (sz // 3, (sz * 2) // 3):
        dr.rectangle([x - 8, 0, x + 8, sz], fill=wood_dark)
        dr.line([(x, 0), (x, sz)], fill=wood_hi, width=2)
    # Horizontal transoms & classic Jiangnan '步步锦 / 冰裂回纹' sub-bars
    for y in range(64, sz, 64):
        w_bar = 7 if (y % 128 == 0) else 4
        dr.rectangle([0, y - w_bar, sz, y + w_bar], fill=wood_dark)
    for bx in (sz // 6, sz // 2, (sz * 5) // 6):
        for r in range(4):
            y0 = r * 128 + 16
            dr.rectangle([bx - 4, y0, bx + 4, y0 + 96], fill=wood_dark)
    # Decorative center diamond lattice medallion
    cx, cy = sz // 2, sz // 2
    dr.polygon([(cx, cy - 72), (cx + 72, cy), (cx, cy + 72), (cx - 72, cy)], outline=wood_dark, width=10)
    dr.rectangle([cx - 34, cy - 34, cx + 34, cy + 34], outline=wood_dark, width=8)
    im.save(PROP_TEX / "window_lattice_wood.png")


def bake_wall_scroll_and_menu() -> None:
    """Bake vertical interior calligraphy wall scroll & tavern wooden menu board (酒水牌)."""
    # 1. Bold high-contrast Song Calligraphy & Ink-Bamboo Wall Scroll (256x512)
    w, h = 256, 512
    im = Image.new("RGB", (w, h), (72, 66, 54))  # dark antique brocade mounting
    dr = ImageDraw.Draw(im)
    dr.rectangle([16, 40, w - 17, h - 48], fill=(184, 170, 140), outline=(48, 34, 24), width=4)
    dr.rectangle([0, 0, w, 22], fill=(38, 22, 16))
    dr.rectangle([0, h - 26, w, h], fill=(38, 22, 16))
    # Subtle dark ink bamboo silhouette along left margin so it unmistakably reads as a hanging painting scroll!
    dr.line([(54, 452), (62, 340), (74, 210)], fill=(38, 42, 38), width=7)
    for lx, ly, dx, dy in ((64, 340, 38, -22), (70, 275, -34, -18), (74, 225, 42, -26), (58, 390, -28, -20)):
        dr.polygon([(lx, ly), (lx + dx, ly + dy), (lx + dx * 0.6, ly + dy + 10)], fill=(30, 36, 32))
    f_big = ImageFont.truetype(str(FONT_BRUSH), 74)
    for i, ch in enumerate("剑气长存"):
        dr.text((112, 64 + i * 92), ch, font=f_big, fill=(18, 16, 15))
    dr.rectangle([42, 386, 72, 418], fill=(154, 38, 30))
    im.save(PROP_TEX / "calligraphy_scroll.png")

    # 2. Tavern wooden wine menu board (384x256) with generous horizontal padding
    mw, mh = 384, 256
    mb = Image.new("RGB", (mw, mh), (44, 28, 20))
    dm = ImageDraw.Draw(mb)
    dm.rectangle([8, 8, mw - 9, mh - 9], outline=(168, 134, 68), width=4)
    f_m = ImageFont.truetype(str(FONT_BRUSH), 34)
    f_ms = ImageFont.truetype(str(FONT_MED), 20)
    dm.text((104, 18), "醉月酒水牌", font=f_m, fill=(228, 198, 124))
    dm.line([(24, 64), (mw - 24, 64)], fill=(154, 120, 62), width=2)
    items = ["陈年花雕 · 三十文", "青溪烧刀 · 十八文", "五香酱牛 · 四十文", "龙井清茶 · 十文"]
    for i, it in enumerate(items):
        dm.text((28, 78 + i * 40), it, font=f_ms, fill=(214, 196, 158))
    mb.save(PROP_TEX / "tavern_menu_board.png")


def bake_soft_water_foam_and_soot() -> None:
    """Soft painterly water-foam splash RGBA (NO solid white bullseye!) + dark soot hearth plaster."""
    sz = 256
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / sz
    nx = (xx - 0.5) * 2.0
    ny = (yy - 0.5) * 2.0
    r = np.sqrt(nx * nx + ny * ny)
    ang = np.arctan2(ny, nx)
    # Organic scalloped concentric foam wavelets (NOT rigid geometric torus!)
    wob = 0.08 * np.sin(ang * 7.0 + 0.5) + 0.05 * np.cos(ang * 13.0 - 1.1)
    rr = r + wob
    ring1 = np.exp(-((rr - 0.34) / 0.10) ** 2) * 0.52
    ring2 = np.exp(-((rr - 0.62) / 0.085) ** 2) * 0.36
    ring3 = np.exp(-((rr - 0.84) / 0.065) ** 2) * 0.22
    # Speckled organic droplet foam noise
    rng = np.random.default_rng(909)
    noise = rng.uniform(0.55, 1.0, (sz, sz)).astype(np.float32)
    a = np.clip((ring1 + ring2 + ring3) * noise * np.clip(1.0 - np.maximum(r - 0.85, 0.0) * 6.5, 0.0, 1.0), 0.0, 0.72)
    a_im = Image.fromarray((a * 255.0).astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(1.4))
    a_u8 = np.array(a_im, dtype=np.uint8)
    rgb = np.zeros((sz, sz, 3), dtype=np.uint8)
    rgb[:, :, 0] = 196
    rgb[:, :, 1] = 228
    rgb[:, :, 2] = 224
    Image.fromarray(np.dstack([rgb, a_u8]), mode="RGBA").save(PROP_TEX / "water_foam_soft.png")

    # Dark soot-weathered grey kitchen hearth hood plaster (replaces stark white cube!)
    yy2, xx2 = np.mgrid[0:256, 0:256].astype(np.float32) / 256.0
    soot_g = np.clip(74.0 - yy2 * 24.0 + rng.normal(0.0, 4.5, (256, 256)), 34, 96)
    soot_rgb = np.dstack([soot_g * 1.02, soot_g * 0.98, soot_g * 0.92]).astype(np.uint8)
    Image.fromarray(soot_rgb, mode="RGB").save(PROP_TEX / "hearth_soot_plaster.png")


def main() -> None:
    PROP_TEX.mkdir(parents=True, exist_ok=True)
    chroma_key_corpse()
    bake_ink_screen_art()
    bake_herb_cabinet_drawers()
    bake_window_lattice()
    bake_wall_scroll_and_menu()
    bake_soft_water_foam_and_soot()
    print("POLISH_PASS_TEXTURES_OK")


if __name__ == "__main__":
    main()

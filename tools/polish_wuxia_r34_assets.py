#!/usr/bin/env python3
"""R34 Craft Asset Polish for 《青溪寒刃》:
1. Extract clean transparent bust portraits (*_bust.png) & tight face avatars (*_avatar.png)
   from character sheets (eliminates #FFFFFF white boxes and awkward full-body A-Pose arms!).
2. Trim pure-white outer borders off world_map_cangzhou_raw.png & add subtle warm parchment edge toning.
3. Bake organic mossy Jiangnan river-granite PBR triplet (river_granite{,_normal,_rough}.png)
   to replace masonry brickwork on river boulders.
4. Bake authentic calligraphic crimson wine banner texture (banner_wine_cal.png with '酒' brush glyph)
   & planked iron-strapped crate texture (wood_crate_planks.png) & Xuan-paper scroll texture.
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
PORT_DIR = ROOT / "godot_project/assets/characters/portraits"
MAP_PATH = ROOT / "godot_project/assets/world_map/world_map_cangzhou_raw.png"
RELIEF_DIR = ROOT / "godot_project/assets/textures/r33_relief"
PROP_TEX_DIR = ROOT / "godot_project/assets/textures/props"
UI_TEX_DIR = ROOT / "godot_project/assets/textures/ui"
FONT_BRUSH = ROOT / "godot_project/assets/fonts/MaShanZheng-Regular.ttf"


def remove_white_bg_floodfill(im_rgb: Image.Image, thresh: int = 232) -> Image.Image:
    """Floodfill remove bright paper OR uniform studio backdrop from edges with smooth AA feathering."""
    arr = np.array(im_rgb.convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    # Sample border corners/edges to handle warm parchment, cream, cool slate, or bright white backdrops!
    border_px = np.concatenate([
        arr[0, :, :], arr[h - 1, :, :], arr[:, 0, :], arr[:, w - 1, :]
    ], axis=0).astype(np.float32)
    bg_med = np.median(border_px, axis=0)
    dist_bg = np.linalg.norm(arr.astype(np.float32) - bg_med[None, None, :], axis=2)

    mx = arr.max(axis=2)
    mn = arr.min(axis=2)
    sat = mx.astype(np.int16) - mn.astype(np.int16)
    is_paper = (mn >= thresh) & (sat <= 32)
    is_uniform_bg = dist_bg <= 34.0
    is_bg_cand = is_paper | is_uniform_bg

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(visited, 0, 255).astype(np.uint8)
    # Remove tiny disconnected floating background specks (< 36 px) across all portraits
    fg_bin = alpha > 0
    seen = np.zeros((h, w), dtype=bool)
    for sy in range(h):
        for sx in range(w):
            if fg_bin[sy, sx] and not seen[sy, sx]:
                cq = deque([(sy, sx)])
                seen[sy, sx] = True
                comp = [(sy, sx)]
                while cq:
                    cy, cx = cq.popleft()
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h and 0 <= nx < w and fg_bin[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            cq.append((ny, nx))
                            comp.append((ny, nx))
                if len(comp) < 36:
                    for cy, cx in comp:
                        alpha[cy, cx] = 0

    # Softly feather 1px edge & remove white fringe halo by darkening semi-transparent rim pixels slightly
    a_img = Image.fromarray(alpha, mode="L").filter(ImageFilter.GaussianBlur(radius=0.85))
    a_np = np.array(a_img, dtype=np.float32) / 255.0
    # Tighten crisp silhouette while keeping smooth AA
    a_np = np.clip((a_np - 0.18) / 0.72, 0.0, 1.0)

    # Decontaminate white fringe on edge pixels (where 0 < alpha < 0.95)
    rgb_f = arr.astype(np.float32)
    edge_mask = (a_np > 0.01) & (a_np < 0.96)
    if np.any(edge_mask):
        # Pull blended white paper out of partially covered edge pixels
        bg_est = 248.0
        a_safe = np.maximum(a_np[edge_mask], 0.25)[:, None]
        rgb_f[edge_mask] = np.clip((rgb_f[edge_mask] - (1.0 - a_safe) * bg_est) / a_safe, 0.0, 255.0)

    out = np.dstack([rgb_f.astype(np.uint8), (a_np * 255.0).astype(np.uint8)])
    return Image.fromarray(out, mode="RGBA")


def clear_enclosed_paper_pockets(rgba: Image.Image, thresh: int = 216, max_sat: int = 24, min_px: int = 40) -> Image.Image:
    """Clear enclosed cream/paper background pockets trapped inside dark-clad silhouettes (e.g., boss_cao arm/blade gap)."""
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape
    rgb = arr[:, :, :3]
    mx = rgb.max(axis=2)
    mn = rgb.min(axis=2)
    sat = mx.astype(np.int16) - mn.astype(np.int16)
    cand = (arr[:, :, 3] > 32) & (mn >= thresh) & (sat <= max_sat)
    seen = np.zeros((h, w), dtype=bool)
    cleared = np.zeros((h, w), dtype=bool)
    for sy in range(h):
        for sx in range(w):
            if cand[sy, sx] and not seen[sy, sx]:
                cq = deque([(sy, sx)])
                seen[sy, sx] = True
                comp = [(sy, sx)]
                while cq:
                    cy, cx = cq.popleft()
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h and 0 <= nx < w and cand[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            cq.append((ny, nx))
                            comp.append((ny, nx))
                if len(comp) >= min_px:
                    for cy, cx in comp:
                        cleared[cy, cx] = True
    if cleared.any():
        # Gently feather 1px border of cleared pocket too
        arr[cleared, 3] = 0
        a_img = Image.fromarray(arr[:, :, 3], mode="L").filter(ImageFilter.GaussianBlur(radius=0.6))
        arr[:, :, 3] = np.where(cleared, 0, np.minimum(arr[:, :, 3], np.array(a_img, dtype=np.uint8)))
    return Image.fromarray(arr, mode="RGBA")


def make_antique_backdrop(w: int, h: int, warm: bool = False) -> Image.Image:
    """Rich dark ink-jade / warm antique silk radial backdrop for character avatars."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / max(1, w - 1)) * 2.0 - 1.0
    ny = (yy / max(1, h - 1)) * 2.0 - 1.0
    rad = np.clip(np.sqrt(nx * nx * 0.9 + (ny + 0.15) * (ny + 0.15) * 0.9), 0.0, 1.35)
    if warm:
        c_in = np.array([72.0, 62.0, 48.0], dtype=np.float32)
        c_out = np.array([28.0, 24.0, 20.0], dtype=np.float32)
    else:
        c_in = np.array([64.0, 58.0, 46.0], dtype=np.float32)
        c_out = np.array([22.0, 20.0, 18.0], dtype=np.float32)
    t = np.clip(rad / 1.25, 0.0, 1.0)[..., None]
    rgb = c_in * (1.0 - t) + c_out * t
    # Subtle paper fiber grain
    rng = np.random.default_rng(77)
    grain = rng.normal(0.0, 2.2, (h, w, 1)).astype(np.float32)
    rgb = np.clip(rgb + grain, 0, 255).astype(np.uint8)
    return Image.fromarray(rgb, mode="RGB").convert("RGBA")


NPC_ALREADY_BUST_IDS = {
    "shenjuan", "subanxia", "luqingshuang",
    "boss_cao", "cellar_overseer", "salt_bandit", "spy_archer", "qian_suanpan", "master_zhou",
    "innkeeper_sun", "waiter_xiaoer", "apothecary_chen", "boatman_wu",
}


def polish_portraits() -> list[str]:
    done = []
    for p in sorted(PORT_DIR.glob("*_portrait.png")):
        cid = p.stem.replace("_portrait", "")
        im = Image.open(p).convert("RGB")
        is_already_bust = cid in NPC_ALREADY_BUST_IDS
        rgba = remove_white_bg_floodfill(im, thresh=218 if is_already_bust else 228)
        if cid in ("boss_cao", "cellar_overseer"):
            rgba = clear_enclosed_paper_pockets(rgba, thresh=214, max_sat=24, min_px=35)
        arr = np.array(rgba)
        mask = arr[:, :, 3] > 32
        ys, xs = np.where(mask)
        if len(ys) < 100:
            continue
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()), int(xs.max())
        bh = max(1, y1 - y0)
        bw = max(1, x1 - x0)

        head_band = mask[y0 : y0 + int(bh * (0.42 if is_already_bust else 0.28)), :]
        _, hxs = np.where(head_band)
        cx = int(np.median(hxs)) if len(hxs) > 20 else (x0 + x1) // 2

        if is_already_bust:
            # Source is already a 3/4 chest-up bust portrait: keep full bust silhouette cleanly!
            by0 = max(0, y0 - int(bh * 0.04))
            by1 = min(rgba.height, y1 + 4)
            bx0 = max(0, x0 - int(bw * 0.04))
            bx1 = min(rgba.width, x1 + int(bw * 0.04))
            crop_b = rgba.crop((bx0, by0, bx1, by1))
        else:
            # Full standing sheet: extract head + shoulders + upper chest ONLY (top 41%)
            bust_h = int(bh * 0.41)
            bust_w = int(bust_h * 0.78)
            by0 = max(0, y0 - int(bust_h * 0.08))
            by1 = min(rgba.height, by0 + bust_h)
            bx0 = max(0, cx - bust_w // 2)
            bx1 = min(rgba.width, bx0 + bust_w)
            crop_b = rgba.crop((bx0, by0, bx1, by1))

        # Fit nicely onto 480x600 transparent canvas aligned bottom-center
        tw, th = 480, 600
        scale = min((tw * 0.94) / max(1, crop_b.width), (th * 0.96) / max(1, crop_b.height))
        nw, nh = max(1, int(crop_b.width * scale)), max(1, int(crop_b.height * scale))
        resized_b = crop_b.resize((nw, nh), Image.Resampling.LANCZOS)
        bust_canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        bust_canvas.paste(resized_b, ((tw - nw) // 2, th - nh), resized_b)
        b_arr = np.array(bust_canvas, dtype=np.float32)
        fade_h = 34
        for row_i in range(fade_h):
            fac = row_i / float(fade_h)
            b_arr[th - 1 - row_i, :, 3] *= fac
        bust_out = PORT_DIR / f"{cid}_bust.png"
        Image.fromarray(np.clip(b_arr, 0, 255).astype(np.uint8), mode="RGBA").save(bust_out)

        # 2. AVATAR tight face + collar medallion composited on rich dark silk wash
        av_h = int(bh * (0.58 if is_already_bust else 0.25))
        av_w = av_h
        ay0 = max(0, y0 - int(av_h * 0.08))
        ay1 = min(rgba.height, ay0 + av_h)
        ax0 = max(0, cx - av_w // 2)
        ax1 = min(rgba.width, ax0 + av_w)
        crop_a = rgba.crop((ax0, ay0, ax1, ay1)).resize((160, 160), Image.Resampling.LANCZOS)
        bg = make_antique_backdrop(160, 160, warm=True)
        bg.alpha_composite(crop_a)
        av_out = PORT_DIR / f"{cid}_avatar.png"
        bg.convert("RGB").save(av_out)
        done.append(cid)
    return done


def trim_world_map_white_borders() -> tuple[int, int]:
    """Crop pure-white margins off world_map_cangzhou_raw.png & apply subtle antique border shading."""
    im = Image.open(MAP_PATH).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    # Detect non-white rows/cols (rows/cols where <85% pixels are pure paper white >240)
    is_white = (arr[:, :, 0] > 240) & (arr[:, :, 1] > 240) & (arr[:, :, 2] > 240)
    row_white_ratio = is_white.mean(axis=1)
    col_white_ratio = is_white.mean(axis=0)
    valid_rows = np.where(row_white_ratio < 0.72)[0]
    valid_cols = np.where(col_white_ratio < 0.72)[0]
    # Add 1.5% safety inward crop to ensure zero white sliver remains on any edge
    pad_y = max(6, int(h * 0.018))
    pad_x = max(8, int(w * 0.015))
    y0 = (int(valid_rows[0]) if len(valid_rows) else 0) + pad_y
    y1 = (int(valid_rows[-1]) if len(valid_rows) else h - 1) - pad_y
    x0 = (int(valid_cols[0]) if len(valid_cols) else 0) + pad_x
    x1 = (int(valid_cols[-1]) if len(valid_cols) else w - 1) - pad_x
    cropped = im.crop((x0, y0, x1, y1)).resize((w, h), Image.Resampling.LANCZOS)

    # Apply subtle antique silk vignette around outermost 4% so map melts into dark rosewood frame
    c_arr = np.array(cropped, dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx = np.minimum(xx, w - 1 - xx) / (w * 0.045)
    dy = np.minimum(yy, h - 1 - yy) / (h * 0.055)
    edge = np.clip(np.minimum(dx, dy), 0.0, 1.0)
    edge = edge * edge * (3.0 - 2.0 * edge)
    warm_rim = np.array([148.0, 134.0, 108.0], dtype=np.float32)
    c_arr = c_arr * (0.62 + 0.38 * edge[..., None]) + warm_rim * (1.0 - edge[..., None]) * 0.22
    Image.fromarray(np.clip(c_arr, 0, 255).astype(np.uint8), mode="RGB").save(MAP_PATH)
    return (x1 - x0, y1 - y0)


def bake_river_granite_pbr() -> None:
    """Bake seamless 512x512 organic weathered Jiangnan mossy granite PBR triplet (ZERO brick lines!)."""
    RELIEF_DIR.mkdir(parents=True, exist_ok=True)
    sz = 512
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / float(sz)
    rng = np.random.default_rng(202634)

    # Seamless multi-octave organic mineral rock height field
    hmap = np.zeros((sz, sz), dtype=np.float32)
    for freq, amp, ph1, ph2 in (
        (2.0, 0.38, 0.4, 1.1),
        (4.0, 0.26, 2.3, 0.7),
        (7.0, 0.18, 1.2, 3.8),
        (13.0, 0.11, 4.1, 2.2),
        (25.0, 0.07, 0.9, 5.4),
    ):
        # Warped periodic waves for natural rock strata & fracture planes
        wx = xx * 6.283185 * freq + 0.55 * np.sin(yy * 6.283185 * max(1.0, freq * 0.5) + ph1)
        wy = yy * 6.283185 * freq + 0.55 * np.cos(xx * 6.283185 * max(1.0, freq * 0.5) + ph2)
        hmap += amp * (0.5 + 0.5 * np.sin(wx + ph1) * np.cos(wy + ph2))
    # Add fine granite mineral speckle
    speck = rng.normal(0.0, 0.035, (sz, sz)).astype(np.float32)
    hmap = np.clip(hmap + speck, 0.0, 1.0)

    # Albedo: cool weathered blue-grey granite + dark damp crevices + subtle Jiangnan moss patches
    moss_mask = np.clip((0.5 + 0.5 * np.sin(xx * 6.283 * 3.0 + 1.2) * np.sin(yy * 6.283 * 3.0 + 2.4) - 0.52) * 3.2, 0.0, 1.0)
    dark_rock = np.array([58.0, 66.0, 64.0], dtype=np.float32)
    light_rock = np.array([128.0, 134.0, 126.0], dtype=np.float32)
    moss_col = np.array([62.0, 88.0, 52.0], dtype=np.float32)
    alb = dark_rock + (light_rock - dark_rock) * hmap[..., None]
    alb = alb * (1.0 - moss_mask[..., None] * 0.55) + moss_col * (moss_mask[..., None] * 0.55)
    Image.fromarray(np.clip(alb, 0, 255).astype(np.uint8), mode="RGB").save(RELIEF_DIR / "river_granite.png")

    # Normal map from smooth height gradients
    gx = (np.roll(hmap, -1, axis=1) - np.roll(hmap, 1, axis=1)) * 5.2
    gy = (np.roll(hmap, -1, axis=0) - np.roll(hmap, 1, axis=0)) * 5.2
    nz = np.ones_like(gx)
    inv_l = 1.0 / np.sqrt(gx * gx + gy * gy + nz * nz)
    nrgb = np.dstack([(-gx * inv_l * 0.5 + 0.5), (-gy * inv_l * 0.5 + 0.5), (nz * inv_l * 0.5 + 0.5)])
    Image.fromarray(np.clip(nrgb * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(RELIEF_DIR / "river_granite_normal.png")

    # Roughness RGBA with A=255 (legacy organic shader path in wuxia_world_relief -> smooth granite, NOT stone-brick parallax!)
    rough_r = np.clip((0.76 + (1.0 - hmap) * 0.18) * 255.0, 0, 255).astype(np.uint8)
    rough_g = np.clip(hmap * 255.0, 0, 255).astype(np.uint8)
    rough_b = np.clip((0.72 + hmap * 0.28) * 255.0, 0, 255).astype(np.uint8)
    rough_a = np.full((sz, sz), 255, dtype=np.uint8)
    Image.fromarray(np.dstack([rough_r, rough_g, rough_b, rough_a]), mode="RGBA").save(RELIEF_DIR / "river_granite_rough.png")


def bake_prop_and_ui_textures() -> None:
    """Bake calligraphic wine banner, planked wooden crate, and aged Xuan-paper scroll textures."""
    PROP_TEX_DIR.mkdir(parents=True, exist_ok=True)
    UI_TEX_DIR.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(202635)

    # 1. Calligraphic Crimson Tavern Banner ('酒') with woven cloth texture & gold trim
    bw, bh = 384, 768
    yy, xx = np.mgrid[0:bh, 0:bw].astype(np.float32)
    weave = (np.sin(xx * 1.4) * 0.5 + np.sin(yy * 1.4) * 0.5) * 6.0 + rng.normal(0.0, 3.0, (bh, bw))
    base_r = np.clip(138.0 + weave - np.abs(xx - bw * 0.5) / bw * 26.0, 72, 178)
    base_g = np.clip(30.0 + weave * 0.35, 16, 56)
    base_b = np.clip(24.0 + weave * 0.30, 14, 48)
    banner = Image.fromarray(np.dstack([base_r, base_g, base_b]).astype(np.uint8), mode="RGB")
    dr = ImageDraw.Draw(banner)
    # Antique gold border & inner frame
    dr.rectangle([16, 18, bw - 17, bh - 19], outline=(204, 168, 92), width=8)
    dr.rectangle([30, 34, bw - 31, bh - 35], outline=(188, 146, 74), width=3)
    # Warm parchment circular seal medallion in upper-middle + bold brush '酒'
    cx, cy, r = bw // 2, int(bh * 0.44), 124
    dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(232, 220, 192), outline=(198, 158, 82), width=6)
    f_big = ImageFont.truetype(str(FONT_BRUSH), 178)
    f_sm = ImageFont.truetype(str(FONT_BRUSH), 56)
    bbox = dr.textbbox((0, 0), "酒", font=f_big)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    dr.text((cx - tw // 2 - bbox[0], cy - th // 2 - bbox[1] - 4), "酒", font=f_big, fill=(24, 18, 14))
    # Subtle lower vertical caption '醉月'
    for i, ch in enumerate("醉月"):
        bb = dr.textbbox((0, 0), ch, font=f_sm)
        cw = bb[2] - bb[0]
        dr.text((cx - cw // 2 - bb[0], int(bh * 0.67) + i * 68), ch, font=f_sm, fill=(236, 212, 146))
    banner.save(PROP_TEX_DIR / "banner_wine_cal.png")

    # 2. Planked Timber Cargo Crate with seams & dark iron corner brackets (512x512)
    sz = 512
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
    grain = np.sin(yy * 0.28 + np.sin(xx * 0.04) * 3.0) * 10.0 + rng.normal(0.0, 4.0, (sz, sz))
    cr = np.clip(114.0 + grain, 58, 152)
    cg = np.clip(80.0 + grain * 0.72, 40, 112)
    cb = np.clip(50.0 + grain * 0.50, 24, 78)
    crate = Image.fromarray(np.dstack([cr, cg, cb]).astype(np.uint8), mode="RGB")
    cd = ImageDraw.Draw(crate)
    # 5 horizontal plank seams
    for y in range(102, sz, 102):
        cd.rectangle([0, y - 3, sz, y + 3], fill=(42, 28, 18))
    # Outer wooden frame batten & diagonal brace + dark wrought iron corner caps
    cd.rectangle([0, 0, sz - 1, sz - 1], outline=(62, 42, 26), width=34)
    cd.line([(36, 36), (sz - 36, sz - 36)], fill=(78, 54, 34), width=26)
    cd.rectangle([0, 0, sz - 1, sz - 1], outline=(34, 34, 36), width=10)
    for ox, oy in ((0, 0), (sz - 46, 0), (0, sz - 46), (sz - 46, sz - 46)):
        cd.rectangle([ox, oy, ox + 46, oy + 46], fill=(46, 48, 52), outline=(26, 26, 28), width=2)
        cd.ellipse([ox + 16, oy + 16, ox + 30, oy + 30], fill=(82, 84, 86))
    crate.save(PROP_TEX_DIR / "wood_crate_planks.png")

    # 3. Warm Aged Xuan-Paper Scroll Texture (512x512) for CRPG Right-Side Dialogue Scroll
    sz = 512
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / float(sz)
    cloud = 0.5 + 0.5 * np.sin(xx * 6.283 * 2.0 + 0.4) * np.cos(yy * 6.283 * 2.0 + 1.1)
    fiber = rng.normal(0.0, 3.2, (sz, sz)).astype(np.float32)
    pr = np.clip(233.0 - cloud * 10.0 + fiber, 206, 245)
    pg = np.clip(223.0 - cloud * 11.0 + fiber * 0.9, 194, 236)
    pb = np.clip(198.0 - cloud * 13.0 + fiber * 0.8, 168, 214)
    Image.fromarray(np.dstack([pr, pg, pb]).astype(np.uint8), mode="RGB").save(UI_TEX_DIR / "xuan_scroll_paper.png")


def main() -> None:
    import sys
    cids = polish_portraits()
    if "--portraits-only" in sys.argv:
        print(f"R34_PORTRAITS_ONLY_POLISHED: portraits={len(cids)} ({','.join(cids)})")
        return
    msz = trim_world_map_white_borders()
    bake_river_granite_pbr()
    bake_prop_and_ui_textures()
    print(f"R34_ASSETS_POLISHED: portraits={len(cids)} ({','.join(cids)}), map_crop={msz}")


if __name__ == "__main__":
    main()

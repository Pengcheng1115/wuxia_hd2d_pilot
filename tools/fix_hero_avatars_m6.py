#!/usr/bin/env python3
"""M6 R3 P1-4 Precision Hero Avatar & Bust Matting + Framing Unification.

Fixes:
1. subanxia_avatar.png & subanxia_bust.png: Removes ALL enclosed warm-paper pockets
   (hair bun loops, hairpin/tassel enclosures, herb leaf gaps) cleanly up to the ink
   outlines while strictly protecting skin, eyes, white inner collar, silver hairpins,
   tassels, hand, and herb white buds; reframes avatar to unified 1:1 head-and-shoulders
   crop matching shenjuan & luqingshuang.
2. huasanye_avatar.png & huasanye_bust.png: Removes ALL enclosed pure-white pockets
   inside messy hair strands while strictly protecting eyes & skin; fixes over-zoomed
   chin-cropped avatar to unified 1:1 head-and-shoulders framing (27%, 0.5%, 63%, 40%).
3. Exports a side-by-side 4-hero QA contact sheet on authentic B2 dark teal UI backing
   for visual verification.
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PORT_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"
QA_OUT = ROOT / "deliverables" / "m6_shots" / "_hero_avatars_qa.png"


def make_antique_backdrop(w: int, h: int, warm: bool = True) -> Image.Image:
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / max(1, w - 1)) * 2.0 - 1.0
    ny = (yy / max(1, h - 1)) * 2.0 - 1.0
    rad = np.clip(np.sqrt(nx * nx * 0.9 + (ny + 0.15) * (ny + 0.15) * 0.9), 0.0, 1.35)
    if warm:
        c_in = np.array([68.0, 58.0, 45.0], dtype=np.float32)
        c_out = np.array([25.0, 22.0, 18.0], dtype=np.float32)
    else:
        c_in = np.array([58.0, 52.0, 42.0], dtype=np.float32)
        c_out = np.array([22.0, 20.0, 18.0], dtype=np.float32)
    t = np.clip(rad / 1.25, 0.0, 1.0)[..., None]
    rgb = c_in * (1.0 - t) + c_out * t
    rng = np.random.default_rng(77)
    grain = rng.normal(0.0, 2.0, (h, w, 1)).astype(np.float32)
    rgb = np.clip(rgb + grain, 0, 255).astype(np.uint8)
    return Image.fromarray(rgb, mode="RGB").convert("RGBA")


def floodfill_border_bg(arr_rgb: np.ndarray, bg_rgb: np.ndarray, dist_thresh: float) -> np.ndarray:
    h, w, _ = arr_rgb.shape
    diff = np.linalg.norm(arr_rgb.astype(np.float32) - bg_rgb[None, None, :], axis=2)
    cand = diff <= dist_thresh
    bg = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if cand[0, x]:
            bg[0, x] = True
            q.append((0, x))
        if cand[h - 1, x] and not bg[h - 1, x]:
            bg[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if cand[y, 0] and not bg[y, 0]:
            bg[y, 0] = True
            q.append((y, 0))
        if cand[y, w - 1] and not bg[y, w - 1]:
            bg[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and cand[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))
    return bg


def clear_enclosed_paper_components(
    arr_rgb: np.ndarray,
    bg_mask: np.ndarray,
    bg_rgb: np.ndarray,
    dist_thresh: float,
    protect_boxes_norm: list[tuple[float, float, float, float]],
    search_boxes_norm: list[tuple[float, float, float, float]] | None = None,
    min_px: int = 10,
    max_sat: float = 28.0,
) -> tuple[np.ndarray, int]:
    """Find ink-enclosed paper-colored connected components that do NOT touch any
    protected region (face/neck/collar/hand/eyes/flowers) and add them to bg_mask.
    """
    h, w, _ = arr_rgb.shape
    f_rgb = arr_rgb.astype(np.float32)
    diff = np.linalg.norm(f_rgb - bg_rgb[None, None, :], axis=2)
    sat = f_rgb.max(axis=2) - f_rgb.min(axis=2)
    cand = (~bg_mask) & (diff <= dist_thresh) & (sat <= max_sat)

    prot = np.zeros((h, w), dtype=bool)
    for x0, y0, x1, y1 in protect_boxes_norm:
        prot[max(0, int(y0 * h)) : min(h, int(y1 * h)), max(0, int(x0 * w)) : min(w, int(x1 * w))] = True

    allowed = np.ones((h, w), dtype=bool)
    if search_boxes_norm is not None:
        allowed[:] = False
        for x0, y0, x1, y1 in search_boxes_norm:
            allowed[max(0, int(y0 * h)) : min(h, int(y1 * h)), max(0, int(x0 * w)) : min(w, int(x1 * w))] = True

    visited = np.zeros((h, w), dtype=bool)
    out_bg = bg_mask.copy()
    removed_px = 0

    ys, xs = np.where(cand & allowed & (~prot))
    for sy, sx in zip(ys.tolist(), xs.tolist()):
        if visited[sy, sx] or out_bg[sy, sx]:
            continue
        comp: list[tuple[int, int]] = []
        touches_prot = False
        q: deque[tuple[int, int]] = deque([(sy, sx)])
        visited[sy, sx] = True
        while q:
            cy, cx = q.popleft()
            if prot[cy, cx]:
                touches_prot = True
            comp.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and cand[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))
        if (not touches_prot) and len(comp) >= min_px:
            # Verify median color of component is truly close to paper
            med_d = float(np.median([diff[py, px] for py, px in comp]))
            if med_d <= dist_thresh * 0.72:
                for py, px in comp:
                    out_bg[py, px] = True
                removed_px += len(comp)

    return out_bg, removed_px


def build_clean_rgba(arr_rgb: np.ndarray, bg_mask: np.ndarray, bg_rgb: np.ndarray, aggressive_defringe: bool = False) -> Image.Image:
    """Convert RGB + binary bg_mask into clean anti-aliased, color-decontaminated RGBA with ZERO dark-UI white halo."""
    h, w, _ = arr_rgb.shape
    f_rgb = arr_rgb.astype(np.float32)
    alpha = np.where(bg_mask, 0.0, 255.0).astype(np.float32)

    diff = np.linalg.norm(f_rgb - bg_rgb[None, None, :], axis=2)
    sat = f_rgb.max(axis=2) - f_rgb.min(axis=2)
    luma = f_rgb[:, :, 0] * 0.299 + f_rgb[:, :, 1] * 0.587 + f_rgb[:, :, 2] * 0.114

    def _dil(m: np.ndarray) -> np.ndarray:
        d = np.zeros_like(m)
        d[1:, :] |= m[:-1, :]
        d[:-1, :] |= m[1:, :]
        d[:, 1:] |= m[:, :-1]
        d[:, :-1] |= m[:, 1:]
        return d

    # Pass 1: Strip 1px..2px bright paper-colored AA halo pixels bordering removed bg
    b1 = _dil(bg_mask) & (~bg_mask)
    h1_thresh = 108.0 if aggressive_defringe else 62.0
    h1_sat = 44.0 if aggressive_defringe else 34.0
    halo1 = b1 & (diff <= h1_thresh) & (sat <= h1_sat)
    if aggressive_defringe:
        # Remove nearly-white outer AA dust cleanly & feather remaining hair fringe
        alpha[halo1 & (diff <= 58.0)] = 0.0
        mid1 = halo1 & (diff > 58.0)
        alpha[mid1] = np.clip((diff[mid1] - 58.0) / 50.0, 0.0, 1.0) * 255.0
    else:
        alpha[halo1] = np.clip((diff[halo1] - 20.0) / 42.0, 0.0, 1.0) * 255.0

    # Pass 2: Second ring decontamination (color un-premultiplication against white paper bg!)
    edge_any = bg_mask | (alpha < 210.0)
    b2 = _dil(edge_any) & (~bg_mask)
    rim_thresh = 135.0 if aggressive_defringe else 72.0
    rim2 = b2 & (diff <= rim_thresh) & (sat <= (46.0 if aggressive_defringe else 32.0))

    # Compute local solid-interior dark reference color via 5x5 min-like median filter on solid fg pixels
    solid_fg = (~bg_mask) & (alpha >= 235.0) & (~rim2)
    # Propagate nearest solid interior ink/hair color outward 3px to completely replace white paper bleed!
    prop_rgb = f_rgb.copy()
    valid_p = solid_fg.copy()
    for _ in range(4):
        need = (~valid_p) & (~bg_mask)
        if not need.any():
            break
        acc = np.zeros_like(prop_rgb)
        cnt = np.zeros((h, w), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            sy0 = max(0, -dy); sy1 = min(h, h - dy)
            sx0 = max(0, -dx); sx1 = min(w, w - dx)
            ty0 = max(0, dy);  ty1 = min(h, h + dy)
            tx0 = max(0, dx);  tx1 = min(w, w + dx)
            vm = valid_p[sy0:sy1, sx0:sx1]
            acc[ty0:ty1, tx0:tx1][vm] += prop_rgb[sy0:sy1, sx0:sx1][vm]
            cnt[ty0:ty1, tx0:tx1][vm] += 1.0
        fill_now = need & (cnt > 0.0)
        prop_rgb[fill_now] = acc[fill_now] / cnt[fill_now, None]
        valid_p |= fill_now

    # Replace halo/rim RGB with clean interior-propagated dark color (eliminates ALL grey/white hair halos on dark UI!)
    decontam = (b1 | rim2) & (~bg_mask) & ((alpha < 245.0) | ((luma > 135.0) & (sat <= 42.0)))
    blend_w = np.where(alpha < 210.0, 0.92, 0.68)[..., None]
    f_rgb = np.where(decontam[..., None], f_rgb * (1.0 - blend_w) + prop_rgb * blend_w, f_rgb)
    if aggressive_defringe:
        # Strong color decontamination on bright low-sat outer wisps & top hair strands (preserves alpha silhouette while eliminating ALL grey/white halo!)
        wisp = b2 & (~bg_mask) & (luma > 120.0) & (sat <= 44.0)
        f_rgb[wisp] = np.minimum(f_rgb[wisp], prop_rgb[wisp] * 0.85)
        alpha[wisp & (diff < 78.0)] = np.minimum(alpha[wisp & (diff < 78.0)], 110.0)
        # Hair-zone dark-ink pull (y < 44% outside face box x in [0.39..0.51], y in [0.14..0.29]):
        # Pull ALL semi-transparent or bright-rim outer hair pixels straight to dark ink-brown (#1e1916)
        yy_n = (np.arange(h, dtype=np.float32) / max(1, h))[:, None]
        xx_n = (np.arange(w, dtype=np.float32) / max(1, w))[None, :]
        in_face = (xx_n >= 0.385) & (xx_n <= 0.515) & (yy_n >= 0.135) & (yy_n <= 0.295)
        in_hair_zone = (yy_n <= 0.44) & (~in_face)
        b3 = _dil(b2 | bg_mask) & (~bg_mask)
        hair_rim = in_hair_zone & (b1 | b2 | b3 | (alpha < 250.0)) & (~bg_mask)
        # Replace contaminated light-grey hair AA with authentic dark ink-brown hair color
        dark_hair = np.array([26.0, 22.0, 20.0], dtype=np.float32)
        bright_hair_rim = hair_rim & ((alpha < 248.0) | ((luma > 88.0) & (sat <= 46.0)))
        # Compute clean alpha from brightness for wispy semi-transparent hair tips so white-bg bleed never glows
        pull_w = np.where(alpha < 220.0, 0.96, np.clip((luma - 72.0) / 85.0, 0.0, 0.92))[..., None]
        f_rgb = np.where(bright_hair_rim[..., None], f_rgb * (1.0 - pull_w) + dark_hair * pull_w, f_rgb)
        # Prune faint isolated alpha dust (<28)
        alpha[hair_rim & (alpha < 28.0)] = 0.0

    # Subtle 0.4px alpha feather for crisp non-jagged edge
    a_img = Image.fromarray(np.clip(alpha, 0, 255).astype(np.uint8), mode="L")
    a_blur = np.array(a_img.filter(ImageFilter.GaussianBlur(0.40)), dtype=np.float32)
    alpha = np.where(bg_mask | (alpha <= 4.0), 0.0, np.minimum(alpha, a_blur + 16.0))

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(f_rgb, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(alpha, 0, 255).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def save_bust_from_rgba(
    rgba: Image.Image,
    crop_norm: tuple[float, float, float, float],
    out_path: Path,
    fade_sides: bool = False,
    fade_bottom_px: int = 12,
    lower_side_taper_y_frac: float = 0.0,
) -> None:
    w, h = rgba.size
    x0 = max(0, int(round(crop_norm[0] * w)))
    y0 = max(0, int(round(crop_norm[1] * h)))
    x1 = min(w, int(round(crop_norm[2] * w)))
    y1 = min(h, int(round(crop_norm[3] * h)))
    crop_b = rgba.crop((x0, y0, x1, y1))

    tw, th = 480, 600
    scale = min((tw * 0.96) / max(1, crop_b.width), (th * 0.92) / max(1, crop_b.height))
    nw, nh = max(1, int(round(crop_b.width * scale))), max(1, int(round(crop_b.height * scale)))
    resized = crop_b.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    px0 = (tw - nw) // 2
    py0 = th - nh
    canvas.paste(resized, (px0, py0), resized)
    b_arr = np.array(canvas, dtype=np.float32)
    # Crisp short bottom alpha taper (no wide grey fog mist!)
    for row_i in range(fade_bottom_px):
        fac = (row_i / float(max(1, fade_bottom_px))) ** 1.35
        b_arr[th - 1 - row_i, :, 3] *= fac
    if fade_sides:
        fade_w = 22
        y_start = int(round(th * lower_side_taper_y_frac))
        for col_i in range(fade_w):
            fac = (col_i / float(fade_w)) ** 1.25
            b_arr[y_start:, px0 + col_i, 3] *= fac
            b_arr[y_start:, px0 + nw - 1 - col_i, 3] *= fac
    Image.fromarray(np.clip(b_arr, 0, 255).astype(np.uint8), mode="RGBA").save(out_path)


def save_avatar_from_rgba(rgba: Image.Image, crop_px: tuple[int, int, int, int], out_path: Path) -> None:
    crop_a = rgba.crop(crop_px).resize((160, 160), Image.Resampling.LANCZOS)
    bg = make_antique_backdrop(160, 160, warm=True)
    bg.alpha_composite(crop_a)
    # Gentle warm highlight knee so pale porcelain skin sits naturally in dark B2 iron frames
    arr = np.array(bg.convert("RGB"), dtype=np.float32)
    luma = arr[:, :, 0] * 0.299 + arr[:, :, 1] * 0.587 + arr[:, :, 2] * 0.114
    knee, max_v = 198.0, 226.0
    over = np.maximum(luma - knee, 0.0)
    span = max_v - knee
    new_luma = np.where(luma > knee, knee + span * (1.0 - np.exp(-over / span)), luma)
    scale = np.where(luma > 1.0, new_luma / np.maximum(luma, 1.0), 1.0)[..., None]
    out = np.clip(arr * scale, 0, 255).astype(np.uint8)
    Image.fromarray(out, mode="RGB").save(out_path)


def process_subanxia() -> None:
    im = Image.open(PORT_DIR / "subanxia_portrait.png").convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    bg_rgb = np.median(arr[10:80, 10:80].reshape(-1, 3), axis=0).astype(np.float32)
    bg = floodfill_border_bg(arr, bg_rgb, dist_thresh=32.0)

    # Strictly inside ink outlines so the enclosed left hairpin-tassel pocket (x=0.22..0.44) NEVER touches protect_boxes!
    protect_boxes = [
        (0.48, 0.25, 0.67, 0.43),  # Inner face, eyes, nose, lips, right ear (strictly right of left-cheek ink outline!)
        (0.46, 0.43, 0.62, 0.64),  # Neck & white V-shaped inner collar
        (0.56, 0.70, 0.74, 0.92),  # Forearm white inner sleeve lining
        (0.76, 0.49, 0.91, 0.63),  # Raised right hand / fingers
        (0.10, 0.57, 0.17, 0.64),  # Small white herb blossom buds on basket twig
    ]
    # Pass 1: Clear ALL ink-enclosed warm-paper pockets across entire portrait (including big left hairpin/tassel pocket & herb leaf gaps!)
    bg, cleared1 = clear_enclosed_paper_components(
        arr, bg, bg_rgb, dist_thresh=38.0, protect_boxes_norm=protect_boxes,
        search_boxes_norm=None, min_px=4, max_sat=30.0
    )
    # Pass 2: Clean tiny bright paper/grey specks strictly inside the herb/tassel gap zones
    bg, cleared2 = clear_enclosed_paper_components(
        arr, bg, bg_rgb, dist_thresh=52.0, protect_boxes_norm=protect_boxes,
        search_boxes_norm=[(0.14, 0.16, 0.45, 0.68), (0.68, 0.16, 0.84, 0.45)],
        min_px=1, max_sat=24.0
    )
    rgba = build_clean_rgba(arr, bg, bg_rgb, aggressive_defringe=False)

    # Unified 1:1 head-and-shoulders crop (13%, 0%, 88%, 56% -> exact 672x672 square!)
    x0, y0 = int(round(0.13 * w)), 0
    side = 672
    save_avatar_from_rgba(rgba, (x0, y0, x0 + side, y0 + side), PORT_DIR / "subanxia_avatar.png")

    # Repair the warm off-white folded inner-sleeve artifact on high-res 896x1200 RGBA BEFORE resizing!
    # Exact region identified on raw portrait: x=492..612, y=832..1130 (thumb-like cuff at 538..598, 836..946 + hanging white sleeve down to 1125).
    rgba_bust = np.array(rgba, dtype=np.float32)
    rng = np.random.default_rng(108)
    # Pre-sample authentic peacock-emerald jade silk colors from her left robe (x=330..450, y=830..1080)
    jade_roi = rgba_bust[830:1080, 330:450]
    jr, jg, jb, ja = jade_roi[:, :, 0], jade_roi[:, :, 1], jade_roi[:, :, 2], jade_roi[:, :, 3]
    j_luma = jr * 0.299 + jg * 0.587 + jb * 0.114
    true_jade_mask = (ja > 230) & ((jg - jr) >= 24.0) & (j_luma >= 42.0) & (j_luma <= 125.0)
    jade_base = np.median(jade_roi[true_jade_mask][:, :3], axis=0) if true_jade_mask.sum() > 50 else np.array([17.0, 93.0, 77.0], dtype=np.float32)

    # Identify all warm off-white inner sleeve pixels inside (486..616, 830..1135)
    roi_y0, roi_y1, roi_x0, roi_x1 = 830, 1135, 486, 616
    sub_r = rgba_bust[roi_y0:roi_y1, roi_x0:roi_x1]
    sr, sg, sb_c, sa = sub_r[:, :, 0], sub_r[:, :, 1], sub_r[:, :, 2], sub_r[:, :, 3]
    s_luma = sr * 0.299 + sg * 0.587 + sb_c * 0.114
    # Off-white sleeve pixels are bright & non-emerald (g - r < 22)
    white_sl = (sa > 30) & (s_luma > 108.0) & ((sg - sr) < 22.0)
    # Fill horizontally between leftmost & rightmost white-sleeve pixel per scanline (captures inner dark fold lines cleanly)
    sleeve_mask = np.zeros_like(white_sl)
    for ly in range(white_sl.shape[0]):
        xs_w = np.where(white_sl[ly])[0]
        if len(xs_w) >= 3:
            lx0 = max(0, int(xs_w[0]) - 5)
            lx1 = min(white_sl.shape[1] - 1, int(xs_w[-1]) + 5)
            # Protect dark-grey waist sash at right side (global x >= 594, y >= 972)
            gy = roi_y0 + ly
            if gy >= 972:
                lx1 = min(lx1, 594 - roi_x0)
            if lx1 >= lx0:
                sleeve_mask[ly, lx0 : lx1 + 1] = True
    # Slight vertical dilation (3px) to swallow the dark outline of the removed white cuff cleanly
    sm_dil = sleeve_mask.copy()
    for _ in range(3):
        n_m = sm_dil.copy()
        n_m[1:, :] |= sm_dil[:-1, :]
        n_m[:-1, :] |= sm_dil[1:, :]
        sm_dil = n_m
    # Only paint where original portrait was opaque (never paint over transparent background)
    paint_mask = sm_dil & (sa > 40)

    # Smooth feather mask via GaussianBlur on paint_mask
    pm_img = Image.fromarray((paint_mask.astype(np.uint8) * 255), mode="L")
    pm_soft = np.array(pm_img.filter(ImageFilter.GaussianBlur(2.2)), dtype=np.float32) / 255.0
    pm_blend = np.where(paint_mask, np.maximum(pm_soft, 0.94), pm_soft)

    # Paint hand-painted emerald-jade crossed-robe silk texture matching surrounding garment + subtle watercolor grain
    yy_l, xx_l = np.mgrid[0 : (roi_y1 - roi_y0), 0 : (roi_x1 - roi_x0)].astype(np.float32)
    # Row-wise authentic jade tint sampled from left jade sleeve (x=340..445)
    for ly in range(roi_y1 - roi_y0):
        gy = roi_y0 + ly
        row_j = rgba_bust[gy, 340:445]
        rl = row_j[:, 0] * 0.299 + row_j[:, 1] * 0.587 + row_j[:, 2] * 0.114
        rm = (row_j[:, 3] > 230) & ((row_j[:, 1] - row_j[:, 0]) >= 24.0) & (rl >= 42.0) & (rl <= 125.0)
        row_col = np.median(row_j[rm][:, :3], axis=0) if rm.sum() >= 12 else jade_base
        # Gentle organic diagonal silk drape waves matching crossed-collar kimono robe
        xs_f = np.arange(roi_x1 - roi_x0, dtype=np.float32)
        diag = (xs_f * 0.055 + ly * 0.022)
        drape = 0.88 + 0.14 * np.sin(diag) + 0.06 * np.cos(diag * 2.1 + 0.8)
        # Subtle shadow deepening near right waist sash / crossed lapel seam
        seam_sh = 1.0 - 0.16 * np.exp(-((xs_f - 102.0) / 18.0) ** 2)
        grain = rng.normal(0.0, 2.2, (roi_x1 - roi_x0, 3)).astype(np.float32)
        synth = np.clip(row_col[None, :] * (drape * seam_sh)[:, None] + grain, 0, 255)
        b_w = pm_blend[ly, :, None]
        rgba_bust[gy, roi_x0:roi_x1, :3] = rgba_bust[gy, roi_x0:roi_x1, :3] * (1.0 - b_w) + synth * b_w

    rgba_clean_bust = Image.fromarray(np.clip(rgba_bust, 0, 255).astype(np.uint8), mode="RGBA")
    bust_out = PORT_DIR / "subanxia_bust.png"
    save_bust_from_rgba(rgba_clean_bust, (0.04, 0.02, 0.97, 0.99), bust_out, fade_sides=False, fade_bottom_px=10)
    # Clean stray detached specks in lower-left corner of subanxia_bust
    sb = np.array(Image.open(bust_out).convert("RGBA"), dtype=np.float32)
    ll = sb[518:574, 110:226]
    sb[518:574, 110:226, 3] = np.where((ll[:, :, 3] > 0) & (ll[:, :, 3] < 185), 0.0, ll[:, :, 3])
    sb[532:572, 148:220, 3] = np.where(sb[532:572, 148:220, 3] < 230, 0.0, sb[532:572, 148:220, 3])
    Image.fromarray(np.clip(sb, 0, 255).astype(np.uint8), mode="RGBA").save(bust_out)
    print(f"[subanxia] bg_rgb={bg_rgb.astype(int).tolist()} enclosed_cleared={cleared1}+{cleared2}px jade_base={jade_base.astype(int).tolist()} repaired_px={int(paint_mask.sum())}")


def process_huasanye() -> None:
    im = Image.open(PORT_DIR / "huasanye_portrait.png").convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    # Sample uniform warm rice-paper corners (top-left & top-right)
    corners = np.concatenate([
        arr[8:56, 8:56].reshape(-1, 3),
        arr[8:56, w - 56 : w - 8].reshape(-1, 3),
    ], axis=0)
    bg_rgb = np.median(corners, axis=0).astype(np.float32)
    # Tight paper floodfill threshold (24.0) preserves pale porcelain skin (#ECE5DC) strictly inside black ink outlines
    bg = floodfill_border_bg(arr, bg_rgb, dist_thresh=24.0)

    # Strictly protect face, eyes, neck, collar, and right hand holding the iron folding fan
    protect_boxes = [
        (0.38, 0.20, 0.65, 0.45),  # Face, eyes, nose, smirk, jawline
        (0.43, 0.43, 0.61, 0.56),  # Neck & inner collar
        (0.34, 0.52, 0.68, 0.74),  # Hand & folding fan ribs
    ]
    bg, cleared1 = clear_enclosed_paper_components(
        arr, bg, bg_rgb, dist_thresh=26.0, protect_boxes_norm=protect_boxes,
        search_boxes_norm=None, min_px=6, max_sat=24.0
    )
    bg, cleared2 = clear_enclosed_paper_components(
        arr, bg, bg_rgb, dist_thresh=34.0, protect_boxes_norm=protect_boxes,
        search_boxes_norm=[(0.24, 0.04, 0.78, 0.42)],
        min_px=3, max_sat=22.0
    )
    rgba = build_clean_rgba(arr, bg, bg_rgb, aggressive_defringe=False)

    # Unified 1:1 head-and-shoulders crop (1.21x tighter zoom matching Shen Juan, Su Banxia & Lu Qingshuang head scale!)
    side = int(round(0.56 * w))  # ~502px square on 896x1200 portrait
    x0 = max(0, min(w - side, int(round(0.525 * w - side * 0.5))))
    y0 = max(0, int(round(0.018 * h)))
    save_avatar_from_rgba(rgba, (x0, y0, x0 + side, y0 + side), PORT_DIR / "huasanye_avatar.png")

    # Unified 480x600 RGBA transparent bust scaled ~1.18x & lifted to match Shen/Su/Lu bun-top & eye-line height!
    bust_h_out = PORT_DIR / "huasanye_bust.png"
    x0b = int(round(0.125 * w))
    y0b = int(round(0.032 * h))
    x1b = int(round(0.905 * w))
    y1b = int(round(0.880 * h))
    crop_b = rgba.crop((x0b, y0b, x1b, y1b))
    tw, th = 480, 600
    scale = min((tw * 0.96) / max(1, crop_b.width), (th * 0.955) / max(1, crop_b.height))
    nw, nh = max(1, int(round(crop_b.width * scale))), max(1, int(round(crop_b.height * scale)))
    resized = crop_b.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    px0 = (tw - nw) // 2
    py0 = max(0, int(round(th * 0.035)))
    canvas.paste(resized, (px0, py0), resized)
    b_arr = np.array(canvas, dtype=np.float32)
    for row_i in range(22):
        fac = (row_i / 22.0) ** 1.35
        b_arr[th - 1 - row_i, :, 3] *= fac
    Image.fromarray(np.clip(b_arr, 0, 255).astype(np.uint8), mode="RGBA").save(bust_h_out)
    print(f"[huasanye] size={w}x{h} bg_rgb={bg_rgb.astype(int).tolist()} enclosed_cleared={cleared1}+{cleared2}px avatar_crop=({x0},{y0},{x0+side},{y0+side}) bust={nw}x{nh}@({px0},{py0})")


def build_qa_sheet() -> None:
    heroes = ["shenjuan", "subanxia", "luqingshuang", "huasanye"]
    # Authentic B2 deep teal UI frame background (RGB 10, 24, 30)
    sheet = Image.new("RGB", (4 * 240 + 40, 240 + 320 + 60), (10, 24, 30))
    draw = ImageDraw.Draw(sheet)
    for idx, cid in enumerate(heroes):
        bx = 20 + idx * 240
        av = Image.open(PORT_DIR / f"{cid}_avatar.png").convert("RGB").resize((200, 200), Image.Resampling.LANCZOS)
        # Gold border frame like B2 HUD card
        draw.rectangle([bx + 18, 22, bx + 221, 225], outline=(188, 152, 86), width=2)
        sheet.paste(av, (bx + 20, 24))

        # Bust composited onto B2 deep teal backdrop to expose ANY white pocket immediately!
        bust = Image.open(PORT_DIR / f"{cid}_bust.png").convert("RGBA").resize((220, 275), Image.Resampling.LANCZOS)
        b_bg = Image.new("RGBA", (220, 275), (14, 32, 40, 255))
        b_bg.alpha_composite(bust)
        draw.rectangle([bx + 8, 258, bx + 231, 536], outline=(104, 140, 146), width=1)
        sheet.paste(b_bg.convert("RGB"), (bx + 10, 260))

    QA_OUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(QA_OUT)
    print(f"[QA SHEET] saved -> {QA_OUT}")


if __name__ == "__main__":
    import sys
    only = sys.argv[1] if len(sys.argv) > 1 else "all"
    if only in ("all", "subanxia"):
        process_subanxia()
    if only in ("all", "huasanye"):
        process_huasanye()
    build_qa_sheet()

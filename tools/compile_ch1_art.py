#!/usr/bin/env python3
"""《青溪寒刃》第一章 (M7 · 烟雨画舫渡) 美术管线编译器、M6 苏半夏立绘修瑕与字库核验工具。

Features:
  1. --downloads-dir <dir>: Auto-discover & ingest Google Flow Chapter 1 assets:
     - 4 new Gongbi NPC portraits (liqi_assassin, liu_ruyan, hu_banxian, yan_tieyi)
       (+ optional yinjiuniang if supplied) -> clean transparent *_bust.png (480x600),
       unified head-and-shoulders *_avatar.png (160x160), normalized *_portrait.png
       in godot_project/assets/characters/portraits/.
     - 5 Chapter 1 5-view turnaround plates (yinjiuniang, liqi_assassin, liu_ruyan,
       hu_banxian, yan_tieyi) -> staged to tools/prologue_raw/sprites_5view/,
       auto-verified panel orientation in tools/prologue_raw/panel_policies.json,
       compiled via build_wuxia_8dir_sprites.py into 512x1280 8-dir sheets + normal + ORM
       in godot_project/assets/sprites/wuxia_8dir/ with strict facing/grounding/0-magenta QA.
     - Chapter 1 Story CG (cg_ch1_01_yanyu_boat.png) -> center-cropped & scaled to exact
       1600x900 16:9 full-bleed (0 black/white bars) in godot_project/assets/cg/.
     - Visual Recognition Gate Board: deliverables/ch1_shots/ch1_chars_recognition_board.png.
  2. --fix-subanxia-bust: Surgically repair M6 art P2 on subanxia_bust.png (removes chest
     smear/cutout hole & reconstructs continuous Gongbi emerald lapel + waist sash cleanly
     from high-res subanxia_portrait.png, backing up original first & writing before/after QA
     comparison to deliverables/ch1_shots/_subanxia_bust_fix_qa.png).
  3. --check-ch1-fonts: Verify LXGWWenKaiGB-Medium.ttf has 0 missing glyphs across
     crpg_ch1_yanyu.json and Chapter 1 scripts.

Usage:
  python tools/compile_ch1_art.py --fix-subanxia-bust
  python tools/compile_ch1_art.py --downloads-dir <path>
  python tools/compile_ch1_art.py --downloads-dir <path> --map liu_ruyan_portrait=foo.jpg
  python tools/compile_ch1_art.py --check-ch1-fonts
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import struct
import subprocess
import sys
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
TOOLS_DIR = ROOT / "tools"
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import build_wuxia_8dir_sprites as b8  # noqa: E402
import fix_hero_avatars_m6 as m6_mat  # noqa: E402

RAW_5V_DIR = ROOT / "tools" / "prologue_raw" / "sprites_5view"
POLICY_JSON = ROOT / "tools" / "prologue_raw" / "panel_policies.json"
PORT_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"
SPRITE_OUT = ROOT / "godot_project" / "assets" / "sprites" / "wuxia_8dir"
CG_OUT_DIR = ROOT / "godot_project" / "assets" / "cg"
CH1_SHOTS_DIR = ROOT / "deliverables" / "ch1_shots"
BACKUP_DIR = ROOT / "deliverables" / "backup_m6_portraits"
FONT_MEDIUM = ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf"

RECOGNITION_BOARD_OUT = CH1_SHOTS_DIR / "ch1_chars_recognition_board.png"
SUBANXIA_QA_OUT = CH1_SHOTS_DIR / "_subanxia_bust_fix_qa.png"
CH1_CG_NAME = "cg_ch1_01_yanyu_boat.png"

CELL_W, CELL_H = 128, 160
SOLE_Y = 155
IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}

CH1_PORTRAIT_NPCS: list[str] = [
    "liqi_assassin",
    "liu_ruyan",
    "hu_banxian",
    "yan_tieyi",
]

CH1_SPRITE_ARCHS: list[tuple[str, str, str]] = [
    ("yinjiuniang", "殷九娘·血衣楼暗刺", "玄黑暗红刺客劲装 + 双血匕 · h=133"),
    ("liqi_assassin", "血刃厉七·血衣执事", "血红滚边黑披风 + 血刃弯刀 · h=140"),
    ("liu_ruyan", "柳如烟·听月画舫花魁", "烟霞锦缎水袖长裙 + 团扇步摇 · h=131"),
    ("hu_banxian", "胡半仙·无影当行掌柜", "暗紫褐长袍瓜皮帽 + 玉扳指算盘 · h=136"),
    ("yan_tieyi", "严铁衣·提刑司水闸暗探", "墨青铁甲飞鱼服 + 重弩铁锏 · h=141"),
]

CH1_ARCH_IDS: list[str] = [a for a, _, _ in CH1_SPRITE_ARCHS]

# Keyword aliases to auto-match Google Flow descriptive filenames if not strictly prefixed
NAME_KEYWORDS: dict[str, list[str]] = {
    "yinjiuniang": ["yinjiuniang", "yin_jiuniang", "jiuniang", "yin", "殷九娘"],
    "liqi_assassin": ["liqi_assassin", "liqi", "li_qi", "blood_blade", "bloodblade", "厉七", "血刃"],
    "liu_ruyan": ["liu_ruyan", "liuruyan", "ruyan", "courtesan", "huakui", "柳如烟", "花魁"],
    "hu_banxian": ["hu_banxian", "hubanxian", "banxian", "pawnshop", "pawnbroker", "胡半仙", "当行"],
    "yan_tieyi": ["yan_tieyi", "yantieyi", "tieyi", "watergate", "tixingsi", "严铁衣", "水闸"],
    "cg_ch1_01_yanyu_boat": ["cg_ch1", "yanyu_boat", "yanyu_cg", "flower_boat", "pleasure_boat", "画舫", "烟雨"],
}


def _load_font(sz: int):
    for p in [
        FONT_MEDIUM,
        ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Regular.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
    ]:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), sz)
            except OSError:
                pass
    return ImageFont.load_default()


def _dilate_4(mask: np.ndarray, iters: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(iters):
        nxt = out.copy()
        nxt[1:, :] |= out[:-1, :]
        nxt[:-1, :] |= out[1:, :]
        nxt[:, 1:] |= out[:, :-1]
        nxt[:, :-1] |= out[:, 1:]
        out = nxt
    return out


# ─────────────────────────────────────────────────────────────────────────────
# 1. M6 Art P2 Fix: Subanxia Bust Chest/Lapel Reconstruction (Zero Smear/Hole)
# ─────────────────────────────────────────────────────────────────────────────

def _lapel_left_x(y: float) -> float:
    """Exact continuation of Subanxia's left brocade lapel outer ink edge (measured x=555 at y=820)."""
    t = max(0.0, (y - 820.0) / 165.0)
    return 555.0 - 46.0 * t - 8.0 * (t * t)


def _lapel_right_x(y: float) -> float:
    """Right brocade lapel piping curve observed directly on subanxia_portrait.png (x=622 at y=820)."""
    t = max(0.0, (y - 820.0) / 165.0)
    return 622.0 - 46.0 * t - 9.0 * (t * t)


def _mirror_idx(idx: int, length: int) -> int:
    if length <= 1:
        return 0
    period = 2 * (length - 1)
    m = idx % period
    return m if m < length else (period - m)


def fix_subanxia_bust() -> dict[str, Any]:
    """Rebuild subanxia_bust.png cleanly from high-res subanxia_portrait.png (896x1200):
    - Backs up the existing M6 subanxia_bust.png once to deliverables/backup_m6_portraits/.
    - Eliminates BOTH the dark blurry green patch AND the jagged transparent torso cutout hole
      created when the hanging white sleeve merged into bottom paper during border floodfill.
    - Reconstructs authentic Gongbi embroidered emerald brocade lapel (cloned & curve-warped from
      her own collar right above y=745..825), smooth emerald silk robe folds to the left, continuous
      charcoal-grey watercolor waist sash, and soft ink-wash lower hem fade with 0 stray specks.
    - Exports side-by-side Before vs After QA comparison to deliverables/ch1_shots/_subanxia_bust_fix_qa.png.
    """
    port_path = PORT_DIR / "subanxia_portrait.png"
    bust_path = PORT_DIR / "subanxia_bust.png"
    if not port_path.exists():
        raise FileNotFoundError(f"Missing {port_path}")

    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    backup_bust = BACKUP_DIR / "subanxia_bust_m6_orig.png"
    if bust_path.exists() and not backup_bust.exists():
        shutil.copy2(bust_path, backup_bust)
        print(f"[BACKUP] Saved original M6 subanxia_bust.png -> {backup_bust}")

    before_im = Image.open(backup_bust if backup_bust.exists() else bust_path).convert("RGBA")

    # Step 1: Load 896x1200 Gongbi portrait RGB and reconstruct chest lapel / sleeve area cleanly BEFORE matting
    im_port = Image.open(port_path).convert("RGB")
    arr = np.array(im_port, dtype=np.uint8)
    h, w, _ = arr.shape
    bg_rgb = np.median(arr[10:80, 10:80].reshape(-1, 3), axis=0).astype(np.float32)

    work = arr.astype(np.float32).copy()
    rng = np.random.default_rng(2026)

    # Identify the exact chest artifact zone (white thumb cuff + hanging white inner sleeve + its ink edges)
    roi_y0, roi_y1 = 824, 1134
    roi_x0, roi_x1 = 480, 620
    sub = work[roi_y0:roi_y1, roi_x0:roi_x1]
    sr, sg, sb = sub[:, :, 0], sub[:, :, 1], sub[:, :, 2]
    s_luma = sr * 0.299 + sg * 0.587 + sb * 0.114
    is_white_sleeve = (s_luma > 106.0) & ((sg - sr) < 24.0)

    art_mask = np.zeros((h, w), dtype=bool)
    for gy in range(roi_y0, roi_y1):
        ly = gy - roi_y0
        rx_edge = _lapel_right_x(float(gy))
        x_cap = int(round(rx_edge - 3.0)) if gy < 974 else 600
        x_cap_l = max(0, min(roi_x1 - roi_x0, x_cap - roi_x0))
        row_ws = is_white_sleeve[ly, :x_cap_l]
        xs_w = np.where(row_ws)[0]
        if len(xs_w) >= 3:
            lx0 = max(0, int(xs_w[0]) - 8)
            lx1 = min(x_cap_l - 1, int(xs_w[-1]) + 7)
            if lx1 >= lx0:
                art_mask[gy, roi_x0 + lx0 : roi_x0 + lx1 + 1] = True

    # Also include the narrow ink-lined valley inside the artifact (y=925..1065)
    for gy in range(925, 1065):
        lx_l = int(round(_lapel_left_x(float(gy)))) - 12
        lx_r = min(600, int(round(_lapel_right_x(float(gy)))) - 4)
        if lx_r > lx_l:
            art_mask[gy, lx_l : lx_r + 1] = True

    # Expand 4px inside y=[824..1058] to absorb all residual ink outlines of the removed white cuff
    art_torso = art_mask.copy()
    art_torso[1058:, :] = False
    art_torso = _dilate_4(art_torso, 4)
    art_torso[:824, :] = False
    for gy in range(824, 1065):
        rx_lim = int(round(_lapel_right_x(float(gy)) - 4.0)) if gy < 972 else 600
        art_torso[gy, rx_lim:] = False
        # Follow the natural left boundary where the original white cuff started (never clip emerald shoulder)
        left_lim = 548 if gy < 846 else (512 if gy < 885 else 486)
        art_torso[gy, :left_lim] = False

    # Precompute clean reference textures from Subanxia's OWN portrait!
    lapel_ref_y0, lapel_ref_y1 = 744, 822
    lapel_ref_h = lapel_ref_y1 - lapel_ref_y0
    chest_src = work[766:836, 468:532].copy()
    lower_src = work[948:1048, 424:482].copy()
    sash_src = work[992:1038, 600:636].copy()

    # Synthesize the reconstructed Gongbi torso into `recon`
    recon = work.copy()
    xs_grid = np.arange(w, dtype=np.float32)
    sash_top_arr = 973.0 + (596.0 - xs_grid) * 0.16
    hem_arr = 1054.0 - (xs_grid - 486.0) * 0.085 + 3.8 * np.sin((xs_grid - 486.0) * 0.075)

    for gy in range(824, 1062):
        lx = _lapel_left_x(float(gy))
        rx = _lapel_right_x(float(gy))
        lapel_w = max(24.0, rx - lx)
        # Diagonal emerald sleeve upper fold curving smoothly from (486, 916) -> (lx, 962)
        sleeve_fold_y = 916.0 + np.clip((xs_grid - 486.0) / max(1.0, lx - 486.0), 0.0, 1.0) * 46.0

        for gx in range(484, 602):
            if not art_torso[gy, gx]:
                continue
            if gy > hem_arr[gx]:
                recon[gy, gx] = bg_rgb
                continue

            if gy >= sash_top_arr[gx] and gx >= lx - 2.0:
                # Waist sash continuation: mirror-tiled from her own grey ink-wash sash (ZERO vertical seam!)
                sy_i = _mirror_idx(int(round((gy - sash_top_arr[gx]) * 0.85)), sash_src.shape[0])
                sx_i = _mirror_idx(int(round((600 - gx) * 0.85)), sash_src.shape[1])
                col = sash_src[sy_i, sx_i].copy()
                # Subtle dark-ink tuck shadow right beneath lapel & along left edge of sash
                dist_top = gy - sash_top_arr[gx]
                if dist_top < 3.0:
                    col *= (0.30 + 0.22 * dist_top)
                elif dist_top < 7.0:
                    col *= (0.80 + 0.045 * (dist_top - 3.0))
                if gx - (lx - 2.0) < 3.0:
                    col *= 0.42
                elif gx - (lx - 2.0) < 7.0:
                    col *= 0.78
                fade_d = hem_arr[gx] - gy
                if fade_d < 16.0:
                    ft = max(0.0, fade_d / 16.0)
                    col = col * (0.50 + 0.50 * ft) + bg_rgb * (0.50 * (1.0 - ft))
                recon[gy, gx] = np.clip(col + rng.normal(0.0, 1.2, 3), 0.0, 255.0)
            elif gx >= lx - 1.8 and gx <= rx - 3.0:
                # Inside embroidered emerald brocade lapel + exact-width ivory piping matching y=815..822!
                dx_l = gx - lx
                u = dx_l / lapel_w
                if dx_l <= 1.6:
                    # Crisp dark-ink outer contour of left piping
                    recon[gy, gx] = np.array([22.0, 34.0, 30.0], dtype=np.float32)
                elif dx_l <= 8.8:
                    # Exact 7.2px ivory-white piping ribbon matching upper collar!
                    pipe_t = (dx_l - 1.6) / 7.2
                    shade = 0.89 + 0.10 * np.sin(pipe_t * np.pi)
                    recon[gy, gx] = np.array([234.0, 234.0, 226.0], dtype=np.float32) * shade
                elif dx_l <= 10.8:
                    # Thin dark-ink inner contour of piping
                    recon[gy, gx] = np.array([20.0, 44.0, 38.0], dtype=np.float32)
                else:
                    # Authentic curve-warped cloud-scroll brocade cloned from her own collar (y=744..822)
                    ref_ly = _mirror_idx(gy - 822, lapel_ref_h)
                    ref_gy = lapel_ref_y0 + (lapel_ref_h - 1 - ref_ly)
                    ref_lx = 567.0 - (ref_gy - 744.0) * 0.04
                    ref_rx = 617.0 + (ref_gy - 744.0) * 0.03
                    u_inner = np.clip((dx_l - 10.8) / max(10.0, lapel_w - 14.0), 0.04, 0.96)
                    ref_gx = int(round(ref_lx + u_inner * (ref_rx - ref_lx)))
                    ref_gx = max(562, min(619, ref_gx))
                    col = work[ref_gy, ref_gx].copy()
                    y_sh = 1.0 - 0.15 * np.clip((gy - 824.0) / 155.0, 0.0, 1.0)
                    col = col * y_sh
                    if dx_l < 15.0:
                        col *= 0.88
                    recon[gy, gx] = col
            else:
                # Left of lapel: smooth emerald chest robe above sleeve fold, lower draped emerald sleeve below!
                if gy < sleeve_fold_y[gx] - 2.0:
                    sy_c = _mirror_idx(int(round((gy - 824) * 0.90)), chest_src.shape[0])
                    sx_c = _mirror_idx(int(round((gx - 484) * 0.90)), chest_src.shape[1])
                    col = chest_src[sy_c, sx_c].copy()
                    # Smoothly match vertical lighting transition right below y=824
                    shade = 0.96 - 0.16 * np.clip((gy - 835.0) / 95.0, 0.0, 1.0)
                    col = col * shade
                elif gy <= sleeve_fold_y[gx] + 2.5:
                    # Natural Gongbi dark-ink silk crease joining her left sleeve smoothly into the lapel!
                    d_f = abs(gy - sleeve_fold_y[gx]) / 2.5
                    col = np.array([14.0, 42.0, 34.0], dtype=np.float32) * (1.0 - 0.45 * d_f) + np.array([10.0, 118.0, 92.0], dtype=np.float32) * (0.45 * d_f)
                else:
                    sy_l = _mirror_idx(max(0, gy - 948), lower_src.shape[0])
                    sx_l = _mirror_idx(max(0, gx - 484), lower_src.shape[1])
                    col = lower_src[sy_l, sx_l].copy()
                    # Gentle shadow darkening toward the lapel & waist edge
                    lap_sh = 0.88 + 0.12 * np.clip((lx - gx) / 36.0, 0.0, 1.0)
                    col = col * lap_sh
                fade_d = hem_arr[gx] - gy
                if fade_d < 20.0:
                    ft = max(0.0, fade_d / 20.0)
                    col = col * (0.42 + 0.58 * ft) + bg_rgb * (0.58 * (1.0 - ft))
                recon[gy, gx] = np.clip(col + rng.normal(0.0, 1.4, 3), 0.0, 255.0)

    # Clear the dangling lower white sleeve & ink streaks cleanly below the reconstructed watercolor hem
    clear_below = np.zeros((h, w), dtype=bool)
    for gx in range(482, 608):
        hy_lim = int(round(hem_arr[gx]))
        clear_below[max(1036, hy_lim) : 1138, gx] = True
    clear_below[:1064, 596:] = False
    recon[clear_below] = bg_rgb

    # Feather-blend `recon` onto `work` cleanly along seam boundary (2.5px smooth feather)
    seam_mask = art_torso | clear_below
    sm_u8 = (seam_mask.astype(np.uint8)) * 255
    sm_soft = np.array(Image.fromarray(sm_u8, mode="L").filter(ImageFilter.GaussianBlur(2.2)), dtype=np.float32) / 255.0
    sm_blend = np.where(clear_below, 1.0, np.where(art_torso, np.maximum(sm_soft, 0.94), sm_soft * 0.80))
    # Smooth horizontal feather along the right seam with the intact sash (x=590..602, y>=972)
    for gx_s in range(590, 602):
        w_s = (601.0 - gx_s) / 11.0
        sm_blend[972:1058, gx_s] = np.minimum(sm_blend[972:1058, gx_s], np.clip(w_s, 0.0, 1.0))
    # Never alter face, neck, collar above y=824, or hand!
    sm_blend[:824, :] = 0.0
    fixed_rgb = np.clip(work * (1.0 - sm_blend[:, :, None]) + recon * sm_blend[:, :, None], 0, 255).astype(np.uint8)

    # Step 2: Run M6 precision border floodfill + enclosed paper pocket clearing on the repaired portrait
    bg = m6_mat.floodfill_border_bg(fixed_rgb, bg_rgb, dist_thresh=30.0)
    protect_boxes = [
        (0.48, 0.25, 0.67, 0.43),  # Inner face, eyes, nose, lips, ear
        (0.46, 0.43, 0.62, 0.64),  # Neck & white V-shaped inner collar
        (0.54, 0.66, 0.70, 0.86),  # Reconstructed lapel white piping!
        (0.76, 0.49, 0.91, 0.63),  # Raised hand & fingers
        (0.10, 0.57, 0.17, 0.64),  # White herb blossom buds
    ]
    bg, cleared1 = m6_mat.clear_enclosed_paper_components(
        fixed_rgb, bg, bg_rgb, dist_thresh=38.0, protect_boxes_norm=protect_boxes,
        search_boxes_norm=None, min_px=4, max_sat=30.0,
    )
    bg, cleared2 = m6_mat.clear_enclosed_paper_components(
        fixed_rgb, bg, bg_rgb, dist_thresh=52.0, protect_boxes_norm=protect_boxes,
        search_boxes_norm=[(0.14, 0.16, 0.45, 0.68), (0.68, 0.16, 0.84, 0.45)],
        min_px=1, max_sat=24.0,
    )
    rgba = m6_mat.build_clean_rgba(fixed_rgb, bg, bg_rgb, aggressive_defringe=False)

    # Step 3: Export 480x600 bust matching exact framing of M6 + strip any detached lower-edge noise specks
    m6_mat.save_bust_from_rgba(rgba, (0.04, 0.02, 0.97, 0.99), bust_path, fade_sides=False, fade_bottom_px=14)
    sb = np.array(Image.open(bust_path).convert("RGBA"), dtype=np.uint8)
    # Also prune faint detached paper-mist specks in lower-left corner (y=508..576, x=112..236)
    ll = sb[508:578, 112:236]
    sb[508:578, 112:236, 3] = np.where((ll[:, :, 3] > 0) & (ll[:, :, 3] < 205), 0, ll[:, :, 3])
    fg_b = sb[:, :, 3] > 18
    bh_i, bw_i = fg_b.shape
    vis = np.zeros_like(fg_b)
    comps: list[list[tuple[int, int]]] = []
    for sy in range(bh_i):
        for sx in range(bw_i):
            if fg_b[sy, sx] and not vis[sy, sx]:
                q: deque[tuple[int, int]] = deque([(sy, sx)])
                vis[sy, sx] = True
                comp = []
                while q:
                    cy, cx = q.popleft()
                    comp.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < bh_i and 0 <= nx < bw_i and fg_b[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                comps.append(comp)
    removed_specks = 0
    if comps:
        main_sz = max(len(c) for c in comps)
        for c in comps:
            if len(c) < min(260, main_sz // 20):
                avg_y = sum(p[0] for p in c) / len(c)
                if avg_y >= 440.0 or len(c) <= 18:
                    for py, px in c:
                        sb[py, px, 3] = 0
                    removed_specks += len(c)
    after_im = Image.fromarray(sb, mode="RGBA")
    after_im.save(bust_path)

    # Step 4: Save side-by-side Before vs After QA comparison (Full Bust on Dark B2 Teal + 2x Chest Zoom)
    CH1_SHOTS_DIR.mkdir(parents=True, exist_ok=True)
    qa_w, qa_h = 1520, 680
    qa = Image.new("RGB", (qa_w, qa_h), (12, 24, 30))
    dr = ImageDraw.Draw(qa)
    f_h = _load_font(22)
    f_l = _load_font(15)
    dr.text((24, 14), "M6 美术 P2 修瑕对照：subanxia_bust.png（修补前 M6 涂抹/破洞 vs 修补后无缝工笔衣襟）", fill=(242, 224, 178), font=f_h)

    panels = [
        ("修补前 (M6 留档 · B2 暗底)", before_im, 24, (14, 32, 40)),
        ("修补后 (M7 重建 · B2 暗底)", after_im, 524, (14, 32, 40)),
    ]
    for title, im_src, px, bg_c in panels:
        dr.text((px, 50), title, fill=(176, 222, 206), font=f_l)
        dr.rectangle([px - 2, 74, px + 481, 675], outline=(168, 138, 82), width=2)
        tile = Image.new("RGBA", (480, 600), (*bg_c, 255))
        tile.alpha_composite(im_src)
        qa.paste(tile.convert("RGB"), (px, 75))

    # Right column: 2x zoomed chest detail (Before top, After bottom)
    zoom_box = (160, 355, 390, 565)  # 230x210 -> scaled to 460x280
    for idx, (lbl, im_src) in enumerate([("胸襟 2x 放大（修补前）", before_im), ("胸襟 2x 放大（修补后）", after_im)]):
        zx = 1028
        zy = 75 + idx * 305
        dr.text((zx, zy - 24), lbl, fill=(242, 210, 142), font=f_l)
        tile = Image.new("RGBA", (480, 600), (14, 32, 40, 255))
        tile.alpha_composite(im_src)
        z_crop = tile.crop(zoom_box).resize((464, 272), Image.Resampling.LANCZOS).convert("RGB")
        dr.rectangle([zx - 2, zy - 1, zx + 465, zy + 273], outline=(112, 152, 158), width=2)
        qa.paste(z_crop, (zx, zy))

    qa.save(SUBANXIA_QA_OUT)
    info = {
        "bust_path": str(bust_path),
        "backup_path": str(backup_bust),
        "qa_path": str(SUBANXIA_QA_OUT),
        "reconstructed_px": int(art_torso.sum()),
        "enclosed_cleared_px": cleared1 + cleared2,
        "detached_specks_removed": removed_specks,
    }
    print(f"[SUBANXIA_FIX_OK] recon_px={info['reconstructed_px']} enclosed={info['enclosed_cleared_px']} specks={removed_specks} qa={SUBANXIA_QA_OUT}")
    return info


# ─────────────────────────────────────────────────────────────────────────────
# 2. Chapter 1 Gongbi Portrait -> Clean Transparent Bust + Unified Avatar
# ─────────────────────────────────────────────────────────────────────────────

def _detect_head_face_box_norm(rgba: Image.Image) -> tuple[float, float, float, float]:
    """Locate foreground silhouette & head/face region automatically for unified head-and-shoulders framing."""
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape
    fg = arr[:, :, 3] > 64
    ys, xs = np.where(fg)
    if len(ys) < 200:
        return (0.20, 0.04, 0.80, 0.64)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    bh = max(1, y1 - y0)
    head_band = fg[y0 : min(h, y0 + int(bh * 0.44)), :]
    _, hxs = np.where(head_band)
    cx = float(np.median(hxs)) if len(hxs) > 30 else 0.5 * (x0 + x1)
    # Unified 1:1 head-and-shoulders crop (matches Shen Juan / Su Banxia / Lu Qingshuang / Huasanye proportions)
    side = max(int(round(bh * 0.58)), int(round(w * 0.54)))
    side = min(side, w, h)
    ax0 = max(0, min(w - side, int(round(cx - side * 0.50))))
    ay0 = max(0, min(h - side, y0 - int(round(side * 0.05))))
    return (ax0 / w, ay0 / h, (ax0 + side) / w, (ay0 + side) / h)


def compile_portrait_asset(cid: str, src_path: Path) -> dict[str, Any]:
    """Ingest a Gongbi NPC portrait -> save *_portrait.png, transparent *_bust.png (480x600), *_avatar.png (160x160)."""
    PORT_DIR.mkdir(parents=True, exist_ok=True)
    im = Image.open(src_path).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape

    # Save canonical portrait PNG
    port_out = PORT_DIR / f"{cid}_portrait.png"
    im.save(port_out)

    # Sample top corners for rice-paper / solid backdrop removal (reuse fix_hero_avatars_m6.py logic!)
    pad_c = max(16, min(56, min(h, w) // 16))
    corners = np.concatenate([
        arr[4:pad_c, 4:pad_c].reshape(-1, 3),
        arr[4:pad_c, w - pad_c : w - 4].reshape(-1, 3),
    ], axis=0)
    bg_rgb = np.median(corners, axis=0).astype(np.float32)

    # Border floodfill with conservative threshold to preserve pale porcelain skin inside ink outlines
    bg = m6_mat.floodfill_border_bg(arr, bg_rgb, dist_thresh=28.0)

    # Auto-detect central face/neck box to strictly protect skin, eyes, collars, hands from enclosed-pocket sweep
    fg0 = ~bg
    ys0, xs0 = np.where(fg0)
    if len(ys0) > 200:
        fy0, fy1 = int(ys0.min()), int(ys0.max())
        fbh = max(1, fy1 - fy0)
        head_m = fg0[fy0 : min(h, fy0 + int(fbh * 0.42)), :]
        _, hxs = np.where(head_m)
        cx_n = (float(np.median(hxs)) / w) if len(hxs) > 20 else 0.50
        y_top_n = fy0 / h
        bh_n = fbh / h
        protect_boxes = [
            (max(0.0, cx_n - 0.13), y_top_n + bh_n * 0.14, min(1.0, cx_n + 0.13), y_top_n + bh_n * 0.48),  # Face + neck
            (max(0.0, cx_n - 0.12), y_top_n + bh_n * 0.44, min(1.0, cx_n + 0.12), y_top_n + bh_n * 0.66),  # Inner collar
        ]
    else:
        protect_boxes = [(0.36, 0.18, 0.64, 0.56)]

    bg, cleared1 = m6_mat.clear_enclosed_paper_components(
        arr, bg, bg_rgb, dist_thresh=30.0, protect_boxes_norm=protect_boxes,
        search_boxes_norm=None, min_px=12, max_sat=24.0,
    )
    rgba = m6_mat.build_clean_rgba(arr, bg, bg_rgb, aggressive_defringe=False)

    # Prune tiny detached floating paper specks (< 48 px) from sky/margins while keeping hair strands & ornaments intact
    arr_a = np.array(rgba, dtype=np.uint8)
    fg_s = arr_a[:, :, 3] > 20
    vis_s = np.zeros_like(fg_s)
    for sy in range(h):
        for sx in range(w):
            if fg_s[sy, sx] and not vis_s[sy, sx]:
                qs: deque[tuple[int, int]] = deque([(sy, sx)])
                vis_s[sy, sx] = True
                comp_s = []
                while qs:
                    cy, cx = qs.popleft()
                    comp_s.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and fg_s[ny, nx] and not vis_s[ny, nx]:
                            vis_s[ny, nx] = True
                            qs.append((ny, nx))
                if len(comp_s) < 48:
                    for py, px in comp_s:
                        arr_a[py, px, 3] = 0
    rgba = Image.fromarray(arr_a, mode="RGBA")

    # Bust crop: trim outer empty paper margin cleanly while preserving full head-to-chest silhouette
    fg = arr_a[:, :, 3] > 32
    ys, xs = np.where(fg)
    if len(ys) > 200:
        by0 = max(0, int(ys.min()) - int(h * 0.02))
        by1 = min(h, int(ys.max()) + 4)
        bx0 = max(0, int(xs.min()) - int(w * 0.02))
        bx1 = min(w, int(xs.max()) + int(w * 0.02))
        bust_norm = (bx0 / w, by0 / h, bx1 / w, by1 / h)
    else:
        bust_norm = (0.04, 0.02, 0.96, 0.98)

    bust_out = PORT_DIR / f"{cid}_bust.png"
    m6_mat.save_bust_from_rgba(rgba, bust_norm, bust_out, fade_sides=False, fade_bottom_px=14)

    # Unified 1:1 head-and-shoulders avatar
    av_n = _detect_head_face_box_norm(rgba)
    ax0, ay0 = int(round(av_n[0] * w)), int(round(av_n[1] * h))
    ax1, ay1 = int(round(av_n[2] * w)), int(round(av_n[3] * h))
    # Ensure exact square inside image bounds
    side = max(32, min(ax1 - ax0, ay1 - ay0, w - ax0, h - ay0))
    av_out = PORT_DIR / f"{cid}_avatar.png"
    m6_mat.save_avatar_from_rgba(rgba, (ax0, ay0, ax0 + side, ay0 + side), av_out)

    print(
        f"  [PORTRAIT_OK] {cid:16s} src={src_path.name} ({w}x{h}) "
        f"bg={bg_rgb.astype(int).tolist()} enc_clr={cleared1}px av=({ax0},{ay0},{side}x{side})"
    )
    return {
        "id": cid,
        "src": str(src_path),
        "portrait": str(port_out),
        "bust": str(bust_out),
        "avatar": str(av_out),
        "enclosed_cleared": cleared1,
    }


# ─────────────────────────────────────────────────────────────────────────────
# 3. Chapter 1 Story CG -> 1600x900 16:9 Full-Bleed Zero-Border
# ─────────────────────────────────────────────────────────────────────────────

def compile_story_cg(src_path: Path, out_path: Path | None = None) -> dict[str, Any]:
    """Trim any accidental thin outer border, center-crop to exact 16:9, and resize to 1600x900 RGB."""
    out_path = out_path or (CG_OUT_DIR / CH1_CG_NAME)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    im = Image.open(src_path).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape

    # Auto-trim accidental uniform near-black (<12) or near-white (>244) letterboxing bars up to 12% per edge
    is_black = (arr[:, :, 0] < 12) & (arr[:, :, 1] < 12) & (arr[:, :, 2] < 12)
    is_white = (arr[:, :, 0] > 244) & (arr[:, :, 1] > 244) & (arr[:, :, 2] > 244)
    is_bar = is_black | is_white
    row_bar = is_bar.mean(axis=1) > 0.94
    col_bar = is_bar.mean(axis=0) > 0.94

    top = 0
    while top < int(h * 0.12) and row_bar[top]:
        top += 1
    bot = h
    while bot > int(h * 0.88) and row_bar[bot - 1]:
        bot -= 1
    left = 0
    while left < int(w * 0.12) and col_bar[left]:
        left += 1
    right = w
    while right > int(w * 0.88) and col_bar[right - 1]:
        right -= 1

    if right - left >= 320 and bot - top >= 180:
        im = im.crop((left, top, right, bot))

    cw, ch = im.size
    target_ar = 1600.0 / 900.0
    cur_ar = cw / max(1.0, float(ch))
    if cur_ar > target_ar + 1e-4:
        # Too wide -> center-crop horizontally
        new_w = int(round(ch * target_ar))
        x0 = max(0, (cw - new_w) // 2)
        im = im.crop((x0, 0, x0 + new_w, ch))
    elif cur_ar < target_ar - 1e-4:
        # Too tall -> center-crop vertically
        new_h = int(round(cw / target_ar))
        y0 = max(0, (ch - new_h) // 2)
        im = im.crop((0, y0, cw, y0 + new_h))

    final_im = im.resize((1600, 900), Image.Resampling.LANCZOS)
    final_im.save(out_path)
    print(f"  [CG_OK] {out_path.name} <- {src_path.name} ({w}x{h} -> trimmed {cw}x{ch} -> 1600x900)")
    return {"src": str(src_path), "out": str(out_path), "size": [1600, 900]}


# ─────────────────────────────────────────────────────────────────────────────
# 4. Download Scanner & 5-View -> 8-Dir Compiler with Strict Facing + 0 Magenta QA
# ─────────────────────────────────────────────────────────────────────────────

def _list_download_images(dl_dir: Path) -> list[Path]:
    if not dl_dir.exists():
        return []
    files: list[Path] = []
    for p in dl_dir.rglob("*"):
        if p.is_file() and p.suffix.lower() in IMAGE_EXTS:
            try:
                if p.stat().st_size >= 8_000:
                    files.append(p)
            except OSError:
                pass
    files.sort(key=lambda x: x.stat().st_mtime, reverse=True)
    return files


def _classify_image_kind(path: Path) -> tuple[str, tuple[int, int]]:
    """Heuristic classification: '5view' (wide chroma bg), 'portrait' (tall/square), or 'cg' (wide painting)."""
    try:
        im = Image.open(path).convert("RGB")
        w, h = im.size
        arr = np.array(im, dtype=np.uint8)
        bg_mode = b8._detect_bg_mode(arr)
        ar = w / max(1.0, float(h))
        if bg_mode in ("magenta", "green") and ar >= 1.25:
            return "5view", (w, h)
        if ar >= 1.35:
            return "cg", (w, h)
        return "portrait", (w, h)
    except Exception:
        return "unknown", (0, 0)


def _match_download_file(
    files: list[Path],
    key: str,
    want_kind: str,
    explicit_map: dict[str, str],
    dl_dir: Path,
) -> Path | None:
    # 1. Explicit --map override (supports both 'liqi_assassin_portrait' and 'liqi_assassin_5view' or 'cg')
    for m_key in (f"{key}_{want_kind}", key):
        if m_key in explicit_map:
            cand = Path(explicit_map[m_key])
            src = cand if cand.is_absolute() else (dl_dir / cand)
            if src.exists():
                return src

    kws = NAME_KEYWORDS.get(key, [key.lower()])
    exact_matches: list[Path] = []
    kind_matches: list[Path] = []
    for p in files:
        stem = p.stem.lower()
        if not any(kw.lower() in stem for kw in kws):
            continue
        has_5v_tok = any(tok in stem for tok in ("5view", "5_view", "turnaround", "sprite", "sheet"))
        has_port_tok = any(tok in stem for tok in ("portrait", "bust", "立绘"))
        has_cg_tok = any(tok in stem for tok in ("cg", "cutscene", "story"))
        if want_kind == "5view":
            if has_5v_tok and not has_port_tok:
                exact_matches.append(p)
            elif not has_port_tok and not has_cg_tok:
                det_k, _ = _classify_image_kind(p)
                if det_k == "5view":
                    kind_matches.append(p)
        elif want_kind == "portrait":
            if has_port_tok and not has_5v_tok:
                exact_matches.append(p)
            elif not has_5v_tok and not has_cg_tok:
                det_k, _ = _classify_image_kind(p)
                if det_k == "portrait":
                    kind_matches.append(p)
        elif want_kind == "cg":
            if has_cg_tok or ("yanyu_boat" in stem and not has_5v_tok and not has_port_tok):
                exact_matches.append(p)
            else:
                det_k, _ = _classify_image_kind(p)
                if det_k == "cg":
                    kind_matches.append(p)

    pool = exact_matches if exact_matches else kind_matches
    return pool[0] if pool else None


def _auto_resolve_panel_policy(
    arch: str,
    raw_path: Path,
    existing_policies: dict[str, Any],
    flip_override: list[bool] | None = None,
    order_override: list[int] | None = None,
) -> dict[str, Any]:
    """Probe panel orientation so R1/R2/R3 face viewer's LEFT strictly (passes _verify_sheet_facing)."""
    order = order_override if order_override is not None else [0, 1, 2, 3, 4]
    if flip_override is not None:
        return {"order": order, "flip": flip_override}

    # Try existing policy first (if any), then left_facing, then right_facing, then targeted R1/R2/R3 flips
    candidates: list[list[bool]] = []
    if arch in existing_policies and isinstance(existing_policies[arch], dict):
        ex_f = existing_policies[arch].get("flip")
        if isinstance(ex_f, list) and len(ex_f) == 5:
            candidates.append([bool(v) for v in ex_f])
    for fl in (
        [False, False, False, False, False],
        [False, True, True, True, False],
        [False, True, True, False, False],
        [False, False, True, True, False],
        [False, False, True, False, False],
        [False, True, False, True, False],
        [False, False, False, True, False],
    ):
        if fl not in candidates:
            candidates.append(fl)

    best_pol = {"order": order, "flip": candidates[0]}
    best_dx = 1e9
    for fl in candidates:
        pol_try = {"order": order, "flip": fl}
        meta = b8.build_one(arch, raw_path, {arch: pol_try}, strict=False)
        fc = meta.get("facing_check", {})
        if fc.get("ok"):
            return pol_try
        dx = float(fc.get("face_dx", 99.0))
        if dx < best_dx:
            best_dx = dx
            best_pol = pol_try
    return best_pol


def measure_sheet_qa(arch: str) -> dict[str, Any]:
    sp = SPRITE_OUT / f"{arch}_sheet.png"
    orm_p = SPRITE_OUT / f"{arch}_sheet_orm.png"
    nrm_p = SPRITE_OUT / f"{arch}_sheet_normal.png"
    if not sp.exists():
        return {"exists": False}
    sh = np.array(Image.open(sp).convert("RGBA"))
    fg = sh[:, :, 3] > 0
    e1 = fg & _dilate_4(~fg)
    e2 = fg & _dilate_4(e1) & (~e1)
    r, g, b = sh[:, :, 0].astype(np.int32), sh[:, :, 1].astype(np.int32), sh[:, :, 2].astype(np.int32)
    mdom = np.minimum(r, b) - g
    e1_m = int((e1 & (mdom > 4)).sum())
    e2_m = int((e2 & (mdom > 4)).sum())

    met_pct = 0.0
    rough_med = 234
    if orm_p.exists():
        orm = np.array(Image.open(orm_p).convert("RGB"))
        fg_n = max(1, int(fg.sum()))
        met_pct = 100.0 * float((orm[:, :, 1] > 0).sum()) / fg_n
        if fg.any():
            rough_med = int(np.median(orm[fg, 0]))

    facing = b8._verify_sheet_facing(arch, sh)
    r0 = sh[0:CELL_H, 0:CELL_W, 3] > 0
    ys = np.where(r0.any(axis=1))[0]
    foot_y = int(ys.max()) if len(ys) else 0
    span_h = int(ys.max() - ys.min() + 1) if len(ys) else 0
    return {
        "exists": True,
        "size": [int(sh.shape[1]), int(sh.shape[0])],
        "e1_mag": e1_m,
        "e2_mag": e2_m,
        "met_pct": round(met_pct, 2),
        "rough_med": rough_med,
        "r0_h": span_h,
        "foot_y": foot_y,
        "facing_ok": bool(facing.get("ok", False)),
        "face_dx": float(facing.get("face_dx", 0.0)),
        "facing_reason": str(facing.get("reason", "")),
        "has_normal": nrm_p.exists(),
        "has_orm": orm_p.exists(),
    }


def compile_5view_batch(
    dl_dir: Path | None,
    explicit_map: dict[str, str],
    flip_overrides: dict[str, list[bool]],
    order_overrides: dict[str, list[int]],
    reuse_existing: bool = False,
    strict: bool = True,
) -> dict[str, Any]:
    RAW_5V_DIR.mkdir(parents=True, exist_ok=True)
    files = _list_download_images(dl_dir) if dl_dir is not None else []
    policies = b8._load_policies()

    staged: list[str] = []
    missing: list[str] = []
    for arch in CH1_ARCH_IDS:
        src = _match_download_file(files, arch, "5view", explicit_map, dl_dir) if dl_dir is not None else None
        dst = RAW_5V_DIR / f"{arch}.png"
        if src is not None:
            im = Image.open(src).convert("RGB")
            im.save(dst)
            staged.append(arch)
            print(f"  [5VIEW_STAGED] {arch:16s} <- {src.name} size={im.size}")
        elif reuse_existing and dst.exists():
            staged.append(arch)
            print(f"  [5VIEW_REUSE]  {arch:16s} <- {dst.name}")
        else:
            missing.append(arch)
            print(f"  [5VIEW_MISS]   {arch:16s}")

    if not staged:
        return {"staged": [], "missing": missing, "qa": {}}

    # Auto-resolve and persist panel policies for every staged Chapter 1 archetype
    for arch in staged:
        raw_p = RAW_5V_DIR / f"{arch}.png"
        pol = _auto_resolve_panel_policy(
            arch,
            raw_p,
            policies,
            flip_override=flip_overrides.get(arch),
            order_override=order_overrides.get(arch),
        )
        policies[arch] = pol

    POLICY_JSON.parent.mkdir(parents=True, exist_ok=True)
    POLICY_JSON.write_text(json.dumps(policies, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[POLICY_OK] Updated {len(staged)} Ch1 entries in {POLICY_JSON}")

    # Run canonical build_wuxia_8dir_sprites.py so manifest + lineup + normal + ORM stay 100% unified
    cmd = [sys.executable, str(TOOLS_DIR / "build_wuxia_8dir_sprites.py"), "--only", *staged]
    if strict:
        cmd.append("--strict")
    print(f"[BUILD_8DIR] {' '.join(cmd)}")
    res = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True, timeout=360)
    if res.stdout:
        print(res.stdout.rstrip())
    if res.returncode != 0:
        if res.stderr:
            print(res.stderr.rstrip(), file=sys.stderr)
        raise RuntimeError(f"build_wuxia_8dir_sprites.py failed (rc={res.returncode})")

    qa_map: dict[str, Any] = {}
    qa_failures: list[str] = []
    for arch in staged:
        q = measure_sheet_qa(arch)
        qa_map[arch] = q
        ok = (
            q.get("exists")
            and q.get("size") == [512, 1280]
            and q.get("facing_ok")
            and q.get("e1_mag", 99) == 0
            and abs(int(q.get("foot_y", 0)) - SOLE_Y) <= 1
            and q.get("has_normal")
            and q.get("has_orm")
        )
        tag = "PASS" if ok else "WARN"
        print(
            f"  [8DIR_{tag}] {arch:16s} size={q.get('size')} h={q.get('r0_h')} foot_y={q.get('foot_y')} "
            f"face_dx={q.get('face_dx'):+.2f} e1_mag={q.get('e1_mag')} met={q.get('met_pct')}%"
        )
        if not ok:
            qa_failures.append(arch)

    return {"staged": staged, "missing": missing, "qa": qa_map, "qa_failures": qa_failures}


# ─────────────────────────────────────────────────────────────────────────────
# 5. Visual Recognition Hard Gate Board (2D Portrait vs 8-Dir Real Sprites)
# ─────────────────────────────────────────────────────────────────────────────

def build_ch1_recognition_board(out_path: Path | None = None) -> Path:
    """Render side-by-side 2D Gongbi Concept Portrait/Avatar/Bust vs 8-Dir Real Sprites for all 5 Ch1 chars."""
    out_path = out_path or RECOGNITION_BOARD_OUT
    out_path.parent.mkdir(parents=True, exist_ok=True)

    f_title = _load_font(24)
    f_name = _load_font(17)
    f_sub = _load_font(13)
    f_col = _load_font(13)

    view_cols: list[tuple[int, int, str]] = [
        (0, 0, "R0 正面"),
        (1, 0, "R1 左前"),
        (2, 0, "R2 正左"),
        (3, 0, "R3 左后"),
        (4, 0, "R4 背面"),
        (6, 0, "R6 正右"),
    ]
    pad = 20
    hdr_h = 68
    row_h = 278
    port_w = 188
    bust_w = 152
    info_w = 274
    sp_w = 152
    gap = 10
    total_w = pad * 2 + info_w + port_w + gap + bust_w + gap + len(view_cols) * (sp_w + gap)
    total_h = hdr_h + len(CH1_SPRITE_ARCHS) * (row_h + 10) + pad

    cv = Image.new("RGB", (total_w, total_h), (12, 20, 26))
    dr = ImageDraw.Draw(cv)
    built_p = sum(1 for a in CH1_ARCH_IDS if (PORT_DIR / f"{a}_portrait.png").exists())
    built_s = sum(1 for a in CH1_ARCH_IDS if (SPRITE_OUT / f"{a}_sheet.png").exists())
    dr.text(
        (pad, 14),
        f"《青溪寒刃》第一章 5 角色 2D 工笔立绘 vs 8 向实机精灵视觉辨识对照板（立绘 {built_p}/5 · 精灵 {built_s}/5）",
        fill=(244, 228, 186),
        font=f_title,
    )
    dr.text(
        (pad, 44),
        "视觉辨识硬门禁：同排并置 2D 立绘 + 暗底半身/头像 + 5 关键朝向 8 向实机精灵，一眼核验五官、配色、武器与 0 品红溢边。",
        fill=(164, 204, 198),
        font=f_sub,
    )

    for ri, (arch, cn_name, desc) in enumerate(CH1_SPRITE_ARCHS):
        y0 = hdr_h + ri * (row_h + 10)
        dr.rectangle([pad, y0, total_w - pad, y0 + row_h], fill=(20, 30, 38), outline=(72, 102, 108), width=2)

        # Column 0: Character identity + Avatar + QA metrics
        x_cur = pad + 12
        dr.text((x_cur, y0 + 12), f"#{ri + 1} {cn_name}", fill=(246, 226, 174), font=f_name)
        dr.text((x_cur, y0 + 36), f"id: {arch}", fill=(142, 196, 184), font=f_sub)
        dr.text((x_cur, y0 + 56), desc, fill=(192, 204, 210), font=f_sub)

        av_p = PORT_DIR / f"{arch}_avatar.png"
        dr.rectangle([x_cur, y0 + 84, x_cur + 96, y0 + 180], fill=(16, 26, 32), outline=(182, 148, 86), width=2)
        if av_p.exists():
            av = Image.open(av_p).convert("RGB").resize((94, 94), Image.Resampling.LANCZOS)
            cv.paste(av, (x_cur + 1, y0 + 85))
        else:
            dr.text((x_cur + 14, y0 + 124), "PENDING", fill=(168, 128, 108), font=f_sub)

        qa = measure_sheet_qa(arch)
        if qa.get("exists"):
            ok = qa.get("facing_ok") and qa.get("e1_mag", 1) == 0 and abs(int(qa.get("foot_y", 0)) - SOLE_Y) <= 1
            col_q = (128, 228, 158) if ok else (246, 186, 104)
            dr.text((x_cur + 106, y0 + 88), "8向状态: PASS" if ok else "8向状态: CHECK", fill=col_q, font=f_sub)
            dr.text((x_cur + 106, y0 + 110), f"高={qa['r0_h']}px 脚={qa['foot_y']}", fill=(208, 218, 224), font=f_sub)
            dr.text((x_cur + 106, y0 + 132), f"朝向dx={qa['face_dx']:+.2f}", fill=col_q, font=f_sub)
            dr.text((x_cur + 106, y0 + 154), f"品红溢边 e1={qa['e1_mag']}", fill=col_q, font=f_sub)
        else:
            dr.text((x_cur + 106, y0 + 110), "8向精灵: 待编译", fill=(214, 150, 118), font=f_sub)

        # Column 1: 2D Concept Portrait
        x_port = pad + info_w
        dr.rectangle([x_port, y0 + 26, x_port + port_w, y0 + row_h - 10], fill=(244, 240, 232), outline=(176, 146, 86), width=2)
        dr.text((x_port + 4, y0 + 6), "2D 工笔概念立绘", fill=(224, 214, 186), font=f_col)
        pp = PORT_DIR / f"{arch}_portrait.png"
        if pp.exists():
            pim = Image.open(pp).convert("RGBA")
            pw, ph = port_w - 8, row_h - 44
            sc = min(pw / max(1, pim.width), ph / max(1, pim.height))
            pr = pim.resize((max(1, int(pim.width * sc)), max(1, int(pim.height * sc))), Image.Resampling.LANCZOS)
            bg_p = Image.new("RGBA", (port_w - 4, row_h - 40), (244, 240, 232, 255))
            bg_p.alpha_composite(pr, ((bg_p.width - pr.width) // 2, (bg_p.height - pr.height) // 2))
            cv.paste(bg_p.convert("RGB"), (x_port + 2, y0 + 28))
        else:
            dr.text((x_port + 48, y0 + 134), "PENDING", fill=(120, 112, 98), font=f_sub)

        # Column 2: Transparent Bust on B2 Dark Teal Backdrop
        x_bust = x_port + port_w + gap
        dr.rectangle([x_bust, y0 + 26, x_bust + bust_w, y0 + row_h - 10], fill=(14, 32, 40), outline=(94, 134, 140), width=2)
        dr.text((x_bust + 4, y0 + 6), "透明半身 (暗底验抠)", fill=(176, 214, 218), font=f_col)
        bp = PORT_DIR / f"{arch}_bust.png"
        if bp.exists():
            bim = Image.open(bp).convert("RGBA")
            bw_i, bh_i = bust_w - 8, row_h - 44
            sc_b = min(bw_i / max(1, bim.width), bh_i / max(1, bim.height))
            br = bim.resize((max(1, int(bim.width * sc_b)), max(1, int(bim.height * sc_b))), Image.Resampling.LANCZOS)
            bg_b = Image.new("RGBA", (bust_w - 4, row_h - 40), (14, 32, 40, 255))
            bg_b.alpha_composite(br, ((bg_b.width - br.width) // 2, bg_b.height - br.height))
            cv.paste(bg_b.convert("RGB"), (x_bust + 2, y0 + 28))
        else:
            dr.text((x_bust + 36, y0 + 134), "PENDING", fill=(120, 140, 148), font=f_sub)

        # Columns 3..7: Compiled 8-dir sprite cells (1.2x crisp nearest preview)
        sp_path = SPRITE_OUT / f"{arch}_sheet.png"
        sheet_im = Image.open(sp_path).convert("RGBA") if sp_path.exists() else None
        x_sp0 = x_bust + bust_w + gap
        for ci, (sr, sc_c, clbl) in enumerate(view_cols):
            cx = x_sp0 + ci * (sp_w + gap)
            dr.text((cx + 4, y0 + 6), clbl, fill=(210, 224, 228), font=f_col)
            dr.rectangle([cx, y0 + 26, cx + sp_w, y0 + row_h - 10], fill=(28, 38, 46), outline=(74, 98, 108), width=1)
            if sheet_im is not None:
                cell = sheet_im.crop((sc_c * CELL_W, sr * CELL_H, (sc_c + 1) * CELL_W, (sr + 1) * CELL_H))
                # Upscale 1.4x nearest for crisp pixel-art inspection
                uw, uh = int(CELL_W * 1.18), int(CELL_H * 1.18)
                cell_u = cell.resize((uw, uh), Image.Resampling.NEAREST)
                tile = Image.new("RGBA", (sp_w - 2, row_h - 38), (28, 38, 46, 255))
                ox = (tile.width - uw) // 2
                oy = tile.height - uh - 12
                # Ground baseline indicator
                t_dr = ImageDraw.Draw(tile)
                t_dr.ellipse([ox + 28, oy + int(SOLE_Y * 1.18) - 8, ox + uw - 28, oy + int(SOLE_Y * 1.18) + 8], fill=(12, 18, 22, 190))
                tile.alpha_composite(cell_u, (ox, oy))
                cv.paste(tile.convert("RGB"), (cx + 1, y0 + 27))
            else:
                dr.text((cx + 42, y0 + 134), "PENDING", fill=(116, 128, 138), font=f_sub)

    cv.save(out_path)
    print(f"[RECOGNITION_BOARD_OK] {out_path} ({total_w}x{total_h}, portraits={built_p}/5, sprites={built_s}/5)")
    return out_path


# ─────────────────────────────────────────────────────────────────────────────
# 6. Pure-Python Simplified Chinese Font Coverage Checker (T10)
# ─────────────────────────────────────────────────────────────────────────────

def _parse_ttf_codepoints(ttf_path: Path) -> set[int]:
    """Read supported Unicode codepoints from a TTF/OTF cmap table without external dependencies."""
    data = ttf_path.read_bytes()
    num_tables = struct.unpack_from(">H", data, 4)[0]
    cmap_off = None
    for i in range(num_tables):
        off = 12 + i * 16
        tag = data[off : off + 4]
        if tag == b"cmap":
            cmap_off = struct.unpack_from(">I", data, off + 8)[0]
            break
    if cmap_off is None:
        raise ValueError(f"No cmap table in {ttf_path}")

    n_sub = struct.unpack_from(">H", data, cmap_off + 2)[0]
    cps: set[int] = set()
    for i in range(n_sub):
        rec = cmap_off + 4 + i * 8
        pid, eid, sub_rel = struct.unpack_from(">HHI", data, rec)
        if (pid == 3 and eid in (1, 10)) or pid == 0:
            sub = cmap_off + sub_rel
            fmt = struct.unpack_from(">H", data, sub)[0]
            if fmt == 4:
                seg_x2 = struct.unpack_from(">H", data, sub + 6)[0]
                seg_cnt = seg_x2 // 2
                ends = struct.unpack_from(f">{seg_cnt}H", data, sub + 14)
                starts = struct.unpack_from(f">{seg_cnt}H", data, sub + 16 + seg_x2)
                for s_cp, e_cp in zip(starts, ends):
                    if s_cp == 0xFFFF and e_cp == 0xFFFF:
                        continue
                    cps.update(range(s_cp, e_cp + 1))
            elif fmt == 12:
                n_grp = struct.unpack_from(">I", data, sub + 12)[0]
                for g in range(n_grp):
                    s_cp, e_cp, _ = struct.unpack_from(">III", data, sub + 16 + g * 12)
                    cps.update(range(s_cp, e_cp + 1))
    return cps


def check_ch1_fonts(font_path: Path | None = None) -> dict[str, Any]:
    """Verify LXGWWenKaiGB-Medium.ttf covers 100% of characters in crpg_ch1_yanyu.json & Ch1 GDScript files."""
    fp = font_path or FONT_MEDIUM
    if not fp.exists():
        raise FileNotFoundError(f"Font not found: {fp}")
    supported = _parse_ttf_codepoints(fp)

    target_files = [
        ROOT / "godot_project" / "data" / "crpg_ch1_yanyu.json",
        ROOT / "godot_project" / "scripts" / "crpg" / "wuxia_faction_system.gd",
        ROOT / "godot_project" / "scripts" / "crpg" / "wuxia_yanyu_blueprint.gd",
        ROOT / "godot_project" / "scripts" / "crpg" / "wuxia_yanyu_chunk_builder.gd",
        ROOT / "godot_project" / "scripts" / "crpg" / "wuxia_quest_log.gd",
        ROOT / "godot_project" / "scripts" / "crpg" / "wuxia_crpg_items.gd",
        ROOT / "godot_project" / "scripts" / "crpg" / "wuxia_crpg_menus_ui.gd",
        ROOT / "godot_project" / "scripts" / "crpg" / "crpg_world_map_ui.gd",
    ]
    # Check non-ASCII visible characters (CJK, Chinese punctuation, symbols used in UI text)
    checked_files: list[str] = []
    missing_by_file: dict[str, list[str]] = {}
    all_chars: set[str] = set()
    str_lit_re = re.compile(r'"((?:[^"\\]|\\.)*)"')

    for p in target_files:
        if not p.exists():
            continue
        checked_files.append(str(p.relative_to(ROOT)))
        txt = p.read_text(encoding="utf-8", errors="ignore")
        if p.suffix == ".json":
            # Extract all string values from JSON cleanly
            data = json.loads(txt)
            texts: list[str] = []

            def _walk(obj: Any) -> None:
                if isinstance(obj, str):
                    texts.append(obj)
                elif isinstance(obj, list):
                    for it in obj:
                        _walk(it)
                elif isinstance(obj, dict):
                    for v in obj.values():
                        _walk(v)

            _walk(data)
            corpus = "".join(texts)
        else:
            # For GDScript, extract string literals (ignore comment-only emoji/arrows if any)
            corpus = "".join(m.group(1) for m in str_lit_re.finditer(txt))

        file_missing: set[str] = set()
        for ch in corpus:
            cp = ord(ch)
            if cp < 0x20:
                continue
            # Focus on CJK & fullwidth/UI text glyphs (plus ASCII printable)
            if cp >= 0x80:
                all_chars.add(ch)
                if cp not in supported:
                    file_missing.add(ch)
        if file_missing:
            missing_by_file[str(p.relative_to(ROOT))] = sorted(file_missing)

    all_missing = sorted({c for vals in missing_by_file.values() for c in vals})
    rep = {
        "font": str(fp.relative_to(ROOT)),
        "font_glyph_count": len(supported),
        "checked_files": checked_files,
        "unique_non_ascii_chars": len(all_chars),
        "missing_count": len(all_missing),
        "missing_chars": all_missing,
        "missing_by_file": missing_by_file,
        "ok": len(all_missing) == 0,
    }
    print(
        f"[FONT_QA] font={fp.name} files={len(checked_files)} unique_cjk={len(all_chars)} "
        f"missing={len(all_missing)} ({'PASS' if rep['ok'] else 'FAIL: ' + ''.join(all_missing)})"
    )
    return rep


# ─────────────────────────────────────────────────────────────────────────────
# Main CLI
# ─────────────────────────────────────────────────────────────────────────────

def main() -> None:
    ap = argparse.ArgumentParser(description="《青溪寒刃》第一章美术编译、苏半夏修瑕与字库核验工具")
    ap.add_argument("--downloads-dir", type=Path, default=None, help="Google Flow 下载目录（自动识别 4 立绘 + 5 五视图 + 1 水墨 CG）")
    ap.add_argument("--map", dest="file_maps", action="append", default=[], help="显式映射 key=filename（如 liqi_assassin_portrait=a.jpg）")
    ap.add_argument("--flip", dest="flip_maps", action="append", default=[], help="显式 5 视图翻转掩码 arch=01110")
    ap.add_argument("--order", dest="order_maps", action="append", default=[], help="显式 5 视图顺序 arch=01234")
    ap.add_argument("--reuse-existing", action="store_true", help="复用 tools/prologue_raw/sprites_5view 中已存在的五视图重新编译")
    ap.add_argument("--no-strict", action="store_true", help="关闭 8 向精灵严苛朝向断言（默认开启）")
    ap.add_argument("--fix-subanxia-bust", action="store_true", help="执行 M6 苏半夏半身立绘胸前衣襟精细修补")
    ap.add_argument("--no-fix-subanxia-bust", action="store_true", help="跳过默认的苏半夏半身立绘修补")
    ap.add_argument("--board-only", action="store_true", help="仅重绘第一章 5 角色视觉辨识对照板")
    ap.add_argument("--check-ch1-fonts", action="store_true", help="核验霞鹜文楷对第一章文案 0 缺字")
    ap.add_argument("--strict-fonts", action="store_true", help="字库存在缺字时以非零退出码失败")
    ap.add_argument("--report-out", type=Path, default=CH1_SHOTS_DIR / "ch1_art_compile_report.json", help="输出编译汇总 JSON")
    args = ap.parse_args()

    explicit_map: dict[str, str] = {}
    for item in args.file_maps:
        if "=" in item:
            k, v = item.split("=", 1)
            explicit_map[k.strip()] = v.strip()

    flip_overrides: dict[str, list[bool]] = {}
    for item in args.flip_maps:
        if "=" in item:
            k, v = item.split("=", 1)
            bits = [c in ("1", "t", "T", "y", "Y") for c in v.strip().replace(",", "")]
            if len(bits) == 5:
                flip_overrides[k.strip()] = bits

    order_overrides: dict[str, list[int]] = {}
    for item in args.order_maps:
        if "=" in item:
            k, v = item.split("=", 1)
            toks = [int(c) for c in v.strip().replace(",", "")]
            if len(toks) == 5:
                order_overrides[k.strip()] = toks

    report: dict[str, Any] = {}

    # Default behavior: run subanxia fix unless explicitly disabled or running font-only / board-only
    run_subanxia = args.fix_subanxia_bust or (
        (not args.no_fix_subanxia_bust) and (not args.board_only) and (not args.check_ch1_fonts or args.downloads_dir is not None)
    )
    if run_subanxia:
        report["subanxia_fix"] = fix_subanxia_bust()

    if args.downloads_dir is not None or args.reuse_existing:
        files = _list_download_images(args.downloads_dir) if args.downloads_dir is not None else []

        # 1) Compile 4 new NPC portraits (+ optional yinjiuniang if supplied in downloads)
        portrait_res: dict[str, Any] = {}
        portrait_targets = list(CH1_PORTRAIT_NPCS)
        if args.downloads_dir is not None:
            if _match_download_file(files, "yinjiuniang", "portrait", explicit_map, args.downloads_dir) is not None:
                portrait_targets.insert(0, "yinjiuniang")
            for cid in portrait_targets:
                src = _match_download_file(files, cid, "portrait", explicit_map, args.downloads_dir)
                if src is not None:
                    portrait_res[cid] = compile_portrait_asset(cid, src)
                else:
                    print(f"  [PORTRAIT_MISS] {cid:16s} (not found in {args.downloads_dir})")
        report["portraits"] = portrait_res

        # 2) Compile 5 Chapter 1 5-view turnarounds -> 8-dir sheets + normal + ORM
        report["sprites_8dir"] = compile_5view_batch(
            args.downloads_dir,
            explicit_map,
            flip_overrides,
            order_overrides,
            reuse_existing=args.reuse_existing,
            strict=not args.no_strict,
        )

        # 3) Compile Chapter 1 Story CG (1600x900 zero-border 16:9)
        if args.downloads_dir is not None:
            cg_src = _match_download_file(files, "cg_ch1_01_yanyu_boat", "cg", explicit_map, args.downloads_dir)
            if cg_src is not None:
                report["story_cg"] = compile_story_cg(cg_src)
            else:
                print(f"  [CG_MISS]       {CH1_CG_NAME} (not found in {args.downloads_dir})")

        # 4) Always regenerate visual recognition board after ingestion
        board_p = build_ch1_recognition_board()
        report["recognition_board"] = str(board_p)
    elif args.board_only:
        board_p = build_ch1_recognition_board()
        report["recognition_board"] = str(board_p)

    if args.check_ch1_fonts:
        f_rep = check_ch1_fonts()
        report["font_qa"] = f_rep
        if args.strict_fonts and not f_rep["ok"]:
            sys.exit(2)

    if report:
        args.report_out.parent.mkdir(parents=True, exist_ok=True)
        args.report_out.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"[CH1_ART_DONE] report={args.report_out}")


if __name__ == "__main__":
    main()

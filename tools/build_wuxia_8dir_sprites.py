#!/usr/bin/env python3
"""Build 8-direction 128x160 (512x1280, 4 cols x 8 rows) HD-2D Wuxia character sprite sheets
+ Volumetric Tangent-Space Normal Map + ORM Map for all 13 Prologue characters of 《青溪寒刃》.

Ported from our proven R6 zero-drift 8-dir kinematic sprite compiler, upgraded with:
  - Auto-detection of #FF00FF magenta OR #00FF00 green chroma-key background (protects jade/green robes!).
  - Strict SOLE_Y = 155 grounding and uniform per-character body height (zero jumping feet / scale pop).
  - Clean deterministic 4-frame walk synthesis (Idle / Contact A / High Passing / Contact B)
    -> ZERO hair/sword popping, ZERO airborne leaping frames, ZERO inverted Left/Right moonwalking!
  - Full 8-direction rows matching R6/Wuxia 8-dir shader convention:
      Row 0 = Front (0 deg)
      Row 1 = Front-Left (45 deg)
      Row 2 = Left (90 deg)
      Row 3 = Back-Left (135 deg)
      Row 4 = Back (180 deg)
      Row 5 = Back-Right (225 deg, mirrored from Row 3)
      Row 6 = Right (270 deg, mirrored from Row 2)
      Row 7 = Front-Right (315 deg, mirrored from Row 1)
"""

from __future__ import annotations

import argparse
import json
import math
from collections import deque
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "tools" / "prologue_raw" / "sprites_5view"
OUT_DIR = ROOT / "godot_project" / "assets" / "sprites" / "wuxia_8dir"
QA_DIR = ROOT / "deliverables" / "prologue_art"
QA_LINEUP_PATH = QA_DIR / "wuxia_13chars_lineup.png"
MANIFEST_PATH = OUT_DIR / "wuxia_8dir_manifest.json"
POLICY_JSON = ROOT / "tools" / "prologue_raw" / "panel_policies.json"

CELL_W, CELL_H = 128, 160
COLS, ROWS = 4, 8
SHEET_W, SHEET_H = CELL_W * COLS, CELL_H * ROWS
SOLE_Y = 155
BASELINE_Y = 156

ARCHETYPES: list[str] = [
    "shenjuan",
    "subanxia",
    "luqingshuang",
    "huasanye",
    "boss_cao",
    "salt_bandit",
    "spy_archer",
    "qian_suanpan",
    "master_zhou",
    "innkeeper_sun",
    "waiter_xiaoer",
    "apothecary_chen",
    "boatman_wu",
    # M5 Diverse 3.2-head Qingxi Living Town NPC archetypes
    "wuguan_disciple",
    "female_vendor",
    "dock_porter",
    "scholar_youth",
    "elder_angler",
    "innkeeper_merchant",
    "waiter_hawker",
    "artisan_smith",
    "girl_apprentice",
    "cellar_overseer",
    # M7 Chapter 1 Yanyu Boat Crossing core characters
    "yinjiuniang",
    "liqi_assassin",
    "liu_ruyan",
    "hu_banxian",
    "yan_tieyi",
]

ARCH_CN: dict[str, str] = {
    "shenjuan": "沈倦·灰道仵作",
    "subanxia": "苏半夏·毒医",
    "luqingshuang": "陆青霜·女剑客",
    "huasanye": "花三爷·神偷",
    "boss_cao": "黑面曹·盐帮头目",
    "cellar_overseer": "疤面洪·盐窖管事",
    "salt_bandit": "盐帮刀手·3.2头身凶悍短打砍刀手",
    "spy_archer": "提刑司暗卫弩手",
    "qian_suanpan": "钱算盘·盐帮账房",
    "master_zhou": "周镇山·武馆馆主",
    "innkeeper_sun": "孙掌柜·客栈掌柜",
    "waiter_xiaoer": "客栈店小二",
    "apothecary_chen": "陈老掌柜·药铺",
    "boatman_wu": "青溪老船夫",
    "wuguan_disciple": "清风武馆练功弟子·青白短打扎马出拳",
    "female_vendor": "江南鱼嫂/茶娘·蓝印花布包头围裙提篮女性",
    "dock_porter": "码头扛盐壮汉·宽肩汗巾背麻袋苦力",
    "scholar_youth": "江南青衫书生·儒巾折扇长衫",
    "elder_angler": "青溪垂钓老翁·箬笠白须蓑衣钓竿",
    "innkeeper_merchant": "富态胖掌柜·圆润体态瓜皮帽红马褂算盘",
    "waiter_hawker": "青溪跑堂摊贩·白巾搭肩围裙端笼伙计",
    "artisan_smith": "铁坊壮汉铁匠·黑皮围裙重锻锤",
    "girl_apprentice": "药铺茶肆少女/药童·双丫髻鹅黄短袄裙",
    "yinjiuniang": "殷九娘·血衣楼暗刺",
    "liqi_assassin": "血刃厉七·血衣执事",
    "liu_ruyan": "柳如烟·听月画舫花魁",
    "hu_banxian": "胡半仙·无影当行掌柜",
    "yan_tieyi": "严铁衣·提刑司水闸暗探",
}

TARGET_BODY_H: dict[str, float] = {
    "boss_cao": 141.0,
    "cellar_overseer": 140.0,
    "artisan_smith": 141.0,
    "dock_porter": 140.0,
    "master_zhou": 139.0,
    "salt_bandit": 139.0,
    "shenjuan": 138.0,
    "spy_archer": 137.0,
    "innkeeper_sun": 136.0,
    "huasanye": 135.0,
    "qian_suanpan": 135.0,
    "apothecary_chen": 134.0,
    "boatman_wu": 134.0,
    "wuguan_disciple": 134.0,
    "scholar_youth": 134.0,
    "innkeeper_merchant": 134.0,
    "luqingshuang": 133.0,
    "elder_angler": 132.0,
    "subanxia": 131.0,
    "waiter_hawker": 131.0,
    "waiter_xiaoer": 130.0,
    "female_vendor": 129.0,
    "girl_apprentice": 124.0,
    # M7 Chapter 1 Yanyu Boat Crossing core characters
    "yinjiuniang": 133.0,
    "liqi_assassin": 140.0,
    "liu_ruyan": 131.0,
    "hu_banxian": 136.0,
    "yan_tieyi": 141.0,
}

# Characters wearing long robes/skirts where lower garment sways continuously instead of trouser split
ROBE_ARCHS = {
    "subanxia",
    "luqingshuang",
    "qian_suanpan",
    "master_zhou",
    "innkeeper_sun",
    "apothecary_chen",
    "shenjuan",
    "female_vendor",
    "scholar_youth",
    "elder_angler",
    "innkeeper_merchant",
    "girl_apprentice",
    "waiter_xiaoer",
    "waiter_hawker",
    "boatman_wu",
    "liu_ruyan",
    "hu_banxian",
}
CLOAK_ARCHS = {"shenjuan", "spy_archer", "boatman_wu", "luqingshuang", "elder_angler", "yinjiuniang", "liqi_assassin", "yan_tieyi"}
METAL_WEAPON_ARCHS = {"shenjuan", "luqingshuang", "boss_cao", "cellar_overseer", "salt_bandit", "spy_archer", "artisan_smith", "master_zhou", "huasanye", "yinjiuniang", "liqi_assassin", "yan_tieyi"}
M4B_ICONIC_32HEAD_ARCHS = {
    "shenjuan",
    "subanxia",
    "luqingshuang",
    "boss_cao",
    "spy_archer",
    "huasanye",
    "master_zhou",
    "apothecary_chen",
    "innkeeper_sun",
    "boatman_wu",
    "qian_suanpan",
    "waiter_xiaoer",
    "salt_bandit",
    "wuguan_disciple",
    "female_vendor",
    "dock_porter",
    "scholar_youth",
    "elder_angler",
    "innkeeper_merchant",
    "waiter_hawker",
    "artisan_smith",
    "girl_apprentice",
    "yinjiuniang",
    "liqi_assassin",
    "liu_ruyan",
    "hu_banxian",
    "yan_tieyi",
}

ROW_LABELS = [
    "0:Front(0)", "1:FrontLeft(45)", "2:Left(90)", "3:BackLeft(135)",
    "4:Back(180)", "5:BackRight(225)", "6:Right(270)", "7:FrontRight(315)",
]

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf",
    ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]


def _dilate_4(mask: np.ndarray) -> np.ndarray:
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out


def _erode_4(mask: np.ndarray) -> np.ndarray:
    out = mask.copy()
    out[1:, :] &= mask[:-1, :]
    out[:-1, :] &= mask[1:, :]
    out[:, 1:] &= mask[:, :-1]
    out[:, :-1] &= mask[:, 1:]
    return out


def _flood_fill_border(passable: np.ndarray) -> np.ndarray:
    h, w = passable.shape
    reached = np.zeros((h, w), dtype=bool)
    reached[0, :] = passable[0, :]
    reached[h - 1, :] = passable[h - 1, :]
    reached[:, 0] |= passable[:, 0]
    reached[:, w - 1] |= passable[:, w - 1]
    prev_count = -1
    for _ in range(96):
        for y in range(1, h):
            reached[y, :] |= reached[y - 1, :] & passable[y, :]
        for y in range(h - 2, -1, -1):
            reached[y, :] |= reached[y + 1, :] & passable[y, :]
        for x in range(1, w):
            reached[:, x] |= reached[:, x - 1] & passable[:, x]
        for x in range(w - 2, -1, -1):
            reached[:, x] |= reached[:, x + 1] & passable[:, x]
        cur = int(reached.sum())
        if cur == prev_count:
            break
        prev_count = cur
    return reached


def _smoothstep(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def _shift_patch(src: np.ndarray, mask: np.ndarray, dx: int, dy: int) -> tuple[np.ndarray, np.ndarray]:
    h, w = src.shape[:2]
    buf = np.zeros_like(src)
    dst_m = np.zeros((h, w), dtype=bool)
    if not mask.any():
        return buf, dst_m
    ys, xs = np.where(mask)
    nys = ys + dy
    nxs = xs + dx
    ok = (nys >= 1) & (nys < h - 3) & (nxs >= 1) & (nxs < w - 1)
    buf[nys[ok], nxs[ok]] = src[ys[ok], xs[ok]]
    dst_m[nys[ok], nxs[ok]] = True
    return buf, dst_m


def _skin_mask_rgba(arr: np.ndarray) -> np.ndarray:
    fg = arr[:, :, 3] > 128
    r = arr[:, :, 0].astype(np.int32)
    g = arr[:, :, 1].astype(np.int32)
    b = arr[:, :, 2].astype(np.int32)
    return fg & (r >= 125) & (g >= 74) & (b >= 48) & ((r - b) >= 20) & ((r - g) >= 5) & ((r - g) <= 85) & (g >= b + 2)


def _remove_tiny_islands(buf: np.ndarray, min_pixels: int = 10, max_detached_debris: int = 150, min_detach_gap: int = 4) -> np.ndarray:
    fg = buf[:, :, 3] > 0
    h, w = fg.shape
    visited = np.zeros_like(fg)
    comps: list[list[tuple[int, int]]] = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not visited[y, x]:
                q: deque[tuple[int, int]] = deque([(y, x)])
                visited[y, x] = True
                comp: list[tuple[int, int]] = []
                while q:
                    cy, cx = q.popleft()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not visited[ny, nx]:
                                visited[ny, nx] = True
                                q.append((ny, nx))
                comps.append(comp)
    if len(comps) <= 1:
        return buf
    out = buf.copy()
    main_idx = max(range(len(comps)), key=lambda i: len(comps[i]))
    main_sz = len(comps[main_idx])
    main_mask = np.zeros((h, w), dtype=bool)
    for my, mx in comps[main_idx]:
        main_mask[my, mx] = True
    # Dilate main body by min_detach_gap-1 pixels (Chebyshev neighborhood) to identify truly detached floating debris
    near_main = main_mask.copy()
    for _ in range(max(1, min_detach_gap - 1)):
        nm = near_main.copy()
        nm[1:, :] |= near_main[:-1, :]
        nm[:-1, :] |= near_main[1:, :]
        nm[:, 1:] |= near_main[:, :-1]
        nm[:, :-1] |= near_main[:, 1:]
        nm[1:, 1:] |= near_main[:-1, :-1]
        nm[1:, :-1] |= near_main[:-1, 1:]
        nm[:-1, 1:] |= near_main[1:, :-1]
        nm[:-1, :-1] |= near_main[1:, 1:]
        near_main = nm
    for idx, c in enumerate(comps):
        if idx == main_idx or len(c) >= main_sz:
            continue
        is_speckle = len(c) < min_pixels
        is_floating_debris = (len(c) <= max_detached_debris) and (not any(near_main[cy, cx] for cy, cx in c))
        if is_speckle or is_floating_debris:
            for cy, cx in c:
                out[cy, cx] = 0
    return out


def _detect_bg_mode(rgb: np.ndarray) -> str:
    h, w = rgb.shape[:2]
    corners = np.concatenate([
        rgb[0:6, 0:6].reshape(-1, 3),
        rgb[0:6, w - 6 : w].reshape(-1, 3),
        rgb[h - 6 : h, 0:6].reshape(-1, 3),
        rgb[h - 6 : h, w - 6 : w].reshape(-1, 3),
    ], axis=0)
    med = np.median(corners, axis=0)
    r, g, b = float(med[0]), float(med[1]), float(med[2])
    if min(r, b) - g > 50 and r > 150 and b > 150:
        return "magenta"
    if g - max(r, b) > 50 and g > 140:
        return "green"
    if min(r, g, b) > 210 and (max(r, g, b) - min(r, g, b)) < 28:
        return "white"
    return "solid"


def _strip_chroma_auto(rgb: np.ndarray) -> tuple[np.ndarray, str, int]:
    """Auto-strip #FF00FF magenta, #00FF00 green, pure white, or corner solid bg cleanly."""
    mode = _detect_bg_mode(rgb)
    r = rgb[:, :, 0].astype(np.int32)
    g = rgb[:, :, 1].astype(np.int32)
    b = rgb[:, :, 2].astype(np.int32)

    if mode == "magenta":
        mdom = np.minimum(r, b) - g
        core = (mdom > 48) & (r > 130) & (b > 130)
        outer = _flood_fill_border(core)
        enclosed = (mdom > 84) & (r > 155) & (b > 155) & (~outer)
        bg = outer | enclosed
        ring1 = _dilate_4(bg) & (~bg) & (mdom > 16) & (np.minimum(r, b) > 78)
        bg |= ring1
        ring2 = _dilate_4(bg) & (~bg) & (mdom > 22) & (np.minimum(r, b) > 90)
        bg |= ring2
        ring3 = _dilate_4(bg) & (~bg) & (mdom > 28) & (np.minimum(r, b) > 102)
        bg |= ring3
        enc_cnt = int(enclosed.sum())
    elif mode == "green":
        max_rb = np.maximum(r, b)
        gdom = g - max_rb
        core = (g > 140) & (gdom > 56)
        outer = _flood_fill_border(core)
        enclosed = (g > 160) & (gdom > 92) & (~outer)
        bg = outer | enclosed
        ring1 = _dilate_4(bg) & (~bg) & (gdom > 18) & (g > 66)
        bg |= ring1
        ring2 = _dilate_4(bg) & (~bg) & (gdom > 26) & (g > 80)
        bg |= ring2
        ring3 = _dilate_4(bg) & (~bg) & (gdom > 34) & (g > 94)
        bg |= ring3
        enc_cnt = int(enclosed.sum())
    elif mode == "white":
        sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
        core = (np.minimum(np.minimum(r, g), b) >= 218) & (sat <= 26)
        outer = _flood_fill_border(core)
        enclosed = (np.minimum(np.minimum(r, g), b) >= 234) & (sat <= 16) & (~outer)
        bg = outer | enclosed
        ring1 = _dilate_4(bg) & (~bg) & (np.minimum(np.minimum(r, g), b) >= 205) & (sat <= 28)
        bg |= ring1
        enc_cnt = int(enclosed.sum())
    else:
        h, w = rgb.shape[:2]
        c_med = np.median(np.concatenate([rgb[0:6, 0:6].reshape(-1, 3), rgb[0:6, w - 6 : w].reshape(-1, 3)], axis=0), axis=0)
        dist = np.linalg.norm(rgb.astype(np.float32) - c_med[None, None, :], axis=-1)
        outer = _flood_fill_border(dist <= 40.0)
        bg = outer | (_dilate_4(outer) & (dist <= 52.0))
        enc_cnt = 0

    fg = ~bg
    # Remove isolated 1px speckles
    nb = (
        np.pad(fg, 1, mode="constant")[:-2, 1:-1].astype(np.int32)
        + np.pad(fg, 1, mode="constant")[2:, 1:-1].astype(np.int32)
        + np.pad(fg, 1, mode="constant")[1:-1, :-2].astype(np.int32)
        + np.pad(fg, 1, mode="constant")[1:-1, 2:].astype(np.int32)
    )
    fg = fg & (nb >= 1)

    rgba = np.zeros((rgb.shape[0], rgb.shape[1], 4), dtype=np.uint8)
    rgba[:, :, :3] = rgb
    rgba[fg, 3] = 255

    # Aggressive 3px outer edge ring despill (plus 4th outer tap in high-res raw space for JPEG chroma bleed)
    e1 = fg & _dilate_4(~fg)
    e2 = fg & _dilate_4(e1) & (~e1)
    e3 = fg & _dilate_4(e2) & (~e1) & (~e2)
    e4 = fg & _dilate_4(e3) & (~e1) & (~e2) & (~e3)
    if mode == "magenta":
        mdom = np.minimum(r, b) - g
        for em, th, pad_g in ((e1, 4, 2), (e2, 4, 4), (e3, 8, 6), (e4, 14, 10)):
            m = em & (mdom > th)
            if m.any():
                # Clamp magenta/pinkish-purple fringe cleanly to neutral green-anchored luminance
                cap = np.clip(g[m] + pad_g, 0, 238).astype(np.uint8)
                rgba[m, 0] = np.minimum(rgba[m, 0], cap)
                rgba[m, 2] = np.minimum(rgba[m, 2], cap)
    elif mode == "green":
        max_rb = np.maximum(r, b)
        gdom = g - max_rb
        for em, th, pad_rb in ((e1, 4, 2), (e2, 4, 4), (e3, 8, 6), (e4, 14, 10)):
            m = em & (gdom > th)
            if m.any():
                rgba[m, 1] = np.clip(np.minimum(g[m], max_rb[m] + pad_rb), 0, 245).astype(np.uint8)
    elif mode == "white":
        sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
        m = (e1 | e2) & (np.minimum(np.minimum(r, g), b) >= 195) & (sat <= 26)
        rgba[m, :3] = np.clip(rgba[m, :3].astype(np.float32) * 0.72, 18, 220).astype(np.uint8)

    return rgba, mode, enc_cnt


def _extract_2d_five_poses(full_rgba: np.ndarray, n_poses: int = 5) -> list[np.ndarray] | None:
    """Extract 5 poses using 2D 8-connected components so overhanging diagonal weapons/hats
    never get chopped by a 1D vertical X-slice into neighboring frames."""
    fg = full_rgba[:, :, 3] > 128
    h, w = fg.shape
    total_fg = int(fg.sum())
    if total_fg < 2000:
        return None

    labels = np.zeros((h, w), dtype=np.int32)
    cur_lbl = 0
    comp_stats: list[dict[str, Any]] = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and labels[y, x] == 0:
                cur_lbl += 1
                q: deque[tuple[int, int]] = deque([(y, x)])
                labels[y, x] = cur_lbl
                cnt = 0
                x0 = x1 = x
                y0 = y1 = y
                sum_x = 0.0
                while q:
                    cy, cx = q.popleft()
                    cnt += 1
                    sum_x += cx
                    if cx < x0: x0 = cx
                    if cx > x1: x1 = cx
                    if cy < y0: y0 = cy
                    if cy > y1: y1 = cy
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and labels[ny, nx] == 0:
                                labels[ny, nx] = cur_lbl
                                q.append((ny, nx))
                comp_stats.append({
                    "lbl": cur_lbl, "area": cnt,
                    "x0": x0, "y0": y0, "x1": x1, "y1": y1,
                    "cx": sum_x / float(cnt),
                })

    big_thresh = max(2500, int(total_fg * 0.045))
    big = [c for c in comp_stats if c["area"] >= big_thresh]
    if len(big) != n_poses:
        return None

    big.sort(key=lambda c: c["cx"])
    # Attach small detached speckles (e.g. stray hair/ring/eye pixels, area >= 8) to nearest main pose if close
    pose_lbls: list[set[int]] = [{c["lbl"]} for c in big]
    for c in comp_stats:
        if c["area"] >= big_thresh or c["area"] < 8:
            continue
        best_i = -1
        best_d = 1e9
        for i, b_c in enumerate(big):
            dx = max(0, b_c["x0"] - c["x1"], c["x0"] - b_c["x1"])
            dy = max(0, b_c["y0"] - c["y1"], c["y0"] - b_c["y1"])
            d = math.hypot(dx, dy)
            if d < best_d:
                best_d = d
                best_i = i
        if best_i >= 0 and best_d <= 14.0:
            pose_lbls[best_i].add(c["lbl"])

    crops: list[np.ndarray] = []
    for i in range(n_poses):
        m = np.isin(labels, list(pose_lbls[i]))
        ys, xs = np.where(m)
        if len(ys) == 0:
            return None
        y0, y1 = max(0, int(ys.min()) - 2), min(h, int(ys.max()) + 3)
        x0, x1 = max(0, int(xs.min()) - 2), min(w, int(xs.max()) + 3)
        crop = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
        sub_m = m[y0:y1, x0:x1]
        crop[sub_m] = full_rgba[y0:y1, x0:x1][sub_m]
        crops.append(crop)
    return crops


def _split_five_poses(rgb: np.ndarray, arch: str) -> tuple[list[np.ndarray], str, int, str]:
    full_rgba, bg_mode, enc_cnt = _strip_chroma_auto(rgb)
    crops_2d = _extract_2d_five_poses(full_rgba)
    if crops_2d is not None:
        return crops_2d, bg_mode, enc_cnt, "connected_2d_5"
    alpha = full_rgba[:, :, 3] > 128
    h, w = alpha.shape

    col_counts = alpha.sum(axis=0)
    fg_cols = np.where(col_counts > 2)[0]
    if len(fg_cols) == 0:
        raise ValueError(f"{arch}: empty foreground after chroma-key removal ({bg_mode})")

    splits = np.where(np.diff(fg_cols) > 4)[0]
    raw_segs = np.split(fg_cols, splits + 1)

    min_pose_w = max(32, int(w * 0.045))
    merged: list[tuple[int, int]] = []
    for seg in raw_segs:
        s0, s1 = int(seg[0]), int(seg[-1])
        sw = s1 - s0 + 1
        if sw < min_pose_w and merged and (s0 - merged[-1][1]) < int(w * 0.045):
            merged[-1] = (merged[-1][0], s1)
            continue
        merged.append((s0, s1))

    segs = [(a, b) for (a, b) in merged if (b - a + 1) >= min_pose_w]
    method = "connected_5"

    while len(segs) > 5:
        areas = [int(col_counts[a : b + 1].sum()) for a, b in segs]
        si = min(range(len(segs)), key=lambda i: areas[i])
        a_s, b_s = segs[si]
        if si == 0:
            segs[1] = (a_s, segs[1][1])
        elif si == len(segs) - 1:
            segs[-2] = (segs[-2][0], b_s)
        else:
            if (a_s - segs[si - 1][1]) <= (segs[si + 1][0] - b_s):
                segs[si - 1] = (segs[si - 1][0], b_s)
            else:
                segs[si + 1] = (a_s, segs[si + 1][1])
        segs.pop(si)
        method = "merged_to_5"

    while 0 < len(segs) < 5:
        wi = max(range(len(segs)), key=lambda i: segs[i][1] - segs[i][0])
        a, b = segs[wi]
        if b - a < 60:
            break
        margin = max(14, (b - a) // 4)
        vrel = int(np.argmin(col_counts[a + margin : b - margin]))
        sx = a + margin + vrel
        segs = segs[:wi] + [(a, sx), (sx + 1, b)] + segs[wi + 1 :]
        method = "valley_split_5"

    areas = [int(col_counts[a : b + 1].sum()) for a, b in segs] if segs else []
    med_ar = float(np.median(areas)) if areas else 0.0
    if len(segs) != 5 or any(ar < med_ar * 0.22 for ar in areas):
        method = "equal_5_slices"
        slice_w = w / 5.0
        segs = []
        bounds = [0]
        for k in range(1, 5):
            nom = int(round(k * slice_w))
            lo = max(bounds[-1] + 24, nom - int(slice_w * 0.10))
            hi = min(w - 24, nom + int(slice_w * 0.10))
            cut = lo + int(np.argmin(col_counts[lo:hi])) if hi > lo else nom
            bounds.append(cut)
        bounds.append(w - 1)
        for k in range(5):
            sa, sb = bounds[k], bounds[k + 1]
            sc = np.where(col_counts[sa : sb + 1] > 0)[0]
            segs.append((sa + int(sc[0]), sa + int(sc[-1])) if len(sc) > 0 else (sa, sb))

    crops: list[np.ndarray] = []
    for a, b in segs:
        crop = full_rgba[:, max(0, a - 2) : min(w, b + 3)].copy()
        ys = np.where(crop[:, :, 3] > 128)[0]
        if len(ys) > 0:
            crop = crop[max(0, int(ys.min()) - 2) : min(h, int(ys.max()) + 3), :].copy()
        crops.append(crop)
    return crops, bg_mode, enc_cnt, method


def _measure_body_span(rgba: np.ndarray) -> dict[str, int]:
    alpha = rgba[:, :, 3] > 128
    h, w = alpha.shape
    ys_all = np.where(alpha.sum(axis=1) > 0)[0]
    if len(ys_all) == 0:
        return {"body_top_y": 19, "foot_y": SOLE_Y, "body_h": 136, "torso_cx": w // 2, "head_cx": w // 2, "raw_top_y": 19}
    foot_y = int(ys_all.max())
    raw_top_y = int(ys_all.min())
    span_raw = max(1, foot_y - raw_top_y)
    ty0 = raw_top_y + int(span_raw * 0.45)
    ty1 = raw_top_y + int(span_raw * 0.75)
    _, xs_t = np.where(alpha[ty0:ty1, :])
    torso_cx = int(np.median(xs_t)) if len(xs_t) > 0 else w // 2
    corr = max(6, min(16, int(round(span_raw * 0.036))))
    cc = alpha[:, max(0, torso_cx - corr) : min(w, torso_cx + corr + 1)].sum(axis=1)
    crows = np.where(cc >= max(3, int(round(corr * 0.50))))[0]
    body_top_y = int(crows.min()) if len(crows) > 0 else raw_top_y
    body_h = max(1, foot_y - body_top_y + 1)
    hy0 = body_top_y + int(body_h * 0.04)
    hy1 = body_top_y + int(body_h * 0.18)
    hcorr = max(10, int(round(body_h * 0.14)))
    _, xs_h = np.where(alpha[hy0:hy1, max(0, torso_cx - hcorr) : min(w, torso_cx + hcorr + 1)])
    head_cx = int(np.median(xs_h)) + max(0, torso_cx - hcorr) if len(xs_h) > 0 else torso_cx
    return {
        "body_top_y": body_top_y, "foot_y": foot_y, "body_h": body_h,
        "torso_cx": torso_cx, "head_cx": head_cx, "raw_top_y": raw_top_y,
    }


def _quantize_protected(rgb_arr: np.ndarray, fg_mask: np.ndarray, n_colors: int, boost_mask: np.ndarray | None = None, boost_repeat: int = 8) -> np.ndarray:
    out = rgb_arr.copy()
    fg_px = out[fg_mask]
    if len(fg_px) == 0:
        return out
    samples = [fg_px]
    if boost_mask is not None:
        bm = fg_mask & boost_mask
        if bm.any():
            samples.append(np.repeat(out[bm], boost_repeat, axis=0))
    cat = np.concatenate(samples, axis=0)
    pal_img = Image.fromarray(cat.reshape(1, -1, 3), mode="RGB").quantize(colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    mapped = Image.fromarray(fg_px.reshape(1, -1, 3), mode="RGB").quantize(palette=pal_img, dither=Image.Dither.NONE).convert("RGB")
    out[fg_mask] = np.array(mapped, dtype=np.uint8).reshape(-1, 3)
    return out


def _apply_ink_outline(buf: np.ndarray) -> np.ndarray:
    out = buf.copy()
    alpha = buf[:, :, 3] > 0
    if not alpha.any():
        return out
    border = _dilate_4(alpha) & (~alpha)
    rgb_f = buf[:, :, :3].astype(np.float32)
    pad_rgb = np.pad(np.where(alpha[:, :, None], rgb_f, 0.0), ((1, 1), (1, 1), (0, 0)), mode="constant")
    pad_a = np.pad(alpha.astype(np.float32), ((1, 1), (1, 1)), mode="constant")
    sum_rgb = np.zeros((CELL_H, CELL_W, 3), dtype=np.float32)
    sum_a = np.zeros((CELL_H, CELL_W), dtype=np.float32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy == 0 and dx == 0:
                continue
            sum_rgb += pad_rgb[1 + dy : 1 + dy + CELL_H, 1 + dx : 1 + dx + CELL_W]
            sum_a += pad_a[1 + dy : 1 + dy + CELL_H, 1 + dx : 1 + dx + CELL_W]
    mean_nb = sum_rgb / np.maximum(sum_a[:, :, None], 1.0)
    # Soft neutral dark Sumi ink outline: suppress chroma-key magenta/purple carry-over from neighbors
    lum_nb = 0.299 * mean_nb[:, :, 0] + 0.587 * mean_nb[:, :, 1] + 0.114 * mean_nb[:, :, 2]
    neutral_nb = 0.28 * mean_nb + 0.72 * lum_nb[:, :, None]
    tinted = np.clip(np.round(0.20 * neutral_nb + np.array([18.0, 17.0, 16.0], dtype=np.float32)), 18.0, 44.0)
    cap_m = tinted[:, :, 1] + 1.0
    tinted[:, :, 0] = np.minimum(tinted[:, :, 0], cap_m)
    tinted[:, :, 2] = np.minimum(tinted[:, :, 2], cap_m)
    out[border, :3] = tinted[border].astype(np.uint8)
    out[border, 3] = 255
    out[BASELINE_Y + 1 :, :, :] = 0
    return out


def _extract_scaled_cell(crop_rgba: np.ndarray, scale_px: float, bg_mode: str, arch: str = "") -> tuple[np.ndarray, dict[str, int]]:
    is_32head = arch in M4B_ICONIC_32HEAD_ARCHS
    max_th = SOLE_Y - 3
    max_tw = (CELL_W - 4) if is_32head else (CELL_W - 8)
    alpha = crop_rgba[:, :, 3] > 128
    ys, xs = np.where(alpha)
    sub = crop_rgba[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1].copy()
    span_sub = _measure_body_span(sub)
    eff_s = scale_px
    if sub.shape[0] * eff_s > max_th:
        eff_s = min(eff_s, max_th / float(sub.shape[0]))
    if sub.shape[1] * eff_s > max_tw:
        eff_s = min(eff_s, float(max_tw) / float(sub.shape[1]))

    tw = max(18, min(max_tw, int(round(sub.shape[1] * eff_s))))
    th = max(40, min(max_th, int(round(sub.shape[0] * eff_s))))

    rgb_bleed = sub[:, :, :3].copy()
    m_fill = (sub[:, :, 3] > 128).copy()
    for _ in range(4):
        m_next = _dilate_4(m_fill) & (~m_fill)
        if not m_next.any():
            break
        for sy, sx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            sy_i = np.clip(np.arange(sub.shape[0]) - sy, 0, sub.shape[0] - 1)
            sx_i = np.clip(np.arange(sub.shape[1]) - sx, 0, sub.shape[1] - 1)
            cand = m_fill[sy_i[:, None], sx_i[None, :]] & m_next
            rgb_bleed[cand] = rgb_bleed[sy_i[:, None], sx_i[None, :]][cand]
        m_fill |= m_next

    head_frac = 0.34 if is_32head else 0.22
    head_end_src = min(sub.shape[0], span_sub["body_top_y"] + max(18, int(round(span_sub["body_h"] * head_frac))))
    bp = Image.fromarray(rgb_bleed, mode="RGB")
    if head_end_src > 10:
        hc = bp.crop((0, 0, sub.shape[1], head_end_src)).filter(ImageFilter.UnsharpMask(radius=1.1, percent=85, threshold=2))
        bp.paste(hc, (0, 0))

    rgb_sm = np.array(bp.resize((tw, th), Image.Resampling.LANCZOS), dtype=np.uint8)
    a_sm = np.array(Image.fromarray(sub[:, :, 3], mode="L").resize((tw, th), Image.Resampling.LANCZOS), dtype=np.uint8)
    fg_sm = (a_sm >= 148) | ((a_sm >= 84) & (~_dilate_4(_erode_4(a_sm >= 112))))
    fg_sm |= (a_sm >= 96) & _erode_4(_dilate_4(fg_sm))

    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    cx_sm = int(round(span_sub["torso_cx"] * eff_s))
    pad_x = 2 if is_32head else 4
    ox = max(pad_x, min(CELL_W - tw - pad_x, (CELL_W // 2) - cx_sm))
    oy = SOLE_Y - th + 1
    cell[oy : oy + th, ox : ox + tw, :3][fg_sm] = rgb_sm[fg_sm]
    cell[oy : oy + th, ox : ox + tw, 3][fg_sm] = 255

    ys_c, _ = np.where(cell[:, :, 3] > 0)
    if len(ys_c) > 0 and int(ys_c.max()) != SOLE_Y:
        cell, _ = _shift_patch(cell, cell[:, :, 3] > 0, 0, SOLE_Y - int(ys_c.max()))

    sc = _measure_body_span(cell)
    bt = sc["body_top_y"]
    bh = max(40, SOLE_Y - bt + 1)
    if is_32head:
        neck_y = min(SOLE_Y - 40, bt + int(round(bh * 0.30)))
        shoulder_y = min(SOLE_Y - 35, bt + int(round(bh * 0.36)))
        elbow_y = min(SOLE_Y - 26, bt + int(round(bh * 0.52)))
        hip_y = min(SOLE_Y - 19, bt + int(round(bh * 0.65)))
        knee_y = min(SOLE_Y - 9, bt + int(round(bh * 0.81)))
    else:
        neck_y = min(SOLE_Y - 48, bt + int(round(bh * 0.18)))
        shoulder_y = min(SOLE_Y - 44, bt + int(round(bh * 0.23)))
        elbow_y = min(SOLE_Y - 34, bt + int(round(bh * 0.42)))
        hip_y = min(SOLE_Y - 25, bt + int(round(bh * 0.57)))
        knee_y = min(SOLE_Y - 11, bt + int(round(bh * 0.77)))

    # Post-resize 3px outer edge ring despill (eliminates downscale JPEG chroma-key halo completely!)
    fg_all = cell[:, :, 3] > 0
    e1 = fg_all & _dilate_4(~fg_all)
    e2 = fg_all & _dilate_4(e1) & (~e1)
    e3 = fg_all & _dilate_4(e2) & (~e1) & (~e2)
    if bg_mode == "magenta":
        r_p, g_p, b_p = cell[:, :, 0].astype(np.int32), cell[:, :, 1].astype(np.int32), cell[:, :, 2].astype(np.int32)
        mdom_p = np.minimum(r_p, b_p) - g_p
        for em, th, pad_g in ((e1, 4, 2), (e2, 4, 4), (e3, 10, 6)):
            sp = em & (mdom_p > th)
            if sp.any():
                cap = np.clip(g_p[sp] + pad_g, 0, 238).astype(np.uint8)
                cell[sp, 0] = np.minimum(cell[sp, 0], cap)
                cell[sp, 2] = np.minimum(cell[sp, 2], cap)
    elif bg_mode == "green":
        r_p, g_p, b_p = cell[:, :, 0].astype(np.int32), cell[:, :, 1].astype(np.int32), cell[:, :, 2].astype(np.int32)
        mrb = np.maximum(r_p, b_p)
        gdom_p = g_p - mrb
        for em, th, pad_rb in ((e1, 4, 2), (e2, 4, 4), (e3, 10, 6)):
            sp = em & (gdom_p > th)
            if sp.any():
                cell[sp, 1] = np.clip(np.minimum(g_p[sp], mrb[sp] + pad_rb), 8, 245).astype(np.uint8)

    yy, _ = np.mgrid[0:CELL_H, 0:CELL_W]
    head_m = fg_all & (yy <= neck_y + 2)
    body_m = fg_all & (yy > neck_y + 2)
    lum = 0.299 * cell[:, :, 0].astype(np.float32) + 0.587 * cell[:, :, 1].astype(np.float32) + 0.114 * cell[:, :, 2].astype(np.float32)
    eye_boost = head_m & (yy >= bt + int(bh * 0.05)) & (yy <= neck_y) & (lum <= 64.0)
    skin_boost = head_m & _skin_mask_rgba(cell)
    q_h = _quantize_protected(cell[:, :, :3], head_m, 40, eye_boost | skin_boost, 8)
    q_b = _quantize_protected(cell[:, :, :3], body_m, 72)
    cell[:, :, :3][head_m] = q_h[head_m]
    cell[:, :, :3][body_m] = q_b[body_m]

    # Final post-quantize 2px rim despill so palette quantization never re-introduces magenta/green halo
    if bg_mode == "magenta":
        r_q, g_q, b_q = cell[:, :, 0].astype(np.int32), cell[:, :, 1].astype(np.int32), cell[:, :, 2].astype(np.int32)
        mdom_q = np.minimum(r_q, b_q) - g_q
        for em, th, pad_g in ((e1, 3, 1), (e2, 4, 3)):
            sp = em & (mdom_q > th)
            if sp.any():
                cap = np.clip(g_q[sp] + pad_g, 0, 238).astype(np.uint8)
                cell[sp, 0] = np.minimum(cell[sp, 0], cap)
                cell[sp, 2] = np.minimum(cell[sp, 2], cap)
    elif bg_mode == "green":
        r_q, g_q, b_q = cell[:, :, 0].astype(np.int32), cell[:, :, 1].astype(np.int32), cell[:, :, 2].astype(np.int32)
        mrb_q = np.maximum(r_q, b_q)
        gdom_q = g_q - mrb_q
        for em, th, pad_rb in ((e1, 3, 1), (e2, 4, 3)):
            sp = em & (gdom_q > th)
            if sp.any():
                cell[sp, 1] = np.clip(np.minimum(g_q[sp], mrb_q[sp] + pad_rb), 8, 245).astype(np.uint8)

    meta = {
        "body_top_y": bt, "body_h": bh, "neck_y": neck_y, "shoulder_y": shoulder_y,
        "elbow_y": elbow_y, "hip_y": hip_y, "knee_y": knee_y,
        "torso_cx": sc["torso_cx"], "head_cx": sc["head_cx"],
    }
    return cell, meta


def _warp_upper_lean(src: np.ndarray, mask: np.ndarray, elbow_y: int, hip_y: int, lean_dx: int, bob_y: int) -> tuple[np.ndarray, np.ndarray]:
    buf = np.zeros_like(src)
    dm = np.zeros(mask.shape, dtype=bool)
    if not mask.any():
        return buf, dm
    span = max(1.0, float(hip_y - elbow_y))
    for y in np.where(mask.any(axis=1))[0]:
        ny = y + bob_y
        if not (1 <= ny < CELL_H - 3):
            continue
        dx = lean_dx if y <= elbow_y else (0 if y >= hip_y else int(round(lean_dx * (1.0 - _smoothstep((y - elbow_y) / span)))))
        xs = np.where(mask[y, :])[0]
        nxs = np.clip(xs + dx, 1, CELL_W - 2)
        buf[ny, nxs] = src[y, xs]
        dm[ny, nxs] = True
    return buf, dm


def _warp_robe_sway(src: np.ndarray, mask: np.ndarray, y0: int, y1: int, dx_base: int, dx_sway: float, dy_base: int, dy_extra: float = 0.0, fold_ph: float = 0.0, cx: int = CELL_W // 2, hem_tilt: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    buf = np.zeros_like(src)
    dm = np.zeros(mask.shape, dtype=bool)
    if not mask.any():
        return buf, dm
    span = max(1.0, float(y1 - y0))
    sdir = -1.0 if dx_sway < -0.1 else (1.0 if dx_sway > 0.1 else 0.0)
    for y in np.where(mask.any(axis=1))[0]:
        t = _smoothstep((y - y0) / span) if y > y0 else 0.0
        dx = dx_base + int(round(dx_sway * t))
        for x in np.where(mask[y, :])[0]:
            sn = max(-1.0, min(1.0, (x - cx) / 22.0))
            ny = y + dy_base + int(round((dy_extra + hem_tilt * sn) * t))
            if not (1 <= ny < CELL_H - 3):
                continue
            nx = max(1, min(CELL_W - 2, x + dx))
            px = src[y, x].copy()
            if abs(fold_ph) > 0.05 and t > 0.05:
                rip = math.sin((x - cx) * 0.30 + fold_ph) * 0.09 * t + sdir * sn * 0.045 * t
                px[:3] = np.clip(px[:3].astype(np.float32) * (1.0 + rip), 14, 238).astype(np.uint8)
            buf[ny, nx] = px
            dm[ny, nx] = True
            if abs(int(round(dx_sway * t))) >= 2:
                sb = -1 if dx_sway > 0 else 1
                if 1 <= nx + sb < CELL_W - 1 and not dm[ny, nx + sb]:
                    buf[ny, nx + sb] = px
                    dm[ny, nx + sb] = True
    gap = (~dm[1:-1, :]) & dm[:-2, :] & dm[2:, :]
    if gap.any():
        yg, xg = np.where(gap)
        yg = yg + 1
        buf[yg, xg, :3] = ((buf[yg - 1, xg, :3].astype(np.int32) + buf[yg + 1, xg, :3].astype(np.int32)) // 2).astype(np.uint8)
        buf[yg, xg, 3] = 255
        dm[yg, xg] = True
    return buf, dm


def _articulate_limb(src: np.ndarray, mask: np.ndarray, anchor_y: int, rigid_y: int, dx_end: float, dy_end: float, shade: float = 1.0, slim: float = 1.0, dx_a: float = 0.0, dy_a: float = 0.0, mid_bend: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    buf = np.zeros_like(src)
    dm = np.zeros(mask.shape, dtype=bool)
    if not mask.any():
        return buf, dm
    ys_m = np.where(mask.any(axis=1))[0]
    span = max(1.0, float(rigid_y - anchor_y))
    ref_ys = ys_m[(ys_m >= max(anchor_y + 10, rigid_y - 16)) & (ys_m <= rigid_y + 8)]
    if len(ref_ys) == 0:
        ref_ys = ys_m
    rws = [int(np.where(mask[ry, :])[0].ptp() + 1) for ry in ref_ys if np.where(mask[ry, :])[0].size > 0]
    gw = float(np.median(rws)) if rws else 14.0
    _, xs_ref = np.where(mask[ref_ys, :])
    pivot = 0.5 * (float(xs_ref.min()) + float(xs_ref.max())) if len(xs_ref) > 0 else float(CELL_W // 2)
    use_slim = (slim < 0.98) and (gw >= 13.0)
    t_rat = max(0.56, max(10.0, gw * slim) / gw) if use_slim else 1.0

    for y in ys_m:
        t = 0.0 if y <= anchor_y else (1.0 if y >= rigid_y else (y - anchor_y) / span)
        bend = 4.0 * t * (1.0 - t) * mid_bend
        dx_r = int(round(dx_a + (dx_end - dx_a) * (t ** 1.05) + bend))
        dy_r = int(round(dy_a + (dy_end - dy_a) * t))
        ny = y + dy_r
        if not (1 <= ny < CELL_H - 3):
            continue
        xs = np.where(mask[y, :])[0]
        rat = 1.0 - (1.0 - t_rat) * (t ** 0.85) if use_slim else 1.0
        for x in xs:
            sx = (pivot + (x - pivot) * rat) if rat < 0.99 else float(x)
            nx = max(1, min(CELL_W - 2, int(round(sx)) + dx_r))
            px = src[y, x].copy()
            if shade != 1.0:
                px[:3] = np.clip(px[:3].astype(np.float32) * shade, 14, 240).astype(np.uint8)
            buf[ny, nx] = px
            dm[ny, nx] = True
            if abs(dx_r - int(round(dx_a))) >= 2 and anchor_y < y < rigid_y:
                sb = -1 if dx_r > dx_a else 1
                if 1 <= nx + sb < CELL_W - 1 and not dm[ny, nx + sb]:
                    buf[ny, nx + sb] = px
                    dm[ny, nx + sb] = True
    return buf, dm


def _bridge_seams(comp: np.ndarray, y0: int, y1: int, cx: int, y_solid: int = 0) -> np.ndarray:
    out = comp.copy()
    fg = out[:, :, 3] > 0
    for y in range(max(2, y0), min(CELL_H - 4, y1 + 1)):
        xs = np.where(fg[y, :])[0]
        if len(xs) < 2:
            continue
        x_lo, x_hi = int(xs.min()), int(xs.max())
        x = x_lo
        while x <= x_hi:
            if not fg[y, x]:
                gx0 = x
                while x <= x_hi and not fg[y, x]:
                    x += 1
                gx1 = x - 1
                gw = gx1 - gx0 + 1
                if gw <= 3 and gx0 > x_lo and gx1 < x_hi and abs(0.5 * (gx0 + gx1) - cx) <= 22:
                    if (y <= y_solid) or (fg[y - 1, gx0 : gx1 + 1].any() and fg[y + 1, gx0 : gx1 + 1].any()):
                        lc = out[y, gx0 - 1, :3].astype(np.float32)
                        rc = out[y, gx1 + 1, :3].astype(np.float32)
                        for gx in range(gx0, gx1 + 1):
                            t = (gx - gx0 + 1) / float(gw + 1)
                            out[y, gx, :3] = np.clip((1.0 - t) * lc + t * rc, 16, 232).astype(np.uint8)
                            out[y, gx, 3] = 255
            else:
                x += 1
    return out


def _foot_bottom(mask: np.ndarray) -> int:
    ys = np.where(mask.any(axis=1))[0]
    return int(ys.max()) if len(ys) > 0 else SOLE_Y


def _is_robe(fg: np.ndarray, hip_y: int, cx: int, arch: str) -> bool:
    if arch in ROBE_ARCHS:
        return True
    y0, y1 = max(hip_y + 4, SOLE_Y - 38), SOLE_Y - 14
    if y1 <= y0:
        return False
    single = total = 0
    for y in range(y0, y1):
        xs = np.where(fg[y, max(0, cx - 26) : min(CELL_W, cx + 27)])[0]
        if len(xs) >= 14:
            total += 1
            if (np.diff(xs) <= 2).all():
                single += 1
    return total >= 8 and (single / float(total)) >= 0.76


def _find_leg_split(fg: np.ndarray, hip_y: int, cx: int) -> int:
    y0, y1 = max(hip_y + 10, SOLE_Y - 34), SOLE_Y - 4
    lo, hi = max(4, cx - 9), min(CELL_W - 4, cx + 10)
    if y1 <= y0 or hi <= lo:
        return cx
    score = fg[max(y0, SOLE_Y - 20) : y1, lo:hi].sum(axis=0) * 2 + fg[y0:y1, lo:hi].sum(axis=0)
    return lo + int(np.argmin(score))


def _smoothstep_arr(t: np.ndarray) -> np.ndarray:
    tc = np.clip(t, 0.0, 1.0)
    return tc * tc * (3.0 - 2.0 * tc)


def _backward_warp_continuous(
    base: np.ndarray,
    dx_field: np.ndarray,
    dy_field: np.ndarray,
    shade_field: np.ndarray | None = None,
) -> np.ndarray:
    """Pull-sample `base` using a smooth C1 continuous displacement field (dx, dy).
    Guarantees ZERO 1px holes, ZERO horizontal cut cracks across aprons/cloaks/robes,
    and ZERO disconnected sword scabbards!
    """
    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W].astype(np.float32)
    sx = np.rint(xx - dx_field).astype(np.int32)
    sy = np.rint(yy - dy_field).astype(np.int32)
    valid = (sx >= 0) & (sx < CELL_W) & (sy >= 0) & (sy < CELL_H)
    sx_c = np.clip(sx, 0, CELL_W - 1)
    sy_c = np.clip(sy, 0, CELL_H - 1)
    out = np.zeros_like(base)
    sampled = base[sy_c, sx_c]
    fg = valid & (sampled[:, :, 3] > 0)
    # Keep 1px border margin for clean Sumi outline
    fg[0, :] = False
    fg[:, 0] = False
    fg[:, CELL_W - 1] = False
    fg[SOLE_Y + 1 :, :] = False
    out[fg] = sampled[fg]
    if shade_field is not None:
        rgb = out[:, :, :3].astype(np.float32)
        rgb *= shade_field[:, :, None]
        out[fg, :3] = np.clip(np.rint(rgb[fg]), 12.0, 244.0).astype(np.uint8)
    return out


def _synth_walk_cardinal(base: np.ndarray, col: int, row: int, arch: str, meta: dict[str, int]) -> np.ndarray:
    """Continuous C1 backward-warped cardinal walk (Rows 0 Front & 4 Back).
    Zero hard horizontal cuts across aprons, robes, cloaks, or diagonal weapons.
    """
    cx = float(meta["torso_cx"])
    sy = float(meta["shoulder_y"])
    ey = float(meta["elbow_y"])
    hy = float(meta["hip_y"])
    ky = float(meta["knee_y"])
    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W].astype(np.float32)

    w_low = _smoothstep_arr((yy - (hy - 6.0)) / max(10.0, float(SOLE_Y - 8) - (hy - 6.0)))
    w_foot = _smoothstep_arr((yy - (ky + 1.0)) / max(6.0, float(SOLE_Y) - (ky + 1.0)))
    w_arm = (
        _smoothstep_arr((np.abs(xx - cx) - 12.0) / 7.0)
        * _smoothstep_arr((yy - (sy - 2.0)) / 8.0)
        * (1.0 - _smoothstep_arr((yy - (hy + 5.0)) / 10.0))
    )
    side_s = np.tanh((xx - cx) / 10.0)  # -1 left side, +1 right side, smooth across center
    left_w = np.maximum(0.0, -side_s)
    right_w = np.maximum(0.0, side_s)

    if col == 1:
        # Left foot planted at SOLE_Y, right foot slightly lifted, torso dips +1.6px & leans gently left
        dx = -1.1 * (1.0 - w_low) - 2.0 * w_low + 0.5 * w_foot * side_s
        dy = 1.7 * (1.0 - w_foot) - 2.4 * w_foot * right_w + 1.6 * w_arm * (-side_s)
        shade = 1.0 + 0.045 * w_low * (left_w - right_w)
    elif col == 3:
        # Right foot planted at SOLE_Y, left foot slightly lifted, torso dips +1.6px & leans gently right
        dx = 1.1 * (1.0 - w_low) + 2.0 * w_low + 0.5 * w_foot * side_s
        dy = 1.7 * (1.0 - w_foot) - 2.4 * w_foot * left_w + 1.6 * w_arm * side_s
        shade = 1.0 + 0.045 * w_low * (right_w - left_w)
    else:
        # Passing frame: high bounce (-1.8px upper body), planted sole stays grounded, subtle center tuck
        dx = -0.6 * w_low * side_s - 0.5 * w_low
        dy = -1.8 * (1.0 - w_foot) - 1.4 * w_foot * left_w
        shade = 1.0 + 0.025 * w_low * side_s

    return _backward_warp_continuous(base, dx, dy, shade)


def _synth_walk_side_diag(base: np.ndarray, col: int, row: int, arch: str, meta: dict[str, int]) -> np.ndarray:
    """Continuous C1 backward-warped side/diagonal walk (Rows 1 Front-Left, 2 Left, 3 Back-Left).
    All 3 rows face Left (fwd = -1). Smooth diffeomorphism prevents horizontal cloak/apron splits
    and preserves straight diagonal swords/staffs with 0 broken segments.
    """
    fwd = -1.0
    is_side = (row == 2)
    is_robe_like = arch in ROBE_ARCHS or _is_robe(base[:, :, 3] > 0, meta["hip_y"], meta["torso_cx"], arch)
    cx = float(meta["torso_cx"])
    sy = float(meta["shoulder_y"])
    ey = float(meta["elbow_y"])
    hy = float(meta["hip_y"])
    ky = float(meta["knee_y"])
    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W].astype(np.float32)

    w_head = 1.0 - _smoothstep_arr((yy - ey) / max(8.0, hy - ey))
    w_low = _smoothstep_arr((yy - (hy - 6.0)) / max(10.0, float(SOLE_Y - 6) - (hy - 6.0)))
    w_foot = _smoothstep_arr((yy - (ky + 1.0)) / max(6.0, float(SOLE_Y) - (ky + 1.0)))
    # Smooth front-to-back coordinate: -1 = front/left side, +1 = back/right side
    u_fb = np.tanh((xx - cx) / 10.5)
    front_w = np.maximum(0.0, -u_fb)
    back_w = np.maximum(0.0, u_fb)

    # Keep stride gentle enough that d(dx)/dx < 0.35 everywhere (strictly monotonic, zero tearing!)
    stride_amp = (3.1 if is_side else 2.2) * (0.84 if is_robe_like else 1.0)
    sway_amp = 1.6 if is_side else 1.2

    if col == 1:
        # Contact A: gentle forward lean, front foot planted forward, rear foot slightly lifted trailing
        dx = (1.2 * fwd) * w_head + stride_amp * w_low * u_fb + (0.7 * fwd) * w_low
        dy = 1.7 * (1.0 - w_foot) - 2.3 * w_foot * back_w
        shade = 1.0 + 0.05 * w_low * (front_w - back_w)
    elif col == 2:
        # High Passing: torso rises -1.8px, stride narrows smoothly inward, trailing ankle lifts
        dx = (0.4 * fwd) * w_head - (stride_amp * 0.48) * w_low * u_fb
        dy = -1.8 * (1.0 - w_foot) - 1.9 * w_foot * back_w
        shade = 1.0 + 0.025 * w_low * (front_w - back_w)
    else:
        # Contact B: opposite phase, rear side swings forward slightly, front ankle eases off ground
        dx = (1.0 * fwd) * w_head + (stride_amp * 0.88) * w_low * u_fb - (sway_amp * fwd) * w_low
        dy = 1.7 * (1.0 - w_foot) - 2.1 * w_foot * front_w
        shade = 1.0 + 0.05 * w_low * (back_w - front_w)

    return _backward_warp_continuous(base, dx, dy, shade)


def _finalize_cell(comp: np.ndarray) -> np.ndarray:
    buf = _remove_tiny_islands(comp, 14)
    buf[0, :, :] = 0
    buf[:, 0, :] = 0
    buf[:, CELL_W - 1, :] = 0
    buf[SOLE_Y + 1 :, :, :] = 0
    ys = np.where(buf[:, :, 3] > 0)[0]
    if len(ys) > 0 and int(ys.max()) != SOLE_Y:
        dy = SOLE_Y - int(ys.max())
        if int(ys.min()) + dy >= 1:
            fx, fm = _shift_patch(buf, buf[:, :, 3] > 0, 0, dy)
            buf = np.zeros_like(buf)
            buf[fm] = fx[fm]
    return _apply_ink_outline(buf)


def _build_cell_normal_and_orm(arch: str, cell: np.ndarray, span: dict[str, int]) -> tuple[np.ndarray, np.ndarray]:
    bt, bh, fy = span["body_top_y"], span["body_h"], span["foot_y"]
    head_frac = 0.29 if arch in M4B_ICONIC_32HEAD_ARCHS else 0.19
    head_end = min(fy, bt + max(18, int(round(bh * head_frac))))
    opaque = cell[:, :, 3] > 0

    # Gentle painterly HD-2D cylindrical normal (no harsh 50/50 vertical crease!)
    nx_cyl = np.zeros((CELL_H, CELL_W), dtype=np.float32)
    for y in range(CELL_H):
        row = opaque[y, :]
        if not row.any():
            continue
        diffs = np.diff(np.concatenate(([False], row, [False])).astype(np.int8))
        for x0, x1 in zip(np.where(diffs == 1)[0], np.where(diffs == -1)[0] - 1):
            cx = 0.5 * (x0 + x1)
            hw = max(0.5 * (x1 - x0), 3.5)
            nx_cyl[y, x0 : x1 + 1] = np.clip(((np.arange(x0, x1 + 1, dtype=np.float32) - cx) / hw) * 0.34, -0.38, 0.38)

    yy = np.arange(CELL_H, dtype=np.float32)[:, None]
    hh = max(float(head_end - bt + 1), 16.0)
    ny_head = np.clip((((bt + 0.48 * hh) - yy) / max(0.5 * hh, 6.0)) * 0.24, -0.22, 0.26)
    t_bl = np.clip((yy - (bt + 0.16 * bh)) / max(0.08 * bh, 1.0), 0.0, 1.0)
    hw = 1.0 - (t_bl * t_bl * (3.0 - 2.0 * t_bl))
    ny_base = hw * ny_head + (1.0 - hw) * 0.04

    rgb_f = cell[:, :, :3].astype(np.float32) / 255.0
    lum = 0.299 * rgb_f[:, :, 0] + 0.587 * rgb_f[:, :, 1] + 0.114 * rgb_f[:, :, 2]
    pl = np.pad(lum, 1, mode="edge")
    gx = (pl[1:-1, 2:] - pl[1:-1, :-2]) * 0.12
    gy = (pl[2:, 1:-1] - pl[:-2, 1:-1]) * 0.12

    nx = nx_cyl - gx
    ny = ny_base + gy
    xy2 = nx * nx + ny * ny
    sc = np.where(xy2 > 0.65, np.sqrt(0.65 / np.maximum(xy2, 1e-6)), 1.0)
    nx *= sc
    ny *= sc
    nz = np.sqrt(np.maximum(0.35, 1.0 - nx * nx - ny * ny))
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv; ny *= inv; nz *= inv

    norm = np.empty((CELL_H, CELL_W, 3), dtype=np.uint8)
    norm[:, :, 0] = np.where(opaque, np.clip(np.round((nx * 0.5 + 0.5) * 255), 0, 255), 128).astype(np.uint8)
    norm[:, :, 1] = np.where(opaque, np.clip(np.round((-ny * 0.5 + 0.5) * 255), 0, 255), 128).astype(np.uint8)
    norm[:, :, 2] = np.where(opaque, np.clip(np.round((nz * 0.5 + 0.5) * 255), 0, 255), 255).astype(np.uint8)

    # ORM (R=Roughness, G=Metallic, B=AO):
    # Fabric & skin stay strictly matte (rough=234, met=0); mild metallic ONLY on crisp bright silver steel!
    cmax = rgb_f.max(axis=2)
    cmin = rgb_f.min(axis=2)
    sat = np.where(cmax > 1e-5, (cmax - cmin) / np.maximum(cmax, 1e-5), 0.0)
    metal = opaque & (arch in METAL_WEAPON_ARCHS) & (yy > head_end) & (sat < 0.10) & (cmax > 0.62) & (cmax < 0.88)
    rough = np.full((CELL_H, CELL_W), 234, dtype=np.uint8)
    rough[metal] = 155
    met_u8 = np.where(metal, 68, 0).astype(np.uint8)

    fzh = max(10.0, 0.15 * float(bh))
    tf = np.clip((yy - (fy - fzh)) / fzh, 0.0, 1.0)
    ao = np.clip(1.0 - 0.18 * (tf * tf), 0.74, 1.0)
    ao_u8 = np.where(opaque, np.clip(np.round(ao * 255.0), 0, 255), 255).astype(np.uint8)
    orm = np.dstack([rough, met_u8, ao_u8])
    return norm, orm


def _find_raw_plate(arch: str) -> Path | None:
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        p = RAW_DIR / f"{arch}{ext}"
        if p.exists():
            return p
    return None


def _load_policies() -> dict[str, Any]:
    if POLICY_JSON.exists():
        try:
            return json.loads(POLICY_JSON.read_text(encoding="utf-8"))
        except Exception:
            pass
    return {}


def _verify_sheet_facing(arch: str, sheet: np.ndarray) -> dict[str, Any]:
    """Verify Rows 1, 2, 3 (Front-Left / Pure-Left / Back-Left) face viewer's LEFT
    and Rows 5, 6, 7 mirror them cleanly. NEVER silently skips masked/hatted roles!
    """
    row_stats: dict[str, dict[str, Any]] = {}
    for r_idx in (1, 2, 3):
        cell = sheet[r_idx * CELL_H : (r_idx + 1) * CELL_H, 0:CELL_W]
        fg = cell[:, :, 3] > 0
        if not fg.any():
            return {"ok": False, "reason": f"empty_r{r_idx}", "face_dx": 0.0, "head_skin_px": 0, "rows": row_stats}
        sp = _measure_body_span(cell)
        bt, bh = sp["body_top_y"], max(40, sp["body_h"])
        hcx = sp["head_cx"]
        hy0 = bt + int(round(bh * 0.06))
        hy1 = bt + int(round(bh * 0.28))
        xlo = max(0, hcx - 20)
        xhi = min(CELL_W, hcx + 21)
        head_fg = np.zeros_like(fg)
        head_fg[hy0:hy1, xlo:xhi] = fg[hy0:hy1, xlo:xhi]
        skin = _skin_mask_rgba(cell) & head_fg
        _, hxs = np.where(head_fg)
        _, sxs = np.where(skin)
        # Structural mid-torso/weapon forward protrusion (fallback when face fully occluded)
        my0 = bt + int(round(bh * 0.26))
        my1 = bt + int(round(bh * 0.66))
        _, xs_all = np.where(fg)
        _, xs_mid = np.where(fg[my0:my1, :])
        med_x = float(np.median(xs_all))
        ext_lr = float((med_x - float(xs_mid.min())) - (float(xs_mid.max()) - med_x)) if len(xs_mid) > 0 else 0.0
        fdx = float(np.mean(sxs) - np.mean(hxs)) if (len(hxs) > 0 and len(sxs) > 0) else None
        row_stats[f"R{r_idx}"] = {
            "head_skin_px": int(len(sxs)),
            "face_dx": round(fdx, 2) if fdx is not None else None,
            "ext_lr": round(ext_lr, 1),
        }

    r1 = row_stats["R1"]
    r2 = row_stats["R2"]
    r3 = row_stats["R3"]
    r2_skin = int(r2["head_skin_px"])
    r1_skin = int(r1["head_skin_px"])

    # Primary check: face-skin centroid in R2 (and weighted R1+R2), lowered to >=15px so masked roles (e.g. spy_archer=56px) are enforced!
    if r2_skin >= 15 and r2["face_dx"] is not None:
        r2_dx = float(r2["face_dx"])
        if r1_skin >= 15 and r1["face_dx"] is not None:
            r1_dx = float(r1["face_dx"])
            w_dx = (r2_dx * max(r2_skin, 40) * 1.4 + r1_dx * max(r1_skin, 30)) / (max(r2_skin, 40) * 1.4 + max(r1_skin, 30))
            ok = (r2_dx <= 0.5) and (w_dx <= 0.5)
        else:
            ok = r2_dx <= 0.5
        return {
            "ok": ok,
            "reason": "left_ok" if ok else "INVERTED_FACING_RIGHT",
            "face_dx": round(r2_dx, 2),
            "head_skin_px": r2_skin,
            "rows": row_stats,
        }

    # Secondary check for completely masked/helmeted sprites (<15 head skin px in R2):
    # Require weapon/torso/hat silhouette protrusion across R1/R2/R3 to lean left (ext_lr >= 0), NEVER silently skip!
    avg_ext_lr = (float(r1["ext_lr"]) + float(r2["ext_lr"]) * 1.5 + float(r3["ext_lr"])) / 3.5
    ok = avg_ext_lr >= 0.0
    return {
        "ok": ok,
        "reason": "masked_silhouette_left_ok" if ok else "MASKED_INVERTED_FACING_RIGHT",
        "face_dx": round(-avg_ext_lr, 2),
        "head_skin_px": r2_skin,
        "rows": row_stats,
    }


WALK_VIEW_FILES = ["front", "front_left", "left", "back_left", "back"]  # -> rows 0..4 (rows 5..7 mirror 3..1)


def _load_walk_rows(arch: str, walk_dir: Path | None) -> tuple[list[list[np.ndarray]], str] | None:
    """Hand-drawn walk frames (docs/handoff/素材升级说明_给电脑端CC.md §2.3).
    walk_dir/<arch>/<view>.png: one view per image, 4 frames in a row
    (idle / left foot forward / passing / right foot forward), chroma-key background,
    side and diagonal views already facing the viewer's LEFT.
    Returns None unless all 5 views exist and each splits into exactly 4 figures."""
    if walk_dir is None:
        return None
    d = walk_dir / arch
    paths = [d / f"{v}.png" for v in WALK_VIEW_FILES]
    if not all(p.exists() for p in paths):
        return None
    rows: list[list[np.ndarray]] = []
    bg_mode = "magenta"
    for p in paths:
        rgba, bg_mode, _ = _strip_chroma_auto(np.array(Image.open(p).convert("RGB"), dtype=np.uint8))
        frames = _extract_2d_five_poses(rgba, n_poses=COLS)
        if frames is None:
            raise ValueError(f"{arch}: {p.name} does not split into exactly {COLS} separate figures")
        rows.append(frames)
    return rows, bg_mode


def _build_walk_rows(arch: str, rows_src: list[list[np.ndarray]], bg_mode: str, sheet: np.ndarray) -> list[int]:
    """Place hand-drawn frames. Each view image may draw the figure at its own size, so every row gets one
    scale from its standing frame (body_h -> TARGET_BODY_H) shared by all 4 frames: no height pop between
    frames, equal height across directions. Feet land on SOLE_Y in _extract_scaled_cell."""
    target_h = TARGET_BODY_H.get(arch, 136.0)
    max_th = SOLE_Y - 3
    max_tw = (CELL_W - 4) if arch in M4B_ICONIC_32HEAD_ARCHS else (CELL_W - 8)
    bheights: list[int] = []
    for row, frames in enumerate(rows_src):
        uscale = target_h / max(40.0, float(_measure_body_span(frames[0])["body_h"]))
        for fr in frames:
            ys, xs = np.where(fr[:, :, 3] > 128)
            uscale = min(uscale, max_th / float(ys.max() - ys.min() + 1), max_tw / float(xs.max() - xs.min() + 1))
        # Generated sheets sometimes draw later frames a little bigger: cap each frame at +2 / -4 px of the
        # standing frame's scaled height so the cycle bobs like the old sheets (<=4 px) but never pops.
        raw_h = [float(np.where(f[:, :, 3] > 128)[0].ptp() + 1) for f in frames]
        for col in range(COLS):
            fh = float(np.clip(raw_h[col], raw_h[0] - 4.0 / uscale, raw_h[0] + 2.0 / uscale))
            cell, meta = _extract_scaled_cell(frames[col], uscale * fh / raw_h[col], bg_mode, arch)
            if col == 0:
                bheights.append(int(meta["body_h"]))
            sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = _finalize_cell(cell)
    return bheights


def build_one(arch: str, raw_path: Path, policies: dict[str, Any], strict: bool = False, walk_dir: Path | None = None) -> dict[str, Any]:
    walk = _load_walk_rows(arch, walk_dir)
    if walk is not None:
        sheet = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
        bheights = _build_walk_rows(arch, walk[0], walk[1], sheet)
        return _finish_sheet(arch, sheet, bheights, walk[1], "walk_dir_4x5", "hand_drawn_walk", strict)
    raw_rgb = np.array(Image.open(raw_path).convert("RGB"), dtype=np.uint8)
    crops, bg_mode, enc_px, split_m = _split_five_poses(raw_rgb, arch)
    spans = [_measure_body_span(c) for c in crops]
    med_h = max(40.0, float(np.median([s["body_h"] for s in spans])))
    target_h = TARGET_BODY_H.get(arch, 136.0)
    uscale = target_h / med_h

    # Default policy: prompt produces [0=Front, 1=Front-Left, 2=Left, 3=Back-Left, 4=Back] -> facing LEFT directly!
    # Policy "right_facing": prompt produced [0=Front, 1=Front-Right, 2=Right, 3=Back-Right, 4=Back] -> flip 1,2,3 to face LEFT!
    # Policy dict {"order": [0,1,2,3,4], "flip": [False, False, False, False, False]} allows per-panel exact control!
    pol = policies.get(arch, "left_facing")
    if isinstance(pol, dict):
        order = pol.get("order", [0, 1, 2, 3, 4])
        flips = pol.get("flip", [False, False, False, False, False])
        oriented = [np.fliplr(crops[order[i]]).copy() if flips[i] else crops[order[i]] for i in range(5)]
    elif pol == "right_facing":
        oriented = [crops[0], np.fliplr(crops[1]).copy(), np.fliplr(crops[2]).copy(), np.fliplr(crops[3]).copy(), crops[4]]
    else:
        oriented = list(crops)

    sheet = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
    bheights: list[int] = []

    for row in range(5):
        base_c, meta = _extract_scaled_cell(oriented[row], uscale, bg_mode, arch)
        bheights.append(int(meta["body_h"]))
        for col in range(COLS):
            if col == 0:
                fr = _finalize_cell(base_c)
            elif row in (0, 4):
                fr = _finalize_cell(_synth_walk_cardinal(base_c, col, row, arch, meta))
            else:
                fr = _finalize_cell(_synth_walk_side_diag(base_c, col, row, arch, meta))
            sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = fr

    return _finish_sheet(arch, sheet, bheights, bg_mode, split_m, pol, strict)


def _finish_sheet(arch: str, sheet: np.ndarray, bheights: list[int], bg_mode: str, split_m: str, pol: Any, strict: bool) -> dict[str, Any]:
    norm_s = np.zeros((SHEET_H, SHEET_W, 3), dtype=np.uint8)
    orm_s = np.zeros((SHEET_H, SHEET_W, 3), dtype=np.uint8)
    for src_r, dst_r in ((1, 7), (2, 6), (3, 5)):
        for col in range(COLS):
            x0, x1 = col * CELL_W, (col + 1) * CELL_W
            sheet[dst_r * CELL_H : (dst_r + 1) * CELL_H, x0:x1] = np.fliplr(sheet[src_r * CELL_H : (src_r + 1) * CELL_H, x0:x1]).copy()

    facing_check = _verify_sheet_facing(arch, sheet)
    if strict and not facing_check["ok"]:
        raise AssertionError(
            f"[FACING_FAIL] {arch}: Row 2 pure-Left profile appears inverted! "
            f"face_dx={facing_check['face_dx']:+.2f}px (head_skin_px={facing_check['head_skin_px']}). "
            f"Fix flip flags in {POLICY_JSON}!"
        )

    for r in range(ROWS):
        for c in range(COLS):
            y0, y1 = r * CELL_H, (r + 1) * CELL_H
            x0, x1 = c * CELL_W, (c + 1) * CELL_W
            cell = sheet[y0:y1, x0:x1]
            sp = _measure_body_span(cell)
            nm, om = _build_cell_normal_and_orm(arch, cell, sp)
            norm_s[y0:y1, x0:x1] = nm
            orm_s[y0:y1, x0:x1] = om

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, mode="RGBA").save(OUT_DIR / f"{arch}_sheet.png")
    Image.fromarray(norm_s, mode="RGB").save(OUT_DIR / f"{arch}_sheet_normal.png")
    Image.fromarray(orm_s, mode="RGB").save(OUT_DIR / f"{arch}_sheet_orm.png")
    return {
        "archetype": arch,
        "cn_name": ARCH_CN.get(arch, arch),
        "bg_mode": bg_mode,
        "split_method": split_m,
        "policy": pol,
        "facing_check": facing_check,
        "body_heights": bheights,
        "sheet": f"res://assets/sprites/wuxia_8dir/{arch}_sheet.png",
        "normal": f"res://assets/sprites/wuxia_8dir/{arch}_sheet_normal.png",
        "orm": f"res://assets/sprites/wuxia_8dir/{arch}_sheet_orm.png",
    }


def _load_font(sz: int):
    for p in FONT_CANDIDATES:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), sz)
            except OSError:
                pass
    return ImageFont.load_default()


def render_qa_lineup(entries: dict[str, dict[str, Any]]) -> Path:
    QA_DIR.mkdir(parents=True, exist_ok=True)
    fh, fs, fl = _load_font(22), _load_font(14), _load_font(12)
    n_cols = 11
    pad, hdr_h, lbl_h = 12, 54, 24
    row_h = CELL_H + lbl_h + 8
    W = pad * 2 + 195 + n_cols * (CELL_W + 6)
    H = hdr_h + len(ARCHETYPES) * row_h + pad
    cv = Image.new("RGB", (W, H), (22, 24, 28))
    dr = ImageDraw.Draw(cv)
    built = sum(1 for a in ARCHETYPES if (OUT_DIR / f"{a}_sheet.png").exists())
    dr.text((pad, 14), f"《青溪寒刃》全镇 {len(ARCHETYPES)} 角色 8 向 HD-2D 精灵质检总表 ({built}/{len(ARCHETYPES)} | 512x1280 4x8 | SOLE_Y={SOLE_Y})", fill=(242, 232, 204), font=fh)
    titles = ["R0 正面", "R1 左前", "R2 正左", "R3 左后", "R4 背面", "R5 右后", "R6 正右", "R7 右前", "R2 走F1", "R2 走F2", "R2 走F3"]
    for ri, arch in enumerate(ARCHETYPES):
        y0 = hdr_h + ri * row_h
        dr.text((pad, y0 + 22), f"#{ri + 1:02d} {arch}", fill=(228, 222, 206), font=fs)
        dr.text((pad, y0 + 44), ARCH_CN.get(arch, arch), fill=(148, 208, 178), font=fs)
        sp = OUT_DIR / f"{arch}_sheet.png"
        im = Image.open(sp).convert("RGBA") if sp.exists() else None
        for ci in range(n_cols):
            x0 = pad + 195 + ci * (CELL_W + 6)
            dr.rectangle([x0, y0 + lbl_h, x0 + CELL_W - 1, y0 + lbl_h + CELL_H - 1], fill=(38, 42, 48), outline=(66, 72, 82))
            if ri == 0:
                dr.text((x0 + 4, y0 + 4), titles[ci], fill=(202, 208, 218), font=fl)
            if im is not None:
                sr, sc = (ci, 0) if ci < 8 else (2, ci - 7)
                cell = im.crop((sc * CELL_W, sr * CELL_H, (sc + 1) * CELL_W, (sr + 1) * CELL_H))
                cv.paste(cell, (x0, y0 + lbl_h), cell)
            else:
                dr.text((x0 + 20, y0 + lbl_h + 70), "PENDING", fill=(110, 116, 126), font=fl)
    cv.save(QA_LINEUP_PATH)
    return QA_LINEUP_PATH


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="+", default=None)
    ap.add_argument("--strict", action="store_true")
    ap.add_argument("--walk-dir", default=None, help="hand-drawn walk frames: <dir>/<arch>/{front,front_left,left,back_left,back}.png")
    args = ap.parse_args()
    walk_dir = Path(args.walk_dir) if args.walk_dir else None
    if walk_dir is not None and not walk_dir.is_absolute():
        walk_dir = ROOT / walk_dir
    targets = []
    if args.only:
        for tok in args.only:
            targets.extend([t.strip() for t in tok.split(",") if t.strip()])
    else:
        targets = list(ARCHETYPES)

    policies = _load_policies()
    entries: dict[str, dict[str, Any]] = {}
    if MANIFEST_PATH.exists():
        try:
            for item in json.loads(MANIFEST_PATH.read_text(encoding="utf-8")).get("archetypes", []):
                entries[item["archetype"]] = item
        except Exception:
            pass

    missing = []
    for arch in targets:
        rp = _find_raw_plate(arch)
        if rp is None:
            missing.append(arch)
            print(f"  [SKIP] {arch:18s} (missing in {RAW_DIR})")
            continue
        meta = build_one(arch, rp, policies, strict=args.strict, walk_dir=walk_dir)
        entries[arch] = meta
        fc = meta.get("facing_check", {})
        print(f"  [OK]   {arch:18s} bg={meta['bg_mode']:7s} split={meta['split_method']:14s} face_dx={fc.get('face_dx', 0.0):+5.2f} h={meta['body_heights']}")

    if args.strict and missing:
        raise FileNotFoundError(f"Missing raw 5-view plates: {missing}")

    manifest = {
        "schema_version": "wuxia_8dir_v1",
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "size": [SHEET_W, SHEET_H],
        "hframes": COLS,
        "vframes": ROWS,
        "row_order": ROW_LABELS,
        "built_count": len(entries),
        "archetypes": [entries[a] for a in ARCHETYPES if a in entries],
    }
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    qa = render_qa_lineup(entries)
    print(f"[WUXIA_8DIR_OK] built={len(entries)}/{len(ARCHETYPES)} qa={qa}")


if __name__ == "__main__":
    main()

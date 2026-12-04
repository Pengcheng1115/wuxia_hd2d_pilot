#!/usr/bin/env python3
"""M6 R1 P1-1 Fix: Scarface Hong (cellar_overseer) 5-View Heavy Iron Axe Restoration & 8-Dir QA Board.

Fixes:
1. Panel 2 (Left side view, mirrored to R6 Right): Transplants Scarface Hong's exact same-palette
   heavy iron battle-axe from Panel 1 (horizontally mirrored so the steel blade hangs forward-down
   into the open space x=[582..675] while the wooden haft passes naturally through his clenched
   right fist at (702, 452), with his fist pixels cleanly layered ON TOP of the haft).
2. Panel 3 (Back-Left, mirrored to R5 Back-Right): Cleanly erases the contradictory second wooden
   axe haft protruding from his right hand (x=1002..1066, y=418..458), preserving the single
   signature iron axe slung diagonally across his back.
3. Panel 4 (Back): Cleanly erases the contradictory second axe handle tips and dangling lower blade
   around his right fist/leg, leaving a single consistent back-slung heavy iron axe.
4. Rebuilds cellar_overseer_sheet.png + _normal.png + _orm.png via build_wuxia_8dir_sprites.py
   and exports an independent high-res concept + 8-dir side-by-side QA board:
   deliverables/m6_shots/cellar_overseer_8dir_qa_board.png.
"""

from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW_5V = ROOT / "tools" / "prologue_raw" / "sprites_5view" / "cellar_overseer.png"
BACKUP_5V = ROOT / "tools" / "prologue_raw" / "sprites_5view" / "_backup_cellar_overseer.png"
SHEET_PATH = ROOT / "godot_project" / "assets" / "sprites" / "wuxia_8dir" / "cellar_overseer_sheet.png"
PORTRAIT_PATH = ROOT / "godot_project" / "assets" / "characters" / "portraits" / "cellar_overseer_portrait.png"
AVATAR_PATH = ROOT / "godot_project" / "assets" / "characters" / "portraits" / "cellar_overseer_avatar.png"
QA_BOARD_OUT = ROOT / "deliverables" / "m6_shots" / "cellar_overseer_8dir_qa_board.png"


def _is_magenta_bg(rgb: np.ndarray) -> np.ndarray:
    r = rgb[..., 0].astype(np.float32)
    g = rgb[..., 1].astype(np.float32)
    b = rgb[..., 2].astype(np.float32)
    # Pure #FF00FF chroma-key background + slight magenta AA fringe
    return (r > 180.0) & (b > 180.0) & (g < 95.0) & ((r + b) * 0.5 - g > 110.0)


def _is_skin_pixel(rgb: np.ndarray) -> np.ndarray:
    r = rgb[..., 0].astype(np.int32)
    g = rgb[..., 1].astype(np.int32)
    b = rgb[..., 2].astype(np.int32)
    return (r >= 135) & (g >= 80) & (b >= 52) & ((r - b) >= 22) & ((r - g) >= 8) & ((r - g) <= 78) & (g >= b + 4)


def _dilate_4(mask: np.ndarray, iters: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(iters):
        n = out.copy()
        n[1:, :] |= out[:-1, :]
        n[:-1, :] |= out[1:, :]
        n[:, 1:] |= out[:, :-1]
        n[:, :-1] |= out[:, 1:]
        out = n
    return out


def _load_font(sz: int):
    for p in [
        ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf",
        ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Regular.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
    ]:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), sz)
            except OSError:
                pass
    return ImageFont.load_default()


def fix_5view_plate() -> None:
    if not BACKUP_5V.exists():
        shutil.copy2(RAW_5V, BACKUP_5V)
        print(f"[BACKUP] saved original -> {BACKUP_5V}")

    src_im = Image.open(BACKUP_5V).convert("RGB")
    arr = np.array(src_im, dtype=np.uint8)
    bg_col = np.median(arr[:20, :20].reshape(-1, 3), axis=0).astype(np.uint8)
    H, W, _ = arr.shape
    print(f"[SRC] {src_im.size}, bg_col={bg_col.tolist()}")

    # ── 1. Extract Panel 1's authentic heavy iron axe (x=312..460, y=428..562) ──
    # Panel 1 grip fist is centered at (365, 450); exclude skin pixels & body/leg on right side!
    ax_x0, ax_y0, ax_x1, ax_y1 = 312, 428, 458, 562
    crop = arr[ax_y0:ax_y1, ax_x0:ax_x1].copy()
    ch, cw = crop.shape[:2]
    fg_c = ~_is_magenta_bg(crop)
    yy, xx = np.mgrid[0:ch, 0:cw]
    gx = xx + ax_x0
    gy = yy + ax_y0

    # Keep axe geometry: handle line from (313,440) -> (412,482) + wide iron axe head (374..457, 456..560)
    # Exclude Panel 1's right forearm/sleeve above y < 438 near x > 350 and body/hip right of x > 432 above y < 480
    keep_axe = fg_c.copy()
    # Exclude upper forearm/wrist entering the fist from above-right (x in [356..425], y < 448)
    keep_axe &= ~((gx >= 358) & (gx <= 435) & (gy < 446))
    # Exclude torso/tunic/leg behind the axe head on far right top
    keep_axe &= ~((gx >= 425) & (gy < 462))
    # Exclude pure skin fist center so we can replace the fist area with solid wooden handle bridge
    skin_c = _is_skin_pixel(crop) & (gx >= 344) & (gx <= 386) & (gy >= 434) & (gy <= 468)
    # Fill the fist gap along the handle axis with authentic dark-wood haft color sampled from the exposed handle
    handle_zone = fg_c & (gx >= 316) & (gx <= 350) & (gy >= 436) & (gy <= 456) & (~skin_c)
    haft_rgb = np.median(crop[handle_zone], axis=0).astype(np.uint8) if handle_zone.sum() > 10 else np.array([112, 74, 48], dtype=np.uint8)
    haft_dark = np.clip(haft_rgb.astype(np.float32) * 0.65, 0, 255).astype(np.uint8)

    # Also build clean RGBA axe patch (alpha=255 where keep_axe)
    axe_rgba = np.zeros((ch, cw, 4), dtype=np.uint8)
    axe_rgba[:, :, :3] = crop
    axe_rgba[:, :, 3] = np.where(keep_axe, 255, 0).astype(np.uint8)
    # Overpaint the fist skin area on the axe patch with clean continuous wooden shaft so it bridges cleanly behind Panel 2's fist
    for hy_i in range(ch):
        for hx_i in range(cw):
            px_g = hx_i + ax_x0
            py_g = hy_i + ax_y0
            if 342 <= px_g <= 390 and 436 <= py_g <= 474:
                # Line from (318, 443) to (404, 480)
                t = (px_g - 318.0) / 86.0
                cy_line = 443.0 + t * 37.0
                dist_l = abs(py_g - cy_line)
                if skin_c[hy_i, hx_i]:
                    if dist_l <= 7.5:
                        axe_rgba[hy_i, hx_i, :3] = haft_rgb if dist_l <= 5.0 else haft_dark
                        axe_rgba[hy_i, hx_i, 3] = 255
                    else:
                        axe_rgba[hy_i, hx_i, 3] = 0

    # Clean isolated tiny specks (<20px) on axe_rgba
    from collections import deque
    am = axe_rgba[:, :, 3] > 128
    vis = np.zeros_like(am)
    comps = []
    for y_i in range(ch):
        for x_i in range(cw):
            if am[y_i, x_i] and not vis[y_i, x_i]:
                q = deque([(y_i, x_i)])
                vis[y_i, x_i] = True
                pts = []
                while q:
                    cy0, cx0 = q.popleft()
                    pts.append((cy0, cx0))
                    for ny, nx in ((cy0 - 1, cx0), (cy0 + 1, cx0), (cy0, cx0 - 1), (cy0, cx0 + 1)):
                        if 0 <= ny < ch and 0 <= nx < cw and am[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                comps.append(pts)
    if comps:
        biggest = max(len(c) for c in comps)
        for c in comps:
            if len(c) < max(35, int(biggest * 0.08)):
                for cy0, cx0 in c:
                    axe_rgba[cy0, cx0, 3] = 0

    # Mirror horizontally so the blade hangs forward-left in front of Panel 2 (who faces Left!)
    # Before flip: fist was at local (365-312=53, 450-428=22), blade at local x=66..144 (right-bottom).
    # After flip: fist is at local (cw-1-53 = 92, 22), blade is at local x=2..80 (left-bottom), handle extends to right!
    axe_im = Image.fromarray(axe_rgba, mode="RGBA").transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    # Slight scale up (1.10x) & gentle -8 deg counter-clockwise tilt so the heavy iron blade hangs boldly clear in front of legs
    nw = int(round(axe_im.width * 1.12))
    nh = int(round(axe_im.height * 1.12))
    axe_im = axe_im.resize((nw, nh), Image.Resampling.NEAREST)
    axe_rot = axe_im.rotate(6.0, resample=Image.Resampling.NEAREST, expand=True)
    # Re-locate shaft grip point near right-upper third of rotated axe
    ra = np.array(axe_rot, dtype=np.uint8)
    # Save Panel 2 original fist/forearm pixels so his hand grips OVER the wooden handle naturally!
    p2_orig = arr.copy()
    p2_fg = ~_is_magenta_bg(p2_orig)

    # Target placement on Panel 2:
    # Panel 2 fist center is at (702, 452); Panel 1 max x is 574 so keep axe_x >= 580!
    # In flipped axe (before rot), grip was at (~63% width, ~17% height).
    grip_lx = int(round(ra.shape[1] * 0.65))
    grip_ly = int(round(ra.shape[0] * 0.22))
    dst_x0 = max(580, 702 - grip_lx)
    dst_y0 = 452 - grip_ly
    print(f"[PANEL 2 AXE] size={ra.shape[1]}x{ra.shape[0]}, place=({dst_x0},{dst_y0})..({dst_x0+ra.shape[1]},{dst_y0+ra.shape[0]})")

    # Composite axe onto Panel 2
    for dy in range(ra.shape[0]):
        ty = dst_y0 + dy
        if not (0 <= ty < H):
            continue
        for dx in range(ra.shape[1]):
            tx = dst_x0 + dx
            if not (578 <= tx < 808):
                continue
            if ra[dy, dx, 3] > 128:
                # Keep Panel 2's clenched fist & wrist cleanly ON TOP of the handle (tx in 680..726, ty in 424..476)
                in_fist = (680 <= tx <= 726) and (424 <= ty <= 476) and p2_fg[ty, tx]
                # Also keep Panel 2's front shin/torso behind handle? No, axe is held in near-side hand (foreground!), so axe overlays leg/hip cleanly except fist fingers!
                if not in_fist:
                    arr[ty, tx] = ra[dy, dx, :3]

    # Add crisp 1px dark-ink outline around newly pasted axe where it borders magenta background (matches pixel art style!)
    out_fg = ~_is_magenta_bg(arr)
    axe_mask_full = np.zeros((H, W), dtype=bool)
    for dy in range(ra.shape[0]):
        ty = dst_y0 + dy
        if 0 <= ty < H:
            for dx in range(ra.shape[1]):
                tx = dst_x0 + dx
                if 578 <= tx < 808 and ra[dy, dx, 3] > 128:
                    axe_mask_full[ty, tx] = True
    # Only outline exterior magenta pixels touching the axe (stays inside x=[578..808])
    ext_ring = _dilate_4(axe_mask_full, 1) & (~out_fg)
    ext_ring[:, :578] = False
    ext_ring[:, 808:] = False
    arr[ext_ring] = np.array([28, 22, 20], dtype=np.uint8)

    # ── 2. Panel 3 (Back-Left, mirrored to R5 Back-Right): Preserve natural arm/cuff, erase ONLY protruding 2nd axe handle & lower wedge ──
    # 2a) Horizontal brown handle protruding right past his cuff/fist (x=1046..1074, y=428..464)
    p3_h = arr[428:464, 1046:1074]
    m3_h = ~_is_magenta_bg(p3_h)
    arr[428:464, 1046:1074][m3_h] = bg_col

    # 2b) Lower protruding handle/fist wedge sticking out right of his leg below y=460 (x=1016..1056, y=460..488)
    p3_w = arr[460:488, 1016:1056]
    m3_w = ~_is_magenta_bg(p3_w)
    arr[460:488, 1016:1056][m3_w] = bg_col

    # 2c) Gently round the bottom-right corner of his hanging fist (x=1038..1048, y=455..462) and leg join (x=1014..1022, y=482..488)
    for dy_r, x_cut in ((455, 1045), (456, 1044), (457, 1043), (458, 1042), (459, 1040)):
        arr[dy_r, x_cut:1050] = bg_col
    # Add clean 1px dark contour on exposed fist bottom/right where it touches magenta
    p3_fg = ~_is_magenta_bg(arr[426:490, 1012:1054])
    p3_edge = p3_fg & _dilate_4(~p3_fg, 1)
    # Darken only bright skin/wood edge pixels along the newly trimmed boundary (y>=454 or x>=1043)
    for ly in range(p3_fg.shape[0]):
        gy = 426 + ly
        for lx in range(p3_fg.shape[1]):
            gx = 1012 + lx
            if p3_edge[ly, lx] and (gy >= 454 or gx >= 1043):
                arr[gy, gx] = np.array([28, 22, 20], dtype=np.uint8)
    print(f"[PANEL 3 CLEAN] erased {int(m3_h.sum())}+{int(m3_w.sum())} px (handle + lower wedge), arm/cuff preserved")

    # ── 3. Panel 4 (Back): Replace right hand + 2nd axe entirely with horizontally-mirrored clean left empty fist ──
    # Extract clean left empty fist from backup BEFORE erasing right side: (1092, 432, 1138, 480)
    left_fist_src = np.array(src_im, dtype=np.uint8)[432:480, 1092:1138].copy()
    mirrored_fist = left_fist_src[:, ::-1, :].copy()
    mf_fg = ~_is_magenta_bg(mirrored_fist)

    # 3a) Wipe entire old right fist + protruding handle tips + dangling lower blade + 1px arc residue
    s4a = arr[424:486, 1296:1366]
    m4a = ~_is_magenta_bg(s4a)
    arr[424:486, 1296:1366][m4a] = bg_col

    s4c = arr[482:548, 1296:1330]
    m4c = ~_is_magenta_bg(s4c)
    arr[482:548, 1296:1330][m4c] = bg_col

    # 3b) Paste clean mirrored empty fist seamlessly onto right cuff (1298, 432, 1344, 480)
    dst_fist = arr[432:480, 1298:1344]
    dst_fist[mf_fg] = mirrored_fist[mf_fg]
    arr[432:480, 1298:1344] = dst_fist
    print(f"[PANEL 4 CLEAN] wiped {int(m4a.sum())}+{int(m4c.sum())} px & transplanted clean mirrored empty fist ({int(mf_fg.sum())} px)")

    Image.fromarray(arr, mode="RGB").save(RAW_5V)
    print(f"[SAVED] updated 5-view plate -> {RAW_5V}")


def recompile_8dir() -> None:
    cmd = [sys.executable, str(ROOT / "tools" / "build_wuxia_8dir_sprites.py"), "--only", "cellar_overseer"]
    print("[RUN]", " ".join(cmd))
    subprocess.run(cmd, cwd=str(ROOT), check=True)


def build_qa_board() -> None:
    sheet = Image.open(SHEET_PATH).convert("RGBA")
    portrait = Image.open(PORTRAIT_PATH).convert("RGBA")
    avatar = Image.open(AVATAR_PATH).convert("RGB")

    # Board layout: Left column = Concept Portrait + Avatar; Right 4x2 grid = All 8 Directions (R0..R7) at 2x scale!
    bw, bh = 1620, 820
    board = Image.new("RGBA", (bw, bh), (14, 24, 30, 255))
    draw = ImageDraw.Draw(board)
    f_title = _load_font(24)
    f_lbl = _load_font(16)
    f_sub = _load_font(14)

    draw.text((28, 18), "疤面洪（cellar_overseer）概念立绘 vs 8 向实机精灵独立验收板（全向重铁斧一致校验）", fill=(242, 224, 178, 255), font=f_title)
    draw.line([(24, 56), (bw - 24, 56)], fill=(140, 118, 72, 255), width=2)

    # Left panel: Concept portrait + avatar
    p_box = (28, 74, 468, 634)
    draw.rectangle(p_box, fill=(22, 34, 40, 255), outline=(176, 146, 86, 255), width=2)
    pw, ph = p_box[2] - p_box[0] - 16, p_box[3] - p_box[1] - 16
    sc = min(pw / portrait.width, ph / portrait.height)
    p_res = portrait.resize((int(portrait.width * sc), int(portrait.height * sc)), Image.Resampling.LANCZOS)
    board.alpha_composite(p_res, (p_box[0] + 8 + (pw - p_res.width) // 2, p_box[1] + 8 + (ph - p_res.height) // 2))
    draw.text((38, 642), "概念立绘：橙棕头巾 · 斜刀疤 · 铁环钥匙 · 重铁斧", fill=(214, 206, 184, 255), font=f_sub)

    av_res = avatar.resize((128, 128), Image.Resampling.LANCZOS).convert("RGBA")
    draw.rectangle((28, 672, 160, 804), outline=(176, 146, 86, 255), width=2)
    board.alpha_composite(av_res, (30, 674))
    draw.text((178, 690), "验收项：", fill=(242, 214, 142, 255), font=f_lbl)
    draw.text((178, 718), "• R0/R1/R2/R6/R7：手持重铁斧清晰可辨", fill=(168, 228, 202, 255), font=f_sub)
    draw.text((178, 742), "• R3/R4/R5：背负单把重铁斧，0 双斧矛盾", fill=(168, 228, 202, 255), font=f_sub)
    draw.text((178, 766), "• R2 正左（m6_08 战斗朝向）：重铁斧醒目", fill=(168, 228, 202, 255), font=f_sub)

    dir_names = [
        "R0 正前 (Front)", "R1 前左 (FL)", "R2 正左 (Left · m6_08)", "R3 后左 (BL)",
        "R4 正背 (Back)", "R5 后右 (BR)", "R6 正右 (Right)", "R7 前右 (FR)",
    ]
    cw, ch = 128, 160
    gx0, gy0 = 498, 74
    tile_w, tile_h = 266, 356
    for r in range(8):
        col_i = r % 4
        row_i = r // 4
        tx = gx0 + col_i * (tile_w + 14)
        ty = gy0 + row_i * (tile_h + 18)
        draw.rectangle((tx, ty, tx + tile_w, ty + tile_h), fill=(24, 38, 46, 255), outline=(92, 128, 134, 255), width=2)
        # Subtle floor shadow oval
        draw.ellipse((tx + 58, ty + 296, tx + 208, ty + 324), fill=(10, 16, 20, 180))
        cell = sheet.crop((0, r * ch, cw, (r + 1) * ch)).resize((cw * 2, ch * 2), Image.Resampling.NEAREST)
        board.alpha_composite(cell, (tx + (tile_w - cw * 2) // 2, ty + 4))
        hl_col = (255, 220, 120, 255) if r in (2, 6) else (220, 232, 230, 255)
        draw.text((tx + 12, ty + tile_h - 28), dir_names[r], fill=hl_col, font=f_lbl)

    QA_BOARD_OUT.parent.mkdir(parents=True, exist_ok=True)
    board.convert("RGB").save(QA_BOARD_OUT)
    print(f"[QA BOARD] saved -> {QA_BOARD_OUT}")


if __name__ == "__main__":
    fix_5view_plate()
    recompile_8dir()
    build_qa_board()

#!/usr/bin/env python3
"""Slice and align a Flow-generated 4x4 Wuxia pixel-art character sprite sheet into Godot-ready
RGBA sheet + volumetric tangent-space normal map (zero scipy dependency, pure numpy+PIL).

Usage:
  python tools/import_wuxia_sprite.py <src_image> <out_name> [--cols 4] [--rows 4] [--cell-w 128] [--cell-h 160]
"""

from __future__ import annotations

import argparse
import json
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "godot_project" / "assets" / "sprites"


def flood_remove_bg(cell: np.ndarray, tol_dist: float = 42.0) -> np.ndarray:
    """BFS flood fill from cell borders using corner median as background color (handles pure white or solid tint)."""
    h, w = cell.shape[:2]
    rgb = cell[..., :3].astype(np.float32)
    corners = np.concatenate([
        rgb[0:4, 0:4].reshape(-1, 3),
        rgb[0:4, w - 4 : w].reshape(-1, 3),
        rgb[h - 4 : h, 0:4].reshape(-1, 3),
        rgb[h - 4 : h, w - 4 : w].reshape(-1, 3),
    ], axis=0)
    bg_col = np.median(corners, axis=0)

    dist = np.linalg.norm(rgb - bg_col[None, None, :], axis=-1)
    # Also treat near-white low-chroma pixels connected to edge as background
    chroma = rgb.max(axis=-1) - rgb.min(axis=-1)
    bg_cand = (dist <= tol_dist) | ((rgb.min(axis=-1) >= 225.0) & (chroma <= 22.0))

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if bg_cand[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if bg_cand[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if bg_cand[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if bg_cand[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    fg = ~visited
    # Defringe 1px bright white halo pixels on outer boundary
    halo = fg & (rgb.min(axis=-1) >= 218.0) & (chroma <= 20.0)
    # Only drop halo pixels that touch background
    pad_bg = np.pad(visited, 1, constant_values=True)
    touches_bg = pad_bg[:-2, 1:-1] | pad_bg[2:, 1:-1] | pad_bg[1:-1, :-2] | pad_bg[1:-1, 2:]
    fg = fg & ~(halo & touches_bg)
    return fg


def build_volumetric_normal(rgba: np.ndarray) -> np.ndarray:
    """Create soft cylindrical-volume + luminance-detail normal map so 2D sprites catch 3D lantern/sun lighting."""
    h, w = rgba.shape[:2]
    a = (rgba[..., 3] > 127).astype(np.float32)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[...] = (128, 128, 255, 255)
    if a.sum() < 10:
        return out

    # Approximate signed horizontal & vertical dome via blurred alpha mask
    a_im = Image.fromarray((a * 255).astype(np.uint8), mode="L")
    dome = np.asarray(a_im.filter(ImageFilter.GaussianBlur(radius=6.0)), dtype=np.float32) / 255.0
    lum = (0.299 * rgba[..., 0] + 0.587 * rgba[..., 1] + 0.114 * rgba[..., 2]).astype(np.float32) / 255.0
    height = dome * 0.78 + lum * 0.22 * a

    p = np.pad(height, 1, mode="edge")
    gx = (p[1:-1, 2:] - p[1:-1, :-2]) * 3.5
    gy = (p[2:, 1:-1] - p[:-2, 1:-1]) * 3.5
    nx = -gx
    ny = gy
    nz = np.ones_like(height)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.stack([nx * inv * 0.5 + 0.5, ny * inv * 0.5 + 0.5, nz * inv * 0.5 + 0.5], axis=-1)
    nrm_u8 = np.clip(np.rint(nrm * 255.0), 0, 255).astype(np.uint8)
    mask = rgba[..., 3] > 127
    out[mask, :3] = nrm_u8[mask]
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("name")
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--rows", type=int, default=4)
    ap.add_argument("--cell-w", type=int, default=128)
    ap.add_argument("--cell-h", type=int, default=160)
    ap.add_argument("--height-m", type=float, default=1.78)
    ap.add_argument("--mirror-side", choices=["none", "r3_to_r2", "r2_to_r3"], default="none")
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGBA")
    arr = np.asarray(im, dtype=np.uint8)
    H, W = arr.shape[:2]
    xs = np.linspace(0, W, args.cols + 1).round().astype(int)
    ys = np.linspace(0, H, args.rows + 1).round().astype(int)

    cw, ch = args.cell_w, args.cell_h
    sole_y = ch - 8
    target_fig_h = int(ch * 0.84)

    sheet = np.zeros((ch * args.rows, cw * args.cols, 4), dtype=np.uint8)
    nsheet = np.zeros((ch * args.rows, cw * args.cols, 4), dtype=np.uint8)
    nsheet[...] = (128, 128, 255, 255)

    # First pass: measure median figure height across all cells so walk frames stay uniform scale
    crops = []
    heights = []
    for r in range(args.rows):
        for c in range(args.cols):
            cell = arr[ys[r] : ys[r + 1], xs[c] : xs[c + 1]].copy()
            fg = flood_remove_bg(cell)
            cell[..., 3] = np.where(fg, 255, 0)
            yy, xx = np.nonzero(fg)
            if len(yy) < 20:
                crops.append(None)
                continue
            y0, y1 = int(yy.min()), int(yy.max()) + 1
            x0, x1 = int(xx.min()), int(xx.max()) + 1
            sub = cell[y0:y1, x0:x1]
            heights.append(y1 - y0)
            crops.append(sub)

    ref_h = float(np.median(heights)) if heights else 1.0
    scale = target_fig_h / max(1.0, ref_h)

    for idx, sub in enumerate(crops):
        if sub is None:
            continue
        r, c = divmod(idx, args.cols)
        sh, sw = sub.shape[:2]
        nw = max(1, min(cw - 8, int(round(sw * scale))))
        nh = max(1, min(ch - 10, int(round(sh * scale))))
        # Use NEAREST for crisp pixel look if source is pixelated, or BOX/LANCZOS cleanly
        sub_im = Image.fromarray(sub, mode="RGBA").resize((nw, nh), Image.Resampling.NEAREST)
        sub_arr = np.array(sub_im, dtype=np.uint8, copy=True)
        # Re-binarize alpha cleanly so no translucent edge haze
        sub_arr[..., 3] = np.where(sub_arr[..., 3] >= 128, 255, 0)

        # Center horizontally by upper torso mass to prevent head wobble during stride
        fg_s = sub_arr[..., 3] > 0
        upper = fg_s[: max(1, nh // 2), :]
        ux = np.nonzero(upper)[1]
        cx = float(ux.mean()) if len(ux) > 0 else nw * 0.5
        ox = int(round(cw * 0.5 - cx))
        oy = sole_y - nh

        dst = sheet[r * ch : (r + 1) * ch, c * cw : (c + 1) * cw]
        for yy in range(nh):
            ty = yy + oy
            if 0 <= ty < ch:
                x_src0 = max(0, -ox)
                x_src1 = min(nw, cw - ox)
                if x_src1 > x_src0:
                    seg = sub_arr[yy, x_src0:x_src1]
                    m = seg[:, 3] > 0
                    dst[ty, ox + x_src0 : ox + x_src1][m] = seg[m]

        nsheet[r * ch : (r + 1) * ch, c * cw : (c + 1) * cw] = build_volumetric_normal(dst)

    if args.mirror_side in ("r3_to_r2", "r2_to_r3") and args.rows >= 4:
        src_r, dst_r = (2, 1) if args.mirror_side == "r3_to_r2" else (1, 2)
        for c in range(args.cols):
            src_cell = sheet[src_r * ch : (src_r + 1) * ch, c * cw : (c + 1) * cw]
            mir = src_cell[:, ::-1, :].copy()
            sheet[dst_r * ch : (dst_r + 1) * ch, c * cw : (c + 1) * cw] = mir
            nsheet[dst_r * ch : (dst_r + 1) * ch, c * cw : (c + 1) * cw] = build_volumetric_normal(mir)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_png = OUT_DIR / f"{args.name}_sheet.png"
    out_nrm = OUT_DIR / f"{args.name}_sheet_normal.png"
    out_json = OUT_DIR / f"{args.name}_sheet.json"

    Image.fromarray(sheet, mode="RGBA").save(out_png)
    Image.fromarray(nsheet, mode="RGBA").save(out_nrm)
    meta = {
        "sheet": f"res://assets/sprites/{args.name}_sheet.png",
        "normal": f"res://assets/sprites/{args.name}_sheet_normal.png",
        "cols": args.cols,
        "rows": args.rows,
        "cell": [cw, ch],
        "sole_y": sole_y,
        "pixel_size": round(args.height_m / float(target_fig_h), 5),
    }
    out_json.write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[SPRITE_OK] {out_png} ({sheet.shape[1]}x{sheet.shape[0]}), pixel_size={meta['pixel_size']}")


if __name__ == "__main__":
    main()

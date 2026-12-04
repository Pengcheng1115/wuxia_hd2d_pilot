#!/usr/bin/env python3
"""Convert white-background Flow-generated Chinese foliage card sheets into crisp RGBA alpha textures
with RGB border-color dilation + quadrant border feathering (prevents cut-off quad edges) +
synthesizes 4 glTF-safe baked organic bark/culm/rock PBR textures (prevents Blender procedural drop).
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "godot_project" / "assets" / "textures" / "foliage"


def white_bg_to_clean_rgba(
    src_path: Path,
    out_path: Path,
    white_thresh: float = 232.0,
    chroma_thresh: float = 24.0,
    quad_margin_px: int = 16,
) -> dict:
    im = Image.open(src_path).convert("RGB")
    if im.size != (1024, 1024):
        im = im.resize((1024, 1024), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.float32)
    h, w = arr.shape[:2]

    min_c = arr.min(axis=-1)
    max_c = arr.max(axis=-1)
    chroma = max_c - min_c
    lum = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]

    is_bg = (min_c >= white_thresh) & (chroma <= chroma_thresh)
    dist_from_white = np.sqrt(((255.0 - arr) ** 2).mean(axis=-1))
    alpha_f = np.clip((dist_from_white - 14.0) / 34.0, 0.0, 1.0)
    alpha_f = np.where(is_bg, 0.0, alpha_f)
    strong_fg = (chroma >= 26.0) | (lum <= 195.0)
    alpha_f = np.where(strong_fg, np.maximum(alpha_f, 0.92), alpha_f)

    # Feather the outer margins of each 2x2 quadrant so NO painted needle/leaf ever gets hard-sliced by quad border!
    if quad_margin_px > 0:
        q = h // 2
        yy, xx = np.mgrid[0:q, 0:q]
        d_edge = np.minimum(np.minimum(xx, q - 1 - xx), np.minimum(yy, q - 1 - yy)).astype(np.float32)
        q_mask = np.clip((d_edge - 4.0) / float(quad_margin_px), 0.0, 1.0)
        full_mask = np.tile(q_mask, (2, 2))
        alpha_f *= full_mask

    # Dilate foreground RGB outward into transparent pixels to prevent mipmap white fringe
    rgb = arr.copy()
    valid = alpha_f > 0.45
    for _ in range(8):
        if valid.all():
            break
        pad_rgb = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
        pad_v = np.pad(valid, ((1, 1), (1, 1)), mode="constant", constant_values=False)
        acc = np.zeros_like(rgb)
        cnt = np.zeros((h, w), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            nv = pad_v[1 + dy : 1 + dy + h, 1 + dx : 1 + dx + w]
            nr = pad_rgb[1 + dy : 1 + dy + h, 1 + dx : 1 + dx + w]
            acc += nr * nv[..., None]
            cnt += nv
        fill = (~valid) & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill, None]
        valid = valid | fill

    edge = (alpha_f > 0.05) & (alpha_f < 0.85)
    rgb[edge] *= 0.84

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(np.rint(alpha_f * 255.0), 0, 255).astype(np.uint8)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba, mode="RGBA").save(out_path)
    return {"out": str(out_path), "alpha_coverage": round(float((rgba[..., 3] > 107).mean()), 3)}


def synthesize_bark_textures() -> dict:
    """Bake glTF-safe organic 256x256 PNG textures for bark, bamboo culms, and Taihu rocks."""
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(20261130)
    sz = 256
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / float(sz)

    def make_noise(freq_x: float, freq_y: float, seed_off: float = 0.0) -> np.ndarray:
        n = np.zeros((sz, sz), dtype=np.float32)
        for k, amp in ((1.0, 0.50), (2.0, 0.28), (4.0, 0.14), (8.0, 0.08)):
            phx = float(rng.uniform(0, 6.28)) + seed_off
            phy = float(rng.uniform(0, 6.28)) + seed_off
            n += amp * (
                0.5 + 0.5 * np.sin(xx * 2 * np.pi * freq_x * k + phx + 0.7 * np.sin(yy * 2 * np.pi * freq_y * k + phy))
            )
        return np.clip(n, 0.0, 1.0)

    specs = {
        # Vertical furrowed dark brown-umber willow bark
        "willow_bark.png": (make_noise(9.0, 1.8, 0.1), np.array([32, 25, 19]), np.array([76, 61, 46])),
        # Rough reddish-dark-brown pine bark
        "pine_bark.png": (make_noise(7.0, 3.2, 1.3), np.array([38, 25, 18]), np.array([92, 62, 42])),
        # Jade green bamboo culm with pale internode horizontal bands
        "bamboo_culm.png": (
            np.clip(make_noise(5.0, 1.2, 2.7) * 0.65 + (0.5 + 0.5 * np.cos(yy * 2 * np.pi * 6.0)) * 0.35, 0.0, 1.0),
            np.array([34, 62, 26]),
            np.array([78, 118, 52]),
        ),
        # Dark weathered mossy limestone Taihu scholar rock
        "taihu_rock.png": (
            np.clip(make_noise(4.0, 4.0, 4.1) * 0.75 + rng.uniform(0.0, 0.25, (sz, sz)), 0.0, 1.0),
            np.array([42, 46, 40]),
            np.array([96, 98, 88]),
        ),
    }
    saved = {}
    for fname, (fac, dark, light) in specs.items():
        rgb = dark[None, None, :] + (light - dark)[None, None, :] * fac[..., None]
        im = Image.fromarray(np.clip(np.rint(rgb), 0, 255).astype(np.uint8), mode="RGB")
        im = im.filter(ImageFilter.GaussianBlur(radius=0.6))
        p = OUT_DIR / fname
        im.save(p, format="PNG")
        saved[fname] = str(p)
    return saved


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--willow", required=True)
    ap.add_argument("--bamboo", required=True)
    ap.add_argument("--pine", required=True)
    args = ap.parse_args()

    res = {
        "willow": white_bg_to_clean_rgba(Path(args.willow), OUT_DIR / "willow_cards.png", quad_margin_px=10),
        "bamboo": white_bg_to_clean_rgba(Path(args.bamboo), OUT_DIR / "bamboo_cards.png", quad_margin_px=14),
        "pine": white_bg_to_clean_rgba(Path(args.pine), OUT_DIR / "pine_cards.png", quad_margin_px=24),
        "barks": synthesize_bark_textures(),
    }
    print(json.dumps(res, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

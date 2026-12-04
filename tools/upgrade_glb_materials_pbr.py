#!/usr/bin/env python3
"""Next-Gen Wuxia PBR Material & Normal-Map Upgrade Pipeline (Local 0-CU, pure numpy+PIL).

Upgrades raw Hunyuan3D-2.1 GLBs into grounded, tactile HD-2D Jianghu game assets:
  1. De-lights baked harsh dark shadows gently while preserving dark ink/timber crevices.
  2. Harmonizes palette across all 12 assets toward aged charcoal-slate tiles, muted antique
     vermilion/chestnut timber, and warm carved limestone (killing bright plastic blues/reds).
  3. Applies multi-scale micro-detail sharpening so roof tiles, wood grain, and stone reliefs
     read crisply at HD-2D camera distances.
  4. Synthesizes genuine 2048x2048 tangent-space Normal Map (multi-scale Scharr height gradient)
     and micro-varied Roughness map -> `raw_colab/pbr_maps/<name>_{albedo,normal,roughness}.png`.
"""

from __future__ import annotations

import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from delight_glb_albedo import delight_srgb_array, GLB_MAGIC, CHUNK_JSON, CHUNK_BIN, _collect_base_color_image_indices

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "raw_colab"
PBR_DIR = RAW_DIR / "pbr_maps"

ASSET_PROFILES = {
    "wuxia_inn": {"sat": 0.78, "blue_tame": 0.42, "red_tame": 0.22, "sharp": 0.78, "nrm_str": 3.2},
    "wuxia_pavilion": {"sat": 0.80, "blue_tame": 0.38, "red_tame": 0.20, "sharp": 0.78, "nrm_str": 3.0},
    "wuxia_paifang": {"sat": 0.96, "blue_tame": 0.08, "red_tame": 0.05, "sharp": 0.75, "nrm_str": 3.4},
    "wuxia_pine_rock": {"sat": 0.90, "blue_tame": 0.05, "red_tame": 0.05, "sharp": 0.65, "nrm_str": 2.6},
    "wuxia_bridge": {"sat": 0.90, "blue_tame": 0.08, "red_tame": 0.05, "sharp": 0.82, "nrm_str": 3.6, "val_mul": 0.88},
    "wuxia_wuguan": {"sat": 0.92, "blue_tame": 0.16, "red_tame": 0.10, "sharp": 0.80, "nrm_str": 3.4},
    "wuxia_house_a": {"sat": 0.90, "blue_tame": 0.20, "red_tame": 0.10, "sharp": 0.80, "nrm_str": 3.4},
    "wuxia_shop": {"sat": 0.90, "blue_tame": 0.18, "red_tame": 0.10, "sharp": 0.78, "nrm_str": 3.2},
    "wuxia_bamboo_clump": {"sat": 0.92, "blue_tame": 0.05, "red_tame": 0.05, "sharp": 0.62, "nrm_str": 2.2},
    "wuxia_willow": {"sat": 1.08, "blue_tame": 0.10, "red_tame": 0.05, "sharp": 0.55, "nrm_str": 2.0, "val_mul": 0.82, "green_tint": 1.12},
    "wuxia_lantern_post": {"sat": 0.90, "blue_tame": 0.12, "red_tame": 0.05, "sharp": 0.78, "nrm_str": 3.0},
    "wuxia_dock_boat": {"sat": 0.92, "blue_tame": 0.10, "red_tame": 0.08, "sharp": 0.80, "nrm_str": 3.2},
}


def _blur_rgb(rgb: np.ndarray, radius: float) -> np.ndarray:
    im = Image.fromarray(np.clip(np.rint(rgb * 255.0), 0, 255).astype(np.uint8), mode="RGB")
    bl = im.filter(ImageFilter.GaussianBlur(radius=radius))
    return np.asarray(bl, dtype=np.float32) / 255.0


def _blur_gray(g: np.ndarray, radius: float) -> np.ndarray:
    im = Image.fromarray(np.clip(np.rint(g * 255.0), 0, 255).astype(np.uint8), mode="L")
    bl = im.filter(ImageFilter.GaussianBlur(radius=radius))
    return np.asarray(bl, dtype=np.float32) / 255.0


def _scharr_grad(h: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    p = np.pad(h, 1, mode="edge")
    gx = (
        3.0 * p[:-2, 2:] + 10.0 * p[1:-1, 2:] + 3.0 * p[2:, 2:]
        - 3.0 * p[:-2, :-2] - 10.0 * p[1:-1, :-2] - 3.0 * p[2:, :-2]
    ) / 16.0
    gy = (
        3.0 * p[2:, :-2] + 10.0 * p[2:, 1:-1] + 3.0 * p[2:, 2:]
        - 3.0 * p[:-2, :-2] - 10.0 * p[:-2, 1:-1] - 3.0 * p[:-2, 2:]
    ) / 16.0
    return gx, gy


def extract_first_albedo(glb_path: Path) -> Image.Image:
    raw = glb_path.read_bytes()
    magic, ver, total = struct.unpack_from("<III", raw, 0)
    assert magic == GLB_MAGIC, f"Not a valid GLB: {glb_path}"
    off = 12
    doc = None
    bin_chunk = b""
    while off < total:
        clen, ctype = struct.unpack_from("<II", raw, off)
        cdata = raw[off + 8 : off + 8 + clen]
        if ctype == CHUNK_JSON:
            doc = json.loads(cdata.decode("utf-8"))
        elif ctype == CHUNK_BIN:
            bin_chunk = cdata
        off += 8 + clen
    assert doc is not None
    idxs = _collect_base_color_image_indices(doc)
    assert idxs, f"No baseColorTexture found in {glb_path}"
    im_meta = doc["images"][idxs[0]]
    bv = doc["bufferViews"][im_meta["bufferView"]]
    bo = bv.get("byteOffset", 0)
    img_bytes = bin_chunk[bo : bo + bv["byteLength"]]
    return Image.open(io.BytesIO(img_bytes)).convert("RGB")


def harmonize_and_sharpen(img: Image.Image, prof: dict) -> np.ndarray:
    if img.width < 2048:
        img = img.resize((2048, 2048), Image.Resampling.LANCZOS)

    rgb_u8, _ = delight_srgb_array(np.asarray(img, dtype=np.uint8), lift=0.38, min_floor=0.19, warm_boost=1.04)
    rgb = rgb_u8.astype(np.float32) / 255.0

    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    blue_excess = np.clip(b - np.maximum(r, g), 0.0, 1.0)
    if prof["blue_tame"] > 0:
        bt = np.clip(blue_excess * 4.5, 0.0, 1.0) * prof["blue_tame"]
        r = r * (1.0 - bt * 0.12) + lum * (bt * 0.28)
        g = g * (1.0 - bt * 0.10) + lum * (bt * 0.24)
        b = b * (1.0 - bt * 0.58) + lum * (bt * 0.36)
        darken = 1.0 - bt * 0.20
        r, g, b = r * darken, g * darken, b * darken

    red_excess = np.clip(r - np.maximum(g, b), 0.0, 1.0)
    if prof["red_tame"] > 0:
        rt = np.clip(red_excess * 3.5, 0.0, 1.0) * prof["red_tame"]
        r = r * (1.0 - rt * 0.22) + lum * (rt * 0.14)
        g = g * (1.0 - rt * 0.05) + lum * (rt * 0.10)
        b = b * (1.0 - rt * 0.10) + lum * (rt * 0.06)

    rgb = np.stack([r, g, b], axis=-1)
    lum2 = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2])[..., None]
    rgb = np.clip(lum2 + (rgb - lum2) * prof["sat"], 0.0, 1.0)

    # Multi-scale detail sharpening (tiles, carved relief, wood grain)
    blur_fine = _blur_rgb(rgb, 1.3)
    blur_med = _blur_rgb(rgb, 4.5)
    sharp_amt = float(prof["sharp"])
    rgb = rgb + (rgb - blur_fine) * (sharp_amt * 0.85) + (rgb - blur_med) * (sharp_amt * 0.22)

    # Subtle weathered Jianghu antique warmth + optional asset-specific tone control
    rgb[..., 0] *= 1.015
    rgb[..., 1] *= 1.005 * float(prof.get("green_tint", 1.0))
    rgb[..., 2] *= 0.975
    val_mul = float(prof.get("val_mul", 1.0))
    if abs(val_mul - 1.0) > 1e-3:
        rgb *= val_mul
    return np.clip(rgb, 0.0, 1.0)


def synthesize_normal_and_roughness(rgb: np.ndarray, nrm_strength: float) -> tuple[np.ndarray, np.ndarray]:
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    h_fine = _blur_gray(lum, 0.9)
    h_med = _blur_gray(lum, 3.0)
    h_coarse = _blur_gray(lum, 8.0)

    gx1, gy1 = _scharr_grad(h_fine)
    gx2, gy2 = _scharr_grad(h_med)
    gx3, gy3 = _scharr_grad(h_coarse)

    dx = (gx1 * 0.55 + gx2 * 0.30 + gx3 * 0.15) * nrm_strength
    dy = (gy1 * 0.55 + gy2 * 0.30 + gy3 * 0.15) * nrm_strength

    # OpenGL / Godot tangent-space normal
    nx = -dx
    ny = dy
    nz = np.ones_like(lum)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.stack([nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5], axis=-1)
    nrm_u8 = np.clip(np.rint(nrm * 255.0), 0, 255).astype(np.uint8)

    edge_mag = np.sqrt(gx1 * gx1 + gy1 * gy1)
    rough = 0.90 - 0.18 * np.clip(lum - 0.22, 0.0, 0.78) + 0.14 * np.clip(edge_mag * 3.0, 0.0, 1.0)
    rough = np.clip(rough, 0.64, 0.96)
    rough_u8 = np.clip(np.rint(rough * 255.0), 0, 255).astype(np.uint8)
    return nrm_u8, rough_u8


def process_asset(name: str) -> dict | None:
    src = RAW_DIR / f"hy3d_{name}_raw.glb"
    if not src.exists():
        return None
    prof = ASSET_PROFILES.get(name, {"sat": 0.90, "blue_tame": 0.12, "red_tame": 0.08, "sharp": 0.75, "nrm_str": 3.0})
    im = extract_first_albedo(src)
    rgb = harmonize_and_sharpen(im, prof)
    nrm_u8, rough_u8 = synthesize_normal_and_roughness(rgb, float(prof["nrm_str"]))

    PBR_DIR.mkdir(parents=True, exist_ok=True)
    alb_p = PBR_DIR / f"{name}_albedo.png"
    nrm_p = PBR_DIR / f"{name}_normal.png"
    rgh_p = PBR_DIR / f"{name}_roughness.png"

    Image.fromarray(np.clip(np.rint(rgb * 255.0), 0, 255).astype(np.uint8)).save(alb_p, compress_level=3)
    Image.fromarray(nrm_u8).save(nrm_p, compress_level=3)
    Image.fromarray(rough_u8).save(rgh_p, compress_level=3)
    print(f"[PBR_UPGRADE] {name}: 2048x2048 albedo+normal+roughness OK", flush=True)
    return {"name": name, "albedo": str(alb_p), "normal": str(nrm_p), "roughness": str(rgh_p)}


def main() -> None:
    import sys
    only = {x.strip() for x in sys.argv[1].split(",") if x.strip()} if len(sys.argv) > 1 else set()
    done = []
    for name in ASSET_PROFILES:
        if only and name not in only:
            continue
        res = process_asset(name)
        if res:
            done.append(res)
    print(f"[PBR_UPGRADE] Done: {len(done)} assets upgraded.", flush=True)


if __name__ == "__main__":
    main()

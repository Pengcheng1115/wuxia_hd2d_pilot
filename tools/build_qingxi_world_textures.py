#!/usr/bin/env python3
"""Build 18 strictly seamless 1024x1024 Jiangnan Wuxia HD-2D PBR texture triplets for 《青溪寒刃》.

Upgrades M2 procedural 512px noise textures to real 1K CC0 Poly Haven photogrammetry scans
(reusing cached scans from `medieval_hd2d_tactics/tools/r3/polyhaven_cache/`), with:
  - 1024x1024 RGB Albedo (`<key>.png`): Jiangnan ink-slate & warm timber color grading
  - 1024x1024 RGB OpenGL Tangent-Space Normal (`<key>_normal.png`): unit-normalized (+X right, +Y up, +Z out)
  - 1024x1024 RGBA R33-Packed PBR (`<key>_rough.png`):
      * R = Physically calibrated Roughness (wide worn-face specular vs matte-crevice contrast)
      * G = Geometric Height (FFT Frankot-Chellappa + AO/Disp fusion; for `vfx_scorch_ground`: Crack Ember Mask)
      * B = Ambient Occlusion (16-bit Poly Haven AO + multi-scale cavity AO fusion)
      * A = R33 Shader Mode Flag (200=Parallax Relief, 128=Stochastic Moss/Grass, 255=Architectural/Wood/Fabric)

Also syncs 5 `r33_relief/` compatibility aliases and writes:
  - `godot_project/assets/textures/qingxi_pbr/qingxi_pbr_manifest.json`
  - `godot_project/assets/textures/qingxi_pbr/CC0_TEXTURE_SOURCES.md`
"""

from __future__ import annotations

import json
import math
import os
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "godot_project" / "assets" / "textures" / "qingxi_pbr"
R33_DIR = ROOT / "godot_project" / "assets" / "textures" / "r33_relief"
POLYHAVEN_CACHE = Path(
    os.environ.get(
        "POLYHAVEN_CACHE_DIR",
        str(ROOT.parent / "medieval_hd2d_tactics" / "tools" / "r3" / "polyhaven_cache"),
    )
)

SZ = 1024


# ---------------------------------------------------------------------------
# Data Structures & Metadata Labels
# ---------------------------------------------------------------------------

@dataclass
class PHMaps:
    asset_id: str
    albedo: np.ndarray  # (SZ, SZ, 3) float32 in [0, 1]
    normal: np.ndarray  # (SZ, SZ, 3) float32 in [-1, 1] OpenGL (+X right, +Y up, +Z out)
    rough: np.ndarray   # (SZ, SZ) float32 in [0, 1]
    ao: np.ndarray      # (SZ, SZ) float32 in [0, 1]
    disp: np.ndarray | None = None  # (SZ, SZ) float32 in [0, 1] when available


CN_LABELS: dict[str, str] = {
    "jiangnan_bluestone": "江南青石板广场",
    "jiangnan_alley_cobble": "江南微湿老街石子路",
    "jiangnan_moss_earth": "江南青苔草皮落叶泥地",
    "jiangnan_embankment_stone": "青溪驳岸与台基块石",
    "jiangnan_plinth_curb": "粗凿青石路缘与桥栏",
    "jiangnan_stucco_wall": "徽派风化老粉墙",
    "jiangnan_slate_tile": "江南小青瓦黛瓦屋顶",
    "interior_timber_floor": "老栗木核桃木大堂地板",
    "interior_stone_tile": "武馆打磨青石演武地砖",
    "interior_cellar_stone": "地下盐窖潮湿盐霜石壁",
    "interior_wood_wall": "老核桃木梁柱与护墙板",
    "interior_lattice_paper": "中式雕花木格宣纸窗棂",
    "jiangnan_crimson_pillar": "沉稳风化朱漆木柱",
    "jiangnan_forged_iron": "锻打微锈乌铁",
    "jiangnan_riverbed_pebbles": "青溪深水鹅卵石河床",
    "interior_carpet_crimson": "朱绯暗金回纹织锦地毯",
    "interior_carpet_indigo": "江南蓝靛扎染暗纹织毯",
    "vfx_scorch_ground": "烈酒燃火海焦黑炭裂地",
}


# ---------------------------------------------------------------------------
# Fast Periodic Signal Processing, FFT Normal Integration & PBR Math
# ---------------------------------------------------------------------------

def _luma(rgb: np.ndarray) -> np.ndarray:
    return (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]).astype(np.float32)


def _fft_freq_grid(sz: int) -> tuple[np.ndarray, np.ndarray]:
    wx = (2.0 * math.pi * np.fft.fftfreq(sz)).astype(np.float32)[None, :]
    wy = (2.0 * math.pi * np.fft.fftfreq(sz)).astype(np.float32)[:, None]
    return wx, wy


_WX_SZ, _WY_SZ = _fft_freq_grid(SZ)
_W2_SZ = _WX_SZ * _WX_SZ + _WY_SZ * _WY_SZ


def gaussian_blur_periodic(arr: np.ndarray, sigma: float) -> np.ndarray:
    """Exact strictly-periodic 2D Gaussian blur via FFT (O(N log N) for any sigma)."""
    if sigma <= 0.15:
        return arr.astype(np.float32, copy=True)
    h, w = arr.shape[:2]
    if h == SZ and w == SZ:
        w2 = _W2_SZ
    else:
        wx = (2.0 * math.pi * np.fft.fftfreq(w)).astype(np.float32)[None, :]
        wy = (2.0 * math.pi * np.fft.fftfreq(h)).astype(np.float32)[:, None]
        w2 = wx * wx + wy * wy
    filt = np.exp(-0.5 * (sigma * sigma) * w2).astype(np.float32)
    if arr.ndim == 2:
        return np.real(np.fft.ifft2(np.fft.fft2(arr.astype(np.float32)) * filt)).astype(np.float32)
    out = np.empty_like(arr, dtype=np.float32)
    for c in range(arr.shape[2]):
        out[:, :, c] = np.real(np.fft.ifft2(np.fft.fft2(arr[:, :, c].astype(np.float32)) * filt))
    return out


def fbm_periodic(sz: int, freqs: list[tuple[int, float]], seed: int) -> np.ndarray:
    """Strictly periodic multi-octave smooth value noise (guaranteed 0.0 wrap seam)."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / float(sz)
    acc = np.zeros((sz, sz), dtype=np.float32)
    wsum = 0.0
    for f, amp in freqs:
        grid = rng.uniform(0.0, 1.0, (f, f)).astype(np.float32)
        u = xx * f
        v = yy * f
        i0 = np.floor(u).astype(np.int32) % f
        j0 = np.floor(v).astype(np.int32) % f
        i1 = (i0 + 1) % f
        j1 = (j0 + 1) % f
        fu = u - np.floor(u)
        fv = v - np.floor(v)
        su = fu * fu * (3.0 - 2.0 * fu)
        sv = fv * fv * (3.0 - 2.0 * fv)
        a = grid[j0, i0] * (1.0 - su) + grid[j0, i1] * su
        b = grid[j1, i0] * (1.0 - su) + grid[j1, i1] * su
        acc += amp * (a * (1.0 - sv) + b * sv)
        wsum += amp
    return np.clip(acc / max(1e-6, wsum), 0.0, 1.0)


def percentile_norm(arr: np.ndarray, p_lo: float = 2.0, p_hi: float = 98.0, min_span: float = 0.01) -> np.ndarray:
    lo = float(np.percentile(arr, p_lo))
    hi = float(np.percentile(arr, p_hi))
    span = max(hi - lo, min_span)
    return np.clip((arr - lo) / span, 0.0, 1.0).astype(np.float32)


def _resize_periodic_rgb_f32(arr_u8: np.ndarray, target: int = SZ) -> np.ndarray:
    h, w = arr_u8.shape[:2]
    if h == target and w == target:
        return arr_u8.astype(np.float32) / 255.0
    pad = 16
    padded = np.pad(arr_u8, ((pad, pad), (pad, pad), (0, 0)), mode="wrap")
    im = Image.fromarray(padded, mode="RGB").resize(
        (target, target), Image.Resampling.LANCZOS, box=(pad, pad, pad + w, pad + h)
    )
    return np.asarray(im, dtype=np.float32) / 255.0


def _resize_periodic_gray_f32(arr_f: np.ndarray, target: int = SZ) -> np.ndarray:
    h, w = arr_f.shape[:2]
    if h == target and w == target:
        return arr_f.astype(np.float32, copy=True)
    pad = 16
    padded = np.pad(arr_f.astype(np.float32), ((pad, pad), (pad, pad)), mode="wrap")
    im = Image.fromarray(padded, mode="F").resize(
        (target, target), Image.Resampling.LANCZOS, box=(pad, pad, pad + w, pad + h)
    )
    return np.clip(np.asarray(im, dtype=np.float32), 0.0, 1.0)


def open_rgb_f32(path: Path, target: int = SZ) -> np.ndarray:
    im = Image.open(path).convert("RGB")
    return _resize_periodic_rgb_f32(np.asarray(im, dtype=np.uint8), target=target)


def open_gray_f32(path: Path, target: int = SZ) -> np.ndarray:
    """Load 8-bit, 16-bit ('I'/'I;16'), float, or RGB/RGBA grayscale map with full precision."""
    im = Image.open(path)
    arr = np.asarray(im)
    if arr.ndim == 3:
        arr = arr[:, :, 0]
    if arr.dtype == np.uint16 or arr.dtype in (np.int32, np.uint32) or (arr.size > 0 and float(arr.max()) > 255.0):
        f = np.clip(arr.astype(np.float32) / 65535.0, 0.0, 1.0)
    elif arr.dtype in (np.float32, np.float64):
        scale = 1.0 if float(arr.max()) <= 1.05 else 1.0 / 255.0
        f = np.clip(arr.astype(np.float32) * scale, 0.0, 1.0)
    else:
        f = np.clip(arr.astype(np.float32) / 255.0, 0.0, 1.0)
    return _resize_periodic_gray_f32(f, target=target)


def unitize_normal(n: np.ndarray) -> np.ndarray:
    nx = n[:, :, 0]
    ny = n[:, :, 1]
    nz = np.maximum(n[:, :, 2], 0.08)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    return np.stack([nx * inv, ny * inv, nz * inv], axis=-1).astype(np.float32)


def scale_normal(n: np.ndarray, strength: float) -> np.ndarray:
    out = np.stack([n[:, :, 0] * strength, n[:, :, 1] * strength, np.maximum(n[:, :, 2], 0.08)], axis=-1)
    return unitize_normal(out)


def rotate_normal_90(n: np.ndarray, k: int = 1) -> np.ndarray:
    """Exact OpenGL tangent-space (+X right, +Y up, +Z out) CCW 90-degree rotation."""
    k = k % 4
    if k == 0:
        return n.copy()
    cur = n
    for _ in range(k):
        r = np.rot90(cur, 1)
        # Verified: 90 deg CCW maps (nx, ny, nz) -> (-ny, +nx, nz)
        cur = np.stack([-r[:, :, 1], r[:, :, 0], r[:, :, 2]], axis=-1)
    return unitize_normal(cur)


def blend_normals(n1: np.ndarray, n2: np.ndarray, w2: float | np.ndarray) -> np.ndarray:
    """Smooth slope-space blend of two OpenGL normals (accepts scalar or 2D mask weight)."""
    if isinstance(w2, np.ndarray):
        w = w2[:, :, None].astype(np.float32)
    else:
        w = float(w2)
    # Blend slopes (nx/nz, ny/nz) for physically accurate relief combination
    s1x = n1[:, :, 0] / np.maximum(n1[:, :, 2], 0.15)
    s1y = n1[:, :, 1] / np.maximum(n1[:, :, 2], 0.15)
    s2x = n2[:, :, 0] / np.maximum(n2[:, :, 2], 0.15)
    s2y = n2[:, :, 1] / np.maximum(n2[:, :, 2], 0.15)
    w_s = w[:, :, 0] if isinstance(w, np.ndarray) else w
    sx = s1x * (1.0 - w_s) + s2x * w_s
    sy = s1y * (1.0 - w_s) + s2y * w_s
    return unitize_normal(np.stack([sx, sy, np.ones_like(sx)], axis=-1))


def add_detail_normal(base_n: np.ndarray, detail_n: np.ndarray, weight: float | np.ndarray, hp_sigma: float = 0.0) -> np.ndarray:
    """Inject high-pass or full detail slopes onto a base OpenGL normal map."""
    dn = detail_n
    if hp_sigma > 0.2:
        dn_lp = unitize_normal(gaussian_blur_periodic(detail_n, hp_sigma))
        dx = (dn[:, :, 0] / np.maximum(dn[:, :, 2], 0.2)) - (dn_lp[:, :, 0] / np.maximum(dn_lp[:, :, 2], 0.2))
        dy = (dn[:, :, 1] / np.maximum(dn[:, :, 2], 0.2)) - (dn_lp[:, :, 1] / np.maximum(dn_lp[:, :, 2], 0.2))
    else:
        dx = dn[:, :, 0] / np.maximum(dn[:, :, 2], 0.2)
        dy = dn[:, :, 1] / np.maximum(dn[:, :, 2], 0.2)
    bx = base_n[:, :, 0] / np.maximum(base_n[:, :, 2], 0.15)
    by = base_n[:, :, 1] / np.maximum(base_n[:, :, 2], 0.15)
    w = weight.astype(np.float32) if isinstance(weight, np.ndarray) else float(weight)
    return unitize_normal(np.stack([bx + dx * w, by + dy * w, np.ones_like(bx)], axis=-1))


def normal_to_height_fft(nrm: np.ndarray, low_cut_cycles: float = 1.5) -> np.ndarray:
    """Strictly periodic band-limited Frankot-Chellappa FFT normal-to-height integration.

    OpenGL convention verified on burned_ground_01: dh/dx = -nx/nz, dh/dy_img = +ny/nz.
    """
    nz = np.maximum(nrm[:, :, 2], 0.22)
    p = -nrm[:, :, 0] / nz
    q = nrm[:, :, 1] / nz

    # Band-limit ultra-low drift while preserving all stone/brick/plank block relief
    wc = (2.0 * math.pi * low_cut_cycles) / float(SZ)
    hp_damp = _W2_SZ / (_W2_SZ + wc * wc)
    denom = np.where(_W2_SZ > 1e-12, _W2_SZ, 1.0)

    fh = (-1j * _WX_SZ * np.fft.fft2(p) - 1j * _WY_SZ * np.fft.fft2(q)) * hp_damp / denom
    fh[0, 0] = 0.0
    h = np.real(np.fft.ifft2(fh)).astype(np.float32)
    return percentile_norm(h, 2.0, 98.0, min_span=1e-4)


def height_to_normal_scharr(
    height: np.ndarray,
    strength: float = 3.2,
    weights: tuple[tuple[float, float], ...] = ((0.0, 0.45), (2.2, 0.35), (6.0, 0.20)),
) -> np.ndarray:
    """Multi-scale strictly periodic Scharr OpenGL tangent-space normal map."""
    h_f = height.astype(np.float32)
    gx_tot = np.zeros_like(h_f, dtype=np.float32)
    gy_tot = np.zeros_like(h_f, dtype=np.float32)

    for sigma, w in weights:
        s = gaussian_blur_periodic(h_f, sigma) if sigma > 0.0 else h_f
        tl = np.roll(np.roll(s, 1, axis=0), 1, axis=1)
        tc = np.roll(s, 1, axis=0)
        tr = np.roll(np.roll(s, 1, axis=0), -1, axis=1)
        ml = np.roll(s, 1, axis=1)
        mr = np.roll(s, -1, axis=1)
        bl = np.roll(np.roll(s, -1, axis=0), 1, axis=1)
        bc = np.roll(s, -1, axis=0)
        br = np.roll(np.roll(s, -1, axis=0), -1, axis=1)
        dx = ((3.0 * tr + 10.0 * mr + 3.0 * br) - (3.0 * tl + 10.0 * ml + 3.0 * bl)) / 32.0
        dy = ((3.0 * bl + 10.0 * bc + 3.0 * br) - (3.0 * tl + 10.0 * tc + 3.0 * tr)) / 32.0
        gx_tot += dx * w
        gy_tot += dy * w

    return unitize_normal(np.stack([-gx_tot * strength, gy_tot * strength, np.ones_like(gx_tot)], axis=-1))


def height_to_cavity_ao(height: np.ndarray, strength: float = 0.72, ao_min: float = 0.26) -> np.ndarray:
    """Multi-scale strictly periodic crevice AO derived from height field (1024px tuned)."""
    h_f = height.astype(np.float32)
    b1 = gaussian_blur_periodic(h_f, 3.5)
    b2 = gaussian_blur_periodic(h_f, 11.0)
    b3 = gaussian_blur_periodic(h_f, 28.0)
    valley = (
        0.42 * np.clip(b1 - h_f, 0.0, 1.0)
        + 0.36 * np.clip(b2 - h_f, 0.0, 1.0)
        + 0.22 * np.clip(b3 - h_f, 0.0, 1.0)
    )
    return np.clip(1.0 - valley * (strength * 3.8), ao_min, 1.0).astype(np.float32)


def load_ph(asset_id: str, rot90_k: int = 0, roll_y: int = 0, roll_x: int = 0) -> PHMaps:
    """Load cached 1K Poly Haven PBR maps (Diffuse, OpenGL Normal, Rough, AO, optional Disp)."""
    d = POLYHAVEN_CACHE / asset_id
    if not d.exists():
        raise FileNotFoundError(f"Missing Poly Haven cache folder: {d}")

    alb = open_rgb_f32(d / f"{asset_id}_diffuse_1k.png", SZ)
    nrm_01 = open_rgb_f32(d / f"{asset_id}_nor_gl_1k.png", SZ)
    nrm = unitize_normal(nrm_01 * 2.0 - 1.0)
    rgh = open_gray_f32(d / f"{asset_id}_rough_1k.png", SZ)
    ao = open_gray_f32(d / f"{asset_id}_ao_1k.png", SZ)
    disp_p = d / f"{asset_id}_disp_1k.png"
    disp = open_gray_f32(disp_p, SZ) if disp_p.exists() else None

    if rot90_k % 4 != 0:
        alb = np.rot90(alb, rot90_k).copy()
        nrm = rotate_normal_90(nrm, rot90_k)
        rgh = np.rot90(rgh, rot90_k).copy()
        ao = np.rot90(ao, rot90_k).copy()
        if disp is not None:
            disp = np.rot90(disp, rot90_k).copy()

    if roll_y != 0 or roll_x != 0:
        alb = np.roll(np.roll(alb, roll_y, axis=0), roll_x, axis=1)
        nrm = np.roll(np.roll(nrm, roll_y, axis=0), roll_x, axis=1)
        rgh = np.roll(np.roll(rgh, roll_y, axis=0), roll_x, axis=1)
        ao = np.roll(np.roll(ao, roll_y, axis=0), roll_x, axis=1)
        if disp is not None:
            disp = np.roll(np.roll(disp, roll_y, axis=0), roll_x, axis=1)

    return PHMaps(asset_id=asset_id, albedo=alb, normal=nrm, rough=rgh, ao=ao, disp=disp)


# ---------------------------------------------------------------------------
# Color Grading, Height/AO Fusion & Dynamic Physical Roughness Calibration
# ---------------------------------------------------------------------------

def synthesize_height_and_ao(
    ph: PHMaps,
    ao_min: float = 0.28,
    cavity_weight: float = 0.40,
    fft_low_cut: float = 1.8,
) -> tuple[np.ndarray, np.ndarray]:
    """Fuse real Poly Haven 16-bit AO + FFT Normal-Integrated Height (or real Disp) into crisp Height & AO."""
    ao_span = float(np.percentile(ph.ao, 98) - np.percentile(ph.ao, 2))
    ao_norm = percentile_norm(ph.ao, 1.5, 98.5, min_span=0.004) if ao_span > 0.008 else np.ones((SZ, SZ), dtype=np.float32)

    if ph.disp is not None:
        h_geom = percentile_norm(ph.disp, 1.5, 98.5, min_span=0.01)
    else:
        h_fft = normal_to_height_fft(ph.normal, low_cut_cycles=fft_low_cut)
        # Anchor FFT height with real scanned AO so deep joints/crevices reliably sit at low height
        ao_w = 0.42 if ao_span > 0.06 else 0.25
        h_geom = percentile_norm((1.0 - ao_w) * h_fft + ao_w * ao_norm, 2.0, 98.0, min_span=0.01)

    cav_ao = height_to_cavity_ao(h_geom, strength=0.78, ao_min=ao_min)
    if ao_span > 0.14:
        # Strong real scanned AO map -> preserve it heavily, enrich subtle micro-crevices
        ao_cal = ao_min + (ao_norm ** 0.92) * (1.0 - ao_min)
        ao_out = np.clip(ao_cal * (1.0 - cavity_weight * 0.45) + (ao_cal * cav_ao) * (cavity_weight * 0.45), ao_min, 1.0)
    else:
        # Narrow-span Poly Haven AO (e.g. medieval_blocks_03, slate_floor_02, dark_wood) -> blend with real cavity AO
        ao_cal = ao_min + (ao_norm ** 0.85) * (1.0 - ao_min)
        ao_out = np.clip(ao_cal * (1.0 - cavity_weight) + cav_ao * cavity_weight, ao_min, 1.0)

    return h_geom.astype(np.float32), ao_out.astype(np.float32)


def calibrate_dynamic_roughness(
    raw_rough: np.ndarray,
    height01: np.ndarray,
    ao01: np.ndarray,
    alb_f: np.ndarray,
    face_min: float,
    face_max: float,
    crev_min: float,
    crev_max: float,
    gamma: float = 1.0,
    crev_boost: float = 0.55,
) -> np.ndarray:
    """Break the 'matte plastic slab' trap: combine real scanned micro-roughness with
    physical worn-face specular sheen vs recessed mortar/seam matte absorption."""
    p02, p98 = float(np.percentile(raw_rough, 2)), float(np.percentile(raw_rough, 98))
    span = p98 - p02
    if span < 0.015:
        # Fallback for flat-1.0 Poly Haven rough maps (e.g. roof_slates_03)
        lum = _luma(alb_f)
        synth = 0.55 * (1.0 - lum) + 0.45 * (1.0 - ao01)
        r_norm = percentile_norm(synth, 2.0, 98.0, min_span=0.05) ** gamma
    else:
        r_norm = np.clip((raw_rough - p02) / max(span, 0.03), 0.0, 1.0) ** gamma

    # Worn raised face roughness (micro-specular variation)
    r_face = face_min + r_norm * (face_max - face_min)

    # Crevice mask from deep AO and low recessed height (mortar, plank gaps, moss crevices)
    crev = np.clip((1.0 - ao01) * 0.65 + (1.0 - height01) * 0.35, 0.0, 1.0)
    crev_m = np.clip((crev - 0.30) / 0.55, 0.0, 1.0) ** 1.15
    r_crev = crev_min + r_norm * (crev_max - crev_min)

    out = r_face * (1.0 - crev_m * crev_boost) + r_crev * (crev_m * crev_boost)
    # Hard pull deepest mortar/seam crevices fully into matte range
    deep_crev = np.clip((crev - 0.58) / 0.35, 0.0, 1.0)
    out = np.maximum(out, crev_min * deep_crev + face_min * (1.0 - deep_crev))
    return np.clip(out, min(face_min, crev_min), max(face_max, crev_max)).astype(np.float32)


def grade_jiangnan_albedo(
    rgb: np.ndarray,
    ao: np.ndarray,
    target_luma: float,
    sat_scale: float = 0.72,
    contrast: float = 1.10,
    tint_rgb: tuple[float, float, float] = (1.0, 1.0, 1.0),
    deorange: float = 0.0,
    crevice_ao_bake: float = 0.18,
    highlight_cap: float = 0.90,
) -> np.ndarray:
    """Cohesive Jiangnan Wuxia color grading preserving full 1K micro-surface texture."""
    out = rgb.astype(np.float32, copy=True)

    # 1. De-orange filter (turns garish orange scans into weathered walnut / slate)
    if deorange > 0.0:
        r, g, b = out[:, :, 0], out[:, :, 1], out[:, :, 2]
        orange_excess = np.clip((r - b) - 0.30 * (g - b), 0.0, 1.0)
        r = r - orange_excess * (0.44 * deorange)
        g = g - orange_excess * (0.14 * deorange)
        b = b + orange_excess * (0.12 * deorange)
        out = np.clip(np.stack([r, g, b], axis=-1), 0.0, 1.0)

    # 2. Contrast around mean luma pivot
    lum = _luma(out)
    pivot = max(0.06, float(np.mean(lum)))
    out = np.clip((out - pivot) * contrast + pivot, 0.0, 1.0)

    # 3. Restrained saturation scaling
    lum = _luma(out)[:, :, None]
    out = np.clip(lum + (out - lum) * sat_scale, 0.0, 1.0)

    # 4. Palette tint
    tint = np.array(tint_rgb, dtype=np.float32)[None, None, :]
    out = np.clip(out * tint, 0.0, 1.0)

    # 5. Subtle cool ink-shadow crevice AO bake for instant HD-2D material legibility
    crev = np.clip(1.0 - ao, 0.0, 1.0)[:, :, None]
    cool_crev = np.array([0.86, 0.92, 1.00], dtype=np.float32)[None, None, :]
    out = out * (1.0 - crev * crevice_ao_bake) * (1.0 - crev * (1.0 - cool_crev) * 0.28)

    # 6. Exposure calibration to hit target mean luma cleanly without clipping
    cur_mean = float(np.mean(_luma(out)))
    if cur_mean > 1e-4:
        gain = float(np.clip(target_luma / cur_mean, 0.28, 2.40))
        out = out * gain

    # 7. Smooth shoulder roll-off below highlight_cap (prevents blown plastic white)
    knee = max(0.45, highlight_cap - 0.18)
    excess = np.maximum(out - knee, 0.0)
    span = max(highlight_cap - knee, 0.08)
    out = np.where(out > knee, knee + span * (excess / (excess + span)), out)
    return np.clip(out, 0.0, highlight_cap).astype(np.float32)


def highpass_detail_ratio(rgb: np.ndarray, sigma: float = 14.0) -> np.ndarray:
    """Multiplicative high-frequency albedo texture detail (mean ~1.0, strictly periodic)."""
    lp = gaussian_blur_periodic(rgb, sigma)
    return np.clip(rgb / np.maximum(lp, 0.08), 0.65, 1.45).astype(np.float32)


# ---------------------------------------------------------------------------
# Output Writer, Seam Verification & Attribution Generator
# ---------------------------------------------------------------------------

def seam_metrics(arr_u8: np.ndarray) -> dict[str, float]:
    a = arr_u8.astype(np.float32)
    wh = float(np.mean(np.abs(a[:, 0] - a[:, -1])))
    wv = float(np.mean(np.abs(a[0, :] - a[-1, :])))
    ih = float(np.mean(np.abs(a[:, 1:] - a[:, :-1])))
    iv = float(np.mean(np.abs(a[1:, :] - a[:-1, :])))
    return {
        "wrap_h": round(wh, 2),
        "wrap_v": round(wv, 2),
        "interior_h": round(ih, 2),
        "interior_v": round(iv, 2),
        "seam_ratio_h": round(wh / max(ih, 0.5), 3),
        "seam_ratio_v": round(wv / max(iv, 0.5), 3),
    }


def save_triplet(
    name: str,
    alb_f: np.ndarray,
    nrm_f: np.ndarray,
    rough_f: np.ndarray,
    height_g_f: np.ndarray,
    ao_f: np.ndarray,
    mode_flag_u8: int,
    polyhaven_ids: list[str],
    notes: str,
    also_overwrite_r33: str | None = None,
    g_channel_role: str = "height",
) -> dict[str, Any]:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    nrm_u = unitize_normal(nrm_f)

    alb_u8 = np.clip(np.rint(alb_f * 255.0), 0, 255).astype(np.uint8)
    nrm_u8 = np.clip(np.rint((nrm_u * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    r_u8 = np.clip(np.rint(rough_f * 255.0), 0, 255).astype(np.uint8)
    g_u8 = np.clip(np.rint(height_g_f * 255.0), 0, 255).astype(np.uint8)
    b_u8 = np.clip(np.rint(ao_f * 255.0), 0, 255).astype(np.uint8)
    a_u8 = np.full((SZ, SZ), mode_flag_u8, dtype=np.uint8)
    rgh_rgba = np.dstack([r_u8, g_u8, b_u8, a_u8])

    assert alb_u8.shape == (SZ, SZ, 3)
    assert nrm_u8.shape == (SZ, SZ, 3)
    assert rgh_rgba.shape == (SZ, SZ, 4)

    Image.fromarray(alb_u8, mode="RGB").save(OUT_DIR / f"{name}.png", format="PNG")
    Image.fromarray(nrm_u8, mode="RGB").save(OUT_DIR / f"{name}_normal.png", format="PNG")
    Image.fromarray(rgh_rgba, mode="RGBA").save(OUT_DIR / f"{name}_rough.png", format="PNG")

    if also_overwrite_r33:
        R33_DIR.mkdir(parents=True, exist_ok=True)
        Image.fromarray(alb_u8, mode="RGB").save(R33_DIR / f"{also_overwrite_r33}.png", format="PNG")
        Image.fromarray(nrm_u8, mode="RGB").save(R33_DIR / f"{also_overwrite_r33}_normal.png", format="PNG")
        Image.fromarray(rgh_rgba, mode="RGBA").save(R33_DIR / f"{also_overwrite_r33}_rough.png", format="PNG")

    sm_alb = seam_metrics(alb_u8)
    sm_nrm = seam_metrics(nrm_u8)
    sm_rgh = seam_metrics(r_u8)
    lum = _luma(alb_u8.astype(np.float32) / 255.0)
    r_f = r_u8.astype(np.float32) / 255.0
    g_f = g_u8.astype(np.float32) / 255.0
    b_f = b_u8.astype(np.float32) / 255.0

    # Verify OpenGL normal map unit length
    n_check = (nrm_u8.astype(np.float32) / 255.0) * 2.0 - 1.0
    n_len = np.sqrt(np.sum(n_check * n_check, axis=-1))

    return {
        "name": name,
        "cn_name": CN_LABELS.get(name, name),
        "size": SZ,
        "mode_flag": mode_flag_u8,
        "g_channel_role": g_channel_role,
        "r33_alias": also_overwrite_r33,
        "polyhaven_ids": polyhaven_ids,
        "polyhaven_urls": [f"https://polyhaven.com/a/{pid}" for pid in polyhaven_ids],
        "license": "CC0 1.0 Universal",
        "notes": notes,
        "mean_luma": round(float(lum.mean()), 3),
        "p98_luma": round(float(np.percentile(lum, 98)), 3),
        "mean_rgb": [round(float(v), 1) for v in alb_u8.mean(axis=(0, 1))],
        "rough_min": round(float(r_f.min()), 3),
        "rough_p10": round(float(np.percentile(r_f, 10)), 3),
        "rough_mean": round(float(r_f.mean()), 3),
        "rough_p90": round(float(np.percentile(r_f, 90)), 3),
        "rough_max": round(float(r_f.max()), 3),
        "g_min": round(float(g_f.min()), 3),
        "g_mean": round(float(g_f.mean()), 3),
        "g_max": round(float(g_f.max()), 3),
        "ao_min": round(float(b_f.min()), 3),
        "ao_mean": round(float(b_f.mean()), 3),
        "normal_len_mean": round(float(n_len.mean()), 4),
        "wrap_h": sm_alb["wrap_h"],
        "wrap_v": sm_alb["wrap_v"],
        "seam_ratio_h": sm_alb["seam_ratio_h"],
        "seam_ratio_v": sm_alb["seam_ratio_v"],
        "normal_seam_ratio_h": sm_nrm["seam_ratio_h"],
        "normal_seam_ratio_v": sm_nrm["seam_ratio_v"],
        "rough_seam_ratio_h": sm_rgh["seam_ratio_h"],
        "rough_seam_ratio_v": sm_rgh["seam_ratio_v"],
    }


def write_cc0_sources_md(results: list[dict[str, Any]], generated_at: str) -> Path:
    unique_ids = sorted({pid for item in results for pid in item["polyhaven_ids"]})
    lines: list[str] = [
        "# 《青溪寒刃》江南武侠 1024×1024 PBR 材质 CC0 开源溯源清单",
        "",
        f"- **生成时间 (UTC)**：`{generated_at}`",
        "- **输出目录**：`godot_project/assets/textures/qingxi_pbr/`（并同步 5 套 `godot_project/assets/textures/r33_relief/` 兼容别名）",
        f"- **总材质套数**：{len(results)} 套 × 3 张 1024×1024 PNG（Albedo + OpenGL Normal + R33-Packed RGBA Rough/Height/AO/ModeFlag）= {len(results) * 3} 张 PNG",
        f"- **独立 Poly Haven CC0 摄影扫描资产数**：{len(unique_ids)} 套",
        "- **本地缓存源目录**：`medieval_hd2d_tactics/tools/r3/polyhaven_cache/`",
        "- **统一开源授权协议**：`CC0 1.0 Universal (Public Domain Dedication)`",
        "- **许可证原文**：<https://creativecommons.org/publicdomain/zero/1.0/>",
        "",
        "## 18 组江南武侠 PBR 材质映射表",
        "",
        "| # | 材质 Key | 中文名称 | R33 兼容别名 | ModeFlag | Poly Haven CC0 资产 ID | 官方出处 URL | 授权协议 | 分辨率 | 粗糙度区间 (P10..P90 / Full) |",
        "|---:|---|---|---|---:|---|---|---|---|---|",
    ]
    for idx, item in enumerate(results, start=1):
        alias = f"`{item['r33_alias']}`" if item["r33_alias"] else "—"
        ph_str = ", ".join(f"`{pid}`" for pid in item["polyhaven_ids"])
        url_str = " / ".join(f"https://polyhaven.com/a/{pid}" for pid in item["polyhaven_ids"])
        r_str = f"{item['rough_p10']:.2f}..{item['rough_p90']:.2f} ({item['rough_min']:.2f}..{item['rough_max']:.2f})"
        lines.append(
            f"| {idx:02d} | `{item['name']}` | {item['cn_name']} | {alias} | `{item['mode_flag']}` | "
            f"{ph_str} | {url_str} | CC0 1.0 Public Domain | {item['size']}×{item['size']} | {r_str} |"
        )

    lines.extend([
        "",
        "## 独立 Poly Haven CC0 原始资产索引",
        "",
        "| # | Poly Haven Asset ID | 许可证 | 官方页面 |",
        "|---:|---|---|---|",
    ])
    for idx, pid in enumerate(unique_ids, start=1):
        lines.append(f"| {idx:02d} | `{pid}` | CC0 1.0 Public Domain | https://polyhaven.com/a/{pid} |")

    lines.extend([
        "",
        "## 通道封装规范（兼容 `wuxia_world_relief.gdshader` 与战斗火海着色器）",
        "- `<key>.png`：1024×1024 sRGB Albedo（江南水墨低饱和青灰/老粉墙/老栗木/沉稳朱漆色彩分级，严格无缝平铺）。",
        "- `<key>_normal.png`：1024×1024 OpenGL 切线空间法线（`+X Right, +Y Up, +Z Out`，严格单位化）。",
        "- `<key>_rough.png`：1024×1024 RGBA 打包图：",
        "  - `R` = 物理粗糙度（拉开磨损高光面与缝隙哑光的真实微距反光动态，杜绝塑料板死哑光）。",
        "  - `G` = 几何高度（由真实 `disp` 或周期性 Frankot-Chellappa FFT 法线积分 + 真实 AO 反演；其中 `vfx_scorch_ground` 的 `G` 通道专用存储裂缝高温余烬掩码供火海着色器实时发光）。",
        "  - `B` = 环境光遮蔽 AO（基于 Poly Haven 16-bit `_ao_1k.png` 融合多尺度缝隙 Cavity AO）。",
        "  - `A` = 着色器模式标志（`200`=立体视差石材/木板，`128`=随机旋转防条纹草皮泥地，`255`=建筑墙面/屋瓦/漆柱/织物/金属）。",
    ])

    md_path = OUT_DIR / "CC0_TEXTURE_SOURCES.md"
    md_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return md_path


# ---------------------------------------------------------------------------
# Procedural Strictly-Periodic Chinese Architectural / Textile Masks (1024px)
# ---------------------------------------------------------------------------

def _chinese_keyfret_border_mask(sz: int = SZ) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Strictly periodic runner-style Chinese key-fret (回纹) crimson carpet layout masks.
    Returns (outer_selvedge, gold_mask, brocade_medallion) as float32 [0, 1].
    """
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)

    # Outer dark maroon/ink selvedge symmetric on left & right -> horizontal wrap seamless!
    outer_selvedge = ((xx < 48) | (xx >= sz - 48)).astype(np.float32)

    # Double antique-gold trim lines flanking the key-fret band
    trim = (
        ((xx >= 54) & (xx < 64))
        | ((xx >= sz - 64) & (xx < sz - 54))
        | ((xx >= 146) & (xx < 156))
        | ((xx >= sz - 156) & (xx < sz - 146))
        | ((xx >= 166) & (xx < 172))
        | ((xx >= sz - 172) & (xx < sz - 166))
    )

    # Classic Chinese 回纹 (key-fret / meander) repeating every 64 px vertically (1024 / 64 = 16 exact)
    # Drawn inside band x in [72, 138] and mirrored in [sz-138, sz-72]
    bx = np.minimum(xx, sz - 1.0 - xx)
    in_band = (bx >= 72.0) & (bx < 136.0)
    u = (bx - 72.0) / 64.0  # [0, 1)
    v = (yy % 64.0) / 64.0  # [0, 1)
    # 8x8 sub-grid per 64x64 cell -> crisp Chinese concentric spiral 回纹
    iu = np.floor(u * 8.0).astype(np.int32)
    iv = np.floor(v * 8.0).astype(np.int32)
    # Symmetric concentric fret pattern (0..7 x 0..7)
    fret_cell = np.array([
        [1, 1, 1, 1, 1, 1, 1, 0],
        [1, 0, 0, 0, 0, 0, 1, 0],
        [1, 0, 1, 1, 1, 0, 1, 0],
        [1, 0, 1, 0, 1, 0, 1, 0],
        [1, 0, 1, 0, 0, 0, 1, 0],
        [1, 0, 1, 1, 1, 1, 1, 0],
        [1, 0, 0, 0, 0, 0, 0, 0],
        [1, 1, 1, 1, 1, 1, 1, 1],
    ], dtype=np.float32)
    fret = np.where(in_band, fret_cell[iv % 8, np.clip(iu, 0, 7)], 0.0)

    # Central woven Jiangnan diamond-lotus brocade medallion repeating every 256 px vertically (4 exact)
    cx = np.abs(xx - sz * 0.5)
    cy = np.abs((yy % 256.0) - 128.0)
    d_man = cx + cy
    d_euc = np.sqrt(cx * cx + cy * cy)
    med_outer = (np.abs(d_man - 164.0) < 9.0) | (np.abs(d_man - 134.0) < 5.0)
    med_inner = (np.abs(d_man - 78.0) < 7.0) | (np.abs(d_euc - 38.0) < 5.0)
    # Four-petal cloud-ruyi cross inside medallion
    petals = (
        ((cx < 12.0) & (cy < 62.0) & (cy > 16.0))
        | ((cy < 12.0) & (cx < 62.0) & (cx > 16.0))
        | ((cx < 14.0) & (cy < 14.0))
    )
    # Corner diamond sprigs in the field
    cy2 = np.abs(((yy + 128.0) % 256.0) - 128.0)
    cx2 = np.abs(cx - 210.0)
    sprig = (np.abs(cx2 + cy2 - 32.0) < 5.0) & (cx > 175.0) & (cx < 275.0)

    medallion = (med_outer | med_inner | petals | sprig).astype(np.float32)
    gold = np.clip(trim.astype(np.float32) + fret + medallion * 0.85, 0.0, 1.0)
    # Softly anti-alias onto woven pile
    gold_soft = gaussian_blur_periodic(gold, 0.9)
    med_soft = gaussian_blur_periodic(medallion, 1.1)
    return outer_selvedge, np.clip(gold_soft, 0.0, 1.0), np.clip(med_soft, 0.0, 1.0)


def _jiangnan_indigo_shibori_mask(sz: int = SZ) -> tuple[np.ndarray, np.ndarray]:
    """Strictly periodic Jiangnan indigo resist-dyed (蓝印花布/扎染) woven carpet motifs.
    Returns (pale_resist_mask, deep_indigo_band) in [0, 1].
    """
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
    # Subtle organic hand-dyed fabric jitter (strictly periodic!)
    warp = (fbm_periodic(sz, [(8, 0.55), (24, 0.45)], 1701) - 0.5) * 7.5
    xw = (xx + warp) % float(sz)
    yw = (yy + np.roll(warp, 256, axis=0)) % float(sz)

    # Border stripes along X (symmetric left/right -> seamless H wrap)
    bx = np.minimum(xw, sz - 1.0 - xw)
    deep_band = ((bx < 76.0) | ((bx >= 112.0) & (bx < 126.0))).astype(np.float32)
    stripe_resist = (
        ((bx >= 82.0) & (bx < 92.0))
        | ((bx >= 100.0) & (bx < 105.0))
        | ((bx >= 134.0) & (bx < 140.0))
    ).astype(np.float32)

    # Repeating 128x128 Jiangnan diamond lattice & plum-blossom dot cluster (8x8 exact across 1024px)
    u = (xw % 128.0) - 64.0
    v = (yw % 128.0) - 64.0
    dm = np.abs(u) + np.abs(v)
    diamond_line = (np.abs(dm - 62.0) < 3.6) | (np.abs(dm - 46.0) < 2.2)
    # Plum blossom 5-dot cluster at cell center + shifted half-cell center
    blossom = np.zeros((sz, sz), dtype=np.float32)
    for ox, oy in [(0.0, 0.0), (64.0, 64.0)]:
        uu = ((xw + ox) % 128.0) - 64.0
        vv = ((yw + oy) % 128.0) - 64.0
        # Center pistil + 4 petals
        for px, py, rad in [(0.0, 0.0, 5.5), (14.0, 0.0, 6.2), (-14.0, 0.0, 6.2), (0.0, 14.0, 6.2), (0.0, -14.0, 6.2)]:
            blossom = np.maximum(blossom, (((uu - px) ** 2 + (vv - py) ** 2) <= rad * rad).astype(np.float32))

    # Keep central field motifs inside inner area
    in_field = (bx >= 148.0).astype(np.float32)
    # Repeating geometric dots along border strip
    by = ((yw % 32.0) - 16.0)
    b_dots = (((bx - 52.0) ** 2 + by ** 2) <= 42.0).astype(np.float32)

    resist = np.clip(stripe_resist * 0.85 + b_dots * 0.78 + in_field * (diamond_line.astype(np.float32) * 0.72 + blossom * 0.85), 0.0, 1.0)
    # Natural dye bleed softness
    resist_soft = gaussian_blur_periodic(resist, 1.4)
    deep_soft = gaussian_blur_periodic(deep_band, 1.6)
    return np.clip(resist_soft, 0.0, 1.0), np.clip(deep_soft, 0.0, 1.0)


def _chinese_lattice_masks(sz: int = SZ) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Strictly periodic 4x4 Jiangnan carved wood lattice window screen (冰裂/回字格心).
    Returns (frame_mask, is_vertical_bar, bevel_height01).
    """
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
    cell = sz / 4.0  # 256 px per window bay (4x4 exact)
    cx = xx % cell
    cy = yy % cell
    dx_edge = np.minimum(cx, cell - cx)
    dy_edge = np.minimum(cy, cell - cy)

    # Primary outer mullions (22px half-width -> 44px beams between bays)
    v_main = dx_edge < 15.0
    h_main = dy_edge < 15.0

    # Inner traditional Chinese concentric rectangular fret (回字格心) + cardinal struts
    dcx = np.abs(cx - cell * 0.5)
    dcy = np.abs(cy - cell * 0.5)
    in_sq_outer = (np.maximum(dcx, dcy) >= 72.0) & (np.maximum(dcx, dcy) <= 84.0)
    in_sq_inner = (np.maximum(dcx, dcy) >= 34.0) & (np.maximum(dcx, dcy) <= 44.0)
    # Corner L-connectors & center cross bars linking outer mullion -> outer fret -> inner fret
    h_strut = (dcy <= 5.5) & (dcx >= 40.0)
    v_strut = (dcx <= 5.5) & (dcy >= 40.0)
    # Corner bracket tabs
    c_tab_h = (np.abs(dcy - 102.0) <= 5.0) & (dcx >= 78.0) & (dcx <= 116.0)
    c_tab_v = (np.abs(dcx - 102.0) <= 5.0) & (dcy >= 78.0) & (dcy <= 116.0)

    v_bars = v_main | ((dcx >= 72.0) & (dcx <= 84.0) & (dcy <= 84.0)) | ((dcx >= 34.0) & (dcx <= 44.0) & (dcy <= 44.0)) | v_strut | c_tab_v
    h_bars = h_main | ((dcy >= 72.0) & (dcy <= 84.0) & (dcx <= 84.0)) | ((dcy >= 34.0) & (dcy <= 44.0) & (dcx <= 44.0)) | h_strut | c_tab_h

    frame = (v_main | h_main | in_sq_outer | in_sq_inner | h_strut | v_strut | c_tab_h | c_tab_v).astype(np.float32)
    is_vert = (v_bars & ~h_main).astype(np.float32)

    # Smooth carved bevel height profile for crisp 3D wood edges
    bevel = gaussian_blur_periodic(frame, 2.2)
    height = np.clip(0.20 + 0.55 * bevel + 0.25 * frame, 0.0, 1.0)
    return frame, is_vert, height.astype(np.float32)


# ---------------------------------------------------------------------------
# Build All 18 Jiangnan Wuxia 1024x1024 PBR Materials
# ---------------------------------------------------------------------------

def bake_all() -> list[dict[str, Any]]:
    if not POLYHAVEN_CACHE.exists():
        raise FileNotFoundError(f"Poly Haven cache not found at {POLYHAVEN_CACHE}")

    print(f"[QINGXI_PBR] Loading real 1K CC0 Poly Haven scans from: {POLYHAVEN_CACHE}")
    results: list[dict[str, Any]] = []

    # Cache loaded Poly Haven base maps in RAM to avoid duplicate disk reads
    _cache: dict[tuple[str, int, int, int], PHMaps] = {}

    def get_ph(aid: str, rot90_k: int = 0, roll_y: int = 0, roll_x: int = 0) -> PHMaps:
        k = (aid, rot90_k, roll_y, roll_x)
        if k not in _cache:
            _cache[k] = load_ph(aid, rot90_k=rot90_k, roll_y=roll_y, roll_x=roll_x)
        return _cache[k]

    # =========================================================================
    # 1. jiangnan_bluestone (alias: plaza_flagstone, A=200)
    #    monastery_stone_floor + slate_floor_02 fine lamination detail
    # =========================================================================
    ph_mon = get_ph("monastery_stone_floor")
    ph_sl2 = get_ph("slate_floor_02")
    h_mon, ao_mon = synthesize_height_and_ao(ph_mon, ao_min=0.26, cavity_weight=0.42, fft_low_cut=1.6)
    sl_detail = highpass_detail_ratio(ph_sl2.albedo, sigma=18.0)

    alb = ph_mon.albedo * (0.80 + 0.20 * sl_detail)
    # Cool blue-slate vs subtle warm-stone block hue variation (strictly periodic)
    n_tone = fbm_periodic(SZ, [(4, 0.55), (10, 0.30), (22, 0.15)], 101)
    stone_face = np.clip((ao_mon - 0.42) / 0.45, 0.0, 1.0)[:, :, None]
    cool_var = np.array([0.92, 0.99, 1.07], dtype=np.float32)[None, None, :]
    warm_var = np.array([1.06, 1.01, 0.94], dtype=np.float32)[None, None, :]
    alb = alb * (1.0 - stone_face * 0.24 + stone_face * 0.24 * (cool_var * (1.0 - n_tone[:, :, None]) + warm_var * n_tone[:, :, None]))
    alb = grade_jiangnan_albedo(
        alb, ao_mon, target_luma=0.38, sat_scale=0.58, contrast=1.14,
        tint_rgb=(0.91, 0.98, 1.06), deorange=0.36, crevice_ao_bake=0.24, highlight_cap=0.72,
    )
    # Subtle damp Jiangnan moss specks tucked strictly in deep mortar crevices
    moss_n = fbm_periodic(SZ, [(4, 0.50), (12, 0.32), (28, 0.18)], 102)
    crev = np.clip(1.0 - ao_mon, 0.0, 1.0)
    moss_m = np.clip((crev - 0.36) * 2.4 * np.clip((moss_n - 0.48) * 2.6, 0.0, 1.0), 0.0, 0.62)
    moss_col = np.array([0.16, 0.24, 0.14], dtype=np.float32)[None, None, :]
    alb = alb * (1.0 - moss_m[:, :, None]) + moss_col * moss_m[:, :, None]

    nrm = scale_normal(ph_mon.normal, 1.24)
    nrm = add_detail_normal(nrm, ph_sl2.normal, 0.24, hp_sigma=10.0)
    rgh_raw = ph_mon.rough * 0.78 + ph_sl2.rough * 0.22
    rgh = calibrate_dynamic_roughness(
        rgh_raw, h_mon, ao_mon, alb,
        face_min=0.42, face_max=0.58, crev_min=0.86, crev_max=0.96, gamma=1.05, crev_boost=0.78,
    )
    rgh = np.clip(rgh + moss_m * 0.14, 0.42, 0.96)
    results.append(save_triplet(
        "jiangnan_bluestone", alb, nrm, rgh, h_mon, ao_mon, 200,
        ["monastery_stone_floor", "slate_floor_02"],
        "Weathered Jiangnan bluestone flagstones: monastery_stone_floor + slate_floor_02 micro-grain, cool/warm slate contrast, crevice moss",
        also_overwrite_r33="plaza_flagstone",
    ))

    # =========================================================================
    # 2. jiangnan_alley_cobble (alias: cobble_street, A=200)
    #    cobblestone_floor_04 + grassy_cobblestone (damp mossy crevices)
    # =========================================================================
    ph_cb4 = get_ph("cobblestone_floor_04")
    ph_gcb = get_ph("grassy_cobblestone")
    h_cb4, ao_cb4 = synthesize_height_and_ao(ph_cb4, ao_min=0.24, cavity_weight=0.40, fft_low_cut=1.8)
    h_gcb, ao_gcb = synthesize_height_and_ao(ph_gcb, ao_min=0.24, cavity_weight=0.35, fft_low_cut=1.8)

    # Mask grassy_cobblestone selectively into damp recessed joints & organic damp pockets
    damp_patch = fbm_periodic(SZ, [(3, 0.55), (9, 0.30), (20, 0.15)], 201)
    crev_cb = np.clip(1.0 - ao_cb4, 0.0, 1.0)
    gcb_w = np.clip(crev_cb * 0.68 * (0.45 + 0.85 * damp_patch) + np.clip((damp_patch - 0.62) * 0.85, 0.0, 0.26), 0.0, 0.62)

    alb_cb4 = grade_jiangnan_albedo(
        ph_cb4.albedo, ao_cb4, target_luma=0.34, sat_scale=0.56, contrast=1.16,
        tint_rgb=(0.90, 0.97, 1.05), deorange=0.34, crevice_ao_bake=0.24, highlight_cap=0.68,
    )
    alb_gcb = grade_jiangnan_albedo(
        ph_gcb.albedo, ao_gcb, target_luma=0.26, sat_scale=0.74, contrast=1.12,
        tint_rgb=(0.86, 1.02, 0.88), deorange=0.28, crevice_ao_bake=0.22, highlight_cap=0.60,
    )
    alb = alb_cb4 * (1.0 - gcb_w[:, :, None]) + alb_gcb * gcb_w[:, :, None]
    # Subtle damp darker wet sheen pockets on street
    wet_puddle = np.clip((damp_patch - 0.44) * 1.9, 0.0, 1.0) * np.clip((h_cb4 - 0.35) * 1.8, 0.0, 1.0)
    alb = alb * (1.0 - wet_puddle[:, :, None] * 0.14)

    nrm = blend_normals(scale_normal(ph_cb4.normal, 1.28), scale_normal(ph_gcb.normal, 1.18), gcb_w * 0.72)
    h_out = np.clip(h_cb4 * (1.0 - gcb_w * 0.35) + h_gcb * (gcb_w * 0.35), 0.0, 1.0)
    ao_out = np.clip(ao_cb4 * (1.0 - gcb_w * 0.35) + ao_gcb * (gcb_w * 0.35), 0.24, 1.0)
    rgh_raw = ph_cb4.rough * (1.0 - gcb_w * 0.5) + ph_gcb.rough * (gcb_w * 0.5)
    rgh = calibrate_dynamic_roughness(
        rgh_raw, h_out, ao_out, alb,
        face_min=0.40, face_max=0.56, crev_min=0.86, crev_max=0.96, gamma=1.10, crev_boost=0.80,
    )
    # Wet cobblestone crowns catch extra lantern reflections
    rgh = np.clip(rgh - wet_puddle * 0.06 + gcb_w * 0.12, 0.38, 0.96)
    results.append(save_triplet(
        "jiangnan_alley_cobble", alb, nrm, rgh, h_out, ao_out, 200,
        ["cobblestone_floor_04", "grassy_cobblestone"],
        "Damp Jiangnan old-alley river cobblestones with wet crown sheen and dark mossy earth joints",
        also_overwrite_r33="cobble_street",
    ))

    # =========================================================================
    # 3. jiangnan_moss_earth (alias: grass_terrace_wheat, A=128)
    #    grass_path_2 + forrest_ground_03 + brown_mud_leaves_01 sharp height-priority biome blend
    # =========================================================================
    ph_gp = get_ph("grass_path_2")
    ph_fg = get_ph("forrest_ground_03")
    ph_bm = get_ph("brown_mud_leaves_01")
    h_gp, ao_gp = synthesize_height_and_ao(ph_gp, ao_min=0.28, cavity_weight=0.40, fft_low_cut=2.8)
    h_fg, ao_fg = synthesize_height_and_ao(ph_fg, ao_min=0.26, cavity_weight=0.38, fft_low_cut=2.8)
    h_bm, ao_bm = synthesize_height_and_ao(ph_bm, ao_min=0.26, cavity_weight=0.40, fft_low_cut=2.8)

    # Sharp height-priority 3-biome blend (prevents ghostly averaging so crisp grass tufts,
    # damp dark humus, and fallen leaves each own distinct organic pockets!)
    m_grass = fbm_periodic(SZ, [(2, 0.45), (5, 0.35), (12, 0.20)], 301)
    m_leaf = fbm_periodic(SZ, [(3, 0.45), (8, 0.35), (18, 0.20)], 302)
    s_gp = (m_grass - 0.36) * 4.2 + (h_gp - 0.5) * 1.65 + 0.55
    s_fg = (m_leaf - 0.46) * 4.4 + (h_fg - 0.5) * 1.55
    s_bm = (0.50 - m_grass) * 4.6 + (h_bm - 0.5) * 1.70 - 0.15
    s_max = np.maximum(np.maximum(s_gp, s_fg), s_bm)
    e_gp = np.exp(np.clip(s_gp - s_max, -12.0, 0.0))
    e_fg = np.exp(np.clip(s_fg - s_max, -12.0, 0.0))
    e_bm = np.exp(np.clip(s_bm - s_max, -12.0, 0.0))
    e_sum = e_gp + e_fg + e_bm + 1e-6
    w_gp, w_fg, w_bm = e_gp / e_sum, e_fg / e_sum, e_bm / e_sum

    a_gp = grade_jiangnan_albedo(
        ph_gp.albedo, ao_gp, target_luma=0.31, sat_scale=0.76, contrast=1.18,
        tint_rgb=(0.86, 1.05, 0.76), deorange=0.20, crevice_ao_bake=0.22, highlight_cap=0.66,
    )
    a_fg = grade_jiangnan_albedo(
        ph_fg.albedo, ao_fg, target_luma=0.26, sat_scale=0.72, contrast=1.20,
        tint_rgb=(0.80, 1.08, 0.74), deorange=0.38, crevice_ao_bake=0.24, highlight_cap=0.58,
    )
    a_bm = grade_jiangnan_albedo(
        ph_bm.albedo, ao_bm, target_luma=0.22, sat_scale=0.68, contrast=1.20,
        tint_rgb=(0.95, 0.91, 0.74), deorange=0.26, crevice_ao_bake=0.24, highlight_cap=0.54,
    )
    alb = a_gp * w_gp[:, :, None] + a_fg * w_fg[:, :, None] + a_bm * w_bm[:, :, None]
    nrm = blend_normals(
        blend_normals(scale_normal(ph_gp.normal, 1.24), scale_normal(ph_fg.normal, 1.26), w_fg / (w_gp + w_fg + 1e-6)),
        scale_normal(ph_bm.normal, 1.24),
        w_bm,
    )
    h_out = np.clip(h_gp * w_gp + h_fg * w_fg + h_bm * w_bm, 0.0, 1.0)
    ao_out = np.clip(ao_gp * w_gp + ao_fg * w_fg + ao_bm * w_bm, 0.26, 1.0)
    rgh_raw = ph_gp.rough * w_gp + ph_fg.rough * w_fg + ph_bm.rough * w_bm
    rgh = calibrate_dynamic_roughness(
        rgh_raw, h_out, ao_out, alb,
        face_min=0.58, face_max=0.80, crev_min=0.84, crev_max=0.96, gamma=1.0, crev_boost=0.62,
    )
    # Damp mud/leaf patches slightly glossier than dry moss tufts
    rgh = np.clip(rgh - w_bm * 0.10, 0.52, 0.96)
    results.append(save_triplet(
        "jiangnan_moss_earth", alb, nrm, rgh, h_out, ao_out, 128,
        ["grass_path_2", "forrest_ground_03", "brown_mud_leaves_01"],
        "Damp Jiangnan mossy turf, forest humus & fallen-leaf loam (sharp height-priority biome blend)",
        also_overwrite_r33="grass_terrace_wheat",
    ))

    # =========================================================================
    # 4. jiangnan_embankment_stone (alias: stone_foundation, A=200)
    #    mossy_stone_wall + castle_wall_slates
    # =========================================================================
    ph_msw = get_ph("mossy_stone_wall")
    ph_cws = get_ph("castle_wall_slates")
    h_msw, ao_msw = synthesize_height_and_ao(ph_msw, ao_min=0.24, cavity_weight=0.46, fft_low_cut=1.6)
    cws_detail = highpass_detail_ratio(ph_cws.albedo, sigma=22.0)

    alb = ph_msw.albedo * (0.76 + 0.24 * cws_detail)
    alb = grade_jiangnan_albedo(
        alb, ao_msw, target_luma=0.31, sat_scale=0.68, contrast=1.18,
        tint_rgb=(0.88, 0.98, 0.96), deorange=0.28, crevice_ao_bake=0.26, highlight_cap=0.66,
    )
    # Boost lush damp creek-side moss in recessed mortar joints
    crev = np.clip(1.0 - ao_msw, 0.0, 1.0)
    g_dom = np.clip(ph_msw.albedo[:, :, 1] - 0.5 * (ph_msw.albedo[:, :, 0] + ph_msw.albedo[:, :, 2]), 0.0, 1.0)
    moss_m = np.clip(crev * 0.58 + g_dom * 2.2, 0.0, 0.52)
    alb = alb * (1.0 - moss_m[:, :, None] * 0.45) + np.array([0.14, 0.23, 0.14], dtype=np.float32) * (moss_m[:, :, None] * 0.45)

    nrm = scale_normal(ph_msw.normal, 1.32)
    nrm = add_detail_normal(nrm, ph_cws.normal, 0.28, hp_sigma=12.0)
    rgh_raw = ph_msw.rough * 0.65 + ph_cws.rough * 0.35
    rgh = calibrate_dynamic_roughness(
        rgh_raw, h_msw, ao_msw, alb,
        face_min=0.44, face_max=0.62, crev_min=0.86, crev_max=0.96, gamma=1.08, crev_boost=0.78,
    )
    results.append(save_triplet(
        "jiangnan_embankment_stone", alb, nrm, rgh, h_msw, ao_msw, 200,
        ["mossy_stone_wall", "castle_wall_slates"],
        "Qingxi canal embankment & plinth mossy stonework with deep relief normals and damp crevices",
        also_overwrite_r33="stone_foundation",
    ))

    # =========================================================================
    # 5. jiangnan_plinth_curb (alias: curb_stone, A=200)
    #    medieval_blocks_03 (chiseled bluestone bridge balustrades & curbs)
    # =========================================================================
    ph_mb3 = get_ph("medieval_blocks_03")
    # High-pass FFT low_cut=4.5 kills low-freq scan tilt; combine with real 16-bit AO & local dark-joint isolation
    h_mb3_fft = normal_to_height_fft(ph_mb3.normal, low_cut_cycles=4.5)
    mb3_ao_n = percentile_norm(ph_mb3.ao, 1.0, 99.0, min_span=0.004)
    mb3_lum = _luma(ph_mb3.albedo)
    mb3_joint = np.clip((gaussian_blur_periodic(mb3_lum, 14.0) - mb3_lum) * 6.5, 0.0, 1.0)
    h_mb3 = percentile_norm(h_mb3_fft * 0.50 + mb3_ao_n * 0.35 - mb3_joint * 0.35, 2.0, 98.0, min_span=0.02)
    ao_mb3 = np.clip(
        (0.28 + (mb3_ao_n ** 0.90) * 0.72) * height_to_cavity_ao(h_mb3, strength=0.82, ao_min=0.30) * (1.0 - mb3_joint * 0.38),
        0.26, 1.0,
    )
    alb = grade_jiangnan_albedo(
        ph_mb3.albedo, ao_mb3, target_luma=0.39, sat_scale=0.50, contrast=1.16,
        tint_rgb=(0.90, 0.97, 1.05), deorange=0.34, crevice_ao_bake=0.24, highlight_cap=0.72,
    )
    nrm = scale_normal(ph_mb3.normal, 1.28)
    rgh = calibrate_dynamic_roughness(
        ph_mb3.rough, h_mb3, ao_mb3, alb,
        face_min=0.44, face_max=0.60, crev_min=0.86, crev_max=0.95, gamma=1.05, crev_boost=0.82,
    )
    rgh = np.clip(np.maximum(rgh, 0.44 + mb3_joint * 0.50), 0.44, 0.95)
    results.append(save_triplet(
        "jiangnan_plinth_curb", alb, nrm, rgh, h_mb3, ao_mb3, 200,
        ["medieval_blocks_03"],
        "Rough-chiseled dressed Qingxi bluestone curb, steps & bridge balustrade blocks",
        also_overwrite_r33="curb_stone",
    ))

    # =========================================================================
    # 6. jiangnan_stucco_wall (A=255)
    #    plaster_grey_04 -> Hui-style aged lime stucco (luma ~0.62..0.70, NEVER clipped white!)
    # =========================================================================
    ph_pl = get_ph("plaster_grey_04")
    h_pl, ao_pl = synthesize_height_and_ao(ph_pl, ao_min=0.46, cavity_weight=0.35, fft_low_cut=4.2)

    # Strictly periodic soft rainwater patina streaks & hairline age mottling
    streak_x = fbm_periodic(SZ, [(6, 0.45), (16, 0.35), (36, 0.20)], 601)
    streak_y = fbm_periodic(SZ, [(2, 0.65), (6, 0.35)], 602)
    patina = np.clip((streak_x * 0.62 + streak_y * 0.38 - 0.38) * 1.4, 0.0, 1.0)
    # Subtle micro-crackle patina in low-AO spots
    crack_m = np.clip((1.0 - ao_pl - 0.25) * 1.6, 0.0, 1.0)

    alb = grade_jiangnan_albedo(
        ph_pl.albedo, ao_pl, target_luma=0.66, sat_scale=0.36, contrast=1.14,
        tint_rgb=(1.02, 1.00, 0.94), deorange=0.12, crevice_ao_bake=0.14, highlight_cap=0.84,
    )
    # Apply subtle weathered Hui-wall ochre-grey rain blotches (keeps luma ~0.64..0.67)
    stain_col = np.array([0.46, 0.45, 0.41], dtype=np.float32)[None, None, :]
    alb = alb * (1.0 - patina[:, :, None] * 0.14 - crack_m[:, :, None] * 0.08) + stain_col * (patina[:, :, None] * 0.14 + crack_m[:, :, None] * 0.08)

    nrm = scale_normal(ph_pl.normal, 1.38)
    rgh = calibrate_dynamic_roughness(
        ph_pl.rough, h_pl, ao_pl, alb,
        face_min=0.68, face_max=0.84, crev_min=0.86, crev_max=0.96, gamma=1.0, crev_boost=0.58,
    )
    results.append(save_triplet(
        "jiangnan_stucco_wall", alb, nrm, rgh, h_pl, ao_pl, 255,
        ["plaster_grey_04"],
        "Hui-style aged lime-stucco plaster wall (mean luma ~0.65, trowel relief, subtle rain patina, zero neon white)",
    ))

    # =========================================================================
    # 7. jiangnan_slate_tile (A=255)
    #    roof_slates_02 + roof_slates_03 (rolled off course seam) + gentle barrel-tile flute
    # =========================================================================
    # Roll both vertically so y=0 sits mid-slate instead of right on a sharp overlap shadow line
    ph_rs2 = get_ph("roof_slates_02", roll_y=20)
    ph_rs3 = get_ph("roof_slates_03", roll_y=18)
    h_rs2, ao_rs2 = synthesize_height_and_ao(ph_rs2, ao_min=0.26, cavity_weight=0.35, fft_low_cut=4.8)
    rs3_detail = highpass_detail_ratio(ph_rs3.albedo, sigma=24.0)

    # Subtle Chinese xiao-qing-wa (小青瓦) periodic barrel-tile curvature (10 flutes across 1024px)
    yy, xx = np.mgrid[0:SZ, 0:SZ].astype(np.float32) / float(SZ)
    flute = 0.5 + 0.5 * np.cos(xx * 10.0 * 2.0 * math.pi)
    flute_nrm = height_to_normal_scharr(flute * 0.28, strength=2.4, weights=((0.0, 0.35), (3.0, 0.45), (8.0, 0.20)))

    # Blend roof_slates_02 macro tile diversity + roof_slates_03 weathered slate texture
    alb_base = ph_rs2.albedo * (0.72 + 0.28 * rs3_detail)
    # Per-tile tonal darkening/lightening + subtle flute trough shading (NOT corrugated metal!)
    alb_base = alb_base * (0.86 + 0.20 * flute[:, :, None])
    ao_tile = np.clip(ao_rs2 * (0.80 + 0.20 * flute), 0.24, 1.0)
    alb = grade_jiangnan_albedo(
        alb_base, ao_tile, target_luma=0.27, sat_scale=0.52, contrast=1.18,
        tint_rgb=(0.86, 0.94, 1.08), deorange=0.32, crevice_ao_bake=0.24, highlight_cap=0.58,
    )
    # Very subtle damp moss/lichen aging tucked in tile troughs
    moss_n = fbm_periodic(SZ, [(4, 0.5), (12, 0.35), (28, 0.15)], 701)
    trough_moss = np.clip((1.0 - flute) * 0.75 * np.clip((moss_n - 0.54) * 2.5, 0.0, 1.0), 0.0, 0.34)
    alb = alb * (1.0 - trough_moss[:, :, None]) + np.array([0.16, 0.22, 0.15], dtype=np.float32) * trough_moss[:, :, None]

    nrm = scale_normal(ph_rs2.normal, 1.24)
    nrm = add_detail_normal(nrm, ph_rs3.normal, 0.28, hp_sigma=10.0)
    nrm = blend_normals(nrm, flute_nrm, 0.26)
    h_tile = np.clip(h_rs2 * 0.50 + ao_rs2 * 0.26 + flute * 0.24, 0.0, 1.0)
    # roof_slates_03 rough is flat 1.0, so drive real rough from roof_slates_02 + trough/moss crevices
    rgh = calibrate_dynamic_roughness(
        ph_rs2.rough, h_tile, ao_tile, alb,
        face_min=0.42, face_max=0.60, crev_min=0.82, crev_max=0.95, gamma=1.08, crev_boost=0.72,
    )
    rgh = np.clip(rgh + trough_moss * 0.16, 0.42, 0.96)
    results.append(save_triplet(
        "jiangnan_slate_tile", alb, nrm, rgh, h_tile, ao_tile, 255,
        ["roof_slates_02", "roof_slates_03"],
        "Charcoal-indigo Jiangnan clay/slate roof tiles (黛瓦) with per-tile tonal variation, gentle barrel-tile curvature & sparse trough moss",
    ))

    # =========================================================================
    # 8. interior_timber_floor (A=200)
    #    weathered_brown_planks + dark_wooden_planks grain enrichment
    # =========================================================================
    ph_wbp = get_ph("weathered_brown_planks")
    ph_dwp = get_ph("dark_wooden_planks")
    h_wbp, ao_wbp = synthesize_height_and_ao(ph_wbp, ao_min=0.24, cavity_weight=0.58, fft_low_cut=3.2)
    # Isolate narrow dark plank joints cleanly so seams drop to true dark AO & matte 0.88..0.96 roughness
    wbp_lum = _luma(ph_wbp.albedo)
    plank_seam = np.clip((gaussian_blur_periodic(wbp_lum, 10.0) - wbp_lum) * 6.0, 0.0, 1.0)
    plank_seam = np.clip(np.maximum(plank_seam, np.clip((0.72 - ao_wbp) * 2.5, 0.0, 1.0)), 0.0, 1.0)
    ao_wbp = np.clip(ao_wbp * (1.0 - plank_seam * 0.45), 0.22, 1.0)
    h_wbp = np.clip(h_wbp * (1.0 - plank_seam * 0.55), 0.0, 1.0)
    dwp_detail = highpass_detail_ratio(ph_dwp.albedo, sigma=16.0)

    alb = ph_wbp.albedo * (0.76 + 0.24 * dwp_detail)
    alb = grade_jiangnan_albedo(
        alb, ao_wbp, target_luma=0.30, sat_scale=0.68, contrast=1.18,
        tint_rgb=(1.04, 0.94, 0.84), deorange=0.34, crevice_ao_bake=0.28, highlight_cap=0.64,
    )
    nrm = scale_normal(ph_wbp.normal, 1.24)
    nrm = add_detail_normal(nrm, ph_dwp.normal, 0.24, hp_sigma=8.0)
    rgh_raw = ph_wbp.rough * 0.72 + ph_dwp.rough * 0.28
    # Prompt explicit: aged chestnut waxed/foot-worn sheen 0.36..0.54, plank seams 0.88..0.96
    rgh = calibrate_dynamic_roughness(
        rgh_raw, h_wbp, ao_wbp, alb,
        face_min=0.36, face_max=0.54, crev_min=0.88, crev_max=0.96, gamma=1.08, crev_boost=0.86,
    )
    rgh = np.clip(np.maximum(rgh, 0.38 + plank_seam * 0.56), 0.36, 0.96)
    results.append(save_triplet(
        "interior_timber_floor", alb, nrm, rgh, h_wbp, ao_wbp, 200,
        ["weathered_brown_planks", "dark_wooden_planks"],
        "Warm aged chestnut/walnut inn floorboards with waxed foot-worn specular contrast (0.36..0.54) and deep matte seams (0.88..0.96)",
    ))

    # =========================================================================
    # 9. interior_stone_tile (A=200)
    #    slate_floor_02 (Qingfeng Wuguan honed bluestone sparring floor)
    # =========================================================================
    h_sl2, ao_sl2 = synthesize_height_and_ao(ph_sl2, ao_min=0.28, cavity_weight=0.56, fft_low_cut=2.6)
    alb = grade_jiangnan_albedo(
        ph_sl2.albedo, ao_sl2, target_luma=0.35, sat_scale=0.54, contrast=1.18,
        tint_rgb=(0.84, 0.96, 1.10), deorange=0.56, crevice_ao_bake=0.26, highlight_cap=0.68,
    )
    nrm = scale_normal(ph_sl2.normal, 1.22)
    rgh = calibrate_dynamic_roughness(
        ph_sl2.rough, h_sl2, ao_sl2, alb,
        face_min=0.38, face_max=0.54, crev_min=0.84, crev_max=0.94, gamma=1.05, crev_boost=0.80,
    )
    results.append(save_triplet(
        "interior_stone_tile", alb, nrm, rgh, h_sl2, ao_sl2, 200,
        ["slate_floor_02"],
        "Honed dark bluestone sparring hall floor tiles with foot-polished slate specular contrast",
    ))

    # =========================================================================
    # 10. interior_cellar_stone (A=200)
    #     stone_wall + rough_block_wall + damp crevice salt efflorescence (盐霜)
    # =========================================================================
    ph_stw = get_ph("stone_wall")
    ph_rbw = get_ph("rough_block_wall")
    h_stw, ao_stw = synthesize_height_and_ao(ph_stw, ao_min=0.22, cavity_weight=0.42, fft_low_cut=1.6)
    rbw_detail = highpass_detail_ratio(ph_rbw.albedo, sigma=20.0)

    alb = ph_stw.albedo * (0.76 + 0.24 * rbw_detail)
    alb = grade_jiangnan_albedo(
        alb, ao_stw, target_luma=0.27, sat_scale=0.46, contrast=1.18,
        tint_rgb=(0.90, 0.96, 1.03), deorange=0.36, crevice_ao_bake=0.26, highlight_cap=0.62,
    )
    # Subtle pale mineral/salt efflorescence creeping out of damp subterranean mortar seams
    salt_n = fbm_periodic(SZ, [(5, 0.45), (16, 0.35), (42, 0.20)], 1001)
    crev = np.clip(1.0 - ao_stw, 0.0, 1.0)
    salt_m = np.clip((crev - 0.34) * 2.2 * np.clip((salt_n - 0.50) * 2.8, 0.0, 1.0), 0.0, 0.46)
    salt_col = np.array([0.74, 0.74, 0.70], dtype=np.float32)[None, None, :]
    alb = alb * (1.0 - salt_m[:, :, None]) + salt_col * salt_m[:, :, None]

    nrm = scale_normal(ph_stw.normal, 1.30)
    nrm = add_detail_normal(nrm, ph_rbw.normal, 0.30, hp_sigma=12.0)
    rgh_raw = ph_stw.rough * 0.60 + ph_rbw.rough * 0.40
    rgh = calibrate_dynamic_roughness(
        rgh_raw, h_stw, ao_stw, alb,
        face_min=0.42, face_max=0.60, crev_min=0.86, crev_max=0.96, gamma=1.05, crev_boost=0.78,
    )
    rgh = np.clip(rgh + salt_m * 0.18, 0.42, 0.96)
    results.append(save_triplet(
        "interior_cellar_stone", alb, nrm, rgh, h_stw, ao_stw, 200,
        ["stone_wall", "rough_block_wall"],
        "Damp underground salt-cellar masonry with subtle pale crystalline salt efflorescence in crevices",
    ))

    # =========================================================================
    # 11. interior_wood_wall (A=255)
    #     dark_wood (rotated vertically for wainscot/beams/frames, strongly de-oranged)
    # =========================================================================
    ph_dw_v = get_ph("dark_wood", rot90_k=1)
    h_dw, ao_dw = synthesize_height_and_ao(ph_dw_v, ao_min=0.34, cavity_weight=0.56, fft_low_cut=2.0)
    alb = grade_jiangnan_albedo(
        ph_dw_v.albedo, ao_dw, target_luma=0.23, sat_scale=0.52, contrast=1.16,
        tint_rgb=(0.95, 0.94, 0.92), deorange=0.72, crevice_ao_bake=0.22, highlight_cap=0.54,
    )
    nrm = scale_normal(ph_dw_v.normal, 1.26)
    rgh = calibrate_dynamic_roughness(
        ph_dw_v.rough, h_dw, ao_dw, alb,
        face_min=0.42, face_max=0.60, crev_min=0.78, crev_max=0.92, gamma=1.05, crev_boost=0.70,
    )
    results.append(save_triplet(
        "interior_wood_wall", alb, nrm, rgh, h_dw, ao_dw, 255,
        ["dark_wood"],
        "Aged dark walnut/rosewood structural beams, door frames & wainscoting (strongly de-oranged real wood grain)",
    ))

    # =========================================================================
    # 12. interior_lattice_paper (A=255)
    #     dark_wood carved Chinese lattice + rough_linen handmade Xuan rice paper
    # =========================================================================
    ph_dw_h = get_ph("dark_wood", rot90_k=0)
    ph_lin = get_ph("rough_linen")
    h_lin, ao_lin = synthesize_height_and_ao(ph_lin, ao_min=0.55, cavity_weight=0.30, fft_low_cut=2.4)

    frame_m, is_vert, lat_h = _chinese_lattice_masks(SZ)

    # Wood muntins with grain aligned to bar orientation (vertical vs horizontal)
    wood_v_alb = grade_jiangnan_albedo(
        ph_dw_v.albedo, ao_dw, target_luma=0.22, sat_scale=0.54, contrast=1.16,
        tint_rgb=(0.96, 0.93, 0.88), deorange=0.66, crevice_ao_bake=0.20, highlight_cap=0.50,
    )
    wood_h_alb = np.rot90(wood_v_alb, -1)
    wood_alb = wood_v_alb * is_vert[:, :, None] + wood_h_alb * (1.0 - is_vert[:, :, None])
    wood_nrm = np.where(is_vert[:, :, None] > 0.5, scale_normal(ph_dw_v.normal, 1.18), scale_normal(ph_dw_h.normal, 1.18))
    wood_rgh = calibrate_dynamic_roughness(
        ph_dw_v.rough, h_dw, ao_dw, wood_alb,
        face_min=0.42, face_max=0.58, crev_min=0.72, crev_max=0.86, gamma=1.0, crev_boost=0.55,
    )

    # Handmade warm Xuan rice paper from real rough_linen fibers (warm amber-cream translucent glow)
    lin_lum = percentile_norm(_luma(ph_lin.albedo), 3.0, 97.0, min_span=0.05)
    pulp_var = fbm_periodic(SZ, [(6, 0.5), (18, 0.35), (48, 0.15)], 1201)
    xuan_base = np.array([0.84, 0.76, 0.61], dtype=np.float32)[None, None, :]
    paper_alb = np.clip(xuan_base * (0.86 + 0.16 * lin_lum[:, :, None]) * (0.94 + 0.10 * pulp_var[:, :, None]), 0.0, 0.90)
    paper_rgh = np.clip(0.84 + 0.12 * (1.0 - lin_lum), 0.80, 0.96)

    # Contact shadow halo cast by carved wood lattice onto recessed paper panes
    frame_halo = gaussian_blur_periodic(frame_m, 7.0) * (1.0 - frame_m)
    paper_alb = paper_alb * (1.0 - frame_halo[:, :, None] * 0.28)

    alb = paper_alb * (1.0 - frame_m[:, :, None]) + wood_alb * frame_m[:, :, None]
    rgh = paper_rgh * (1.0 - frame_m) + wood_rgh * frame_m
    ao_out = np.clip(
        (ao_lin * (1.0 - frame_halo * 0.52)) * (1.0 - frame_m) + np.clip(ao_dw + 0.15, 0.45, 1.0) * frame_m,
        0.36, 1.0,
    )
    h_out = np.clip(lat_h * 0.85 + h_lin * 0.15 * (1.0 - frame_m) + h_dw * 0.15 * frame_m, 0.0, 1.0)
    step_n = height_to_normal_scharr(lat_h, strength=4.2, weights=((0.0, 0.45), (2.2, 0.35), (5.5, 0.20)))
    base_n = np.where(frame_m[:, :, None] > 0.5, wood_nrm, scale_normal(ph_lin.normal, 0.72))
    nrm = blend_normals(base_n, step_n, 0.44)
    results.append(save_triplet(
        "interior_lattice_paper", alb, nrm, rgh, h_out, ao_out, 255,
        ["dark_wood", "rough_linen"],
        "Carved Chinese walnut lattice window screen with handmade fibrous Xuan paper panes & beveled 3D muntin normals",
    ))

    # =========================================================================
    # 13. jiangnan_crimson_pillar (NEW, A=255)
    #     dark_wood vertical grain -> dignified weathered cinnabar-ochre lacquer pillar (rough 0.38..0.64)
    # =========================================================================
    # Extract true wood grain luminance & fissures from rotated dark_wood
    dw_lum = percentile_norm(_luma(ph_dw_v.albedo), 3.0, 97.0, min_span=0.04)
    # Weathered lacquer palette: deep dignified cinnabar-ochre (暗绯赭红), zero plastic neon red
    lacq_dark = np.array([0.28, 0.085, 0.072], dtype=np.float32)[None, None, :]
    lacq_mid = np.array([0.48, 0.155, 0.125], dtype=np.float32)[None, None, :]
    lacq_hi = np.array([0.58, 0.215, 0.165], dtype=np.float32)[None, None, :]
    lacq_col = np.where(
        dw_lum[:, :, None] < 0.55,
        lacq_dark + (lacq_mid - lacq_dark) * (dw_lum[:, :, None] / 0.55),
        lacq_mid + (lacq_hi - lacq_mid) * ((dw_lum[:, :, None] - 0.55) / 0.45),
    )
    # Subtle weathered lacquer micro-peeling / oxidation revealing dark wood grain beneath
    peel_n = fbm_periodic(SZ, [(4, 0.45), (14, 0.35), (36, 0.20)], 1301)
    grain_crack = np.clip((1.0 - ao_dw) * 1.45, 0.0, 1.0)
    peel_m = np.clip((grain_crack * 0.70 + np.clip((peel_n - 0.62) * 2.4, 0.0, 1.0) * 0.55) - 0.28, 0.0, 0.65)
    raw_walnut = np.array([0.19, 0.12, 0.085], dtype=np.float32)[None, None, :] * (0.75 + 0.45 * dw_lum[:, :, None])
    alb = lacq_col * (1.0 - peel_m[:, :, None]) + raw_walnut * peel_m[:, :, None]
    # Subtle crevice AO bake
    alb = np.clip(alb * (0.82 + 0.22 * ao_dw[:, :, None]), 0.0, 0.68)

    nrm = scale_normal(ph_dw_v.normal, 1.24)
    peel_nrm = height_to_normal_scharr(1.0 - peel_m, strength=1.8, weights=((0.0, 0.5), (2.0, 0.5)))
    nrm = blend_normals(nrm, peel_nrm, 0.18)
    # Prompt explicit: lacquer roughness strictly 0.38..0.64 (hand-rubbed semi-gloss lacquer vs matte cracks)
    rgh = calibrate_dynamic_roughness(
        ph_dw_v.rough, h_dw, ao_dw, alb,
        face_min=0.38, face_max=0.52, crev_min=0.56, crev_max=0.64, gamma=1.05, crev_boost=0.72,
    )
    rgh = np.clip(rgh + peel_m * 0.12, 0.38, 0.64)
    results.append(save_triplet(
        "jiangnan_crimson_pillar", alb, nrm, rgh, h_dw, ao_dw, 255,
        ["dark_wood"],
        "Weathered cinnabar-ochre lacquered timber pillar (暗绯赭红) with visible wood grain, subtle micro-peel & 0.38..0.64 lacquer sheen",
    ))

    # =========================================================================
    # 14. jiangnan_forged_iron (NEW, A=255)
    #     metal_plate_02 + rusty_metal_02 (hammered dark wrought iron w/ subtle rust)
    # =========================================================================
    ph_mp2 = get_ph("metal_plate_02")
    ph_rm2 = get_ph("rusty_metal_02")
    h_mp2, ao_mp2 = synthesize_height_and_ao(ph_mp2, ao_min=0.32, cavity_weight=0.45, fft_low_cut=2.0)

    # Organic rust patches hugging hammered dents & crevices
    rust_n = fbm_periodic(SZ, [(4, 0.50), (14, 0.32), (38, 0.18)], 1401)
    crev_m = np.clip(1.0 - ao_mp2, 0.0, 1.0)
    rust_w = np.clip((crev_m * 0.62 + np.clip((rust_n - 0.52) * 2.1, 0.0, 1.0) * 0.55) - 0.16, 0.0, 0.58)

    iron_alb = grade_jiangnan_albedo(
        ph_mp2.albedo, ao_mp2, target_luma=0.25, sat_scale=0.30, contrast=1.22,
        tint_rgb=(0.92, 0.96, 1.04), deorange=0.35, crevice_ao_bake=0.20, highlight_cap=0.56,
    )
    rust_alb = grade_jiangnan_albedo(
        ph_rm2.albedo, ao_mp2, target_luma=0.24, sat_scale=0.72, contrast=1.18,
        tint_rgb=(1.12, 0.84, 0.68), deorange=0.12, crevice_ao_bake=0.20, highlight_cap=0.52,
    )
    alb = iron_alb * (1.0 - rust_w[:, :, None]) + rust_alb * rust_w[:, :, None]

    nrm = scale_normal(ph_mp2.normal, 1.24)
    nrm = add_detail_normal(nrm, ph_rm2.normal, 0.34 * rust_w + 0.10, hp_sigma=8.0)
    # Prompt explicit: forged iron specular dynamic range 0.28..0.55 (slight matte oxide up to 0.58)
    rgh_raw = ph_mp2.rough * (1.0 - rust_w * 0.5) + ph_rm2.rough * (rust_w * 0.5)
    rgh = calibrate_dynamic_roughness(
        rgh_raw, h_mp2, ao_mp2, alb,
        face_min=0.28, face_max=0.44, crev_min=0.48, crev_max=0.58, gamma=1.10, crev_boost=0.75,
    )
    rgh = np.clip(rgh + rust_w * 0.10, 0.28, 0.58)
    results.append(save_triplet(
        "jiangnan_forged_iron", alb, nrm, rgh, h_mp2, ao_mp2, 255,
        ["metal_plate_02", "rusty_metal_02"],
        "Hammered dark wrought iron with pitted rust patina & crisp metallic specular roughness (0.28..0.58)",
    ))

    # =========================================================================
    # 15. jiangnan_riverbed_pebbles (NEW, A=200)
    #     rocks_ground_02 -> submerged Qingxi dark river cobbles & silt
    # =========================================================================
    ph_rg2 = get_ph("rocks_ground_02")
    h_rg2, ao_rg2 = synthesize_height_and_ao(ph_rg2, ao_min=0.22, cavity_weight=0.42, fft_low_cut=1.8)
    alb = grade_jiangnan_albedo(
        ph_rg2.albedo, ao_rg2, target_luma=0.22, sat_scale=0.58, contrast=1.18,
        tint_rgb=(0.82, 0.95, 0.96), deorange=0.32, crevice_ao_bake=0.26, highlight_cap=0.52,
    )
    nrm = scale_normal(ph_rg2.normal, 1.30)
    rgh = calibrate_dynamic_roughness(
        ph_rg2.rough, h_rg2, ao_rg2, alb,
        face_min=0.36, face_max=0.52, crev_min=0.78, crev_max=0.92, gamma=1.12, crev_boost=0.76,
    )
    results.append(save_triplet(
        "jiangnan_riverbed_pebbles", alb, nrm, rgh, h_rg2, ao_rg2, 200,
        ["rocks_ground_02"],
        "Submerged Qingxi riverbed dark river pebbles & mossy silt with wet specular pebbles",
    ))

    # =========================================================================
    # 16. interior_carpet_crimson (NEW, A=255)
    #     dirty_carpet + dignified cinnabar brocade & antique-gold Chinese 回纹 border
    # =========================================================================
    ph_cp = get_ph("dirty_carpet")
    h_cp, ao_cp = synthesize_height_and_ao(ph_cp, ao_min=0.32, cavity_weight=0.32, fft_low_cut=2.2)
    cp_lum = percentile_norm(_luma(ph_cp.albedo), 3.0, 97.0, min_span=0.04)
    pile_shade = 0.68 + 0.46 * cp_lum

    selvedge_m, gold_m, med_m = _chinese_keyfret_border_mask(SZ)
    crim_col = np.array([0.46, 0.14, 0.145], dtype=np.float32)[None, None, :]
    selv_col = np.array([0.18, 0.11, 0.13], dtype=np.float32)[None, None, :]
    gold_col = np.array([0.66, 0.52, 0.27], dtype=np.float32)[None, None, :]

    alb = crim_col * pile_shade[:, :, None]
    alb = alb * (1.0 - selvedge_m[:, :, None]) + (selv_col * pile_shade[:, :, None]) * selvedge_m[:, :, None]
    # Subtle darker inner damask contrast behind medallion
    alb = alb * (1.0 - med_m[:, :, None] * 0.10)
    alb = alb * (1.0 - gold_m[:, :, None]) + (gold_col * (0.76 + 0.34 * cp_lum[:, :, None])) * gold_m[:, :, None]
    alb = np.clip(alb * (0.84 + 0.20 * ao_cp[:, :, None]), 0.0, 0.78)

    emb_h = np.clip(h_cp * 0.72 + gold_m * 0.28, 0.0, 1.0)
    emb_n = height_to_normal_scharr(gold_m * 0.32, strength=2.6, weights=((0.0, 0.5), (2.2, 0.5)))
    nrm = blend_normals(scale_normal(ph_cp.normal, 1.18), emb_n, 0.32)

    rgh = calibrate_dynamic_roughness(
        ph_cp.rough, emb_h, ao_cp, alb,
        face_min=0.78, face_max=0.92, crev_min=0.88, crev_max=0.96, gamma=1.0, crev_boost=0.52,
    )
    # Antique gold silk thread catches soft candlelight shimmer (0.54..0.64 vs 0.80..0.95 crimson wool)
    rgh = np.clip(rgh * (1.0 - gold_m * 0.72) + (0.54 + 0.10 * (1.0 - cp_lum)) * (gold_m * 0.72), 0.54, 0.96)
    results.append(save_triplet(
        "interior_carpet_crimson", alb, nrm, rgh, emb_h, ao_cp, 255,
        ["dirty_carpet"],
        "Woven cinnabar-crimson brocade carpet with antique-gold Chinese key-fret (回纹) border & silk thread sheen",
    ))

    # =========================================================================
    # 17. interior_carpet_indigo (NEW, A=255)
    #     wool_boucle + Jiangnan indigo resist-dyed subtle woven rug
    # =========================================================================
    ph_wb = get_ph("wool_boucle")
    h_wb, ao_wb = synthesize_height_and_ao(ph_wb, ao_min=0.34, cavity_weight=0.34, fft_low_cut=2.2)
    wb_lum = percentile_norm(_luma(ph_wb.albedo), 4.0, 96.0, min_span=0.05)
    weave_shade = 0.70 + 0.42 * wb_lum

    resist_m, deep_band = _jiangnan_indigo_shibori_mask(SZ)
    indigo_mid = np.array([0.16, 0.25, 0.35], dtype=np.float32)[None, None, :]
    indigo_deep = np.array([0.10, 0.16, 0.24], dtype=np.float32)[None, None, :]
    resist_col = np.array([0.62, 0.63, 0.59], dtype=np.float32)[None, None, :]

    base_ind = indigo_mid * (1.0 - deep_band[:, :, None] * 0.65) + indigo_deep * (deep_band[:, :, None] * 0.65)
    alb = base_ind * weave_shade[:, :, None]
    alb = alb * (1.0 - resist_m[:, :, None] * 0.78) + (resist_col * (0.80 + 0.28 * wb_lum[:, :, None])) * (resist_m[:, :, None] * 0.78)
    alb = np.clip(alb * (0.85 + 0.18 * ao_wb[:, :, None]), 0.0, 0.76)

    h_ind = np.clip(h_wb * 0.84 + resist_m * 0.16, 0.0, 1.0)
    pat_n = height_to_normal_scharr(resist_m * 0.20, strength=2.0, weights=((0.0, 0.5), (2.5, 0.5)))
    nrm = blend_normals(scale_normal(ph_wb.normal, 1.22), pat_n, 0.22)
    rgh = calibrate_dynamic_roughness(
        ph_wb.rough, h_ind, ao_wb, alb,
        face_min=0.72, face_max=0.90, crev_min=0.86, crev_max=0.96, gamma=1.0, crev_boost=0.55,
    )
    results.append(save_triplet(
        "interior_carpet_indigo", alb, nrm, rgh, h_ind, ao_wb, 255,
        ["wool_boucle"],
        "Jiangnan natural plant-indigo woven wool carpet with resist-dyed diamond & plum-blossom damask motif",
    ))

    # =========================================================================
    # 18. vfx_scorch_ground (NEW, A=200)
    #     burned_ground_01 -> charred cracked earth + G channel = Crisp Crack High-Temp Ember Mask!
    # =========================================================================
    ph_bg = get_ph("burned_ground_01")
    h_bg, ao_bg = synthesize_height_and_ao(ph_bg, ao_min=0.20, cavity_weight=0.38, fft_low_cut=3.2)
    # Isolate SHARP LOCAL FISSURE CRACKS (not broad macro hills!) using multi-scale valley detectors
    disp_raw = ph_bg.disp if ph_bg.disp is not None else h_bg
    ao_raw = ph_bg.ao
    lum_raw = _luma(ph_bg.albedo)

    v_disp_fine = np.clip(gaussian_blur_periodic(disp_raw, 8.0) - disp_raw, 0.0, 1.0)
    v_disp_mid = np.clip(gaussian_blur_periodic(disp_raw, 22.0) - disp_raw, 0.0, 1.0)
    v_ao_fine = np.clip(gaussian_blur_periodic(ao_raw, 10.0) - ao_raw, 0.0, 1.0)
    v_ao_mid = np.clip(gaussian_blur_periodic(ao_raw, 26.0) - ao_raw, 0.0, 1.0)
    v_lum = np.clip(gaussian_blur_periodic(lum_raw, 12.0) - lum_raw, 0.0, 1.0)

    # Combine normalized local crack valleys into a crisp interconnected glowing fissure network
    crack_net = (
        0.34 * percentile_norm(v_disp_fine, 15.0, 99.0, min_span=0.005)
        + 0.22 * percentile_norm(v_disp_mid, 15.0, 99.0, min_span=0.005)
        + 0.24 * percentile_norm(v_ao_fine, 15.0, 99.0, min_span=0.005)
        + 0.12 * percentile_norm(v_ao_mid, 15.0, 99.0, min_span=0.005)
        + 0.08 * percentile_norm(v_lum, 20.0, 99.0, min_span=0.005)
    )
    # Modulate ember heat gently with strictly periodic smolder noise so fire sea breathes organically
    smolder = fbm_periodic(SZ, [(4, 0.55), (10, 0.30), (24, 0.15)], 1801)
    ember_core = np.clip((crack_net - 0.24) / 0.52, 0.0, 1.0) ** 1.05
    ember_mask = np.clip(ember_core * (0.82 + 0.58 * smolder), 0.0, 1.0)
    # Crisp 3-4px thermal rim along fissure edges so ember veins survive isometric mipmapping cleanly
    ember_bleed = gaussian_blur_periodic(ember_mask, 3.2) * 0.55
    ember_g = np.clip(np.maximum(ember_mask, ember_bleed * np.clip((crack_net - 0.16) * 3.2, 0.0, 1.0)), 0.0, 1.0)

    # Albedo: authentic charred charcoal cracked earth + ash-dusted clinker rims + smoldering crack line tint
    char_alb = grade_jiangnan_albedo(
        ph_bg.albedo, ao_bg, target_luma=0.14, sat_scale=0.26, contrast=1.30,
        tint_rgb=(0.94, 0.92, 0.90), deorange=0.36, crevice_ao_bake=0.30, highlight_cap=0.38,
    )
    smolder_tint = np.array([0.52, 0.14, 0.03], dtype=np.float32)[None, None, :]
    alb = np.clip(char_alb * (1.0 - ember_mask[:, :, None] * 0.55) + smolder_tint * (ember_mask[:, :, None] * 0.72), 0.0, 0.65)

    nrm = scale_normal(ph_bg.normal, 1.32)
    rgh = calibrate_dynamic_roughness(
        ph_bg.rough, percentile_norm(disp_raw, 5.0, 95.0, min_span=0.05), ao_bg, alb,
        face_min=0.72, face_max=0.92, crev_min=0.82, crev_max=0.96, gamma=1.0, crev_boost=0.40,
    )
    # Molten / vitrified fissure floor slightly smoother than porous matte charcoal ash
    rgh = np.clip(rgh * (1.0 - ember_mask * 0.48) + 0.40 * (ember_mask * 0.48), 0.40, 0.96)
    results.append(save_triplet(
        "vfx_scorch_ground", alb, nrm, rgh, ember_g, ao_bg, 200,
        ["burned_ground_01"],
        "Scorched charred cracked ground for fire-sea combat VFX (rough.G encodes crisp local-fissure high-temp ember mask)",
        g_channel_role="ember_mask",
    ))

    # =========================================================================
    # Write Manifest & CC0 Sources Attribution
    # =========================================================================
    generated_at = datetime.now(timezone.utc).isoformat()
    unique_ph = sorted({pid for item in results for pid in item["polyhaven_ids"]})
    manifest = {
        "schema_version": "qingxi_pbr_1k_polyhaven_v2",
        "generated_at": generated_at,
        "resolution": SZ,
        "count": len(results),
        "r33_alias_count": sum(1 for r in results if r["r33_alias"]),
        "unique_polyhaven_count": len(unique_ph),
        "unique_polyhaven_ids": unique_ph,
        "all_1024x1024": all(r["size"] == SZ for r in results),
        "max_seam_ratio": round(max(max(r["seam_ratio_h"], r["seam_ratio_v"]) for r in results), 3),
        "mean_seam_ratio": round(
            sum(max(r["seam_ratio_h"], r["seam_ratio_v"]) for r in results) / max(len(results), 1), 3
        ),
        "textures": results,
    }
    rep = OUT_DIR / "qingxi_pbr_manifest.json"
    rep.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    cc0_path = write_cc0_sources_md(results, generated_at)

    print(f"[QINGXI_PBR_OK] Baked {len(results)} seamless 1024x1024 Poly Haven CC0 PBR triplets -> {OUT_DIR}")
    print(f"  Unique Poly Haven CC0 assets: {len(unique_ph)} | Attribution: {cc0_path}")
    print(f"  {'Material':26s} | {'Luma':>5s} | {'Rough (P10..P90)':>16s} | {'AO':>4s} | {'wrapH/V':>11s} | {'srH/V':>11s} | {'Alias'}")
    print("  " + "-" * 102)
    for r in results:
        print(
            f"  {r['name']:26s} | {r['mean_luma']:5.3f} | "
            f"{r['rough_p10']:4.2f}..{r['rough_p90']:4.2f} ({r['rough_min']:.2f}-{r['rough_max']:.2f}) | "
            f"{r['ao_mean']:4.2f} | {r['wrap_h']:5.2f}/{r['wrap_v']:5.2f} | "
            f"{r['seam_ratio_h']:5.2f}/{r['seam_ratio_v']:5.2f} | {r['r33_alias'] or '-'}"
        )
    return results


if __name__ == "__main__":
    bake_all()

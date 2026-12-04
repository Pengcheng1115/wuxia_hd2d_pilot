"""Generate redesigned 256x256 true-pixel HD-2D ground base textures (Option A & Option B)
into godot_project/assets/textures/stage2_preview_a & stage2_preview_b
WITHOUT touching legacy 1024px textures in qingxi_pbr/.

V2 Calibration (post cold-start visual critique):
- Calibrated dark, damp Jiangnan bluestone base albedo (~0.62-0.70x of V1 -> target luma 0.25-0.34, matching arch bridge masonry)
- Base stone textures carry rich 256px hand-chiseled pixel stone grain & subtle micro-fractures WITHOUT harsh black grid lines
  that would fight the shader's world-space zoned masonry (3.4:1 strip road / square or diagonal plaza / beveled curb / Voronoi gravel)!
- Gravel/earth texture carries crisp periodic Voronoi packed gravel & dry damp earth (ZERO green blotches).
- Exact _rough.png RGBA channel contract preserved (A=200 stone, A=128 gravel/earth, A=255 general).
"""
import os
import numpy as np
from PIL import Image

ROOT = r"E:\Antigravity_Projects\wuxia_hd2d_pilot"
SRC_DIR = os.path.join(ROOT, "godot_project", "assets", "textures", "qingxi_pbr")
OUT_A = os.path.join(ROOT, "godot_project", "assets", "textures", "stage2_preview_a")
OUT_B = os.path.join(ROOT, "godot_project", "assets", "textures", "stage2_preview_b")
SZ = 256


def tileable_value_noise(size: int, freq: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    grid = rng.random((freq, freq), dtype=np.float32)
    y = np.linspace(0, freq, size, endpoint=False, dtype=np.float32)
    x = np.linspace(0, freq, size, endpoint=False, dtype=np.float32)
    xx, yy = np.meshgrid(x, y)
    x0 = np.floor(xx).astype(np.int32) % freq
    y0 = np.floor(yy).astype(np.int32) % freq
    x1 = (x0 + 1) % freq
    y1 = (y0 + 1) % freq
    fx = xx - np.floor(xx)
    fy = yy - np.floor(yy)
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    n00 = grid[y0, x0]
    n10 = grid[y0, x1]
    n01 = grid[y1, x0]
    n11 = grid[y1, x1]
    nx0 = n00 * (1.0 - sx) + n10 * sx
    nx1 = n01 * (1.0 - sx) + n11 * sx
    return (nx0 * (1.0 - sy) + nx1 * sy).astype(np.float32)


def tileable_fbm(size: int, base_freq: int, octaves: int, seed: int) -> np.ndarray:
    out = np.zeros((size, size), dtype=np.float32)
    amp = 0.55
    norm = 0.0
    for i in range(octaves):
        out += amp * tileable_value_noise(size, base_freq * (1 << i), seed + i * 97)
        norm += amp
        amp *= 0.5
    return out / max(norm, 1e-6)


def height_to_normal(height: np.ndarray, strength: float = 2.6) -> np.ndarray:
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(height, dtype=np.float32)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    rgb = np.stack([(nx / ln * 0.5 + 0.5) * 255.0, (ny / ln * 0.5 + 0.5) * 255.0, (nz / ln * 0.5 + 0.5) * 255.0], axis=-1)
    return np.clip(rgb, 0, 255).astype(np.uint8)


def quantize_pixel(rgb: np.ndarray, levels: float, dither_amt: float = 0.22, blend: float = 0.78) -> np.ndarray:
    bayer = np.array([[0.0, 0.5], [0.75, 0.25]], dtype=np.float32) - 0.375
    bt = np.tile(bayer, (rgb.shape[0] // 2, rgb.shape[1] // 2))[..., None]
    q = np.round((rgb / 255.0) * levels + bt * dither_amt) / levels * 255.0
    out = blend * q + (1.0 - blend) * rgb
    return np.clip(out, 0, 255).astype(np.uint8)


def pack_rough_rgba(rough: np.ndarray, height: np.ndarray, ao: np.ndarray, alpha_code: int) -> np.ndarray:
    r = np.clip(rough * 255.0, 56.0, 248.0)
    g = np.clip(height * 255.0, 14.0, 248.0)
    b = np.clip(ao * 255.0, 48.0, 250.0)
    a = np.full_like(r, float(alpha_code))
    return np.stack([r, g, b, a], axis=-1).astype(np.uint8)


def build_chiseled_stone_surface(
    base_rgb: tuple,
    grain_contrast: float,
    chisel_strength: float,
    rough_base: float,
    normal_strength: float,
    quant_levels: float,
    quant_blend: float,
    seed: int,
    alpha_code: int = 200,
) -> tuple:
    """Rich 256x256 pixel-craft hand-chiseled Jiangnan stone grain (no conflicting grid seams!).
    World-space shader handles crisp zone-specific joints (3.4:1 strip / square / 45-deg / curb)."""
    yy, xx = np.mgrid[0:SZ, 0:SZ].astype(np.float32)
    low = tileable_fbm(SZ, 8, 3, seed + 7)
    mid = tileable_fbm(SZ, 16, 3, seed + 31)
    fine = tileable_value_noise(SZ, 64, seed + 67)
    # Subtle chisel strokes & pitted granite weathering
    chisel = (np.sin((yy * 0.85 + mid * 9.0) * (2.0 * np.pi / 16.0)) * 0.5 + 0.5)
    pits = np.clip((tileable_value_noise(SZ, 32, seed + 89) - 0.78) / 0.22, 0.0, 1.0)
    veins = 1.0 - np.clip(np.abs(tileable_fbm(SZ, 8, 3, seed + 113) - 0.50) * 16.0, 0.0, 1.0)

    base = np.array(base_rgb, dtype=np.float32)[None, None, :]
    # Subtle warm/cool mineral variation inside stone surface
    mineral = np.stack([
        1.0 + (low - 0.5) * 0.09,
        1.0 + (low - 0.5) * 0.03,
        1.0 - (low - 0.5) * 0.07,
    ], axis=-1)
    val_mod = (
        1.0
        + (mid - 0.5) * grain_contrast
        + (fine - 0.5) * (grain_contrast * 0.45)
        + (chisel - 0.5) * chisel_strength
        - pits * 0.14
        + veins * 0.06
    )[..., None]

    albedo = np.clip(base * mineral * val_mod, 0.0, 255.0)
    albedo_u8 = quantize_pixel(albedo, levels=quant_levels, dither_amt=0.22, blend=quant_blend)

    height = np.clip(0.56 + (mid - 0.5) * 0.28 + (chisel - 0.5) * 0.10 - pits * 0.22 + (fine - 0.5) * 0.08, 0.08, 0.96)
    normal_u8 = height_to_normal(height, strength=normal_strength)
    rough = np.clip(rough_base + (0.5 - mid) * 0.16 + pits * 0.20, 0.34, 0.94)
    ao = np.clip(0.86 + (mid - 0.5) * 0.14 - pits * 0.26, 0.36, 0.98)
    rough_u8 = pack_rough_rgba(rough, height, ao, alpha_code=alpha_code)
    return albedo_u8, normal_u8, rough_u8


def build_curb_or_wall_masonry(
    cols: int,
    rows: int,
    base_rgb: tuple,
    mortar_rgb: tuple,
    var_range: float,
    rough_base: float,
    normal_strength: float,
    quant_levels: float,
    seed: int,
    alpha_code: int = 200,
) -> tuple:
    """Restrained dark carved stone masonry for physical curb boxes & canal embankments."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:SZ, 0:SZ].astype(np.float32)
    cell_h = SZ / float(rows)
    cell_w = SZ / float(cols)
    jx = (tileable_fbm(SZ, 16, 2, seed + 11) - 0.5) * 1.8
    jy = (tileable_fbm(SZ, 16, 2, seed + 23) - 0.5) * 1.8
    row_f = (yy + jy) / cell_h
    row_i = np.floor(row_f).astype(np.int32) % rows
    col_f = (xx + jx + (row_i % 2) * 0.5 * cell_w) / cell_w
    col_i = np.floor(col_f).astype(np.int32) % cols
    lx = (col_f - np.floor(col_f)) * cell_w
    ly = (row_f - np.floor(row_f)) * cell_h
    edge_d = np.minimum(np.minimum(lx, cell_w - lx), np.minimum(ly, cell_h - ly))

    stone_m = np.clip((edge_d - 1.4) / 3.2, 0.0, 1.0)
    mortar_m = 1.0 - np.clip((edge_d - 1.1) / 1.4, 0.0, 1.0)
    sv = rng.uniform(-var_range, var_range, size=(rows, cols)).astype(np.float32)[row_i, col_i]
    grain = tileable_fbm(SZ, 16, 3, seed + 43)

    base = np.array(base_rgb, dtype=np.float32)[None, None, :]
    mortar = np.array(mortar_rgb, dtype=np.float32)[None, None, :]
    col = base * (1.0 + sv + (grain - 0.5) * 0.16)[..., None]
    albedo = col * (1.0 - mortar_m[..., None]) + mortar * mortar_m[..., None]
    albedo_u8 = quantize_pixel(albedo, levels=quant_levels, dither_amt=0.20, blend=0.80)

    height = np.clip(0.18 + stone_m * 0.68 + (grain - 0.5) * 0.10, 0.08, 0.96)
    normal_u8 = height_to_normal(height, strength=normal_strength)
    rough = np.clip(rough_base + mortar_m * 0.25 + (grain - 0.5) * 0.10, 0.38, 0.95)
    ao = np.clip(0.42 + 0.54 * stone_m, 0.30, 0.98)
    rough_u8 = pack_rough_rgba(rough, height, ao, alpha_code=alpha_code)
    return albedo_u8, normal_u8, rough_u8


def build_gravel_pbr(
    pebble_count: int,
    earth_rgb: tuple,
    pebble_rgb_a: tuple,
    pebble_rgb_b: tuple,
    contrast: float,
    quant_levels: float,
    seed: int,
    alpha_code: int = 128,
) -> tuple:
    """True-256px periodic Voronoi packed gravel & damp earth (碎石土路, zero green blotches)."""
    rng = np.random.default_rng(seed)
    pts_x = rng.uniform(0.0, SZ, size=pebble_count).astype(np.float32)
    pts_y = rng.uniform(0.0, SZ, size=pebble_count).astype(np.float32)
    pts_r = rng.uniform(0.72, 1.35, size=pebble_count).astype(np.float32)
    pts_c = rng.uniform(0.0, 1.0, size=pebble_count).astype(np.float32)
    pts_v = rng.uniform(-0.15, 0.15, size=pebble_count).astype(np.float32)

    yy, xx = np.mgrid[0:SZ, 0:SZ].astype(np.float32)
    d1 = np.full((SZ, SZ), 1e9, dtype=np.float32)
    d2 = np.full((SZ, SZ), 1e9, dtype=np.float32)
    best_idx = np.zeros((SZ, SZ), dtype=np.int32)

    for i in range(pebble_count):
        dx = np.abs(xx - pts_x[i])
        dx = np.minimum(dx, SZ - dx)
        dy = np.abs(yy - pts_y[i])
        dy = np.minimum(dy, SZ - dy)
        dist = np.sqrt(dx * dx + dy * dy) / pts_r[i]
        m1 = dist < d1
        d2 = np.where(m1, d1, np.minimum(d2, dist))
        d1 = np.where(m1, dist, d1)
        best_idx = np.where(m1, i, best_idx)

    gap = d2 - d1
    peb_mask = np.clip((gap - 1.1) / 2.0, 0.0, 1.0)
    is_stone = (pts_c[best_idx] > 0.24).astype(np.float32) * peb_mask
    grain = tileable_fbm(SZ, 16, 3, seed + 13)
    fine = tileable_value_noise(SZ, 64, seed + 29)

    earth = np.array(earth_rgb, dtype=np.float32)[None, None, :] * (0.86 + 0.26 * grain[..., None])
    pa = np.array(pebble_rgb_a, dtype=np.float32)[None, None, :]
    pb = np.array(pebble_rgb_b, dtype=np.float32)[None, None, :]
    t_col = pts_c[best_idx][..., None]
    peb_col = (pa * (1.0 - t_col) + pb * t_col) * (1.0 + pts_v[best_idx][..., None] * contrast + (fine[..., None] - 0.5) * 0.10)
    dome = np.clip(1.0 - d1 / 12.0, 0.72, 1.08)[..., None]
    peb_col *= dome

    albedo = earth * (1.0 - is_stone[..., None]) + peb_col * is_stone[..., None]
    albedo_u8 = quantize_pixel(albedo, levels=quant_levels, dither_amt=0.22, blend=0.80)

    height = np.clip(0.20 + is_stone * (0.58 * np.clip(1.0 - d1 / 14.0, 0.2, 1.0)) + (grain - 0.5) * 0.08, 0.05, 0.95)
    normal_u8 = height_to_normal(height, strength=3.2 * contrast)
    rough = np.clip(0.88 - is_stone * 0.18 + (grain - 0.5) * 0.08, 0.58, 0.96)
    ao = np.clip(0.45 + 0.50 * is_stone, 0.28, 0.96)
    rough_u8 = pack_rough_rgba(rough, height, ao, alpha_code=alpha_code)
    return albedo_u8, normal_u8, rough_u8


def downsample_legacy_256(key: str, tint: tuple, quant_levels: float, nrm_str: float) -> tuple:
    p_alb = os.path.join(SRC_DIR, f"{key}.png")
    p_nrm = os.path.join(SRC_DIR, f"{key}_normal.png")
    p_rgh = os.path.join(SRC_DIR, f"{key}_rough.png")
    alb = np.array(Image.open(p_alb).convert("RGB"), dtype=np.float32)
    nrm = np.array(Image.open(p_nrm).convert("RGB"), dtype=np.float32)
    rgh = np.array(Image.open(p_rgh), dtype=np.float32)

    def box256(a):
        if a.shape[0] == 1024 and a.shape[1] == 1024:
            if a.ndim == 2:
                return a.reshape(256, 4, 256, 4).mean(axis=(1, 3))
            return a.reshape(256, 4, 256, 4, a.shape[2]).mean(axis=(1, 3))
        im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((256, 256), Image.Resampling.BOX)
        return np.array(im, dtype=np.float32)

    a256 = box256(alb) * np.array(tint, dtype=np.float32)[None, None, :]
    a_u8 = quantize_pixel(a256, levels=quant_levels, dither_amt=0.20, blend=0.76)

    n256 = box256(nrm)
    nx = ((n256[..., 0] / 255.0) * 2.0 - 1.0) * nrm_str
    ny = ((n256[..., 1] / 255.0) * 2.0 - 1.0) * nrm_str
    nz = np.maximum(0.08, (n256[..., 2] / 255.0) * 2.0 - 1.0)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    n_u8 = np.clip(np.stack([(nx / ln * 0.5 + 0.5) * 255.0, (ny / ln * 0.5 + 0.5) * 255.0, (nz / ln * 0.5 + 0.5) * 255.0], axis=-1), 0, 255).astype(np.uint8)

    if rgh.ndim == 3 and rgh.shape[2] == 4:
        a_code = int(np.median(rgh[..., 3]))
        rgb_r = box256(rgh[..., :3])
        r_u8 = np.clip(np.concatenate([rgb_r, np.full((256, 256, 1), a_code, dtype=np.float32)], axis=-1), 0, 255).astype(np.uint8)
    else:
        r_u8 = np.clip(box256(rgh), 0, 255).astype(np.uint8)
    return a_u8, n_u8, r_u8


def save_pack(out_dir: str, key: str, alb: np.ndarray, nrm: np.ndarray, rgh: np.ndarray) -> None:
    os.makedirs(out_dir, exist_ok=True)
    Image.fromarray(alb).save(os.path.join(out_dir, f"{key}.png"))
    Image.fromarray(nrm).save(os.path.join(out_dir, f"{key}_normal.png"))
    Image.fromarray(rgh).save(os.path.join(out_dir, f"{key}_rough.png"))


def check_wrap_diff(arr: np.ndarray) -> float:
    dh = np.abs(arr[0].astype(np.float32) - arr[-1].astype(np.float32)).mean()
    dv = np.abs(arr[:, 0].astype(np.float32) - arr[:, -1].astype(np.float32)).mean()
    return float(max(dh, dv))


def main():
    os.makedirs(OUT_A, exist_ok=True)
    os.makedirs(OUT_B, exist_ok=True)

    # ── OPTION A: 宋韵素青 (Restrained, dark-damp Song Ink-Slate — cool cohesive dark slate, subtle joints, calm readability) ──
    pack_a = {
        "jiangnan_bluestone": build_chiseled_stone_surface(
            base_rgb=(98, 106, 110), grain_contrast=0.18, chisel_strength=0.06,
            rough_base=0.72, normal_strength=2.4, quant_levels=22.0, quant_blend=0.74, seed=101, alpha_code=200,
        ),
        "jiangnan_alley_cobble": build_chiseled_stone_surface(
            base_rgb=(84, 92, 97), grain_contrast=0.20, chisel_strength=0.08,
            rough_base=0.70, normal_strength=2.6, quant_levels=22.0, quant_blend=0.76, seed=202, alpha_code=200,
        ),
        # Physical curb boxes: dark weathered slate (NEVER white road paint!)
        "jiangnan_plinth_curb": build_curb_or_wall_masonry(
            cols=2, rows=2, base_rgb=(92, 98, 100), mortar_rgb=(58, 63, 66),
            var_range=0.07, rough_base=0.72, normal_strength=2.8, quant_levels=20.0, seed=303, alpha_code=200,
        ),
        "jiangnan_embankment_stone": build_curb_or_wall_masonry(
            cols=2, rows=4, base_rgb=(76, 84, 86), mortar_rgb=(46, 52, 55),
            var_range=0.10, rough_base=0.66, normal_strength=3.0, quant_levels=20.0, seed=404, alpha_code=200,
        ),
        "jiangnan_moss_earth": build_gravel_pbr(
            pebble_count=165, earth_rgb=(74, 74, 68),
            pebble_rgb_a=(86, 92, 93), pebble_rgb_b=(104, 103, 96),
            contrast=0.95, quant_levels=20.0, seed=505, alpha_code=128,
        ),
        "jiangnan_slate_tile": downsample_legacy_256("jiangnan_slate_tile", (0.86, 0.90, 0.94), 20.0, 1.0),
        "jiangnan_riverbed_pebbles": downsample_legacy_256("jiangnan_riverbed_pebbles", (0.84, 0.88, 0.90), 20.0, 1.0),
    }

    # ── OPTION B: 沧州古砌 (Distinct warm-cool regional contrast: cool deep strip road + warm weathered diagonal/blocky plaza + chunky gravel) ──
    pack_b = {
        "jiangnan_bluestone": build_chiseled_stone_surface(
            base_rgb=(104, 100, 92), grain_contrast=0.28, chisel_strength=0.11,
            rough_base=0.76, normal_strength=3.4, quant_levels=14.0, quant_blend=0.86, seed=111, alpha_code=200,
        ),
        "jiangnan_alley_cobble": build_chiseled_stone_surface(
            base_rgb=(78, 86, 92), grain_contrast=0.28, chisel_strength=0.12,
            rough_base=0.72, normal_strength=3.6, quant_levels=14.0, quant_blend=0.88, seed=212, alpha_code=200,
        ),
        # Physical curb boxes: weathered warm-gray granite (still dark & grounded, never chalky!)
        "jiangnan_plinth_curb": build_curb_or_wall_masonry(
            cols=2, rows=2, base_rgb=(102, 98, 90), mortar_rgb=(56, 56, 54),
            var_range=0.11, rough_base=0.76, normal_strength=3.6, quant_levels=14.0, seed=313, alpha_code=200,
        ),
        "jiangnan_embankment_stone": build_curb_or_wall_masonry(
            cols=2, rows=4, base_rgb=(72, 79, 82), mortar_rgb=(42, 46, 49),
            var_range=0.13, rough_base=0.68, normal_strength=3.6, quant_levels=14.0, seed=414, alpha_code=200,
        ),
        "jiangnan_moss_earth": build_gravel_pbr(
            pebble_count=120, earth_rgb=(76, 72, 64),
            pebble_rgb_a=(88, 90, 88), pebble_rgb_b=(116, 109, 96),
            contrast=1.30, quant_levels=14.0, seed=515, alpha_code=128,
        ),
        "jiangnan_slate_tile": downsample_legacy_256("jiangnan_slate_tile", (0.84, 0.87, 0.92), 14.0, 1.15),
        "jiangnan_riverbed_pebbles": downsample_legacy_256("jiangnan_riverbed_pebbles", (0.82, 0.85, 0.87), 14.0, 1.15),
    }

    for key in pack_a:
        save_pack(OUT_A, key, *pack_a[key])
        save_pack(OUT_B, key, *pack_b[key])
        wa = check_wrap_diff(pack_a[key][0])
        wb = check_wrap_diff(pack_b[key][0])
        ra = int(pack_a[key][2][0, 0, 3]) if pack_a[key][2].ndim == 3 and pack_a[key][2].shape[2] == 4 else -1
        print(f"[OK] {key}: A(256, edge_delta={wa:.1f}) B(256, edge_delta={wb:.1f}) alpha_code={ra}")
    print("Done: V2 calibrated dark-damp 256px masonry packs generated.")


if __name__ == "__main__":
    main()

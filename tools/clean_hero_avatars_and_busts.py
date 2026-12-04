#!/usr/bin/env python3
"""Precisely strip enclosed white-paper background pockets from Shen Juan, Su Banxia,
and Lu Qingshuang busts & avatars using verified seed bounding boxes, while strictly
protecting skin, eyes, silver hair, white collars, raised hands, and flowing ribbons.
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PORT_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"


def _make_antique_backdrop(w: int, h: int) -> Image.Image:
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / max(1, w - 1)) * 2.0 - 1.0
    ny = (yy / max(1, h - 1)) * 2.0 - 1.0
    rad = np.clip(np.sqrt(nx * nx * 0.9 + (ny + 0.15) * (ny + 0.15) * 0.9), 0.0, 1.35)
    c_in = np.array([68.0, 58.0, 45.0], dtype=np.float32)
    c_out = np.array([26.0, 22.0, 18.0], dtype=np.float32)
    t = np.clip(rad / 1.25, 0.0, 1.0)[..., None]
    rgb = c_in * (1.0 - t) + c_out * t
    rng = np.random.default_rng(77)
    grain = rng.normal(0.0, 2.0, (h, w, 1)).astype(np.float32)
    rgb = np.clip(rgb + grain, 0, 255).astype(np.uint8)
    return Image.fromarray(rgb, mode="RGB").convert("RGBA")


def _clear_paper_zones(
    im: Image.Image,
    zones: list[tuple[int, int, int, int]],
    protect_boxes: list[tuple[int, int, int, int]],
    is_rgba_bust: bool,
    thresh: int = 205,
    max_sat: int = 34,
) -> tuple[Image.Image, int]:
    """Flood-fill remove paper-colored pixels ONLY inside verified paper-bleed zones,
    strictly respecting protect_boxes so faces, collars, hands, and white ribbons stay 100% intact.
    """
    rgba = im.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)
    al = arr[:, :, 3]
    cmax = np.maximum(np.maximum(r, g), b)
    cmin = np.minimum(np.minimum(r, g), b)
    sat = cmax - cmin

    # Paper candidate: bright & low saturation (covers warm cream paper RGB ~220..255 + AA fringe ~195..220)
    is_paper = (al > 10) & (cmin >= thresh) & (sat <= max_sat)
    # Exclude protected areas (face, ear, collar, hand, white ribbon)
    prot = np.zeros((h, w), dtype=bool)
    for x0, y0, x1, y1 in protect_boxes:
        prot[max(0, y0) : min(h, y1 + 1), max(0, x0) : min(w, x1 + 1)] = True

    allowed = np.zeros((h, w), dtype=bool)
    for x0, y0, x1, y1 in zones:
        allowed[max(0, y0) : min(h, y1 + 1), max(0, x0) : min(w, x1 + 1)] = True
    allowed &= ~prot

    # Direct paper pixels inside allowed zones
    kill = is_paper & allowed

    # Also absorb 1px light-grey anti-aliased fringe immediately bordering killed paper pixels inside allowed zones
    if kill.any():
        dil = np.zeros_like(kill)
        dil[1:, :] |= kill[:-1, :]
        dil[:-1, :] |= kill[1:, :]
        dil[:, 1:] |= kill[:, :-1]
        dil[:, :-1] |= kill[:, 1:]
        fringe = dil & (~kill) & allowed & (cmin >= thresh - 36) & (sat <= max_sat + 14)
        kill |= fringe

    cleared_px = int(kill.sum())
    if is_rgba_bust:
        arr[kill, 3] = 0
        # Decontaminate 1px halo around newly cleared holes
        if kill.any():
            dil2 = np.zeros_like(kill)
            dil2[1:, :] |= kill[:-1, :]
            dil2[:-1, :] |= kill[1:, :]
            dil2[:, 1:] |= kill[:, :-1]
            dil2[:, :-1] |= kill[:, 1:]
            rim = dil2 & (~kill) & (arr[:, :, 3] > 20)
            # Slightly darken/de-halo bright rim pixels adjacent to removed white paper
            rim_hi = rim & (cmin >= 185) & (sat <= 38)
            arr[rim_hi, 3] = (arr[rim_hi, 3].astype(np.float32) * 0.45).astype(np.uint8)
        return Image.fromarray(arr, mode="RGBA"), cleared_px
    else:
        bg = np.array(_make_antique_backdrop(w, h), dtype=np.uint8)
        # Feather mask slightly for seamless edge blend onto antique backdrop
        m_img = Image.fromarray(np.where(kill, 255, 0).astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(0.65))
        m = np.array(m_img, dtype=np.float32) / 255.0
        m = np.where(kill, np.maximum(m, 0.92), m)
        m = np.where(prot, 0.0, m)[..., None]
        blended = arr[:, :, :3].astype(np.float32) * (1.0 - m) + bg[:, :, :3].astype(np.float32) * m
        out = np.clip(blended, 0, 255).astype(np.uint8)
        return Image.fromarray(out, mode="RGB"), cleared_px


def _glaze_avatar_highlights(im: Image.Image, max_v: float = 224.0) -> Image.Image:
    """Gentle warm ink-parchment highlight shoulder on 160x160 HUD avatars so pale paper-white
    face/collar highlights harmonize naturally inside dark B2 iron frames without glaring #FFFFFF peaks.
    """
    arr = np.array(im.convert("RGB"), dtype=np.float32)
    luma = arr[:, :, 0] * 0.299 + arr[:, :, 1] * 0.587 + arr[:, :, 2] * 0.114
    knee = 192.0
    over = np.maximum(luma - knee, 0.0)
    span = max_v - knee
    new_luma = np.where(luma > knee, knee + span * (1.0 - np.exp(-over / max(span, 1.0))), luma)
    scale = np.where(luma > 1.0, new_luma / np.maximum(luma, 1.0), 1.0)[..., None]
    out = arr * scale
    # Subtle warm parchment tint on compressed highlights
    hi_w = np.clip((luma - 195.0) / 55.0, 0.0, 1.0)[..., None]
    out[:, :, 2] *= (1.0 - 0.05 * hi_w[:, :, 0])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGB")


def main() -> None:
    specs = {
        "subanxia": {
            "avatar_zones": [
                (55, 22, 70, 44),     # Left hair bun loop
                (121, 33, 132, 50),   # Right hair bun loop
                (28, 43, 60, 75),     # Under left hairpin bar & bells
                (43, 70, 56, 92),     # Lower-left hair loop
                (18, 84, 71, 140),    # Behind left ear / tassel / basket herbs
                (130, 66, 141, 92),   # Right behind-ear tassel slit
                (108, 128, 138, 159), # Any small gap between right neck/collar & tassel
            ],
            "avatar_protect": [
                (61, 70, 125, 134),   # Face, neck, left ear (starts x=61)
                (66, 118, 102, 159),  # White inner collar
                (138, 128, 159, 159), # Raised hand/fingers
            ],
            "bust_zones": [
                (194, 82, 218, 122),
                (321, 100, 340, 132),
                (130, 124, 198, 184),
                (168, 174, 194, 216),
                (122, 176, 222, 306),
                (340, 174, 360, 254),
            ],
            "bust_protect": [
                (201, 172, 329, 300), # Face, neck & left ear
                (212, 266, 282, 368), # White inner collar
                (290, 445, 322, 520), # Sleeve white trim
                (348, 250, 424, 486), # Hand/wrist/white inner sleeve
            ],
        },
        "luqingshuang": {
            "avatar_zones": [
                (31, 43, 49, 75),     # Upper-left ponytail outer arc above sword hilt
                (32, 78, 42, 100),    # Narrow continuation gap
                (28, 107, 40, 130),   # Below sword guard between scabbard & ponytail
                (46, 56, 65, 106),    # Narrow gap left of white ribbon if paper
            ],
            "avatar_protect": [
                (65, 62, 134, 159),   # Face, neck, white collar, white falling ribbon (x>=65!)
                (88, 30, 102, 43),    # Hair crown jade ornament
                (126, 128, 159, 159), # Flowing blue-white ribbon bottom-right
            ],
            "bust_zones": [
                (110, 102, 144, 170),
                (112, 176, 128, 224),
                (102, 234, 123, 278),
            ],
            "bust_protect": [
                (174, 114, 214, 268), # Upper white ribbon
                (225, 158, 307, 273), # Face & neck
                (212, 271, 348, 504), # White collar/robe/sash
                (185, 250, 385, 336), # Flowing ribbons
            ],
        },
        "shenjuan": {
            "avatar_zones": [
                (24, 66, 33, 81),     # Upper-left bangs gap
                (33, 96, 42, 115),    # Lower-left bangs gap
                (101, 64, 109, 84),   # Right hair bun gap
                (91, 104, 99, 113),   # Behind right ear dot
            ],
            "avatar_protect": [
                (43, 56, 85, 140),    # Face, left cheek, silver bangs, neck
            ],
            "bust_zones": [
                (132, 154, 144, 183),
                (148, 214, 163, 251),
                (164, 227, 173, 250),
                (282, 152, 298, 189),
                (263, 231, 277, 247),
                (297, 240, 308, 259),
            ],
            "bust_protect": [
                (173, 155, 252, 299), # Face & neck
                (196, 136, 240, 185), # Silver bangs
            ],
        },
    }

    for cid, cfg in specs.items():
        # 1. Clean bust RGBA
        bp = PORT_DIR / f"{cid}_bust.png"
        im_b = Image.open(bp)
        clean_b, nb = _clear_paper_zones(im_b, cfg["bust_zones"], cfg["bust_protect"], is_rgba_bust=True, thresh=196, max_sat=36)
        clean_b.save(bp)

        # 2. Clean avatar RGB + gentle antique highlight glaze
        ap = PORT_DIR / f"{cid}_avatar.png"
        im_a = Image.open(ap)
        clean_a, na = _clear_paper_zones(im_a, cfg["avatar_zones"], cfg["avatar_protect"], is_rgba_bust=False, thresh=192, max_sat=38)
        clean_a = _glaze_avatar_highlights(clean_a, max_v=220.0)
        clean_a.save(ap)

        arr = np.array(clean_a)
        nw235 = ((arr[:, :, 0] > 235) & (arr[:, :, 1] > 235) & (arr[:, :, 2] > 235)).mean() * 100.0
        nw225 = ((arr[:, :, 0] > 225) & (arr[:, :, 1] > 225) & (arr[:, :, 2] > 225)).mean() * 100.0
        print(f"[CLEANED] {cid:14s} bust_cleared={nb:5d}px  avatar_cleared={na:4d}px  avatar_>225={nw225:.2f}%  >235={nw235:.2f}%")


if __name__ == "__main__":
    main()

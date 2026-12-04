#!/usr/bin/env python3
"""Blender 5.2.1 High-Craft Jiangnan Exterior & 4-Interior Architecture/Furniture Kit Builder.

Replaces rough placeholder props & supplies rich, cleanly UV'd 3D Chinese assets for 《青溪寒刃》:
Exterior Craft Kit (`godot_project/assets/models/props/`):
  1. `wuxia_corpse_clue_v2.glb`   — Grounded rain-soaked courier on woven reed mat, tilted woven bamboo hat,
                                    folded dark indigo robe, bronze Shen plaque, fallen wooden river lantern.
  2. `wuxia_market_stall_v2.glb`  — Dark chestnut timber street stall, curved slate-indigo valance awning,
                                    stoneware jars, woven bamboo baskets, tea canisters, hanging gourd.
  3. `wuxia_wine_banner_v2.glb`   — Weathered antique linen tavern pennant with muted calligraphy on bamboo pole.
  4. `wuxia_courtyard_wall.glb`   — Authentic Jiangnan 粉墙黛瓦 whitewashed stucco garden wall + tile coping + bluestone plinth.
  5. `wuxia_moon_gate.glb`        — Jiangnan garden wall segment with carved circular moon gate / lattice opening.
  6. `wuxia_stone_well.glb`       — Octagonal carved bluestone village well + timber windlass roof + bucket.
  7. `wuxia_wuguan_rack.glb`      — Traditional martial hall weapon rack (swords/spears/halberd) + wooden sparring dummy.
  8. `wuxia_herb_rack.glb`        — Bamboo drying rack with bundled medicinal herbs & clay medicine pots.
  9. `wuxia_wharf_pier.glb`       — Weathered timber river pier stairs, planked deck, mooring posts & fishing basket.

Interior Craft Kit (`godot_project/assets/models/interiors/`):
  10. `int_tavern_counter.glb`    — Carved L-shaped rosewood inn bar counter + wine jar shelf + abacus + ledger + candle.
  11. `int_banquet_table.glb`     — Polished dark-wood Baxian dining table + 4 stools + stoneware wine pot & cups.
  12. `int_ink_screen.glb`        — 4-panel carved rosewood folding mountain-ink room divider screen (水墨屏风).
  13. `int_canopy_bed.glb`        — Traditional Chinese carved canopy bed (架子床) with muted silk drapes & pillows.
  14. `int_scholar_desk.glb`      — Rosewood desk with salt-permit scroll, inkstone, brush rack, brass lamp & chair.
  15. `int_kitchen_hearth.glb`    — Jiangnan brick-and-plaster hearth stove with iron wok, heated wine kettle & firewood.
  16. `int_herb_cabinet.glb`      — Tall traditional Chinese 100-drawer apothecary cabinet (百子药柜) w/ brass pulls.
  17. `int_cellar_vat.glb`        — Massive stoneware wine vat + stamped Huizhou salt sacks + iron-bound clue chest.
  18. `int_palace_lantern.glb`    — Carved rosewood & glowing warm-silk Chinese lantern.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector

ROOT = Path(__file__).resolve().parent.parent
PROP_OUT = ROOT / "godot_project" / "assets" / "models" / "props"
INT_OUT = ROOT / "godot_project" / "assets" / "models" / "interiors"
PBR_DIR = ROOT / "godot_project" / "assets" / "textures" / "qingxi_pbr"
PROP_TEX = ROOT / "godot_project" / "assets" / "textures" / "props"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_extra_textures() -> dict[str, Path]:
    PROP_TEX.mkdir(parents=True, exist_ok=True)
    sz = 256
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / float(sz)

    def n2(fx: float, fy: float, s: float) -> np.ndarray:
        a = np.zeros((sz, sz), dtype=np.float32)
        for k, amp in ((1.0, 0.50), (2.0, 0.30), (4.0, 0.14), (8.0, 0.06)):
            a += amp * (0.5 + 0.5 * np.sin(xx * 6.283 * fx * k + s * k + 0.55 * np.sin(yy * 6.283 * fy * k + s)))
        return np.clip(a, 0.0, 1.0)

    # Bake muted antique wine banner & mountain-ink screen & brass/silk/plaster textures
    specs = {
        "wood_rosewood": (n2(2.0, 12.0, 1.1), [46, 26, 20], [88, 52, 36]),
        "wood_aged_oak": (n2(2.0, 10.0, 2.3), [68, 48, 32], [116, 86, 58]),
        "silk_cream": (n2(5.0, 5.0, 3.1), [182, 170, 144], [218, 206, 180]),
        "silk_amber_glow": (n2(4.0, 4.0, 4.2), [218, 162, 82], [250, 212, 134]),
        "cloth_slate_indigo": (n2(5.0, 5.0, 5.3), [34, 46, 58], [64, 82, 96]),
        "cloth_muted_crimson": (n2(5.0, 5.0, 6.4), [92, 32, 28], [136, 52, 42]),
        "iron_dark": (n2(6.0, 6.0, 7.5), [38, 42, 46], [78, 84, 90]),
        "brass_antique": (n2(5.0, 5.0, 8.6), [132, 102, 46], [198, 162, 82]),
        "ceramic_celadon": (n2(4.0, 4.0, 9.7), [104, 128, 118], [156, 180, 168]),
        "herb_dried": (n2(10.0, 10.0, 10.8), [52, 66, 38], [98, 112, 64]),
        "salt_sack": (n2(12.0, 12.0, 11.9), [128, 118, 98], [176, 166, 142]),
        "bamboo_aged": (n2(4.0, 2.0, 12.1), [86, 84, 52], [142, 132, 84]),
        "wet_cloak_dark": (n2(5.0, 7.0, 13.2), [30, 36, 42], [58, 66, 74]),
        "wet_blood_subtle": (n2(4.0, 4.0, 14.3), [48, 16, 16], [82, 24, 22]),
    }
    paths: dict[str, Path] = {}
    for k, (fac, c0, c1) in specs.items():
        d = np.array(c0, dtype=np.float32) / 255.0
        l = np.array(c1, dtype=np.float32) / 255.0
        rgb = np.clip(d[None, None, :] + (l - d)[None, None, :] * fac[..., None], 0.0, 1.0)
        rgba = np.concatenate([rgb, np.ones((sz, sz, 1), dtype=np.float32)], axis=-1).astype(np.float32)
        p = PROP_TEX / f"{k}.png"
        bimg = bpy.data.images.new(name=f"tmp_{k}", width=sz, height=sz, alpha=False)
        bimg.pixels.foreach_set(rgba.ravel())
        bimg.filepath_raw = str(p.resolve())
        bimg.file_format = "PNG"
        bimg.save()
        bpy.data.images.remove(bimg)
        paths[k] = p

    # Reference existing & newly baked high-contrast polish textures!
    for key, src in (
        ("stucco", PBR_DIR / "jiangnan_stucco_wall.png"),
        ("slate_tile", PBR_DIR / "jiangnan_slate_tile.png"),
        ("bluestone", PBR_DIR / "jiangnan_embankment_stone.png"),
        ("curb", PBR_DIR / "jiangnan_plinth_curb.png"),
        ("clay_jar", PROP_TEX / "clay_jar.png"),
        ("straw", PROP_TEX / "straw_burlap.png"),
        ("banner_cal", PROP_TEX / "banner_wine_cal.png"),
        ("wood_crate", PROP_TEX / "wood_crate_planks.png"),
        ("ink_screen_art", PROP_TEX / "ink_screen_art.png"),
        ("herb_drawers", PROP_TEX / "herb_cabinet_drawers.png"),
        ("hearth_soot", PROP_TEX / "hearth_soot_plaster.png"),
    ):
        if src.exists():
            paths[key] = src
    return paths


def make_mat(name: str, tex_path: Path, rough: float = 0.82, metallic: float = 0.0, emission: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(str(tex_path.resolve()), check_existing=True)
    img.pack()
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if emission > 0.0:
        if "Emission Color" in bsdf.inputs:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def box_uv(bm: bmesh.types.BMesh, uv_layer, scale: float = 0.75) -> None:
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            co = lp.vert.co * scale
            if az >= ax and az >= ay:
                lp[uv_layer].uv = (co.x, co.y)
            elif ax >= ay:
                lp[uv_layer].uv = (co.y, co.z)
            else:
                lp[uv_layer].uv = (co.x, co.z)


def add_box(bm: bmesh.types.BMesh, center: Vector, size: Vector, mat_idx: int, rot_deg: Vector = Vector((0, 0, 0))) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    rot_m = Euler((math.radians(rot_deg.x), math.radians(rot_deg.y), math.radians(rot_deg.z)), "XYZ").to_matrix()
    vmap = {v: bm.verts.new(rot_m @ Vector((v.co.x * size.x, v.co.y * size.y, v.co.z * size.z)) + center) for v in tmp.verts}
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    tmp.free()


def add_cyl(bm: bmesh.types.BMesh, center: Vector, r_bot: float, r_top: float, height: float, segs: int, mat_idx: int, rot_deg: Vector = Vector((0, 0, 0)), smooth: bool = True) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=height)
    rot_m = Euler((math.radians(rot_deg.x), math.radians(rot_deg.y), math.radians(rot_deg.z)), "XYZ").to_matrix()
    vmap = {v: bm.verts.new(rot_m @ v.co + center) for v in tmp.verts}
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    tmp.free()


def add_lathe(bm: bmesh.types.BMesh, prof: list[tuple[float, float]], segs: int, center: Vector, mat_idx: int, smooth: bool = True) -> None:
    rings = []
    for r, z in prof:
        rings.append([bm.verts.new(center + Vector((math.cos(2 * math.pi * s / segs) * r, math.sin(2 * math.pi * s / segs) * r, z))) for s in range(segs)])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            f.smooth = smooth
    if len(rings[-1]) >= 3:
        f = bm.faces.new(rings[-1]); f.material_index = mat_idx
    if len(rings[0]) >= 3:
        f = bm.faces.new(list(reversed(rings[0]))); f.material_index = mat_idx


def export_glb(bm: bmesh.types.BMesh, mats: list, out_dir: Path, name: str, uv_scale: float = 0.75, custom_uv=None) -> dict:
    uv_layer = bm.loops.layers.uv.new("UVMap")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    box_uv(bm, uv_layer, scale=uv_scale)
    if custom_uv:
        custom_uv(bm, uv_layer)
    mesh = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    bpy.context.view_layer.update()
    corners = [obj.matrix_world @ Vector(b) for b in obj.bound_box]
    obj.location.z -= min(c.z for c in corners)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out_dir.mkdir(parents=True, exist_ok=True)
    glb = out_dir / f"{name}.glb"
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_apply=True, export_materials="EXPORT", export_normals=True, export_texcoords=True)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons if len(p.vertices) >= 3)
    return {"name": name, "tris": tris, "path": str(glb)}


# --- EXTERIOR CRAFT ASSETS ---

def build_corpse_clue_v2(tex: dict[str, Path]) -> dict:
    """Atmospheric grounded Jianghu courier corpse wrapped in rain-soaked dark cloak on woven mat + tilted bamboo hat + bronze Shen plaque + fallen lantern."""
    clear_scene()
    bm = bmesh.new()
    # Woven damp reed mat (irregular rolled edges, NOT bright yellow block!)
    add_box(bm, Vector((0, 0, 0.018)), Vector((1.78, 0.94, 0.032)), 0, Vector((0, 0, 4)))
    add_cyl(bm, Vector((-0.88, 0, 0.042)), 0.042, 0.042, 0.92, 10, 0, Vector((90, 0, 4)))
    # Subtle dark damp seep stain tucked close to torso
    add_cyl(bm, Vector((0.18, 0.14, 0.008)), 0.34, 0.34, 0.012, 14, 4)
    # Sculpted draped cloak-covered recumbent body (layered soft curved shroud, natural silhouette)
    # Torso & shoulders wrapped in soaked dark indigo cloak
    add_cyl(bm, Vector((-0.08, 0.0, 0.15)), 0.24, 0.20, 0.72, 12, 1, Vector((0, 88, 6)))
    add_cyl(bm, Vector((0.36, -0.05, 0.12)), 0.18, 0.13, 0.56, 12, 1, Vector((0, 92, -10)))
    add_cyl(bm, Vector((0.38, 0.12, 0.11)), 0.15, 0.11, 0.52, 12, 1, Vector((0, 90, 14)))
    # Boots peeking from wet robe hem
    add_box(bm, Vector((0.68, -0.09, 0.08)), Vector((0.20, 0.10, 0.13)), 3, Vector((0, 18, -14)))
    add_box(bm, Vector((0.66, 0.16, 0.075)), Vector((0.19, 0.10, 0.12)), 3, Vector((0, 10, 20)))
    # Bent arm clutching bronze Shen escort plaque
    add_cyl(bm, Vector((-0.24, 0.24, 0.09)), 0.085, 0.065, 0.42, 10, 1, Vector((58, 72, 24)))
    add_box(bm, Vector((-0.14, 0.42, 0.055)), Vector((0.13, 0.18, 0.024)), 2, Vector((0, 0, -24)))
    # Wide tilted woven bamboo rain hat resting partly over head/shoulder (classic gritty wuxia visual storytelling!)
    hat_prof = [(0.34, 0.0), (0.28, 0.045), (0.16, 0.115), (0.04, 0.175), (0.01, 0.19)]
    add_lathe(bm, hat_prof, 18, Vector((-0.52, -0.02, 0.12)), 5, smooth=True)
    # Fallen wooden river lantern beside mat
    add_box(bm, Vector((-0.68, 0.44, 0.10)), Vector((0.18, 0.18, 0.24)), 3, Vector((78, 12, 26)))
    add_box(bm, Vector((-0.68, 0.44, 0.10)), Vector((0.14, 0.14, 0.18)), 6, Vector((78, 12, 26)))

    mats = [
        make_mat("ReedMat", tex["bamboo_aged"], 0.92),
        make_mat("WetCloak", tex["wet_cloak_dark"], 0.68),
        make_mat("ShenPlaqueBronze", tex["brass_antique"], 0.35, 0.72),
        make_mat("DarkLeatherWood", tex["wood_rosewood"], 0.78),
        make_mat("SubtleDarkStain", tex["wet_blood_subtle"], 0.42),
        make_mat("BambooHat", tex["straw"], 0.88),
        make_mat("LanternPaper", tex["silk_cream"], 0.72, 0.0, 0.35),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_corpse_clue")


def build_courtyard_wall(tex: dict[str, Path], with_gate: bool = False) -> dict:
    """Authentic Jiangnan 粉墙黛瓦 whitewashed garden wall (length 4.8m, height 2.55m)."""
    clear_scene()
    bm = bmesh.new()
    # Weathered dark bluestone base plinth
    if not with_gate:
        add_box(bm, Vector((0, 0, 0.24)), Vector((4.80, 0.48, 0.48)), 0)
        add_box(bm, Vector((0, 0, 1.32)), Vector((4.76, 0.38, 1.72)), 1)
        # End piers
        for px in (-2.34, 2.34):
            add_box(bm, Vector((px, 0, 1.24)), Vector((0.36, 0.50, 2.48)), 0)
        # Pierced Jiangnan lattice flower window centered in wall
        add_box(bm, Vector((0, 0, 1.48)), Vector((0.92, 0.44, 0.76)), 3)
        add_box(bm, Vector((0, 0, 1.48)), Vector((0.76, 0.46, 0.60)), 2)
    else:
        # Left & right wall wings around 1.85m arched moon-gate passage
        for sx in (-1.68, 1.68):
            add_box(bm, Vector((sx, 0, 0.24)), Vector((1.44, 0.48, 0.48)), 0)
            add_box(bm, Vector((sx, 0, 1.32)), Vector((1.42, 0.38, 1.72)), 1)
        # Upper lintel wall over gate
        add_box(bm, Vector((0, 0, 2.02)), Vector((2.10, 0.40, 0.46)), 1)
        # Carved dark wood gate frame posts & lintel
        for px in (-0.96, 0.96):
            add_box(bm, Vector((px, 0, 1.04)), Vector((0.18, 0.46, 2.08)), 3)
        add_box(bm, Vector((0, 0, 1.98)), Vector((2.12, 0.48, 0.18)), 3)
        # Threshold stone step
        add_box(bm, Vector((0, 0, 0.06)), Vector((1.96, 0.62, 0.12)), 0)

    # Sloped dark charcoal clay-tile roof coping (黛瓦压顶)
    add_box(bm, Vector((0, -0.22, 2.26)), Vector((5.10, 0.52, 0.10)), 2, Vector((-22, 0, 0)))
    add_box(bm, Vector((0, 0.22, 2.26)), Vector((5.10, 0.52, 0.10)), 2, Vector((22, 0, 0)))
    # Top ridge tile beam
    add_box(bm, Vector((0, 0, 2.38)), Vector((5.14, 0.16, 0.14)), 2)

    mats = [
        make_mat("BluestonePlinth", tex["bluestone"], 0.86),
        make_mat("JiangnanStucco", tex["stucco"], 0.90),
        make_mat("CharcoalTile", tex["slate_tile"], 0.76),
        make_mat("RosewoodTrim", tex["wood_rosewood"], 0.72),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_moon_gate" if with_gate else "wuxia_courtyard_wall")


def build_market_stall_v2(tex: dict[str, Path]) -> dict:
    """Refined Jiangnan timber tea & herb street stall with slate-indigo canopy & wares."""
    clear_scene()
    bm = bmesh.new()
    # Timber corner posts
    for px in (-1.22, 1.22):
        add_box(bm, Vector((px, -0.58, 1.18)), Vector((0.11, 0.11, 2.36)), 0)
        add_box(bm, Vector((px, 0.58, 1.02)), Vector((0.11, 0.11, 2.04)), 0)
    # Cross beams & wooden counter table with apron panels
    add_box(bm, Vector((0, 0.0, 0.82)), Vector((2.52, 1.18, 0.08)), 1)
    add_box(bm, Vector((0, 0.50, 0.42)), Vector((2.38, 0.07, 0.76)), 0)
    add_box(bm, Vector((-1.18, 0.0, 0.42)), Vector((0.07, 1.06, 0.76)), 0)
    add_box(bm, Vector((1.18, 0.0, 0.42)), Vector((0.07, 1.06, 0.76)), 0)
    # Sloped indigo cloth roof canopy + hanging scalloped front valance
    add_box(bm, Vector((0, 0.0, 2.22)), Vector((2.82, 1.56, 0.06)), 2, Vector((12, 0, 0)))
    add_box(bm, Vector((0, 0.72, 1.94)), Vector((2.82, 0.04, 0.24)), 2)
    add_box(bm, Vector((0, -0.62, 2.36)), Vector((2.84, 0.12, 0.12)), 0)
    # Wares on counter: celadon teapots, stoneware wine jars, bamboo herb trays
    for jx in (-0.82, -0.48):
        add_lathe(bm, [(0.11, 0.0), (0.16, 0.14), (0.13, 0.28), (0.09, 0.34)], 14, Vector((jx, -0.10, 0.86)), 3)
    for tx in (0.08, 0.68):
        add_cyl(bm, Vector((tx, 0.08, 0.90)), 0.24, 0.26, 0.08, 14, 4)
        add_cyl(bm, Vector((tx, 0.08, 0.95)), 0.20, 0.14, 0.09, 12, 5)
    # Celadon tea canister + cups
    add_cyl(bm, Vector((-0.12, 0.24, 0.96)), 0.07, 0.07, 0.18, 12, 6)
    # Hanging lantern under eave
    add_cyl(bm, Vector((1.22, 0.68, 1.72)), 0.12, 0.12, 0.26, 12, 7)

    mats = [
        make_mat("DarkTimber", tex["wood_rosewood"], 0.78),
        make_mat("WarmCounter", tex["wood_aged_oak"], 0.72),
        make_mat("IndigoCanopy", tex["cloth_slate_indigo"], 0.88),
        make_mat("ClayPot", tex["clay_jar"], 0.64),
        make_mat("BambooTray", tex["bamboo_aged"], 0.86),
        make_mat("DriedHerbs", tex["herb_dried"], 0.92),
        make_mat("CeladonTea", tex["ceramic_celadon"], 0.42),
        make_mat("SoftLantern", tex["silk_amber_glow"], 0.60, 0.0, 0.85),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_market_stall")


def build_wine_banner_v2(tex: dict[str, Path]) -> dict:
    """Muted antique weathered linen tavern pennant on leaning bamboo pole."""
    clear_scene()
    bm = bmesh.new()
    # Bluestone socket base
    add_box(bm, Vector((0, 0, 0.16)), Vector((0.36, 0.36, 0.32)), 0)
    # Leaning bamboo mast + horizontal yardarm
    add_cyl(bm, Vector((0, 0.22, 1.85)), 0.048, 0.032, 3.55, 10, 1, Vector((-10, 0, 0)))
    add_cyl(bm, Vector((0, 0.96, 3.22)), 0.025, 0.022, 0.96, 8, 1, Vector((0, 90, 0)))
    # Hanging muted crimson/antique linen cloth pennant
    add_box(bm, Vector((0, 0.96, 2.48)), Vector((0.68, 0.028, 1.38)), 2)
    add_box(bm, Vector((0, 0.96, 1.76)), Vector((0.72, 0.04, 0.06)), 3)

    mats = [
        make_mat("StoneBase", tex["bluestone"], 0.85),
        make_mat("BambooPole", tex["bamboo_aged"], 0.76),
        make_mat("AntiquePennant", tex["cloth_muted_crimson"], 0.86),
        make_mat("TrimWood", tex["wood_rosewood"], 0.78),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_wine_banner")


def build_stone_well(tex: dict[str, Path]) -> dict:
    """Octagonal carved bluestone village well with timber A-frame tiled roof & windlass."""
    clear_scene()
    bm = bmesh.new()
    # Stone apron pad + octagonal well curb
    add_cyl(bm, Vector((0, 0, 0.05)), 1.24, 1.20, 0.10, 8, 0, smooth=False)
    add_cyl(bm, Vector((0, 0, 0.44)), 0.72, 0.68, 0.72, 8, 0, smooth=False)
    add_cyl(bm, Vector((0, 0, 0.78)), 0.56, 0.56, 0.08, 8, 4, smooth=False)  # dark water depth inside
    # Twin timber posts + cross windlass roller + wooden bucket
    for sx in (-0.64, 0.64):
        add_box(bm, Vector((sx, 0, 1.38)), Vector((0.12, 0.12, 2.10)), 1)
    add_cyl(bm, Vector((0, 0, 1.54)), 0.08, 0.08, 1.36, 10, 2, Vector((0, 90, 0)))
    add_cyl(bm, Vector((0.20, 0.0, 0.96)), 0.15, 0.18, 0.28, 12, 2)
    # Mini tiled pitched roof over well
    add_box(bm, Vector((0, -0.34, 2.32)), Vector((1.72, 0.84, 0.09)), 3, Vector((-26, 0, 0)))
    add_box(bm, Vector((0, 0.34, 2.32)), Vector((1.72, 0.84, 0.09)), 3, Vector((26, 0, 0)))
    add_box(bm, Vector((0, 0, 2.52)), Vector((1.76, 0.14, 0.12)), 3)

    mats = [
        make_mat("WellStone", tex["bluestone"], 0.84),
        make_mat("WellTimber", tex["wood_rosewood"], 0.78),
        make_mat("WellOak", tex["wood_aged_oak"], 0.74),
        make_mat("WellRoofTile", tex["slate_tile"], 0.76),
        make_mat("WellDark", tex["iron_dark"], 0.95),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_stone_well")


def build_wuguan_rack(tex: dict[str, Path]) -> dict:
    """Traditional martial hall weapon rack (swords, spears, broadsword) + wooden sparring dummy."""
    clear_scene()
    bm = bmesh.new()
    # Carved hardwood weapon rack frame
    for sx in (-0.92, 0.92):
        add_box(bm, Vector((sx, 0, 0.06)), Vector((0.14, 0.64, 0.12)), 0)
        add_box(bm, Vector((sx, 0, 0.86)), Vector((0.10, 0.10, 1.62)), 0)
    add_box(bm, Vector((0, 0, 0.38)), Vector((1.92, 0.08, 0.10)), 0)
    add_box(bm, Vector((0, 0, 1.38)), Vector((1.96, 0.09, 0.11)), 0)
    # 5 upright martial weapons (spears, broadswords, staff)
    for i, wx in enumerate((-0.66, -0.34, 0.0, 0.34, 0.66)):
        add_cyl(bm, Vector((wx, 0.04, 1.05)), 0.024, 0.022, 2.02, 8, 1)
        if i % 2 == 0:
            add_cyl(bm, Vector((wx, 0.04, 2.18)), 0.045, 0.004, 0.30, 6, 2)  # spearhead
            add_cyl(bm, Vector((wx, 0.04, 1.98)), 0.055, 0.035, 0.12, 8, 3)  # crimson tassel
        else:
            add_box(bm, Vector((wx, 0.04, 1.68)), Vector((0.08, 0.018, 0.72)), 2)  # broadsword blade
    # Classic wooden martial sparring dummy (木人桩) beside rack
    dx = 1.65
    add_box(bm, Vector((dx, 0, 0.06)), Vector((0.72, 0.72, 0.12)), 0)
    add_cyl(bm, Vector((dx, 0, 0.88)), 0.13, 0.125, 1.64, 14, 1)
    add_cyl(bm, Vector((dx - 0.14, 0.24, 1.24)), 0.032, 0.028, 0.48, 8, 1, Vector((78, 0, 16)))
    add_cyl(bm, Vector((dx + 0.14, 0.24, 1.18)), 0.032, 0.028, 0.48, 8, 1, Vector((78, 0, -16)))
    add_cyl(bm, Vector((dx, 0.26, 0.90)), 0.032, 0.028, 0.46, 8, 1, Vector((85, 0, 0)))

    mats = [
        make_mat("RackRosewood", tex["wood_rosewood"], 0.72),
        make_mat("HardwoodShaft", tex["wood_aged_oak"], 0.74),
        make_mat("BladeSteel", tex["iron_dark"], 0.34, 0.78),
        make_mat("SpearTassel", tex["cloth_muted_crimson"], 0.86),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_wuguan_rack")


def build_herb_rack(tex: dict[str, Path]) -> dict:
    """Jiangnan apothecary bamboo drying rack with hanging herbs & clay pots."""
    clear_scene()
    bm = bmesh.new()
    for sx in (-0.84, 0.84):
        add_cyl(bm, Vector((sx, -0.22, 0.90)), 0.035, 0.030, 1.82, 8, 0, Vector((8, 0, 0)))
        add_cyl(bm, Vector((sx, 0.22, 0.90)), 0.035, 0.030, 1.82, 8, 0, Vector((-8, 0, 0)))
    for hz in (0.68, 1.28, 1.66):
        add_cyl(bm, Vector((0, 0, hz)), 0.026, 0.026, 1.88, 8, 0, Vector((0, 90, 0)))
    # Hanging herb bundles & woven drying trays
    for bx in (-0.58, -0.22, 0.16, 0.52):
        add_cyl(bm, Vector((bx, 0, 1.44)), 0.09, 0.04, 0.36, 8, 1)
    add_cyl(bm, Vector((-0.34, 0.0, 0.74)), 0.34, 0.36, 0.06, 14, 0)
    add_cyl(bm, Vector((-0.34, 0.0, 0.78)), 0.28, 0.20, 0.08, 12, 1)
    add_cyl(bm, Vector((0.40, 0.0, 0.74)), 0.32, 0.34, 0.06, 14, 0)
    add_lathe(bm, [(0.14, 0.0), (0.20, 0.18), (0.16, 0.34), (0.11, 0.42)], 12, Vector((0.76, 0.32, 0.0)), 2)

    mats = [
        make_mat("BambooStand", tex["bamboo_aged"], 0.82),
        make_mat("DriedHerbs", tex["herb_dried"], 0.92),
        make_mat("MedicinePot", tex["clay_jar"], 0.65),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_herb_rack")


def build_wharf_pier(tex: dict[str, Path]) -> dict:
    """Weathered planked timber river wharf deck, stone landing steps, mooring posts & woven fish trap."""
    clear_scene()
    bm = bmesh.new()
    # Weathered timber plank deck (individual spaced planks for tactile relief!)
    for i in range(11):
        pz = -1.65 + i * 0.33
        add_box(bm, Vector((0.0, pz, 0.92)), Vector((2.60, 0.29, 0.09)), 0)
    # Longitudinal timber stringers
    for sx in (-1.05, 0.0, 1.05):
        add_box(bm, Vector((sx, 0.0, 0.82)), Vector((0.16, 3.70, 0.14)), 1)
    # Heavy round wooden pilings driven into riverbed
    for px in (-1.12, 1.12):
        for py in (-1.58, 0.0, 1.58):
            add_cyl(bm, Vector((px, py, 0.58)), 0.13, 0.12, 1.48, 10, 1)
    # Rope coil & bamboo fishing basket on wharf corner
    add_cyl(bm, Vector((0.88, -1.20, 1.12)), 0.22, 0.16, 0.32, 12, 2)
    add_cyl(bm, Vector((-0.85, 1.32, 1.02)), 0.24, 0.22, 0.10, 12, 2)

    mats = [
        make_mat("WharfPlanks", tex["wood_aged_oak"], 0.80),
        make_mat("WharfPilings", tex["wood_rosewood"], 0.86),
        make_mat("FishBasket", tex["bamboo_aged"], 0.88),
    ]
    return export_glb(bm, mats, PROP_OUT, "wuxia_wharf_pier")


# --- INTERIOR FURNITURE & ARCHITECTURE PROPS ---

def build_int_tavern_counter(tex: dict[str, Path]) -> dict:
    """Carved rosewood inn counter facing Godot +Z (Blender -Y) + tall wine shelf at back (Blender +Y)."""
    clear_scene()
    bm = bmesh.new()
    add_box(bm, Vector((0.0, 0.0, 0.52)), Vector((3.40, 0.76, 1.04)), 0)
    add_box(bm, Vector((0.0, 0.0, 1.07)), Vector((3.56, 0.90, 0.08)), 1)
    add_box(bm, Vector((1.42, 0.82, 0.52)), Vector((0.76, 1.24, 1.04)), 0)
    add_box(bm, Vector((1.42, 0.82, 1.07)), Vector((0.88, 1.34, 0.08)), 1)
    for px in (-1.05, 0.0, 1.05):
        add_box(bm, Vector((px, -0.39, 0.54)), Vector((0.82, 0.04, 0.72)), 1)
    by = 1.60
    for sx in (-1.55, -0.52, 0.52, 1.55):
        add_box(bm, Vector((sx, by, 1.25)), Vector((0.10, 0.44, 2.50)), 0)
    for sz in (0.45, 1.15, 1.85, 2.46):
        add_box(bm, Vector((0.0, by, sz)), Vector((3.24, 0.46, 0.07)), 0)
    for sz in (0.50, 1.20, 1.90):
        for jx in (-1.22, -0.82, -0.18, 0.22, 0.86, 1.24):
            add_lathe(bm, [(0.10, 0.0), (0.15, 0.14), (0.12, 0.28), (0.08, 0.34)], 12, Vector((jx, by, sz)), 2)
            add_cyl(bm, Vector((jx, by, sz + 0.36)), 0.09, 0.05, 0.07, 10, 3)
    add_box(bm, Vector((-0.65, -0.08, 1.13)), Vector((0.36, 0.28, 0.04)), 4, Vector((0, 0, 12)))
    add_box(bm, Vector((-0.10, -0.10, 1.14)), Vector((0.34, 0.18, 0.05)), 0, Vector((0, 0, -8)))
    add_cyl(bm, Vector((0.72, -0.06, 1.18)), 0.08, 0.03, 0.14, 10, 5)
    add_cyl(bm, Vector((0.72, -0.06, 1.32)), 0.025, 0.025, 0.16, 8, 6)

    mats = [
        make_mat("CounterRosewood", tex["wood_rosewood"], 0.62),
        make_mat("CounterPolished", tex["wood_aged_oak"], 0.52),
        make_mat("ShelfWineJar", tex["clay_jar"], 0.60),
        make_mat("JarRedCap", tex["cloth_muted_crimson"], 0.84),
        make_mat("LedgerPaper", tex["silk_cream"], 0.86),
        make_mat("BrassCandlestick", tex["brass_antique"], 0.32, 0.80),
        make_mat("CandleGlow", tex["silk_amber_glow"], 0.50, 0.0, 1.40),
    ]
    return export_glb(bm, mats, INT_OUT, "int_tavern_counter")


def build_int_apothecary_counter(tex: dict[str, Path]) -> dict:
    """Dedicated Chinese apothecary front counter with brass balance scale, herbal mortar, paper packets & ledger."""
    clear_scene()
    bm = bmesh.new()
    add_box(bm, Vector((0.0, 0.0, 0.50)), Vector((2.80, 0.72, 1.00)), 0)
    add_box(bm, Vector((0.0, 0.0, 1.03)), Vector((2.96, 0.84, 0.07)), 1)
    for px in (-0.86, 0.0, 0.86):
        add_box(bm, Vector((px, -0.37, 0.52)), Vector((0.70, 0.04, 0.68)), 1)
    add_cyl(bm, Vector((-0.68, -0.06, 1.10)), 0.11, 0.09, 0.06, 12, 2)
    add_cyl(bm, Vector((-0.68, -0.06, 1.32)), 0.02, 0.018, 0.42, 8, 2)
    add_box(bm, Vector((-0.68, -0.06, 1.50)), Vector((0.46, 0.025, 0.025)), 2)
    for sx in (-0.88, -0.48):
        add_cyl(bm, Vector((sx, -0.06, 1.36)), 0.008, 0.008, 0.24, 6, 2)
        add_cyl(bm, Vector((sx, -0.06, 1.24)), 0.09, 0.07, 0.03, 12, 2)
    add_lathe(bm, [(0.08, 0.0), (0.12, 0.08), (0.14, 0.18), (0.11, 0.20)], 14, Vector((0.05, -0.08, 1.06)), 3)
    add_cyl(bm, Vector((0.10, -0.06, 1.24)), 0.025, 0.018, 0.26, 8, 1, Vector((18, -22, 0)))
    for i, (hx, hy, rot) in enumerate(((0.56, -0.08, 10), (0.82, -0.02, -14), (0.68, 0.12, 4))):
        add_box(bm, Vector((hx, hy, 1.10 + i * 0.004)), Vector((0.20, 0.16, 0.07)), 4, Vector((0, 0, rot)))
        add_box(bm, Vector((hx, hy, 1.105 + i * 0.004)), Vector((0.21, 0.022, 0.076)), 5, Vector((0, 0, rot)))
    add_box(bm, Vector((-0.05, 0.16, 1.08)), Vector((0.36, 0.26, 0.035)), 4, Vector((0, 0, -6)))

    mats = [
        make_mat("ApothRosewood", tex["wood_rosewood"], 0.62),
        make_mat("ApothOakTop", tex["wood_aged_oak"], 0.50),
        make_mat("ApothBrassScale", tex["brass_antique"], 0.30, 0.84),
        make_mat("ApothMortar", tex["ceramic_celadon"], 0.44),
        make_mat("ApothHerbPaper", tex["salt_sack"], 0.88),
        make_mat("ApothRedCord", tex["cloth_muted_crimson"], 0.82),
    ]
    return export_glb(bm, mats, INT_OUT, "int_apothecary_counter")


def build_int_banquet_table(tex: dict[str, Path]) -> dict:
    """Traditional Jiangnan Baxian square banquet table + 4 stools + stoneware teapot & cups."""
    clear_scene()
    bm = bmesh.new()
    add_box(bm, Vector((0, 0, 0.82)), Vector((1.22, 1.22, 0.07)), 0)
    add_box(bm, Vector((0, 0, 0.72)), Vector((1.06, 1.06, 0.14)), 1)
    for lx in (-0.50, 0.50):
        for ly in (-0.50, 0.50):
            add_box(bm, Vector((lx, ly, 0.40)), Vector((0.09, 0.09, 0.80)), 1)
    for sx, sy in ((0, -0.94), (0, 0.94), (-0.94, 0), (0.94, 0)):
        add_box(bm, Vector((sx, sy, 0.48)), Vector((0.40, 0.40, 0.06)), 0)
        for ox in (-0.14, 0.14):
            for oy in (-0.14, 0.14):
                add_box(bm, Vector((sx + ox, sy + oy, 0.24)), Vector((0.05, 0.05, 0.48)), 1)
    add_lathe(bm, [(0.07, 0.0), (0.11, 0.10), (0.06, 0.20), (0.04, 0.24)], 12, Vector((-0.08, 0.04, 0.86)), 2)
    for cx, cy in ((0.18, 0.14), (0.20, -0.14), (-0.24, -0.16), (-0.18, 0.24)):
        add_cyl(bm, Vector((cx, cy, 0.89)), 0.038, 0.046, 0.06, 10, 2)
    add_cyl(bm, Vector((0.12, 0.0, 0.87)), 0.15, 0.16, 0.03, 12, 3)

    mats = [
        make_mat("TablePolished", tex["wood_aged_oak"], 0.50),
        make_mat("TableRosewood", tex["wood_rosewood"], 0.62),
        make_mat("CeladonSet", tex["ceramic_celadon"], 0.36),
        make_mat("DishCream", tex["silk_cream"], 0.52),
    ]
    return export_glb(bm, mats, INT_OUT, "int_banquet_table")


def build_int_ink_screen(tex: dict[str, Path]) -> dict:
    """4-panel carved rosewood folding mountain-ink room divider screen with crisp 1:1 planar-mapped Song ink art!"""
    clear_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    angles = (-12, 12, -12, 12)
    for i in range(4):
        cx = -1.14 + i * 0.76
        cy = -0.07 if i % 2 == 0 else 0.07
        ang = angles[i]
        add_box(bm, Vector((cx, cy, 1.12)), Vector((0.76, 0.055, 2.24)), 0, Vector((0, 0, ang)))
        add_box(bm, Vector((cx, cy, 0.04)), Vector((0.76, 0.18, 0.08)), 0, Vector((0, 0, ang)))
        verts_before = len(bm.verts)
        add_box(bm, Vector((cx, cy, 1.24)), Vector((0.64, 0.068, 1.72)), 1, Vector((0, 0, ang)))
        u0 = i * 0.25
        u1 = (i + 1) * 0.25
        rad = math.radians(-ang)
        c_a, s_a = math.cos(rad), math.sin(rad)
        bm.verts.ensure_lookup_table()
        panel_verts = set(bm.verts[verts_before:])
        for f in bm.faces:
            if f.material_index == 1 and any(v in panel_verts for v in f.verts):
                for loop in f.loops:
                    lx = (loop.vert.co.x - cx) * c_a - (loop.vert.co.y - cy) * s_a
                    u_loc = max(0.0, min(1.0, (lx / 0.64) + 0.5))
                    v_loc = max(0.0, min(1.0, (loop.vert.co.z - (1.24 - 0.86)) / 1.72))
                    loop[uv_layer].uv = (u0 + u_loc * (u1 - u0), v_loc)

    for f in bm.faces:
        if f.material_index != 0:
            continue
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            c = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (c.x * 0.8, c.y * 0.8)
            elif ax >= ay:
                loop[uv_layer].uv = (c.y * 0.8, c.z * 0.8)
            else:
                loop[uv_layer].uv = (c.x * 0.8, c.z * 0.8)

    mesh = bpy.data.meshes.new("int_ink_screen_mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("int_ink_screen", mesh)
    bpy.context.collection.objects.link(obj)
    mats = [
        make_mat("ScreenRosewood", tex["wood_rosewood"], 0.58),
        make_mat("ScreenInkArt", tex["ink_screen_art"], 0.86),
    ]
    for m in mats:
        obj.data.materials.append(m)
    out = INT_OUT / "int_ink_screen.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", use_selection=True, export_apply=True)
    return {"name": "int_ink_screen", "tris": len(mesh.polygons), "kb": round(out.stat().st_size / 1024.0, 1)}


def build_int_canopy_bed(tex: dict[str, Path]) -> dict:
    """Open-front traditional carved Chinese canopy bed (架子床): back rail at +Y (Godot -Z), open front at -Y (Godot +Z)!"""
    clear_scene()
    bm = bmesh.new()
    add_box(bm, Vector((0, 0, 0.30)), Vector((2.24, 1.56, 0.38)), 0)
    add_box(bm, Vector((0, 0, 0.56)), Vector((2.08, 1.44, 0.16)), 1)
    add_box(bm, Vector((0.26, -0.02, 0.67)), Vector((1.38, 1.36, 0.11)), 2)
    add_box(bm, Vector((-0.24, -0.02, 0.69)), Vector((0.26, 1.38, 0.08)), 3)
    add_cyl(bm, Vector((-0.76, 0.02, 0.72)), 0.13, 0.13, 0.96, 12, 1, Vector((90, 0, 0)))
    for lx in (-1.06, 1.06):
        for ly in (-0.74, 0.74):
            add_box(bm, Vector((lx, ly, 1.24)), Vector((0.09, 0.09, 2.48)), 0)
    add_box(bm, Vector((0, -0.74, 2.42)), Vector((2.22, 0.09, 0.14)), 0)
    add_box(bm, Vector((0, 0.74, 2.42)), Vector((2.22, 0.09, 0.14)), 0)
    add_box(bm, Vector((-1.06, 0, 2.42)), Vector((0.09, 1.56, 0.14)), 0)
    add_box(bm, Vector((1.06, 0, 2.42)), Vector((0.09, 1.56, 0.14)), 0)
    add_box(bm, Vector((0, 0.74, 1.06)), Vector((2.12, 0.08, 0.92)), 0)
    add_box(bm, Vector((-1.06, 0.12, 0.96)), Vector((0.08, 1.24, 0.72)), 0)
    add_box(bm, Vector((1.06, 0.24, 0.90)), Vector((0.08, 0.98, 0.60)), 0)
    for lx in (-0.98, 0.98):
        add_box(bm, Vector((lx, -0.68, 1.54)), Vector((0.26, 0.08, 1.62)), 1)
        add_box(bm, Vector((lx, -0.68, 1.20)), Vector((0.30, 0.11, 0.06)), 2)

    mats = [
        make_mat("BedRosewood", tex["wood_rosewood"], 0.56),
        make_mat("BedSilkCream", tex["silk_cream"], 0.84),
        make_mat("BedQuiltCrimson", tex["cloth_muted_crimson"], 0.82),
        make_mat("BedGoldTrim", tex["brass_antique"], 0.45, 0.50),
    ]
    return export_glb(bm, mats, INT_OUT, "int_canopy_bed")


def build_int_scholar_desk(tex: dict[str, Path]) -> dict:
    """Rosewood desk facing Godot +Z (Blender -Y), with official armchair tucked BEHIND desk at +Y (Godot -Z)!"""
    clear_scene()
    bm = bmesh.new()
    add_box(bm, Vector((0, 0, 0.82)), Vector((1.72, 0.84, 0.08)), 0)
    for sx in (-0.64, 0.64):
        add_box(bm, Vector((sx, 0, 0.40)), Vector((0.36, 0.74, 0.78)), 1)
    add_box(bm, Vector((-0.14, -0.04, 0.875)), Vector((0.56, 0.36, 0.02)), 2, Vector((0, 0, -6)))
    for rx in (-0.42, 0.14):
        add_cyl(bm, Vector((rx, -0.04, 0.885)), 0.024, 0.024, 0.40, 8, 1, Vector((90, 0, -6)))
    add_box(bm, Vector((0.46, -0.12, 0.88)), Vector((0.18, 0.12, 0.035)), 3)
    add_cyl(bm, Vector((0.58, 0.18, 1.02)), 0.08, 0.04, 0.32, 10, 4)
    add_cyl(bm, Vector((0.58, 0.18, 1.20)), 0.04, 0.02, 0.10, 8, 5)
    add_box(bm, Vector((0, 0.78, 0.48)), Vector((0.58, 0.54, 0.07)), 0)
    add_box(bm, Vector((0, 1.02, 0.94)), Vector((0.58, 0.07, 0.92)), 1)
    for lx in (-0.25, 0.25):
        for ly in (0.54, 1.00):
            add_box(bm, Vector((lx, ly, 0.24)), Vector((0.06, 0.06, 0.48)), 1)

    mats = [
        make_mat("DeskPolished", tex["wood_aged_oak"], 0.48),
        make_mat("DeskRosewood", tex["wood_rosewood"], 0.60),
        make_mat("ScrollPaper", tex["silk_cream"], 0.84),
        make_mat("Inkstone", tex["iron_dark"], 0.45),
        make_mat("BrassLamp", tex["brass_antique"], 0.32, 0.78),
        make_mat("LampGlow", tex["silk_amber_glow"], 0.40, 0.0, 1.50),
    ]
    return export_glb(bm, mats, INT_OUT, "int_scholar_desk")


def build_int_kitchen_hearth(tex: dict[str, Path]) -> dict:
    """Jiangnan tavern dark-stone & soot-hood kitchen hearth facing Godot +Z (Blender -Y) — ZERO white box!"""
    clear_scene()
    bm = bmesh.new()
    add_box(bm, Vector((0, 0, 0.46)), Vector((2.14, 1.08, 0.92)), 0)
    add_box(bm, Vector((0, 0.36, 1.56)), Vector((1.52, 0.38, 1.32)), 1)
    add_box(bm, Vector((0, 0.26, 2.24)), Vector((1.66, 0.56, 0.10)), 0)
    add_box(bm, Vector((-0.34, -0.54, 0.28)), Vector((0.54, 0.08, 0.38)), 2)
    add_box(bm, Vector((-0.34, -0.56, 0.26)), Vector((0.42, 0.06, 0.28)), 5)
    add_cyl(bm, Vector((-0.34, -0.06, 0.98)), 0.44, 0.48, 0.16, 16, 2)
    add_lathe(bm, [(0.12, 0.0), (0.18, 0.12), (0.15, 0.25), (0.09, 0.32)], 12, Vector((0.50, -0.10, 0.92)), 4)
    for fy in (-0.20, 0.0, 0.20):
        for fz in (0.08, 0.20):
            add_cyl(bm, Vector((1.34, fy, fz)), 0.06, 0.055, 0.52, 8, 3, Vector((0, 90, 0)))

    mats = [
        make_mat("HearthStone", tex["bluestone"], 0.88),
        make_mat("HearthSootHood", tex.get("hearth_soot", tex["bluestone"]), 0.92),
        make_mat("CastIronWok", tex["iron_dark"], 0.42, 0.72),
        make_mat("Firewood", tex["wood_aged_oak"], 0.86),
        make_mat("BronzeKettle", tex["brass_antique"], 0.36, 0.78),
        make_mat("HearthEmbers", tex["silk_amber_glow"], 0.50, 0.0, 2.00),
    ]
    return export_glb(bm, mats, INT_OUT, "int_kitchen_hearth")


def build_int_herb_cabinet(tex: dict[str, Path]) -> dict:
    """Traditional Chinese 100-drawer apothecary cabinet (百子药柜) facing Godot +Z (Blender -Y) with crisp labeled drawers & brass pulls!"""
    clear_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    add_box(bm, Vector((0, 0, 1.24)), Vector((2.60, 0.62, 2.48)), 0)
    add_box(bm, Vector((0, -0.04, 2.52)), Vector((2.76, 0.74, 0.12)), 0)
    verts_before = len(bm.verts)
    add_box(bm, Vector((0.0, -0.315, 1.24)), Vector((2.46, 0.02, 2.26)), 1)
    bm.verts.ensure_lookup_table()
    front_verts = set(bm.verts[verts_before:])
    for f in bm.faces:
        if f.material_index == 1 and any(v in front_verts for v in f.verts):
            for loop in f.loops:
                u = max(0.0, min(1.0, (loop.vert.co.x / 2.46) + 0.5))
                v = max(0.0, min(1.0, (loop.vert.co.z - 0.11) / 2.26))
                loop[uv_layer].uv = (u, v)
    for r in range(6):
        dz = 0.25 + r * 0.376
        for c in range(6):
            dx = -1.02 + c * 0.408
            add_box(bm, Vector((dx, -0.34, dz)), Vector((0.07, 0.035, 0.045)), 2)
    for jx in (-0.85, -0.25, 0.35, 0.92):
        add_lathe(bm, [(0.10, 0.0), (0.14, 0.14), (0.11, 0.26), (0.08, 0.32)], 12, Vector((jx, 0.0, 2.58)), 3)

    for f in bm.faces:
        if f.material_index == 1:
            continue
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            c = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (c.x * 0.9, c.y * 0.9)
            elif ax >= ay:
                loop[uv_layer].uv = (c.y * 0.9, c.z * 0.9)
            else:
                loop[uv_layer].uv = (c.x * 0.9, c.z * 0.9)

    mesh = bpy.data.meshes.new("int_herb_cabinet_mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("int_herb_cabinet", mesh)
    bpy.context.collection.objects.link(obj)
    mats = [
        make_mat("CabinetRosewood", tex["wood_rosewood"], 0.62),
        make_mat("DrawerGridFront", tex.get("herb_drawers", tex["wood_aged_oak"]), 0.72),
        make_mat("BrassPull", tex["brass_antique"], 0.28, 0.85),
        make_mat("CeladonJar", tex["ceramic_celadon"], 0.40),
    ]
    for m in mats:
        obj.data.materials.append(m)
    out = INT_OUT / "int_herb_cabinet.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", use_selection=True, export_apply=True)
    return {"name": "int_herb_cabinet", "tris": len(mesh.polygons), "kb": round(out.stat().st_size / 1024.0, 1)}


def build_int_cellar_vat(tex: dict[str, Path]) -> dict:
    """Underground cellar cluster: giant Huadiao stoneware wine vat + stacked salt sacks + iron-bound clue chest."""
    clear_scene()
    bm = bmesh.new()
    vat_p = [(0.36, 0.0), (0.50, 0.24), (0.58, 0.62), (0.52, 0.98), (0.38, 1.24), (0.42, 1.32), (0.34, 1.34)]
    add_lathe(bm, vat_p, 18, Vector((-0.68, 0.0, 0.0)), 0, smooth=True)
    add_cyl(bm, Vector((-0.68, 0.0, 1.35)), 0.38, 0.36, 0.06, 16, 1)
    for sx, sy, sz, rot in ((0.46, 0.24, 0.22, 12), (0.94, 0.18, 0.22, -16), (0.68, 0.20, 0.56, 6)):
        add_cyl(bm, Vector((sx, sy, sz)), 0.24, 0.21, 0.46, 12, 2, Vector((82, 0, rot)))
    add_box(bm, Vector((0.46, -0.56, 0.28)), Vector((0.86, 0.52, 0.52)), 1, Vector((0, 0, -8)))
    for bx in (0.14, 0.46, 0.78):
        add_box(bm, Vector((bx, -0.56, 0.29)), Vector((0.06, 0.55, 0.55)), 3, Vector((0, 0, -8)))
    add_box(bm, Vector((0.46, -0.83, 0.34)), Vector((0.12, 0.05, 0.14)), 4, Vector((0, 0, -8)))

    mats = [
        make_mat("GiantVatClay", tex["clay_jar"], 0.62),
        make_mat("ChestTimber", tex["wood_rosewood"], 0.74),
        make_mat("SaltBurlap", tex["salt_sack"], 0.92),
        make_mat("ChestIron", tex["iron_dark"], 0.45, 0.75),
        make_mat("BrassLock", tex["brass_antique"], 0.32, 0.84),
    ]
    return export_glb(bm, mats, INT_OUT, "int_cellar_vat")


def build_int_palace_lantern(tex: dict[str, Path]) -> dict:
    """Hanging carved hexagonal Chinese palace lantern with full wrought-iron suspension rod (NEVER floats mid-air!)."""
    clear_scene()
    bm = bmesh.new()
    add_cyl(bm, Vector((0, 0, 1.05)), 0.018, 0.018, 1.35, 6, 3)
    add_cyl(bm, Vector((0, 0, 0.38)), 0.22, 0.14, 0.09, 6, 0, smooth=False)
    add_cyl(bm, Vector((0, 0, 0.20)), 0.19, 0.21, 0.30, 6, 1, smooth=False)
    add_cyl(bm, Vector((0, 0, 0.04)), 0.14, 0.19, 0.06, 6, 0, smooth=False)
    add_cyl(bm, Vector((0, 0, -0.09)), 0.035, 0.015, 0.20, 6, 2)

    mats = [
        make_mat("LanternFrame", tex["wood_rosewood"], 0.65),
        make_mat("LanternSilkGlow", tex["silk_amber_glow"], 0.45, 0.0, 1.55),
        make_mat("LanternTassel", tex["cloth_muted_crimson"], 0.84),
        make_mat("LanternRodIron", tex["iron_dark"], 0.55, 0.75),
    ]
    return export_glb(bm, mats, INT_OUT, "int_palace_lantern")


def main() -> None:
    tex = ensure_extra_textures()
    built = [
        build_corpse_clue_v2(tex),
        build_courtyard_wall(tex, with_gate=False),
        build_courtyard_wall(tex, with_gate=True),
        build_market_stall_v2(tex),
        build_wine_banner_v2(tex),
        build_stone_well(tex),
        build_wuguan_rack(tex),
        build_herb_rack(tex),
        build_wharf_pier(tex),
        build_int_tavern_counter(tex),
        build_int_apothecary_counter(tex),
        build_int_banquet_table(tex),
        build_int_ink_screen(tex),
        build_int_canopy_bed(tex),
        build_int_scholar_desk(tex),
        build_int_kitchen_hearth(tex),
        build_int_herb_cabinet(tex),
        build_int_cellar_vat(tex),
        build_int_palace_lantern(tex),
    ]
    rep = ROOT / "deliverables" / "prologue_art" / "blender_craft_kit_report.json"
    rep.parent.mkdir(parents=True, exist_ok=True)
    rep.write_text(json.dumps(built, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[BLENDER_CRAFT_KIT_OK] Exported {len(built)} GLBs:")
    for b in built:
        print(f"  - {b['name']:24s} tris={b['tris']}")


if __name__ == "__main__":
    main()

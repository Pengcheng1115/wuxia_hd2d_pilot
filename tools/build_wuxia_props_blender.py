#!/usr/bin/env python3
"""Blender 5.2.1 Handcrafted Wuxia Jianghu Prop Kit Builder for 《青溪寒刃》.

Replaces ALL crude BoxMesh/SphereMesh placeholders with genuine sculpted, textured 3D props:
  1. `wuxia_corpse_clue.glb` — Slumped reed-cloak Jianghu courier corpse on wet straw mat with
     tilted bamboo hat, dark bloodstain accent, and bronze Shen escort plaque (NO grey box + red ball!).
  2. `wuxia_wine_jar.glb` — Authentic belly-curved Jiangnan stoneware Huadiao wine jar with woven
     hemp rope sling, crimson silk cloth cap, twine tie, and clay label (NO orange sphere!).
  3. `wuxia_market_stall.glb` — Jiangnan timber tea & herb street stall with indigo cloth canopy,
     bamboo trays, stoneware teapots & bowls.
  4. `wuxia_tea_table.glb` — Rustic square timber tea table + 4 benches + stoneware teapot & cups.
  5. `wuxia_cargo_crates.glb` — Salt-gang wharf timber crates, stacked burlap salt sacks & bamboo baskets.
  6. `wuxia_wine_banner.glb` — Traditional projecting bamboo tavern pole with hanging crimson-indigo cloth pennant.
  7. `wuxia_stone_bollard.glb` — Carved bluestone wharf mooring bollard with coiled hemp rope.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "models" / "props"
TEX_DIR = PROJECT_ROOT / "godot_project" / "assets" / "textures" / "props"


def ensure_prop_textures() -> dict[str, Path]:
    """Bake crisp glTF-safe organic textures for wood, terracotta, cloth, burlap, stone, straw."""
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(20261130)
    sz = 256
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / float(sz)

    def n2(fx: float, fy: float, s: float) -> np.ndarray:
        a = np.zeros((sz, sz), dtype=np.float32)
        for k, amp in ((1.0, 0.52), (2.0, 0.28), (4.0, 0.14), (8.0, 0.06)):
            a += amp * (0.5 + 0.5 * np.sin(xx * 6.283 * fx * k + s * k + 0.6 * np.sin(yy * 6.283 * fy * k + s)))
        return np.clip(a, 0.0, 1.0)

    specs = {
        "wood_dark": (n2(2.0, 11.0, 0.4), [48, 32, 22], [96, 68, 46]),
        "wood_warm": (n2(2.0, 10.0, 1.2), [88, 60, 38], [142, 104, 68]),
        "clay_jar": (n2(5.0, 5.0, 2.1) * 0.7 + rng.uniform(0, 0.3, (sz, sz)), [72, 42, 28], [134, 82, 52]),
        "cloth_crimson": (n2(6.0, 6.0, 3.3), [108, 22, 20], [164, 42, 34]),
        "cloth_indigo": (n2(6.0, 6.0, 4.1), [28, 42, 62], [54, 76, 102]),
        "cloth_dark_cloak": (n2(4.0, 8.0, 5.0), [32, 36, 40], [64, 70, 74]),
        "straw_burlap": (n2(14.0, 14.0, 6.2) * 0.6 + n2(3.0, 9.0, 1.8) * 0.4, [108, 92, 62], [168, 148, 106]),
        "stone_carved": (n2(4.0, 4.0, 7.1) * 0.75 + rng.uniform(0, 0.25, (sz, sz)), [68, 72, 70], [126, 128, 120]),
        "bamboo_pole": (n2(4.0, 1.5, 8.2), [68, 94, 42], [116, 142, 74]),
        "bronze_gold": (n2(5.0, 5.0, 9.4), [158, 122, 46], [228, 186, 86]),
        "cloth_wet_robe": (n2(5.0, 7.0, 10.1), [128, 142, 148], [186, 198, 202]),
        "skin_pale": (n2(4.0, 4.0, 11.2), [176, 152, 134], [208, 186, 168]),
        "hair_ink": (n2(6.0, 6.0, 12.0), [18, 20, 24], [40, 42, 46]),
        "blood_dark": (n2(4.0, 4.0, 13.4), [68, 14, 14], [122, 22, 20]),
    }
    paths: dict[str, Path] = {}
    for key, (fac, c0, c1) in specs.items():
        d = np.array(c0, dtype=np.float32) / 255.0
        l = np.array(c1, dtype=np.float32) / 255.0
        rgb = np.clip(d[None, None, :] + (l - d)[None, None, :] * fac[..., None], 0.0, 1.0)
        rgba = np.concatenate([rgb, np.ones((sz, sz, 1), dtype=np.float32)], axis=-1).astype(np.float32)
        p = TEX_DIR / f"{key}.png"
        bimg = bpy.data.images.new(name=f"tmp_{key}", width=sz, height=sz, alpha=False)
        bimg.pixels.foreach_set(rgba.ravel())
        bimg.filepath_raw = str(p.resolve())
        bimg.file_format = "PNG"
        bimg.save()
        bpy.data.images.remove(bimg)
        paths[key] = p
    for pre in ("banner_wine_cal", "wood_crate_planks"):
        pp = TEX_DIR / f"{pre}.png"
        if pp.exists():
            paths[pre] = pp
    return paths


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, tex_path: Path, rough: float = 0.84, metallic: float = 0.0):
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
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def box_uv_assign(bm: bmesh.types.BMesh, uv_layer, scale: float = 0.8) -> None:
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co * scale
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x, co.y)
            elif ax >= ay:
                loop[uv_layer].uv = (co.y, co.z)
            else:
                loop[uv_layer].uv = (co.x, co.z)


def add_box(bm: bmesh.types.BMesh, center: Vector, size: Vector, mat_idx: int, rot_deg: Vector = Vector((0, 0, 0))) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    rot_m = Euler((math.radians(rot_deg.x), math.radians(rot_deg.y), math.radians(rot_deg.z)), "XYZ").to_matrix()
    vmap = {}
    for v in tmp.verts:
        p = Vector((v.co.x * size.x, v.co.y * size.y, v.co.z * size.z))
        vmap[v] = bm.verts.new(rot_m @ p + center)
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    tmp.free()


def add_lathe(bm: bmesh.types.BMesh, profile: list[tuple[float, float]], segs: int, center: Vector, mat_idx: int, smooth: bool = True) -> None:
    rings = []
    for r, z in profile:
        ring = []
        for s in range(segs):
            a = 2.0 * math.pi * s / segs
            ring.append(bm.verts.new(center + Vector((math.cos(a) * r, math.sin(a) * r, z))))
        rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            f.smooth = smooth
    if len(rings[-1]) >= 3:
        f = bm.faces.new(rings[-1])
        f.material_index = mat_idx
    if len(rings[0]) >= 3:
        f = bm.faces.new(list(reversed(rings[0])))
        f.material_index = mat_idx


def finalize_and_export(bm: bmesh.types.BMesh, mats: list, name: str, custom_uv_fn=None) -> dict:
    uv_layer = bm.loops.layers.uv.new("UVMap")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    box_uv_assign(bm, uv_layer, scale=0.9)
    if custom_uv_fn is not None:
        custom_uv_fn(bm, uv_layer)

    mesh = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.context.view_layer.update()
    corners = [obj.matrix_world @ Vector(b) for b in obj.bound_box]
    min_z = min(c.z for c in corners)
    obj.location.z -= min_z
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    glb_path = OUT_DIR / f"{name}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=True,
    )
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons if len(p.vertices) >= 3)
    return {"name": name, "tris": tris, "glb": str(glb_path)}


def build_wine_jar(tex: dict[str, Path]) -> dict:
    clear_scene()
    bm = bmesh.new()
    # Authentic Huadiao stoneware amphora profile (curved belly, flared shoulder, narrow neck, rolled rim)
    jar_prof = [
        (0.18, 0.00), (0.24, 0.08), (0.33, 0.24), (0.36, 0.42),
        (0.32, 0.56), (0.21, 0.68), (0.16, 0.74), (0.19, 0.79), (0.15, 0.80),
    ]
    add_lathe(bm, jar_prof, 18, Vector((0, 0, 0)), 0, smooth=True)
    # Red silk cloth cap draped tightly over mouth + pleated skirt
    cap_prof = [
        (0.20, 0.69), (0.175, 0.73), (0.205, 0.79), (0.17, 0.84), (0.04, 0.855),
    ]
    add_lathe(bm, cap_prof, 18, Vector((0, 0, 0)), 1, smooth=True)
    # Braided hemp rope neck ring & belly carrier bands
    for z_ring, r_ring in [(0.725, 0.185), (0.44, 0.368), (0.26, 0.342)]:
        rope_p = [(r_ring - 0.012, z_ring - 0.016), (r_ring + 0.014, z_ring), (r_ring - 0.012, z_ring + 0.016)]
        add_lathe(bm, rope_p, 16, Vector((0, 0, 0)), 2, smooth=True)
    # Front antique square paper label
    add_box(bm, Vector((0.0, -0.358, 0.40)), Vector((0.20, 0.018, 0.20)), 2, Vector((0, 0, 0)))

    mats = [
        make_mat("ClayJar", tex["clay_jar"], 0.62),
        make_mat("RedSealCloth", tex["cloth_crimson"], 0.82),
        make_mat("HempRopeLabel", tex["straw_burlap"], 0.90),
    ]
    return finalize_and_export(bm, mats, "wuxia_wine_jar")


def add_limb(bm: bmesh.types.BMesh, p0: Vector, p1: Vector, r0: float, r1: float, segs: int, mat_idx: int) -> None:
    """Create a tapered organic capsule/limb segment between p0 and p1."""
    axis = p1 - p0
    length = axis.length
    if length < 1e-4:
        return
    z_dir = axis.normalized()
    up_ref = Vector((0, 0, 1)) if abs(z_dir.z) < 0.92 else Vector((1, 0, 0))
    x_dir = up_ref.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()
    rings = []
    for t, r in ((0.0, r0), (0.35, r0 * 0.96 + r1 * 0.04), (0.7, r0 * 0.35 + r1 * 0.65), (1.0, r1)):
        ctr = p0 + axis * t
        ring = []
        for s in range(segs):
            a = 2.0 * math.pi * s / segs
            ring.append(bm.verts.new(ctr + (x_dir * math.cos(a) + y_dir * math.sin(a)) * r))
        rings.append(ring)
    for i in range(len(rings) - 1):
        ra, rb = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((ra[s], ra[sn], rb[sn], rb[s]))
            f.material_index = mat_idx
            f.smooth = True
    f_cap0 = bm.faces.new(list(reversed(rings[0])))
    f_cap0.material_index = mat_idx
    f_cap1 = bm.faces.new(rings[-1])
    f_cap1.material_index = mat_idx


def build_corpse_clue(tex: dict[str, Path]) -> dict:
    """Unmistakable sculpted recumbent Jianghu courier corpse on wet straw mat with pale drenched robe,
    distinct human head & topknot, bent legs & boots, outstretched clutching arm holding bronze Shen plaque,
    dark bloodstain, reed cloak drape, and tilted bamboo Douli hat resting beside the shoulder."""
    clear_scene()
    bm = bmesh.new()
    # 0: Pale celadon-grey drenched robe (high contrast vs dark stone!)
    # 1: Dark indigo-charcoal inner trousers/boots/cloak trim
    # 2: Woven straw mat & bamboo Douli hat
    # 3: Gleaming bronze Shen escort plaque
    # 4: Pale human skin (head + hands)
    # 5: Ink-black hair topknot
    # 6: Dark wet crimson sash & bloodstain pool

    # Damp woven reed straw mat underneath body (2.1m x 1.15m)
    add_box(bm, Vector((0.0, 0.0, 0.02)), Vector((2.08, 1.16, 0.04)), 2, Vector((0, 0, 4)))
    # Dark wet crimson bloodstain pool near ribs & outstretched hand
    add_lathe(bm, [(0.36, 0.042), (0.28, 0.045), (0.04, 0.046)], 14, Vector((-0.18, -0.22, 0.0)), 6, smooth=True)

    # Human Torso (broad shoulders -> chest -> waist in pale wet Jianghu robe!)
    add_limb(bm, Vector((-0.44, 0.02, 0.20)), Vector((0.18, 0.0, 0.18)), 0.25, 0.21, 14, 0)
    # Draped robe skirts over hips
    add_limb(bm, Vector((0.12, 0.0, 0.18)), Vector((0.46, -0.02, 0.15)), 0.23, 0.24, 14, 0)
    # Crimson waist sash across robe
    add_limb(bm, Vector((0.06, 0.01, 0.19)), Vector((0.18, 0.0, 0.18)), 0.235, 0.235, 14, 6)
    # Dark outer lapel/collar + half-draped reed rain cloak edge
    add_limb(bm, Vector((-0.46, 0.02, 0.22)), Vector((-0.26, 0.02, 0.23)), 0.21, 0.26, 12, 1)

    # Distinct Human Head (pale face tilted upward/sideways + dark ink topknot hair bun!)
    add_limb(bm, Vector((-0.54, 0.04, 0.19)), Vector((-0.78, 0.06, 0.17)), 0.125, 0.115, 14, 4)
    add_limb(bm, Vector((-0.68, 0.08, 0.21)), Vector((-0.82, 0.09, 0.20)), 0.122, 0.08, 12, 5)
    add_lathe(bm, [(0.055, 0.0), (0.065, 0.05), (0.045, 0.09), (0.01, 0.10)], 10, Vector((-0.84, 0.09, 0.21)), 5, smooth=True)

    # Bent Right & Left Legs (dark trousers + black Jianghu cloth boots)
    add_limb(bm, Vector((0.38, -0.10, 0.15)), Vector((0.76, -0.20, 0.14)), 0.12, 0.095, 12, 1)
    add_limb(bm, Vector((0.76, -0.20, 0.14)), Vector((1.06, -0.10, 0.10)), 0.09, 0.075, 12, 1)
    add_box(bm, Vector((1.10, -0.09, 0.11)), Vector((0.12, 0.10, 0.18)), 5, Vector((0, 20, -15)))

    add_limb(bm, Vector((0.38, 0.12, 0.15)), Vector((0.72, 0.24, 0.15)), 0.12, 0.095, 12, 1)
    add_limb(bm, Vector((0.72, 0.24, 0.15)), Vector((0.98, 0.14, 0.10)), 0.09, 0.075, 12, 1)
    add_box(bm, Vector((1.02, 0.13, 0.11)), Vector((0.12, 0.10, 0.18)), 5, Vector((0, 15, 22)))

    # Left arm bent across chest (wide pale robe sleeve)
    add_limb(bm, Vector((-0.38, 0.22, 0.20)), Vector((-0.16, 0.26, 0.18)), 0.095, 0.085, 12, 0)
    add_limb(bm, Vector((-0.16, 0.26, 0.18)), Vector((-0.02, 0.04, 0.28)), 0.085, 0.07, 12, 0)
    add_lathe(bm, [(0.045, 0.0), (0.055, 0.04), (0.03, 0.07)], 10, Vector((0.02, 0.02, 0.26)), 4, smooth=True)

    # Right arm outstretched toward riverside clutching gleaming bronze Shen escort plaque!
    add_limb(bm, Vector((-0.38, -0.20, 0.18)), Vector((-0.46, -0.48, 0.11)), 0.095, 0.08, 12, 0)
    add_limb(bm, Vector((-0.46, -0.48, 0.11)), Vector((-0.62, -0.68, 0.08)), 0.075, 0.06, 12, 0)
    add_lathe(bm, [(0.048, 0.0), (0.055, 0.04), (0.025, 0.07)], 10, Vector((-0.66, -0.72, 0.05)), 4, smooth=True)
    # Gleaming gold-bronze Shen Escort Plaque right beside outstretched hand!
    add_box(bm, Vector((-0.72, -0.78, 0.065)), Vector((0.20, 0.13, 0.03)), 3, Vector((0, 0, 28)))

    # Woven bamboo Douli conical hat resting tilted beside the upper left shoulder (does NOT hide head!)
    hat_prof = [(0.38, 0.00), (0.28, 0.07), (0.16, 0.14), (0.05, 0.19), (0.01, 0.20)]
    tmp_h = bmesh.new()
    add_lathe(tmp_h, hat_prof, 18, Vector((0, 0, 0)), 2, smooth=True)
    rot_h = Euler((math.radians(-26), math.radians(18), math.radians(-12)), "XYZ").to_matrix()
    vmap = {v: bm.verts.new(rot_h @ v.co + Vector((-0.56, 0.48, 0.12))) for v in tmp_h.verts}
    for f in tmp_h.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        nf.material_index = 2
        nf.smooth = True
    tmp_h.free()

    mats = [
        make_mat("WetPaleRobe", tex["cloth_wet_robe"], 0.72),
        make_mat("DarkCloakTrousers", tex["cloth_dark_cloak"], 0.86),
        make_mat("BambooHatStraw", tex["straw_burlap"], 0.90),
        make_mat("BronzeEscortPlaque", tex["bronze_gold"], 0.34, 0.65),
        make_mat("PaleSkin", tex["skin_pale"], 0.78),
        make_mat("HairInk", tex["hair_ink"], 0.85),
        make_mat("DarkCrimsonBlood", tex["blood_dark"], 0.55),
    ]
    return finalize_and_export(bm, mats, "wuxia_corpse_clue")


def build_market_stall(tex: dict[str, Path]) -> dict:
    clear_scene()
    bm = bmesh.new()
    # 4 corner timber posts + crossbeams
    for px in (-1.35, 1.35):
        for py in (-0.75, 0.75):
            h = 2.45 if py < 0 else 2.10
            add_box(bm, Vector((px, py, h * 0.5)), Vector((0.11, 0.11, h)), 0)
    # Sloped blue-indigo cloth canopy with overhanging scalloped valance
    add_box(bm, Vector((0.0, 0.0, 2.30)), Vector((3.10, 1.85, 0.07)), 2, Vector((12, 0, 0)))
    add_box(bm, Vector((0.0, -0.92, 2.28)), Vector((3.10, 0.05, 0.34)), 2)
    # Front timber sales counter + lower shelf
    add_box(bm, Vector((0.0, -0.42, 0.84)), Vector((2.76, 0.74, 0.08)), 1)
    add_box(bm, Vector((0.0, -0.42, 0.38)), Vector((2.64, 0.66, 0.06)), 0)
    add_box(bm, Vector((0.0, -0.76, 0.42)), Vector((2.72, 0.05, 0.78)), 0)
    # Display woven bamboo trays + stoneware jars/bowls on counter
    for tx in (-0.85, 0.0, 0.85):
        add_lathe(bm, [(0.26, 0.88), (0.30, 0.94), (0.28, 0.94)], 14, Vector((tx, -0.42, 0.0)), 3, smooth=False)
    for jx in (-0.92, 0.78):
        add_lathe(bm, [(0.10, 0.88), (0.16, 1.02), (0.11, 1.18), (0.08, 1.24)], 12, Vector((jx, -0.25, 0.0)), 4)

    mats = [
        make_mat("StallDarkWood", tex["wood_dark"], 0.86),
        make_mat("StallWarmWood", tex["wood_warm"], 0.82),
        make_mat("IndigoCanopy", tex["cloth_indigo"], 0.88),
        make_mat("BambooTrays", tex["straw_burlap"], 0.90),
        make_mat("ClayWare", tex["clay_jar"], 0.62),
    ]
    return finalize_and_export(bm, mats, "wuxia_market_stall")


def build_tea_table(tex: dict[str, Path]) -> dict:
    clear_scene()
    bm = bmesh.new()
    # Classic Chinese Baxian square timber table
    add_box(bm, Vector((0.0, 0.0, 0.78)), Vector((1.16, 1.16, 0.08)), 1)
    for lx in (-0.48, 0.48):
        for ly in (-0.48, 0.48):
            add_box(bm, Vector((lx, ly, 0.38)), Vector((0.09, 0.09, 0.76)), 0)
    add_box(bm, Vector((0.0, -0.48, 0.22)), Vector((0.92, 0.05, 0.06)), 0)
    add_box(bm, Vector((0.0, 0.48, 0.22)), Vector((0.92, 0.05, 0.06)), 0)
    # 2 flanking long wooden benches
    for side in (-1.0, 1.0):
        by = side * 0.95
        add_box(bm, Vector((0.0, by, 0.44)), Vector((1.12, 0.28, 0.06)), 1)
        add_box(bm, Vector((-0.42, by, 0.22)), Vector((0.07, 0.24, 0.44)), 0)
        add_box(bm, Vector((0.42, by, 0.22)), Vector((0.07, 0.24, 0.44)), 0)
    # Stoneware teapot + 3 teacups on table
    add_lathe(bm, [(0.08, 0.82), (0.13, 0.90), (0.11, 0.99), (0.06, 1.04), (0.02, 1.06)], 12, Vector((0.08, -0.05, 0.0)), 2)
    for cx, cy in [(-0.22, 0.16), (-0.18, -0.22), (0.26, 0.18)]:
        add_lathe(bm, [(0.035, 0.82), (0.048, 0.88), (0.042, 0.88)], 10, Vector((cx, cy, 0.0)), 2)

    mats = [
        make_mat("TableDarkWood", tex["wood_dark"], 0.85),
        make_mat("TableWarmTop", tex["wood_warm"], 0.78),
        make_mat("TeaPottery", tex["clay_jar"], 0.55),
    ]
    return finalize_and_export(bm, mats, "wuxia_tea_table")


def build_cargo_crates(tex: dict[str, Path]) -> dict:
    clear_scene()
    bm = bmesh.new()
    # Two timber cargo crates + stacked burlap salt sacks + bamboo fish basket
    add_box(bm, Vector((-0.45, 0.0, 0.40)), Vector((0.86, 0.78, 0.80)), 0, Vector((0, 0, 8)))
    add_box(bm, Vector((-0.38, 0.04, 1.08)), Vector((0.62, 0.58, 0.56)), 1, Vector((0, 0, -14)))
    # Rounded burlap salt sacks
    for pos, rot in [(Vector((0.46, 0.12, 0.24)), Vector((0, 0, 18))), (Vector((0.54, -0.32, 0.22)), Vector((0, 0, -25))), (Vector((0.48, -0.06, 0.56)), Vector((6, 0, 8)))]:
        tmp = bmesh.new()
        bmesh.ops.create_icosphere(tmp, subdivisions=2, radius=1.0)
        rot_m = Euler((math.radians(rot.x), math.radians(rot.y), math.radians(rot.z)), "XYZ").to_matrix()
        vmap = {v: bm.verts.new(rot_m @ Vector((v.co.x * 0.44, v.co.y * 0.30, v.co.z * 0.23)) + pos) for v in tmp.verts}
        for f in tmp.faces:
            nf = bm.faces.new([vmap[v] for v in f.verts])
            nf.material_index = 2
            nf.smooth = True
        tmp.free()
    # Open woven bamboo basket
    add_lathe(bm, [(0.22, 0.0), (0.30, 0.28), (0.34, 0.54), (0.31, 0.54)], 14, Vector((-0.15, -0.76, 0.0)), 2)

    plank_tex = tex.get("wood_crate_planks", tex["wood_warm"])
    mats = [
        make_mat("CratePlanksA", plank_tex, 0.84),
        make_mat("CratePlanksB", plank_tex, 0.82),
        make_mat("SaltBurlap", tex["straw_burlap"], 0.92),
    ]

    def crate_uv(bm_in, uv_l):
        for f in bm_in.faces:
            if f.material_index in (0, 1) and len(f.loops) == 4:
                uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
                for lp, uv in zip(f.loops, uvs):
                    lp[uv_l].uv = uv

    return finalize_and_export(bm, mats, "wuxia_cargo_crates", custom_uv_fn=crate_uv)


def build_wine_banner(tex: dict[str, Path]) -> dict:
    clear_scene()
    bm = bmesh.new()
    # Vertical timber/bamboo stand + diagonal projecting pole + hanging calligraphic crimson pennant ('酒')
    add_box(bm, Vector((0.0, 0.0, 1.75)), Vector((0.11, 0.11, 3.50)), 0)
    add_box(bm, Vector((0.0, 0.0, 0.18)), Vector((0.46, 0.46, 0.36)), 2)
    add_box(bm, Vector((0.68, 0.0, 3.40)), Vector((1.55, 0.07, 0.07)), 3, Vector((0, -18, 0)))
    # Hanging banner cloth (explicitly mapped 0..1 upright to banner_wine_cal.png!)
    add_box(bm, Vector((1.12, 0.0, 2.75)), Vector((0.66, 0.035, 1.40)), 1, Vector((0, 0, 0)))
    # Gold border strips top & bottom
    add_box(bm, Vector((1.12, 0.0, 3.46)), Vector((0.72, 0.06, 0.07)), 4)
    add_box(bm, Vector((1.12, 0.0, 2.04)), Vector((0.70, 0.06, 0.07)), 4)

    cal_tex = tex.get("banner_wine_cal", tex["cloth_crimson"])
    mats = [
        make_mat("BannerPoleWood", tex["wood_dark"], 0.86),
        make_mat("BannerCalligraphyCloth", cal_tex, 0.80),
        make_mat("BannerStoneBase", tex["stone_carved"], 0.90),
        make_mat("BannerBambooArm", tex["bamboo_pole"], 0.68),
        make_mat("BannerGoldTrim", tex["bronze_gold"], 0.42, 0.45),
    ]

    def banner_uv(bm_in, uv_l):
        for f in bm_in.faces:
            if f.material_index == 1:
                for lp in f.loops:
                    co = lp.vert.co
                    u = (co.x - (1.12 - 0.33)) / 0.66
                    v = (co.z - (2.75 - 0.70)) / 1.40
                    if f.normal.y > 0.0:
                        u = 1.0 - u
                    lp[uv_l].uv = (max(0.0, min(1.0, u)), max(0.0, min(1.0, v)))

    return finalize_and_export(bm, mats, "wuxia_wine_banner", custom_uv_fn=banner_uv)


def build_stone_bollard(tex: dict[str, Path]) -> dict:
    clear_scene()
    bm = bmesh.new()
    # Carved Jiangnan wharf stone mooring bollard + lotus finial + coiled hemp rope
    prof = [
        (0.24, 0.0), (0.24, 0.18), (0.17, 0.24), (0.15, 0.72),
        (0.20, 0.82), (0.16, 0.94), (0.08, 1.02), (0.01, 1.05),
    ]
    add_lathe(bm, prof, 10, Vector((0, 0, 0)), 0, smooth=False)
    for z in (0.42, 0.50, 0.58):
        add_lathe(bm, [(0.16, z - 0.03), (0.21, z), (0.16, z + 0.03)], 14, Vector((0, 0, 0)), 1, smooth=True)
    mats = [
        make_mat("CarvedStone", tex["stone_carved"], 0.88),
        make_mat("MooringRope", tex["straw_burlap"], 0.92),
    ]
    return finalize_and_export(bm, mats, "wuxia_stone_bollard")


def main() -> None:
    tex = ensure_prop_textures()
    results = [
        build_wine_jar(tex),
        build_corpse_clue(tex),
        build_market_stall(tex),
        build_tea_table(tex),
        build_cargo_crates(tex),
        build_wine_banner(tex),
        build_stone_bollard(tex),
    ]
    print("WUXIA_PROPS_BUILT:", json.dumps(results, ensure_ascii=False))


if __name__ == "__main__":
    main()

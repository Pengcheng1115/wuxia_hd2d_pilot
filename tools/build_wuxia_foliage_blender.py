#!/usr/bin/env python3
"""Blender 5.2.1 Upgraded Alpha-Card Foliage & Baked-Texture Trunk/Rock Builder (V2.1 QA Polish).

Fixes all Visual QA findings:
  1. Wires genuine baked PNG bark/culm/rock textures (`ShaderNodeTexImage`, packed) so glTF 2.0
     NEVER drops procedural Blender links into chalk-white defaults in Godot!
  2. Willow V2.1: 9-point smooth Bezier limbs (zero sharp 90° elbows), soft root base,
     5-segment bottom-tapered willow curtains + 24 crown-cap cards covering all upper forks.
  3. Bamboo V2.1: Clamps highest leaf card strictly below culm tip (zero floating leaf tuft),
     culms start cleanly inside subdiv=3 craggy dark mossy rocks.
  4. Pine+Rock V2.1: 140 lush varied pine needle fan cards with feathered quadrant UVs (zero
     sliced quad edges) + subdiv=3 sculpted dark Taihu scholar rock.
"""

from __future__ import annotations

import argparse
import json
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_GLB_DIR = PROJECT_ROOT / "godot_project" / "assets" / "models"
FOLIAGE_TEX_DIR = PROJECT_ROOT / "godot_project" / "assets" / "textures" / "foliage"
TURNTABLE_DIR = PROJECT_ROOT / "deliverables" / "turntables"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_image_pbr_material(name: str, png_path: Path, roughness: float = 0.88):
    """glTF-2.0 safe Principled BSDF with packed Image Texture (zero procedural drop!)."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0

    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(str(png_path.resolve()), check_existing=True)
    img.pack()
    tex.image = img

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_foliage_card_material(name: str, png_path: Path):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    if hasattr(mat, "blend_method"):
        mat.blend_method = "CLIP"
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.42
    mat.use_backface_culling = False
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.84
    bsdf.inputs["Metallic"].default_value = 0.0

    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(str(png_path.resolve()), check_existing=True)
    img.pack()
    tex.image = img

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def bezier_quad(p0: Vector, p1: Vector, p2: Vector, n: int) -> list[Vector]:
    out = []
    for i in range(n):
        t = i / max(1, n - 1)
        mt = 1.0 - t
        out.append(p0 * (mt * mt) + p1 * (2.0 * mt * t) + p2 * (t * t))
    return out


def add_tube(
    bm: bmesh.types.BMesh,
    uv_layer,
    pts: list[Vector],
    radii: list[float],
    sides: int = 8,
    cap_end: bool = True,
    mat_idx: int = 0,
    vcol_layer=None,
    vcol_weights: list[float] | None = None,
) -> None:
    rings = []
    n_pts = len(pts)
    prev_up = Vector((1.0, 0.0, 0.0))
    for i in range(n_pts):
        p = pts[i]
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n_pts - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        if abs(t.dot(prev_up)) > 0.96:
            prev_up = Vector((0.0, 1.0, 0.0)) if abs(t.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        side = t.cross(prev_up).normalized()
        up = side.cross(t).normalized()
        prev_up = up

        r = radii[i]
        ring = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            vpos = p + (side * math.cos(ang) + up * math.sin(ang)) * r
            ring.append(bm.verts.new(vpos))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0, r1 = rings[i], rings[i + 1]
        v0 = float(i) / max(1, n_pts - 1) * 2.0
        v1 = float(i + 1) / max(1, n_pts - 1) * 2.0
        w0 = vcol_weights[i] if vcol_weights else 0.0
        w1 = vcol_weights[i + 1] if vcol_weights else 0.0
        for s in range(sides):
            sn = (s + 1) % sides
            u0 = float(s) / sides
            u1 = float(s + 1) / sides
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mat_idx
                f.smooth = True
                uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
                ws = [w0, w0, w1, w1]
                for loop, uv, w in zip(f.loops, uvs, ws):
                    loop[uv_layer].uv = uv
                    if vcol_layer is not None:
                        loop[vcol_layer] = (w, 0.0, 0.0, 1.0)
            except ValueError:
                pass

    if cap_end and len(rings[-1]) >= 3:
        try:
            f = bm.faces.new(rings[-1])
            f.material_index = mat_idx
            f.smooth = True
            for loop in f.loops:
                loop[uv_layer].uv = (0.5, 0.5)
        except ValueError:
            pass


def add_curved_card(
    bm: bmesh.types.BMesh,
    uv_layer,
    vcol_layer,
    origin: Vector,
    rot_mat: Matrix,
    width: float,
    length: float,
    bend_z: float,
    segs_v: int,
    uv_tile: tuple[float, float, float, float],
    w_top: float,
    w_bot: float,
    mat_idx: int = 1,
    droop_down: bool = False,
    taper_bottom: float = 0.0,
) -> None:
    u0, v0, u1, v1 = uv_tile
    rows = []
    for j in range(segs_v + 1):
        t = j / segs_v
        w_cur = width * (1.0 - taper_bottom * t * t)
        if droop_down:
            local_l = Vector((-w_cur * 0.5, bend_z * math.sin(t * math.pi), -length * t))
            local_m = Vector((0.0, bend_z * math.sin(t * math.pi) + w_cur * 0.10, -length * t))
            local_r = Vector((w_cur * 0.5, bend_z * math.sin(t * math.pi), -length * t))
        else:
            local_l = Vector((-w_cur * 0.5, length * t, bend_z * (t * t) - w_cur * 0.10))
            local_m = Vector((0.0, length * t, bend_z * (t * t) + w_cur * 0.07))
            local_r = Vector((w_cur * 0.5, length * t, bend_z * (t * t) - w_cur * 0.10))
        vl = bm.verts.new(origin + rot_mat @ local_l)
        vm = bm.verts.new(origin + rot_mat @ local_m)
        vr = bm.verts.new(origin + rot_mat @ local_r)
        rows.append((vl, vm, vr, t))

    um = (u0 + u1) * 0.5
    for j in range(segs_v):
        l0, m0, r0, t0 = rows[j]
        l1, m1, r1, t1 = rows[j + 1]
        va = v1 + (v0 - v1) * t0
        vb = v1 + (v0 - v1) * t1
        wa = w_top + (w_bot - w_top) * t0
        wb = w_top + (w_bot - w_top) * t1
        quads = [
            ((l0, m0, m1, l1), [(u0, va), (um, va), (um, vb), (u0, vb)], [wa, wa, wb, wb]),
            ((m0, r0, r1, m1), [(um, va), (u1, va), (u1, vb), (um, vb)], [wa, wa, wb, wb]),
        ]
        for verts, uvs, ws in quads:
            try:
                f = bm.faces.new(verts)
                f.material_index = mat_idx
                f.smooth = True
                for loop, uv, w in zip(f.loops, uvs, ws):
                    loop[uv_layer].uv = uv
                    # Encode wind tip weight in R and radial canopy depth AO (0.52..1.0) in G!
                    rad_ao = min(1.0, max(0.52, 0.50 + 0.19 * (loop.vert.co - Vector((0.0, 0.0, 3.2))).length))
                    loop[vcol_layer] = (w, rad_ao, 0.0, 1.0)
            except ValueError:
                pass


def add_sculpted_rock(bm: bmesh.types.BMesh, uv_layer, vcol_layer, center: Vector, scale: Vector, seed: int, mat_idx: int, smooth: bool = False) -> None:
    br = bmesh.new()
    bmesh.ops.create_icosphere(br, subdivisions=3, radius=1.0)
    for v in br.verts:
        p = v.co
        d = (
            1.0
            + 0.24 * math.sin(p.x * 3.6 + seed * 1.7) * math.cos(p.z * 4.3 + seed)
            + 0.14 * math.cos(p.y * 5.8 - seed * 0.9)
            + 0.08 * math.sin((p.x + p.y + p.z) * 7.2)
        )
        v.co = Vector((p.x * scale.x * d + center.x, p.y * scale.y * d + center.y, max(-0.14, p.z * scale.z * d + center.z)))
    vmap = {v.index: bm.verts.new(v.co) for v in br.verts}
    for f in br.faces:
        try:
            nf = bm.faces.new([vmap[v.index] for v in f.verts])
            nf.material_index = mat_idx
            nf.smooth = smooth
            for loop in nf.loops:
                co = loop.vert.co
                loop[uv_layer].uv = (co.x * 0.45 + 0.5, co.z * 0.45 + co.y * 0.25 + 0.5)
                loop[vcol_layer] = (0.0, 0.0, 0.0, 1.0)
        except ValueError:
            pass
    br.free()


def pick_quad_tile(rng: random.Random, pad: float = 0.015) -> tuple[float, float, float, float]:
    qi = rng.randint(0, 3)
    col = qi % 2
    row = qi // 2
    return (col * 0.5 + pad, row * 0.5 + pad, (col + 1) * 0.5 - pad, (row + 1) * 0.5 - pad)


def build_willow(tex_path: Path) -> bpy.types.Object:
    rng = random.Random(20261130)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vcol_layer = bm.loops.layers.color.new("Col")

    # Smooth 9-point leaning gnarled willow trunk with organic flared base
    trunk_pts = bezier_quad(Vector((0.0, 0.0, -0.15)), Vector((0.46, 0.18, 2.05)), Vector((0.76, -0.08, 4.10)), 9)
    trunk_r = [0.48, 0.36, 0.30, 0.26, 0.23, 0.21, 0.18, 0.15, 0.11]
    add_tube(bm, uv_layer, trunk_pts, trunk_r, sides=10, mat_idx=0, vcol_layer=vcol_layer, vcol_weights=[0.0] * 9)

    # Low subtle organic root mounds (no stiff tent-peg cones)
    for ri in range(4):
        ang = ri * (2.0 * math.pi / 4.0) + rng.uniform(-0.25, 0.25)
        rpts = bezier_quad(
            Vector((math.cos(ang) * 0.22, math.sin(ang) * 0.22, 0.38)),
            Vector((math.cos(ang) * 0.45, math.sin(ang) * 0.45, 0.12)),
            Vector((math.cos(ang) * 0.72, math.sin(ang) * 0.72, -0.12)),
            5,
        )
        add_tube(bm, uv_layer, rpts, [0.16, 0.13, 0.10, 0.07, 0.04], sides=6, mat_idx=0, vcol_layer=vcol_layer, vcol_weights=[0.0] * 5)

    # 6 Smooth 8-point Bezier arching main limbs + 18 smooth secondary boughs
    card_anchors: list[tuple[Vector, float]] = []
    for bi in range(6):
        ang = bi * (2.0 * math.pi / 6.0) + rng.uniform(-0.22, 0.22)
        base = trunk_pts[6 if bi < 4 else 8]
        reach = rng.uniform(2.2, 2.95)
        peak_z = rng.uniform(5.45, 6.45)
        dir2 = Vector((math.cos(ang), math.sin(ang), 0.0))
        lpts = bezier_quad(
            base,
            base + dir2 * (reach * 0.55) + Vector((0, 0, peak_z - base.z + 0.55)),
            base + dir2 * reach + Vector((0, 0, (peak_z - base.z) * 0.65)),
            8,
        )
        lrads = [0.12 * (1.0 - 0.85 * (i / 7.0)) for i in range(8)]
        lws = [0.02 + 0.16 * (i / 7.0) for i in range(8)]
        add_tube(bm, uv_layer, lpts, lrads, sides=7, mat_idx=0, vcol_layer=vcol_layer, vcol_weights=lws)
        for idx in (3, 5, 7):
            card_anchors.append((lpts[idx] + Vector((0, 0, 0.15)), ang))

        for si in range(3):
            sub_ang = ang + (si - 1) * 0.50 + rng.uniform(-0.16, 0.16)
            sdir = Vector((math.cos(sub_ang), math.sin(sub_ang), 0.0))
            s0 = lpts[3 + si]
            spts = bezier_quad(
                s0,
                s0 + sdir * rng.uniform(0.65, 1.05) + Vector((0, 0, rng.uniform(0.35, 0.72))),
                s0 + sdir * rng.uniform(1.35, 2.05) + Vector((0, 0, rng.uniform(-0.25, 0.15))),
                6,
            )
            srads = [0.055 * (1.0 - 0.75 * (i / 5.0)) for i in range(6)]
            add_tube(bm, uv_layer, spts, srads, sides=5, mat_idx=0, vcol_layer=vcol_layer, vcol_weights=[0.10] * 6)
            card_anchors.append((spts[3] + Vector((0, 0, 0.16)), sub_ang))
            card_anchors.append((spts[5] + Vector((0, 0, 0.08)), sub_ang))

    # Rich 28-point crown-cap foliage blanket concealing all upper forks cleanly
    crown_center = Vector((0.76, -0.06, 6.20))
    for ti in range(28):
        ang = ti * (2.0 * math.pi / 28.0) + rng.uniform(-0.18, 0.18)
        rad = rng.uniform(0.20, 2.10)
        z_off = 0.55 * (1.0 - rad / 2.4) + rng.uniform(-0.25, 0.25)
        card_anchors.append((crown_center + Vector((math.cos(ang) * rad, math.sin(ang) * rad, z_off)), ang))

    # Hang 5-segment tapered graceful willow curtain cards (3-way crossed for lush volumetric canopy!)
    for anchor, ang in card_anchors:
        for pair in range(3):
            yaw = ang + pair * (math.pi / 3.0) + rng.uniform(-0.28, 0.28)
            pitch = rng.uniform(-0.14, 0.14)
            rot = Euler((pitch, 0.0, yaw), "XYZ").to_matrix()
            w = rng.uniform(1.18, 1.65)
            h = min(rng.uniform(2.1, 3.35), max(1.45, anchor.z - 1.15))
            offset = Vector((rng.uniform(-0.26, 0.26), rng.uniform(-0.26, 0.26), rng.uniform(-0.10, 0.16)))
            add_curved_card(
                bm, uv_layer, vcol_layer,
                origin=anchor + offset,
                rot_mat=rot,
                width=w,
                length=h,
                bend_z=rng.uniform(0.18, 0.40),
                segs_v=5,
                uv_tile=pick_quad_tile(rng),
                w_top=0.14,
                w_bot=1.0,
                mat_idx=1,
                droop_down=True,
                taper_bottom=0.28,
            )

    mesh = bpy.data.meshes.new("WuxiaWillowV2Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("WuxiaWillowV2", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_image_pbr_material("WillowBark", FOLIAGE_TEX_DIR / "willow_bark.png", 0.90))
    obj.data.materials.append(make_foliage_card_material("WillowLeafCards", tex_path))
    return obj


def build_bamboo(tex_path: Path) -> bpy.types.Object:
    rng = random.Random(20261131)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vcol_layer = bm.loops.layers.color.new("Col")

    # 3 Sculpted subdiv=3 craggy dark mossy garden stones
    for si in range(3):
        ang = si * 2.1 + 0.4
        ox, oy = math.cos(ang) * rng.uniform(0.32, 0.62), math.sin(ang) * rng.uniform(0.32, 0.62)
        add_sculpted_rock(bm, uv_layer, vcol_layer, Vector((ox, oy, 0.24)), Vector((rng.uniform(0.45, 0.68), rng.uniform(0.42, 0.64), rng.uniform(0.28, 0.46))), si + 10, mat_idx=2, smooth=False)

    # 11 Slender Segmented Jade Bamboo Culms anchored cleanly at z=+0.08
    n_culms = 11
    for ci in range(n_culms):
        ang = ci * (2.0 * math.pi / n_culms) + rng.uniform(-0.22, 0.22)
        base_r = rng.uniform(0.18, 0.80) if ci > 0 else 0.06
        bx, by = math.cos(ang) * base_r, math.sin(ang) * base_r
        height = rng.uniform(4.4, 6.5)
        lean = rng.uniform(0.42, 1.15)
        base_rad = rng.uniform(0.050, 0.068)

        n_segs = 12
        pts, rads, ws = [], [], []
        for s in range(n_segs + 1):
            t = s / n_segs
            bend = lean * (t * t)
            pts.append(Vector((bx + math.cos(ang) * bend, by + math.sin(ang) * bend, 0.06 + height * t)))
            r = base_rad * (1.0 - 0.62 * t) * (1.14 if (s % 2 == 1 and 0 < s < n_segs) else 1.0)
            rads.append(r)
            ws.append(t * t * 0.45)

        add_tube(bm, uv_layer, pts, rads, sides=7, mat_idx=0, vcol_layer=vcol_layer, vcol_weights=ws)

        # Clamped strictly below culm tip (s in 5..n_segs-1, z <= pts[-1].z - 0.22) so ZERO detached floating tufts!
        max_z = pts[-1].z - 0.22
        for s in range(5, n_segs):
            anchor = pts[s]
            t = s / n_segs
            for k in range(2 if s < n_segs - 1 else 3):
                cyaw = ang + rng.uniform(-1.5, 1.5) + k * 2.1
                cpitch = rng.uniform(-0.30, 0.24)
                croll = rng.uniform(-0.40, 0.40)
                rot = Euler((cpitch, croll, cyaw), "XYZ").to_matrix()
                cw = rng.uniform(0.95, 1.42) * (0.85 + 0.30 * (1.0 - t))
                cl = rng.uniform(0.92, 1.38)
                a_clamped = Vector((anchor.x, anchor.y, min(anchor.z, max_z)))
                add_curved_card(
                    bm, uv_layer, vcol_layer,
                    origin=a_clamped,
                    rot_mat=rot,
                    width=cw,
                    length=cl,
                    bend_z=-rng.uniform(0.20, 0.38),
                    segs_v=2,
                    uv_tile=pick_quad_tile(rng),
                    w_top=0.28 * t,
                    w_bot=min(1.0, 0.55 + 0.45 * t),
                    mat_idx=1,
                    droop_down=False,
                )

    mesh = bpy.data.meshes.new("WuxiaBambooV2Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("WuxiaBambooV2", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_image_pbr_material("BambooCulm", FOLIAGE_TEX_DIR / "bamboo_culm.png", 0.56))
    obj.data.materials.append(make_foliage_card_material("BambooLeafCards", tex_path))
    obj.data.materials.append(make_image_pbr_material("MossyTaihuRock", FOLIAGE_TEX_DIR / "taihu_rock.png", 0.92))
    return obj


def build_pine_rock(tex_path: Path) -> bpy.types.Object:
    rng = random.Random(20261132)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vcol_layer = bm.loops.layers.color.new("Col")

    # 1. Sculpted subdiv=3 craggy weathered Taihu Scholar Rock base
    rock_specs = [
        (Vector((0.0, 0.0, 0.55)), Vector((1.12, 0.84, 0.72))),
        (Vector((-0.78, 0.25, 0.42)), Vector((0.72, 0.62, 0.54))),
        (Vector((0.84, -0.22, 0.38)), Vector((0.68, 0.55, 0.48))),
        (Vector((-0.24, -0.34, 1.05)), Vector((0.54, 0.46, 0.56))),
    ]
    for idx, (pos, scl) in enumerate(rock_specs):
        add_sculpted_rock(bm, uv_layer, vcol_layer, pos, scl, idx + 30, mat_idx=2, smooth=False)

    # 2. Smooth 10-point S-curved Huangshan Welcoming Pine Trunk
    trunk_pts = [
        Vector((0.05, 0.0, 0.42)),
        Vector((-0.14, 0.10, 0.92)),
        Vector((-0.36, 0.14, 1.48)),
        Vector((-0.44, 0.10, 2.02)),
        Vector((-0.26, 0.02, 2.58)),
        Vector((0.02, -0.06, 3.10)),
        Vector((0.28, -0.08, 3.55)),
        Vector((0.46, -0.02, 3.95)),
        Vector((0.42, 0.08, 4.28)),
        Vector((0.30, 0.12, 4.52)),
    ]
    trunk_r = [0.34, 0.28, 0.24, 0.21, 0.18, 0.16, 0.13, 0.10, 0.075, 0.048]
    add_tube(bm, uv_layer, trunk_pts, trunk_r, sides=9, mat_idx=0, vcol_layer=vcol_layer, vcol_weights=[0.0] * 10)

    # 3. 7 Smooth curved welcoming boughs + 140 lush overlapping cloud-tier pine needle fans
    bough_specs = [
        (3, 18.0, 2.50, 0.22, 1.25),
        (4, 150.0, 1.90, 0.30, 1.08),
        (5, -55.0, 1.72, 0.24, 1.04),
        (6, 35.0, 2.12, 0.28, 1.18),
        (6, -135.0, 1.75, 0.32, 1.05),
        (8, 105.0, 1.52, 0.30, 1.00),
        (9, -20.0, 1.32, 0.26, 1.14),
    ]
    for idx, deg, reach, dz, pscl in bough_specs:
        ang = math.radians(deg)
        d2 = Vector((math.cos(ang), math.sin(ang), 0.0))
        b0 = trunk_pts[idx]
        bpts = bezier_quad(b0, b0 + d2 * (reach * 0.52) + Vector((0, 0, dz * 0.65 + 0.18)), b0 + d2 * reach + Vector((0, 0, dz)), 6)
        brads = [0.10 * (1.0 - 0.72 * (i / 5.0)) for i in range(6)]
        add_tube(bm, uv_layer, bpts, brads, sides=6, mat_idx=0, vcol_layer=vcol_layer, vcol_weights=[0.02] * 6)

        # 20 lush varied overlapping pine needle fan cards per bough (= 140 total!)
        for _k in range(20):
            u = rng.uniform(0.32, 1.10)
            i0 = min(4, int(u * 4.5))
            base_c = bpts[i0].lerp(bpts[i0 + 1], rng.uniform(0.0, 1.0)) + Vector((rng.uniform(-0.62, 0.62) * pscl, rng.uniform(-0.62, 0.62) * pscl, rng.uniform(-0.16, 0.36)))
            cyaw = rng.uniform(0.0, 2.0 * math.pi)
            cpitch = rng.uniform(-0.42, 0.42)
            croll = rng.uniform(-0.32, 0.32)
            rot = Euler((cpitch, croll, cyaw), "XYZ").to_matrix()
            w = rng.uniform(0.95, 1.38) * pscl
            l = rng.uniform(0.88, 1.28) * pscl
            add_curved_card(
                bm, uv_layer, vcol_layer,
                origin=base_c,
                rot_mat=rot,
                width=w,
                length=l,
                bend_z=-rng.uniform(0.12, 0.24),
                segs_v=2,
                uv_tile=pick_quad_tile(rng, pad=0.01),
                w_top=0.08,
                w_bot=0.40,
                mat_idx=1,
                droop_down=False,
            )

    mesh = bpy.data.meshes.new("WuxiaPineRockV2Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("WuxiaPineRockV2", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_image_pbr_material("PineBark", FOLIAGE_TEX_DIR / "pine_bark.png", 0.90))
    obj.data.materials.append(make_foliage_card_material("PineNeedleCards", tex_path))
    obj.data.materials.append(make_image_pbr_material("TaihuScholarRock", FOLIAGE_TEX_DIR / "taihu_rock.png", 0.92))
    return obj


def export_and_render(obj: bpy.types.Object, out_name: str) -> dict:
    OUT_GLB_DIR.mkdir(parents=True, exist_ok=True)
    TURNTABLE_DIR.mkdir(parents=True, exist_ok=True)

    bpy.context.view_layer.update()
    corners = [obj.matrix_world @ Vector(b) for b in obj.bound_box]
    min_z = min(c.z for c in corners)
    max_z = max(c.z for c in corners)
    obj.location.z -= min_z
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons if len(p.vertices) >= 3)
    glb_path = OUT_GLB_DIR / f"{out_name}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=True,
        export_attributes=True,
    )

    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = eng
            break
        except Exception:
            continue
    scene.render.resolution_x = 768
    scene.render.resolution_y = 768
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.76, 0.80, 0.82, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    sun_d = bpy.data.lights.new("Sun", type="SUN")
    sun_d.energy = 3.2
    sun_o = bpy.data.objects.new("Sun", sun_d)
    sun_o.rotation_euler = (math.radians(48), math.radians(15), math.radians(-35))
    bpy.context.collection.objects.link(sun_o)

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 48.0
    cam_o = bpy.data.objects.new("Cam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    scene.camera = cam_o

    h = max_z - min_z
    target = Vector((0.0, 0.0, h * 0.48))
    dist = max(7.0, h * 1.65)
    cam_o.location = Vector((dist * 0.72, -dist * 0.72, h * 0.65))
    cam_o.rotation_euler = (target - cam_o.location).normalized().to_track_quat("-Z", "Y").to_euler()

    shot_path = TURNTABLE_DIR / f"{out_name}_preview.png"
    scene.render.filepath = str(shot_path)
    bpy.ops.render.render(write_still=True)

    return {"name": out_name, "glb": str(glb_path), "preview": str(shot_path), "tris": tris, "height_m": round(h, 2)}


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--willow-tex", required=True)
    ap.add_argument("--bamboo-tex", required=True)
    ap.add_argument("--pine-tex", required=True)
    args = ap.parse_args(argv)

    results = []
    for builder, tex, out_name in [
        (build_willow, Path(args.willow_tex), "wuxia_willow_v2"),
        (build_bamboo, Path(args.bamboo_tex), "wuxia_bamboo_v2"),
        (build_pine_rock, Path(args.pine_tex), "wuxia_pine_rock_v2"),
    ]:
        clear_scene()
        obj = builder(tex)
        results.append(export_and_render(obj, out_name))

    rep = PROJECT_ROOT / "deliverables" / "foliage_v2_report.json"
    rep.parent.mkdir(parents=True, exist_ok=True)
    rep.write_text(json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8")
    print("FOLIAGE_V2_BUILT:", json.dumps(results, ensure_ascii=False))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Blender 5.2.1 Next-Gen PBR & Normal-Map Post-Processor for all 12 Wuxia HD-2D GLBs.

For each available raw asset (`hy3d_<name>_raw.glb`):
  1. Imports into clean Blender scene, merges meshes into one object.
  2. Auto-scales to real-world Wuxia Jianghu architectural scale, centers X/Y, grounds min_Z = 0.0.
  3. Preserves original clean geometry (no destructive auto-decimation tearing thin clay roof tiles)
     and recalculates outward normals.
  4. Wires upgraded 2048x2048 PBR maps (`raw_colab/pbr_maps/<name>_{albedo,normal,roughness}.png`)
     directly into Principled BSDF (Base Color + Tangent-Space Normal Map + Non-Color Roughness)
     so roof tiles, wood grain, and stone reliefs catch Godot directional sun & lantern speculars.
  5. Applies zero-bleed 3D-mesh-face canopy fix for `wuxia_pine_rock` (z >= 81% height only).
  6. Exports game-ready GLB to `godot_project/assets/models/<name>.glb` and renders 640x640
     Front-3/4 + 90-deg Side turntable PNGs for mandatory 2D-vs-3D recognition gate.
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = PROJECT_ROOT / "raw_colab"
PBR_DIR = RAW_DIR / "pbr_maps"
OUT_GLB_DIR = PROJECT_ROOT / "godot_project" / "assets" / "models"
TURNTABLE_DIR = PROJECT_ROOT / "deliverables" / "turntables"
REPORT_PATH = PROJECT_ROOT / "deliverables" / "blender_clean_report.json"

SPECS = [
    # Original 4 pilot landmarks
    {"name": "wuxia_inn", "target_height_m": 8.6, "normal_str": 0.95, "fix_top_white": False},
    {"name": "wuxia_pavilion", "target_height_m": 5.8, "normal_str": 0.90, "fix_top_white": False},
    {"name": "wuxia_paifang", "target_height_m": 6.6, "normal_str": 1.05, "fix_top_white": False},
    {"name": "wuxia_pine_rock", "target_height_m": 4.8, "normal_str": 0.85, "fix_top_white": True},
    # Town expansion Batch 1 (4 architectural modules)
    {"name": "wuxia_bridge", "target_height_m": 3.4, "normal_str": 1.10, "fix_top_white": False},
    {"name": "wuxia_wuguan", "target_height_m": 7.6, "normal_str": 1.00, "fix_top_white": False},
    {"name": "wuxia_house_a", "target_height_m": 8.2, "normal_str": 1.00, "fix_top_white": False},
    {"name": "wuxia_shop", "target_height_m": 5.2, "normal_str": 0.95, "fix_top_white": False},
    # Town expansion Batch 2 (4 landscape & atmosphere props — gentle decimation on high-instance foliage/lanterns for 100+ FPS!)
    {"name": "wuxia_bamboo_clump", "target_height_m": 6.4, "normal_str": 0.70, "fix_top_white": False, "decimate_tris": 6500},
    {"name": "wuxia_willow", "target_height_m": 7.4, "normal_str": 0.75, "fix_top_white": False, "decimate_tris": 7500},
    {"name": "wuxia_lantern_post", "target_height_m": 3.1, "normal_str": 0.95, "fix_top_white": False, "decimate_tris": 4800},
    {"name": "wuxia_dock_boat", "target_height_m": 2.2, "normal_str": 0.95, "fix_top_white": False},
]


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_world_bbox(objs):
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for obj in objs:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    return mins, maxs


def count_tris(obj) -> int:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = eval_obj.to_mesh()
    mesh.calc_loop_triangles()
    n = len(mesh.loop_triangles)
    eval_obj.to_mesh_clear()
    return n


def wire_upgraded_pbr_material(obj, name: str, normal_str: float) -> tuple[bool, Path | None]:
    alb_p = PBR_DIR / f"{name}_albedo.png"
    nrm_p = PBR_DIR / f"{name}_normal.png"
    rgh_p = PBR_DIR / f"{name}_roughness.png"
    if not (alb_p.exists() and nrm_p.exists() and rgh_p.exists()):
        return False, None

    mat = bpy.data.materials.new(f"mat_{name}_pbr")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (480, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (160, 0)
    bsdf.inputs["Metallic"].default_value = 0.04
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Albedo (sRGB)
    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.location = (-360, 260)
    im_alb = bpy.data.images.load(str(alb_p), check_existing=False)
    im_alb.colorspace_settings.name = "sRGB"
    im_alb.pack()
    tex_alb.image = im_alb
    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness (Non-Color)
    tex_rgh = nt.nodes.new("ShaderNodeTexImage")
    tex_rgh.location = (-360, -20)
    im_rgh = bpy.data.images.load(str(rgh_p), check_existing=False)
    im_rgh.colorspace_settings.name = "Non-Color"
    im_rgh.pack()
    tex_rgh.image = im_rgh
    nt.links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    # Normal Map (Non-Color -> Tangent Space NormalMap)
    tex_nrm = nt.nodes.new("ShaderNodeTexImage")
    tex_nrm.location = (-440, -320)
    im_nrm = bpy.data.images.load(str(nrm_p), check_existing=False)
    im_nrm.colorspace_settings.name = "Non-Color"
    im_nrm.pack()
    tex_nrm.image = im_nrm

    nrm_node = nt.nodes.new("ShaderNodeNormalMap")
    nrm_node.location = (-120, -320)
    nrm_node.space = "TANGENT"
    nrm_node.inputs["Strength"].default_value = normal_str
    nt.links.new(tex_nrm.outputs["Color"], nrm_node.inputs["Color"])
    nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

    obj.data.materials.clear()
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.material_index = 0
    return True, alb_p


def fix_pine_crown_3d_faces(obj, alb_p: Path) -> int:
    """Reassign strictly top-canopy white-bleed polygons (z >= 81% height) to a matte pine material."""
    if not obj.data.uv_layers.active:
        return 0
    import numpy as np
    im = bpy.data.images.load(str(alb_p), check_existing=True)
    w, h = im.size[0], im.size[1]
    px = np.empty(w * h * 4, dtype=np.float32)
    im.pixels.foreach_get(px)
    rgb = px.reshape((h, w, 4))[..., :3]

    uv_layer = obj.data.uv_layers.active.data
    verts = obj.data.vertices
    mins_c, maxs_c = get_world_bbox([obj])
    z_strict = mins_c.z + (maxs_c.z - mins_c.z) * 0.81

    pine_mat = bpy.data.materials.new("PineCrownFix")
    pine_mat.use_nodes = True
    bsdf = pine_mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.048, 0.118, 0.056, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.88
        bsdf.inputs["Metallic"].default_value = 0.0
    obj.data.materials.append(pine_mat)
    pine_slot = len(obj.data.materials) - 1

    fixed = 0
    for poly in obj.data.polygons:
        avg_z = sum(verts[obj.data.loops[li].vertex_index].co.z for li in poly.loop_indices) / len(poly.loop_indices)
        if avg_z < z_strict:
            continue
        us = [uv_layer[li].uv.x for li in poly.loop_indices]
        vs = [uv_layer[li].uv.y for li in poly.loop_indices]
        ix = max(0, min(w - 1, int(((sum(us) / len(us)) % 1.0) * (w - 1))))
        iy = max(0, min(h - 1, int(((sum(vs) / len(vs)) % 1.0) * (h - 1))))
        c = rgb[iy, ix]
        lum = float(0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])
        sat = float((max(c[0], c[1], c[2]) - min(c[0], c[1], c[2])) / max(max(c[0], c[1], c[2]), 1e-4))
        if lum > 0.36 and sat < 0.26:
            poly.material_index = pine_slot
            fixed += 1
    return fixed


def render_turntable(obj, out_front: Path, out_side: Path) -> None:
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = eng
            break
        except Exception:
            continue
    if scene.render.engine == "CYCLES":
        scene.cycles.device = "CPU"
        scene.cycles.samples = 24
    elif hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 24

    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items] else "Standard"

    world = bpy.data.worlds.new("StudioWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.85, 0.87, 0.88, 1.0)
    bg.inputs[1].default_value = 0.72
    scene.world = world

    mins, maxs = get_world_bbox([obj])
    center = (mins + maxs) * 0.5
    size = maxs - mins
    radius = max(size.x, size.y, size.z) * 0.58

    key_data = bpy.data.lights.new("KeySun", type="SUN")
    key_data.energy = 2.9
    key_data.color = (1.0, 0.93, 0.82)
    key_obj = bpy.data.objects.new("KeySun", key_data)
    scene.collection.objects.link(key_obj)
    key_obj.rotation_euler = (math.radians(46), math.radians(12), math.radians(-35))

    fill_data = bpy.data.lights.new("FillSun", type="SUN")
    fill_data.energy = 0.95
    fill_data.color = (0.74, 0.86, 1.0)
    fill_obj = bpy.data.objects.new("FillSun", fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = (math.radians(55), math.radians(-10), math.radians(145))

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    def look_at(cam, target: Vector):
        direction = target - cam.location
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    dist = radius * 3.15
    elev = math.radians(24.0)

    for az_deg, out_p in [(-30.0, out_front), (60.0, out_side)]:
        az = math.radians(az_deg)
        cam_obj.location = Vector((
            center.x + dist * math.cos(elev) * math.sin(az),
            center.y - dist * math.cos(elev) * math.cos(az),
            center.z + dist * math.sin(elev),
        ))
        look_at(cam_obj, center)
        scene.render.filepath = str(out_p)
        bpy.ops.render.render(write_still=True)


def process_one(spec: dict) -> dict | None:
    name = spec["name"]
    src_path = RAW_DIR / f"hy3d_{name}_raw.glb"
    if not src_path.exists():
        return None

    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(src_path))
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not mesh_objs:
        return {"name": name, "status": "no_mesh"}

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name

    raw_tris = count_tris(obj)
    mins, maxs = get_world_bbox([obj])
    cur_h = max(1e-4, maxs.z - mins.z)
    scale_f = spec["target_height_m"] / cur_h
    obj.scale = (scale_f, scale_f, scale_f)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    mins, maxs = get_world_bbox([obj])
    cx = (mins.x + maxs.x) * 0.5
    cy = (mins.y + maxs.y) * 0.5
    obj.location = (-cx, -cy, -mins.z)
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    dec_target = int(spec.get("decimate_tris", 0))
    if dec_target > 0 and raw_tris > dec_target:
        mod = obj.modifiers.new("DecimateProp", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(0.20, min(0.95, dec_target / float(raw_tris)))
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()

    pbr_wired, alb_p = wire_upgraded_pbr_material(obj, name, float(spec.get("normal_str", 0.95)))
    crown_fixed = 0
    if spec.get("fix_top_white") and alb_p is not None:
        crown_fixed = fix_pine_crown_3d_faces(obj, alb_p)

    final_tris = count_tris(obj)
    mins, maxs = get_world_bbox([obj])
    dims = maxs - mins

    OUT_GLB_DIR.mkdir(parents=True, exist_ok=True)
    out_glb = OUT_GLB_DIR / f"{name}.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=str(out_glb),
        export_format="GLB",
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )

    TURNTABLE_DIR.mkdir(parents=True, exist_ok=True)
    out_front = TURNTABLE_DIR / f"{name}_front.png"
    out_side = TURNTABLE_DIR / f"{name}_side.png"
    render_turntable(obj, out_front, out_side)

    return {
        "name": name,
        "status": "ok",
        "pbr_2048_normal": pbr_wired,
        "crown_fixed_faces": crown_fixed,
        "raw_tris": raw_tris,
        "final_tris": final_tris,
        "dims_m": [round(dims.x, 2), round(dims.y, 2), round(dims.z, 2)],
        "min_z": round(mins.z, 4),
        "out_glb": str(out_glb),
    }


def main() -> None:
    only = set()
    if "--" in sys.argv:
        extra = sys.argv[sys.argv.index("--") + 1 :]
        if extra:
            only = {x.strip() for x in extra[0].split(",") if x.strip()}
    existing = {}
    if REPORT_PATH.exists():
        try:
            for r in json.loads(REPORT_PATH.read_text(encoding="utf-8")):
                existing[r["name"]] = r
        except Exception:
            pass
    for spec in SPECS:
        if only and spec["name"] not in only:
            continue
        info = process_one(spec)
        if info:
            existing[info["name"]] = info
            print(json.dumps(info, ensure_ascii=False), flush=True)
    REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    ordered = [existing[s["name"]] for s in SPECS if s["name"] in existing]
    REPORT_PATH.write_text(json.dumps(ordered, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"SAVED REPORT ({len(ordered)} assets): {REPORT_PATH}", flush=True)


if __name__ == "__main__":
    main()

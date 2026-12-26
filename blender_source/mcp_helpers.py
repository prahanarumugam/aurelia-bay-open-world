import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"

def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)
    for c in list(bpy.data.collections):
        if c != bpy.context.scene.collection:
            bpy.data.collections.remove(c)

def make_mat(name, color, metallic=0.0, roughness=0.45, clearcoat=0.0, emission=None, emission_strength=0.0, alpha=1.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, alpha)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = clearcoat
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.06
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
    return mat

def make_tex_mat(name, tex_rel_path, roughness=0.55, metallic=0.0, alpha_cutout=False, repeat=1.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    abs_path = os.path.join(ROOT, tex_rel_path.replace("/", os.sep))
    if os.path.exists(abs_path):
        tex = nt.nodes.new("ShaderNodeTexImage")
        img = bpy.data.images.load(abs_path, check_existing=True)
        tex.image = img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_cutout:
            nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return mat

def add_box(bm, center, size, rot=(0, 0, 0), mat_idx=0, bevel=0.0):
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    bmesh.ops.scale(b, vec=size, verts=b.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(b, geom=list(b.edges), offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    m = Matrix.Translation(center) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
    bmesh.ops.transform(b, matrix=m, verts=b.verts)
    for f in b.faces:
        f.material_index = mat_idx
        f.smooth = (bevel > 0.0)
    me = bpy.data.meshes.new("_tmp")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)

def add_cyl(bm, center, r1, depth, r2=None, segs=20, rot=(0, 0, 0), mat_idx=0, smooth=True):
    if r2 is None:
        r2 = r1
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    m = Matrix.Translation(center) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
    bmesh.ops.transform(b, matrix=m, verts=b.verts)
    for f in b.faces:
        f.material_index = mat_idx
        f.smooth = smooth
    me = bpy.data.meshes.new("_tmp")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)

def add_uv_quad(bm, uv_layer, p0, p1, p2, p3, mat_idx=0, double_sided=True):
    verts = [bm.verts.new(p) for p in (p0, p1, p2, p3)]
    f = bm.faces.new(verts)
    f.material_index = mat_idx
    f.smooth = False
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(f.loops, uvs):
        loop[uv_layer].uv = uv
    if double_sided:
        # Slight normal offset back face to avoid z-fighting while remaining crisp from rear
        n = f.normal.copy()
        if n.length > 1e-6:
            n.normalize()
        else:
            n = Vector((0, 1, 0))
        bverts = [bm.verts.new(Vector(p) - n * 0.008) for p in (p3, p2, p1, p0)]
        fb = bm.faces.new(bverts)
        fb.material_index = mat_idx
        fb.smooth = False
        buvs = [(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)]
        for loop, uv in zip(fb.loops, buvs):
            loop[uv_layer].uv = uv

def add_wheel(bm, x, y, r, w, tire_idx, rim_idx, dark_idx, brake_idx):
    add_cyl(bm, (x, y, r), r, w, segs=24, rot=(0, math.pi / 2, 0), mat_idx=tire_idx)
    side = 1.0 if x > 0 else -1.0
    add_cyl(bm, (x + side * w * 0.26, y, r), r * 0.64, w * 0.52, segs=20, rot=(0, math.pi / 2, 0), mat_idx=dark_idx)
    add_cyl(bm, (x + side * w * 0.46, y, r), r * 0.58, w * 0.14, segs=20, rot=(0, math.pi / 2, 0), mat_idx=rim_idx)
    add_cyl(bm, (x + side * w * 0.30, y, r), r * 0.38, w * 0.08, segs=16, rot=(0, math.pi / 2, 0), mat_idx=brake_idx)
    add_cyl(bm, (x + side * w * 0.50, y, r), r * 0.14, w * 0.12, segs=12, rot=(0, math.pi / 2, 0), mat_idx=rim_idx)
    for i in range(7):
        a = i * 2.0 * math.pi / 7.0
        sy = y + math.cos(a) * r * 0.34
        sz = r + math.sin(a) * r * 0.34
        add_box(bm, (x + side * w * 0.48, sy, sz), (0.035, 0.045, r * 0.56), rot=(a - math.pi / 2, 0, 0), mat_idx=rim_idx, bevel=0.008)

def apply_box_uvs(bm, scale=0.35, skip_mat_indices=None):
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    skip = set(skip_mat_indices or [])
    for f in bm.faces:
        if f.material_index in skip:
            continue
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for l in f.loops:
            co = l.vert.co
            if az >= ax and az >= ay:
                l[uv_layer].uv = (co.x * scale + 0.5, co.y * scale + 0.5)
            elif ax >= ay:
                l[uv_layer].uv = (co.y * scale + 0.5, co.z * scale)
            else:
                l[uv_layer].uv = (co.x * scale + 0.5, co.z * scale)
    return uv_layer

def finalize_export(name, bm, mats, category="vehicles", box_uv_scale=0.35, skip_uv_mats=None, recalc_normals=True):
    apply_box_uvs(bm, scale=box_uv_scale, skip_mat_indices=skip_uv_mats)
    if recalc_normals:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    src_dir = os.path.join(ROOT, "blender_source", category)
    out_dir = os.path.join(ROOT, "assets", category)
    os.makedirs(src_dir, exist_ok=True)
    os.makedirs(out_dir, exist_ok=True)
    blend_path = os.path.join(src_dir, f"{name}.blend")
    glb_path = os.path.join(out_dir, f"{name}.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format='GLB', export_yup=True, export_apply=True)
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    return (name, len(mesh.vertices), tris, os.path.getsize(glb_path))

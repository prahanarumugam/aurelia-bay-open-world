import bpy, bmesh, os

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"
blend = os.path.join(ROOT, "blender_source", "vehicles", "car_luxury_gt.blend")
bpy.ops.wm.open_mainfile(filepath=blend)

for o in bpy.data.objects:
    if o.type != 'MESH':
        continue
    me = o.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for l in f.loops:
            co = l.vert.co
            if az >= ax and az >= ay:
                l[uv].uv = (co.x * 0.35 + 0.5, co.y * 0.35 + 0.5)
            elif ax >= ay:
                l[uv].uv = (co.y * 0.35 + 0.5, co.z * 0.35)
            else:
                l[uv].uv = (co.x * 0.35 + 0.5, co.z * 0.35)
    bm.to_mesh(me)
    bm.free()

bpy.ops.wm.save_as_mainfile(filepath=blend)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "vehicles", "car_luxury_gt.glb"), export_format='GLB', export_yup=True, export_apply=True)

# Re-export LOD1 from the UV-fixed car_luxury_gt
bm = bmesh.new()
mats = []
mat_map = {}
for o in bpy.data.objects:
    if o.type != 'MESH':
        continue
    me = o.data.copy()
    me.transform(o.matrix_world)
    remap = {}
    for i, m in enumerate(me.materials):
        if m is None:
            continue
        if m.name not in mat_map:
            mat_map[m.name] = len(mats)
            mats.append(m)
        remap[i] = mat_map[m.name]
    tmp = bmesh.new()
    tmp.from_mesh(me)
    for f in tmp.faces:
        f.material_index = remap.get(f.material_index, 0)
    tmp.to_mesh(me)
    tmp.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)

lod_me = bpy.data.meshes.new("car_luxury_gt_lod1_Mesh")
bm.to_mesh(lod_me); bm.free()
for m in mats: lod_me.materials.append(m)
lod = bpy.data.objects.new("car_luxury_gt_lod1", lod_me)
bpy.context.scene.collection.objects.link(lod)
mod = lod.modifiers.new("Decimate_LOD1", 'DECIMATE')
mod.ratio = 0.42
dg = bpy.context.evaluated_depsgraph_get()
ev = lod.evaluated_get(dg)
final_me = bpy.data.meshes.new_from_object(ev)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
final_obj = bpy.data.objects.new("car_luxury_gt_lod1", final_me)
bpy.context.scene.collection.objects.link(final_obj)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "vehicles", "car_luxury_gt_lod1.glb"), export_format='GLB', export_yup=True, export_apply=True)
print("FIXED_GT_UVS_AND_LOD1:", len(final_me.vertices), sum(len(p.vertices)-2 for p in final_me.polygons))

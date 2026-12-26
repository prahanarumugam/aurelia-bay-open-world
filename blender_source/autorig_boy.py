import math
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parents[1]
IN_GLB = ROOT / "assets" / "characters" / "urw6es6e.glb"
OUT_GLB = ROOT / "assets" / "characters" / "boy_rigged.glb"
OUT_BLEND = ROOT / "blender_source" / "characters" / "boy_rigged.blend"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(IN_GLB))

# Gather mesh objects
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
if not meshes:
    raise RuntimeError("No mesh found in urw6es6e.glb")
mesh_obj = meshes[0]
bpy.context.view_layer.objects.active = mesh_obj
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Normalize the source mesh before fitting joints at measured body coordinates.
bbox = [mesh_obj.matrix_world @ Vector(c) for c in mesh_obj.bound_box]
min_x = min(v.x for v in bbox); max_x = max(v.x for v in bbox)
min_y = min(v.y for v in bbox); max_y = max(v.y for v in bbox)
min_z = min(v.z for v in bbox); max_z = max(v.z for v in bbox)
h = max_z - min_z
w = max_x - min_x
cx = (min_x + max_x) * 0.5
cy = (min_y + max_y) * 0.5
print(f"BOY BOUNDS: h={h:.3f} w={w:.3f} cx={cx:.3f} cy={cy:.3f} min_z={min_z:.3f} max_z={max_z:.3f}")

# Normalize height to 1.80m and ground feet at z=0
if h > 0.001:
    sc = 1.80 / h
    mesh_obj.location = Vector((-cx, -cy, -min_z))
    bpy.ops.object.transform_apply(location=True)
    mesh_obj.scale = (sc, sc, sc)
    bpy.ops.object.transform_apply(scale=True)

# Recompute exact normalized bounds
bbox = [mesh_obj.matrix_world @ Vector(c) for c in mesh_obj.bound_box]
min_z = min(v.z for v in bbox); max_z = max(v.z for v in bbox)
min_x = min(v.x for v in bbox); max_x = max(v.x for v in bbox)
H = max_z - min_z
print(f"NORM BOUNDS: H={H:.3f} X=[{min_x:.3f},{max_x:.3f}]")

# Build clean humanoid armature tailored to Boy's exact proportions
bpy.ops.object.armature_add(enter_editmode=True, location=(0, 0, 0))
arm_obj = bpy.context.active_object
arm_obj.name = "BoyArmature"
arm = arm_obj.data
for b in list(arm.edit_bones):
    arm.edit_bones.remove(b)

def bone(name, head, tail, parent=None, connect=False):
    b = arm.edit_bones.new(name)
    origin = Vector((0.125, 0.072, 0))
    b.head = Vector(head) - origin
    b.tail = Vector(tail) - origin
    if parent:
        b.parent = parent
        b.use_connect = connect
    return b

b_hips = bone("Hips", (0.125, 0.065, 0.85), (0.125, 0.065, 1.02))
b_spine = bone("Spine", (0.125, 0.065, 1.02), (0.115, 0.095, 1.47), b_hips, True)
b_neck = bone("Neck", (0.115, 0.095, 1.47), (0.105, 0.10, 1.55), b_spine, True)
bone("Head", (0.105, 0.10, 1.55), (0.102, 0.085, 1.78), b_neck, True)

for side, shoulder, elbow, wrist, grip in (
    ("Left", (0.285, 0.10, 1.40), (0.385, 0.105, 1.13), (0.397, 0.005, 0.86), (0.39, -0.01, 0.77)),
    ("Right", (-0.05, 0.095, 1.40), (-0.135, 0.105, 1.13), (-0.19, 0.005, 0.86), (-0.205, -0.012, 0.78)),
):
    upper_arm = bone(side + "UpperArm", shoulder, elbow, b_spine)
    forearm = bone(side + "ForeArm", elbow, wrist, upper_arm, True)
    bone(side + "Hand", wrist, grip, forearm, True)

for side, hip, knee, ankle, toe in (
    ("Left", (0.222, 0.072, 0.83), (0.29, 0.133, 0.45), (0.32, 0.14, 0.112), (0.335, -0.043, 0.044)),
    ("Right", (0.027, 0.072, 0.83), (-0.020, 0.125, 0.45), (-0.061, 0.14, 0.112), (-0.12, -0.014, 0.044)),
):
    thigh = bone(side + "Thigh", hip, knee, b_hips)
    shin = bone(side + "Shin", knee, ankle, thigh, True)
    bone(side + "Foot", ankle, toe, shin, True)

bpy.ops.object.mode_set(mode='OBJECT')

def smoothstep(a, b, value):
    t = max(0.0, min(1.0, (value - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def hanging_accessories(mesh):
    # Weld coincident UV seam vertices while finding the disconnected parts
    # hanging below the tunic. The scabbard overlaps the left leg in projection.
    roots = {}
    welded = {}

    def find(index):
        while roots[index] != index:
            roots[index] = roots[roots[index]]
            index = roots[index]
        return index

    for vertex in mesh.vertices:
        if vertex.co.z < 0.69:
            key = tuple(round(component, 5) for component in vertex.co)
            roots[vertex.index] = welded.setdefault(key, vertex.index)
    for edge in mesh.edges:
        a, b = edge.vertices
        if a in roots and b in roots:
            roots[find(a)] = find(b)

    components = {}
    for index in roots:
        components.setdefault(find(index), []).append(index)
    bindings = {}
    for indices in components.values():
        points = [mesh.vertices[index].co for index in indices]
        lowest = min(p.z for p in points)
        if 0.28 < lowest < 0.33 and min(p.x for p in points) < -0.45:
            bindings.update(dict.fromkeys(indices, "RightHand"))
        elif 0.34 < lowest < 0.40 and max(p.x for p in points) > 0.45:
            bindings.update(dict.fromkeys(indices, "Hips"))
    return bindings


def weights(x, y, z):
    side = "Left" if x >= 0.125 else "Right"
    arm_offset = abs(x - 0.125)
    arm_weight = smoothstep(0.158, 0.243, arm_offset)
    wrist = 1.0 - smoothstep(0.82, 0.97, z)
    if side == "Left":
        # The scabbard sits behind the wrist and forearm in the source mesh.
        # Carry poses expose pull-through if those vertices share arm weights.
        upper_arm = smoothstep(1.10, 1.30, z)
        arm_weight = smoothstep(0.202 - 0.044 * upper_arm, 0.233 + 0.010 * upper_arm, arm_offset)
        arm_weight *= 1.0 - smoothstep(0.148, 0.205, y)
    # These components extend below the waist independently of the legs.
    if 0.69 <= z < 0.79 and x < -0.345 + 0.58 * (z - 0.45):
        return {"RightHand": 1.0}
    if 0.69 <= z < 0.83 and x > 0.36 and y > 0.16:
        return {"Hips": 1.0}
    if z < 0.88:
        foot = 1.0 - smoothstep(0.25, 0.33, z)
        thigh = smoothstep(0.365, 0.525, z)
        # Blend the tunic into the pelvis and keep both legs separate below it.
        pelvis = smoothstep(0.68, 0.86, z)
        inner = 1.0 - smoothstep(0.0, 0.075, abs(x - 0.125))
        pelvis = max(pelvis, inner * smoothstep(0.64, 0.74, z))
        arm = smoothstep(0.70, 0.75, z) * arm_weight
        body = 1.0 - arm
        return {side + "Foot": body * foot, side + "Shin": body * (1.0 - foot - thigh),
                side + "Thigh": body * thigh * (1.0 - pelvis),
                "Hips": body * thigh * pelvis, side + "ForeArm": arm * (1.0 - wrist),
                side + "Hand": arm * wrist}

    if z > 1.43:
        head = smoothstep(1.47, 1.61, z)
        neck = smoothstep(1.43, 1.53, z)
        return {"Spine": 1.0 - neck, "Neck": neck * (1.0 - head), "Head": neck * head}

    elbow = smoothstep(1.05, 1.21, z)
    spine = smoothstep(0.90, 1.15, z)
    return {side + "UpperArm": arm_weight * elbow,
            side + "ForeArm": arm_weight * (1.0 - elbow) * (1.0 - wrist),
            side + "Hand": arm_weight * (1.0 - elbow) * wrist,
            "Spine": (1.0 - arm_weight) * spine, "Hips": (1.0 - arm_weight) * (1.0 - spine)}


groups = {b.name: mesh_obj.vertex_groups.new(name=b.name) for b in arm.bones}
accessories = hanging_accessories(mesh_obj.data)
for vertex in mesh_obj.data.vertices:
    accessory = accessories.get(vertex.index)
    vertex_weights = {accessory: 1.0} if accessory else weights(*vertex.co)
    for name, weight in vertex_weights.items():
        if weight > 0.00001:
            groups[name].add([vertex.index], weight, "REPLACE")

for vertex in mesh_obj.data.vertices:
    vertex.co.x -= 0.125
    vertex.co.y -= 0.072

mod = mesh_obj.modifiers.new("Armature", 'ARMATURE')
mod.object = arm_obj
mesh_obj.parent = arm_obj

# Bake crisp Idle, Walk, Run, and Jump skeletal animations!
bpy.context.view_layer.objects.active = arm_obj
bpy.ops.object.mode_set(mode='POSE')
for pb in arm_obj.pose.bones:
    pb.rotation_mode = 'QUATERNION'

def rot(bn, rx=0, ry=0, rz=0, f=1):
    pb = arm_obj.pose.bones[bn]
    world_rotation = (
        Quaternion((0, 0, 1), math.radians(ry))
        @ Quaternion((0, 1, 0), math.radians(rz))
        @ Quaternion((1, 0, 0), math.radians(rx))
    )
    rest_rotation = pb.bone.matrix_local.to_quaternion()
    pb.rotation_quaternion = rest_rotation.inverted() @ world_rotation @ rest_rotation
    pb.keyframe_insert(data_path="rotation_quaternion", frame=f)

def loc_hips(z=0, f=1):
    pb = arm_obj.pose.bones["Hips"]
    pb.location = pb.bone.matrix_local.to_quaternion().inverted() @ Vector((0, 0, z))
    pb.keyframe_insert(data_path="location", frame=f)

def new_act(name):
    a = bpy.data.actions.new(name=name)
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = a
    for pb in arm_obj.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
        pb.keyframe_insert(data_path="rotation_quaternion", frame=1)
    return a

def push_nla(a, name):
    t = arm_obj.animation_data.nla_tracks.new()
    t.name = name
    t.strips.new(name, int(a.frame_range[0]), a)

# Idle
a = new_act("Idle")
for f, z, sp in [(1, 0.0, 0), (30, -0.015, 2.5), (60, 0.0, 0)]:
    loc_hips(z, f); rot("Spine", sp, 0, 0, f)
    rot("LeftUpperArm", -3, 0, -5, f); rot("RightUpperArm", -3, 0, 5, f)
push_nla(a, "Idle")

# Walk
a = new_act("Walk")
for f, lt, rt, ls, rs, la, ra, z in [
    (1,  24, -21,  -5, -18, -17,  17, -0.055),
    (9,   2,  -4, -31,  -5,   0,   0, -0.005),
    (17,-21,  24, -18,  -5,  17, -17, -0.055),
    (25, -4,   2,  -5, -31,   0,   0, -0.005),
    (33, 24, -21,  -5, -18, -17,  17, -0.055),
]:
    loc_hips(z, f)
    rot("Spine", 4, math.sin((f-1)/32*math.tau)*5, 0, f)
    rot("LeftThigh", lt, 0, 0, f); rot("RightThigh", rt, 0, 0, f)
    rot("LeftShin", ls, 0, 0, f); rot("RightShin", rs, 0, 0, f)
    rot("LeftFoot", -0.50 * (lt + ls), 0, 0, f)
    rot("RightFoot", -0.50 * (rt + rs), 0, 0, f)
    rot("LeftUpperArm", la, 0, -4, f); rot("RightUpperArm", ra, 0, 4, f)
    rot("LeftForeArm", -18, 0, 0, f); rot("RightForeArm", -18, 0, 0, f)
push_nla(a, "Walk")

# Run / Sprint
a = new_act("Run")
for f, lt, rt, ls, rs, la, ra, z in [
    (1,  42, -28,  -9, -49, -32,  29, -0.025),
    (6,  -7,  15, -11, -62,   8, -14, 0.03),
    (11,-28,  42, -49,  -9,  29, -32, -0.025),
    (16, 15,  -7, -62, -11, -14,   8, 0.03),
    (21, 42, -28,  -9, -49, -32,  29, -0.025),
]:
    loc_hips(z, f)
    rot("Spine", 14, math.sin((f-1)/20*math.tau)*8, 0, f)
    rot("LeftThigh", lt, 0, 0, f); rot("RightThigh", rt, 0, 0, f)
    rot("LeftShin", ls, 0, 0, f); rot("RightShin", rs, 0, 0, f)
    rot("LeftFoot", -0.32 * (lt + ls), 0, 0, f)
    rot("RightFoot", -0.32 * (rt + rs), 0, 0, f)
    rot("LeftUpperArm", la, 0, -6, f); rot("RightUpperArm", ra, 0, 6, f)
    rot("LeftForeArm", -68, 0, 0, f); rot("RightForeArm", -68, 0, 0, f)
push_nla(a, "Run")

# Jump
a = new_act("Jump")
for f, z, lt, rt, ls, rs, la, ra in [
    (1,  0.0,  28, -14, -36, -24, -48, -48),
    (10, 0.10, 38, -22, -48, -32, -68, -68),
    (20, 0.0,  28, -14, -36, -24, -48, -48),
]:
    loc_hips(z, f); rot("Spine", 8, 0, 0, f)
    rot("LeftThigh", lt, 0, 0, f); rot("RightThigh", rt, 0, 0, f)
    rot("LeftShin", ls, 0, 0, f); rot("RightShin", rs, 0, 0, f)
    rot("LeftUpperArm", la, 0, -14, f); rot("RightUpperArm", ra, 0, 14, f)
push_nla(a, "Jump")

arm_obj.animation_data.action = None
bpy.ops.object.mode_set(mode='OBJECT')

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
bpy.ops.export_scene.gltf(
    filepath=str(OUT_GLB),
    export_format='GLB',
    export_animations=True,
    export_animation_mode="NLA_TRACKS",
    export_yup=True
)
print(f"EXPORTED boy_rigged.glb: {OUT_GLB.stat().st_size} bytes")

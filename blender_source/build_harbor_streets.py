"""Build the original Aurelia Bay street furniture in a clean Blender scene."""

import math
import random
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / "assets" / "environment" / "harbor_streets"
RUNTIME.mkdir(parents=True, exist_ok=True)


def material(name, color, roughness, metal=0.0, glow=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = (*color, 1.0)
    shader.inputs["Emission Strength"].default_value = glow
    return mat


def finish(mat, smooth=False):
    obj = bpy.context.object
    obj.data.materials.append(mat)
    if smooth:
        for face in obj.data.polygons:
            face.use_smooth = True
    return obj


def box(location, size, mat, bevel=0.012):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = finish(mat)
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        edge = obj.modifiers.new("Rounded edges", "BEVEL")
        edge.width = bevel
        edge.segments = 2
        normals = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return obj


def tube(start, end, radius, tip, mat, sides=10):
    axis = Vector(end) - Vector(start)
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides, radius1=radius, radius2=tip, depth=axis.length,
        location=Vector(start) + axis * 0.5,
        rotation=axis.to_track_quat("Z", "Y").to_euler(),
    )
    obj = finish(mat, True)
    for face in obj.data.polygons:
        if len(face.vertices) > 4:
            face.use_smooth = False


def merge_asset(name, build, display_x):
    previous = set(bpy.context.scene.objects)
    build()
    parts = set(bpy.context.scene.objects) - previous
    for part in sorted(parts, key=lambda obj: obj.name):
        if part.type == "MESH" and not part.data.uv_layers:
            bpy.ops.object.select_all(action="DESELECT")
            part.select_set(True)
            bpy.context.view_layer.objects.active = part
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.uv.smart_project(island_margin=0.02)
            bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    for part in sorted(parts, key=lambda obj: obj.name):
        part.select_set(True)
        bpy.context.view_layer.objects.active = part
        for modifier in list(part.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name.replace("_", " ").title()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    # Joined primitives may carry the same material in multiple slots.
    slots = list(obj.data.materials)
    unique = list(dict.fromkeys(slots))
    indices = [unique.index(slots[face.material_index]) for face in obj.data.polygons]
    obj.data.materials.clear()
    for mat in unique:
        obj.data.materials.append(mat)
    for face, index in zip(obj.data.polygons, indices):
        face.material_index = index
    # glTF may export the joined color attribute on every primitive.
    tint = obj.data.color_attributes.get("CanopyTint")
    if tint is not None:
        for face in obj.data.polygons:
            if obj.data.materials[face.material_index].name.startswith("Weathered bark"):
                for vertex in face.vertices:
                    tint.data[vertex].color = (1, 1, 1, 1)
    bpy.ops.export_scene.gltf(
        filepath=str(RUNTIME / (name + ".glb")),
        use_selection=True, use_active_scene=True, export_format="GLB",
    )
    obj.location.x = display_x


def build_tree():
    bark = material("Weathered bark", (0.125, 0.074, 0.038), 0.94)
    leaves = material("Canopy", (0.24, 0.31, 0.13), 0.90)
    shader = next(n for n in leaves.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    color = leaves.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "CanopyTint"
    leaves.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    tube((0, 0, 0), (0.16, -0.08, 3.4), 0.29, 0.18, bark)
    tube((0.16, -0.08, 3.4), (-0.15, 0.15, 6.25), 0.18, 0.055, bark)
    rng = random.Random(174)

    def crown(location, scale):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=location)
        obj = finish(leaves, True)
        obj.scale = scale
        variation = rng.uniform(0.73, 1.19)
        layer = obj.data.color_attributes.new(name="CanopyTint", type="FLOAT_COLOR", domain="POINT")
        for vertex in obj.data.vertices:
            brightness = (0.71 + 0.27 * (vertex.co.z + 1.0)) * variation * rng.uniform(0.91, 1.08)
            layer.data[vertex.index].color = (brightness * 0.144, brightness * 0.21, brightness * 0.074, 1)
            vertex.co *= rng.uniform(0.80, 1.14)

    for limb in range(8):
        angle = limb * math.tau / 8 + rng.uniform(-0.27, 0.27)
        reach = rng.uniform(1.58, 2.65)
        end = (math.cos(angle) * reach, math.sin(angle) * reach, rng.uniform(5.6, 7.0))
        joint = (end[0] * 0.53, end[1] * 0.53, end[2] - 1.4)
        tube((0.09, 0, rng.uniform(2.95, 3.9)), joint, 0.12, 0.075, bark)
        tube(joint, end, 0.075, 0.022, bark)
        for _ in range(5):
            location = (end[0] + rng.uniform(-0.95, 0.95), end[1] + rng.uniform(-0.95, 0.95),
                        end[2] + rng.uniform(-0.70, 0.92))
            scale = (rng.uniform(0.63, 1.42), rng.uniform(0.66, 1.43), rng.uniform(0.47, 0.89))
            crown(location, scale)
    for x, y, z in ((0, 0, 7.1), (-0.7, 0.5, 7.45), (0.4, -0.2, 7.8)):
        crown((x, y, z), (1.38, 1.23, 1.02))


def build_lamp():
    iron = material("Dark enamel", (0.034, 0.057, 0.058), 0.44, 0.57)
    bronze = material("Oxidized bronze", (0.188, 0.123, 0.058), 0.49, 0.62)
    glass = material("Warm opal", (0.93, 0.63, 0.28), 0.36, glow=0.52)
    tube((0, 0, 0), (0, 0, 0.13), 0.30, 0.27, iron, 12)
    tube((0, 0, 0.13), (0, 0, 0.83), 0.19, 0.135, iron)
    tube((0, 0, 0.82), (0, 0, 6.55), 0.105, 0.068, iron)
    for z in (0.23, 0.75, 6.17):
        r = 0.18 if z < 1 else 0.09
        tube((0, 0, z), (0, 0, z + 0.06), r, r, bronze)
    arm = [(0, 0, 6.35), (0, -0.20, 6.55), (0, -0.46, 6.67),
           (0, -0.77, 6.71), (0, -1.07, 6.66)]
    for a, b in zip(arm, arm[1:]):
        tube(a, b, 0.059, 0.059, iron)
    tube((0, 0, 5.93), (0, -0.71, 6.69), 0.035, 0.035, iron)
    tube((0, -1.07, 6.10), (0, -1.07, 6.19), 0.14, 0.17, bronze, 6)
    tube((0, -1.07, 6.19), (0, -1.07, 6.55), 0.163, 0.234, glass, 6)
    tube((0, -1.07, 6.55), (0, -1.07, 6.70), 0.29, 0.095, iron, 6)
    for side in range(6):
        a = side * math.tau / 6
        tube((0.162 * math.cos(a), -1.07 + 0.162 * math.sin(a), 6.18),
             (0.233 * math.cos(a), -1.07 + 0.233 * math.sin(a), 6.56), 0.018, 0.015, iron, 6)


def build_bench():
    iron = material("Bench cast iron", (0.027, 0.055, 0.043), 0.53, 0.55)
    oak = material("Oiled oak", (0.265, 0.137, 0.061), 0.68)
    edge_oak = material("Worn oak", (0.34, 0.186, 0.087), 0.72)
    for x in (-0.72, 0.72):
        for y in (-0.22, 0.20):
            tube((x, y * 1.3, 0.02), (x, y, 0.47), 0.046, 0.033, iron)
            box((x, y * 1.3, 0.027), (0.15, 0.16, 0.04), iron)
        tube((x, 0.18, 0.38), (x, 0.31, 0.96), 0.035, 0.027, iron)
        tube((x, -0.24, 0.43), (x, -0.20, 0.68), 0.033, 0.026, iron)
        tube((x, -0.20, 0.68), (x, 0.28, 0.70), 0.031, 0.027, iron)
        box((x, 0, 0.44), (0.11, 0.52, 0.05), iron)
    for i in range(5):
        box((0, -0.22 + i * 0.10, 0.49), (1.85, 0.085, 0.043), oak if i else edge_oak)
    for i in range(3):
        box((0, 0.235 + i * 0.026, 0.69 + i * 0.11), (1.85, 0.046, 0.088), oak if i < 2 else edge_oak)


def build_news_box():
    red = material("Oxblood powder coat", (0.27, 0.057, 0.041), 0.62, 0.21)
    iron = material("Steel plinth", (0.038, 0.036, 0.032), 0.56, 0.63)
    cream = material("Newspaper stock", (0.63, 0.51, 0.33), 0.87)
    ink = material("Newsprint", (0.074, 0.054, 0.042), 0.98)
    brass = material("Brass coin slot", (0.26, 0.16, 0.064), 0.39, 0.64)
    box((0, 0, 0.045), (0.53, 0.48, 0.09), iron, 0.017)
    box((0, 0, 0.53), (0.44, 0.39, 0.96), red, 0.035)
    box((0, 0, 1.02), (0.48, 0.43, 0.07), red, 0.022)
    box((0, -0.201, 0.73), (0.36, 0.025, 0.41), iron)
    box((0, -0.217, 0.75), (0.285, 0.008, 0.30), cream, 0.002)
    box((0, -0.222, 0.847), (0.234, 0.004, 0.027), ink, 0)
    box((0.062, -0.222, 0.755), (0.1, 0.004, 0.125), ink, 0)
    for z in (0.79, 0.767, 0.744, 0.721, 0.698):
        box((-0.066, -0.222, z), (0.095, 0.004, 0.009), ink, 0)
    box((0.12, -0.225, 0.535), (0.075, 0.03, 0.035), brass)
    box((0.12, -0.242, 0.535), (0.048, 0.004, 0.009), iron, 0)


def build_shopfront():
    wood = material("Painted shop joinery", (0.049, 0.108, 0.092), 0.54)
    trim = material("Painted molding", (0.104, 0.186, 0.143), 0.60)
    brass = material("Antique brass", (0.42, 0.276, 0.11), 0.46, 0.62)
    glass = material("Shop glass", (0.047, 0.068, 0.068), 0.25, 0.12, 0.08)
    stone = material("Limestone sill", (0.32, 0.28, 0.20), 0.89)
    canvas = material("Deep claret canvas", (0.226, 0.029, 0.027), 0.92)
    stripe = material("Faded canvas stripe", (0.64, 0.47, 0.265), 0.94)
    lettering = material("Gilt signage", (0.77, 0.57, 0.28), 0.62)
    box((0, 0, 1.83), (4.86, 0.17, 3.66), wood)
    for x in (-2.35, -0.62, 0.62, 2.35):
        box((x, -0.12, 1.52), (0.17, 0.12, 3.04), trim)
    for x in (-1.49, 1.49):
        box((x, -0.13, 1.72), (1.52, 0.09, 1.63), glass)
        box((x, -0.16, 0.88), (1.65, 0.24, 0.10), stone)
        box((x, -0.14, 0.48), (1.53, 0.11, 0.56), trim)
        box((x, -0.18, 1.71), (0.057, 0.039, 1.64), trim)
        box((x, -0.18, 1.94), (1.52, 0.039, 0.054), trim)
        box((x, -0.164, 2.81), (1.5, 0.04, 0.27), glass)
    box((0, -0.13, 1.99), (0.91, 0.08, 1.37), glass)
    box((0, -0.13, 0.58), (0.91, 0.10, 0.91), trim)
    box((0, -0.15, 0.06), (1.06, 0.21, 0.105), stone)
    tube((0.31, -0.23, 1.02), (0.31, -0.23, 1.24), 0.025, 0.025, brass, 8)
    box((0, -0.12, 3.38), (4.95, 0.15, 0.56), trim)
    box((0, -0.209, 3.38), (4.48, 0.06, 0.40), wood)
    for z in (3.208, 3.553):
        box((0, -0.247, z), (4.30, 0.019, 0.018), brass, 0)
    bpy.ops.object.text_add(location=(0, -0.249, 3.38), rotation=(math.pi / 2, 0, 0))
    sign = bpy.context.object
    sign.data.body = "B A Y   M E R C A N T I L E"
    sign.data.align_x = "CENTER"
    sign.data.align_y = "CENTER"
    sign.data.size = 0.219
    sign.data.extrude = 0.003
    sign.data.materials.append(lettering)
    bpy.ops.object.convert(target="MESH")
    for panel in range(16):
        x = (panel - 7.5) * 0.29
        mat = stripe if panel % 2 else canvas
        panel_obj = box((x, -0.72, 2.90), (0.2902, 1.18, 0.038), mat, 0)
        panel_obj.rotation_euler.x = 0.24
        box((x, -1.29, 2.67), (0.29, 0.038, 0.18), mat, 0)
    for x in (-2.31, 2.31):
        tube((x, -0.16, 2.48), (x, -1.29, 2.75), 0.025, 0.025, brass, 8)


if __name__ == "__main__":
    initial_scene = bpy.context.scene
    bpy.context.window.scene = bpy.data.scenes.new("Aurelia Bay Street Kit")
    if {obj.name for obj in initial_scene.objects} == {"Camera", "Cube", "Light"}:
        bpy.data.scenes.remove(initial_scene)
    merge_asset("street_tree", build_tree, -7)
    merge_asset("harbor_lantern", build_lamp, -2)
    merge_asset("oak_bench", build_bench, 2)
    merge_asset("news_box", build_news_box, 4)
    merge_asset("bay_mercantile", build_shopfront, 8)
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "blender_source" / "environment" / "harbor_streets.blend"))

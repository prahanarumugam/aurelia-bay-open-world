"""Build modular Aurelia Bay meshes in a clean Blender MCP session."""

import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_harbor_streets as kit

ROOT = Path(__file__).resolve().parents[1]
kit.RUNTIME = ROOT / "assets/environment/city_detail"
kit.RUNTIME.mkdir(parents=True, exist_ok=True)
box, tube, material = kit.box, kit.tube, kit.material


def window_frame():
    metal = material("Satin window aluminum", (0.14, 0.17, 0.176), 0.42, 0.53)
    stone = material("Weathered window sill", (0.34, 0.32, 0.27), 0.79)
    for x in (-0.47, 0.47):
        box((x, -0.012, 0), (0.06, 0.09, 1.01), metal, 0)
    for z in (-0.47, 0.47):
        box((0, -0.012, z), (0.9, 0.09, 0.06), metal, 0)
    box((0, -0.009, 0), (0.035, 0.075, 0.89), metal, 0)
    box((0, -0.053, -0.52), (1.12, 0.17, 0.045), stone, 0)


def balcony():
    concrete = material("Precast balcony slab", (0.36, 0.34, 0.29), 0.85)
    metal = material("Powder-coated rail", (0.046, 0.060, 0.057), 0.49, 0.4)
    box((0, -0.43, -0.068), (2.23, 0.93, 0.14), concrete, 0.018)
    box((0, -0.86, 0.99), (2.14, 0.067, 0.074), metal)
    box((0, -0.86, 0.11), (2.14, 0.044, 0.045), metal)
    for x in (-1.025, 1.025):
        box((x, -0.45, 0.99), (0.067, 0.86, 0.074), metal)
        for y in (-0.18, -0.53):
            tube((x, y, 0.02), (x, y, 1.0), 0.018, 0.018, metal, 6)
    for x in (-1.025, -0.77, -0.51, -0.26, 0, 0.26, 0.51, 0.77, 1.025):
        tube((x, -0.86, 0.095), (x, -0.86, 0.99), 0.016, 0.016, metal, 6)


def condenser():
    casing = material("Aged enamel enclosure", (0.39, 0.41, 0.37), 0.55, 0.23)
    dark = material("Vent recess", (0.042, 0.049, 0.051), 0.76)
    metal = material("Galvanized brackets", (0.21, 0.23, 0.23), 0.51, 0.52)
    box((0, -0.23, 0.32), (1.02, 0.43, 0.62), casing, 0.036)
    box((0, -0.449, 0.32), (0.91, 0.018, 0.49), dark)
    for j in range(9):
        box((0, -0.473, 0.12 + j * 0.05), (0.89, 0.036, 0.013), metal, 0)
    for x in (-0.38, 0.38):
        box((x, -0.23, 0.018), (0.09, 0.50, 0.063), metal)
        tube((x, 0, -0.23), (x, -0.43, 0.006), 0.019, 0.019, metal, 6)


def roof_plant():
    steel = material("Galvanized rooftop flashing", (0.27, 0.31, 0.32), 0.54, 0.62)
    composite = material("Weatherproof HVAC enclosure", (0.37, 0.38, 0.33), 0.70, 0.15)
    black = material("Fan guard", (0.052, 0.064, 0.060), 0.67, 0.24)
    box((0, 0, 0.13), (2.57, 1.72, 0.26), steel, 0.052)
    box((0, 0, 0.67), (2.38, 1.51, 0.94), composite, 0.04)
    for x in (-0.61, 0.61):
        tube((x, 0, 1.10), (x, 0, 1.21), 0.46, 0.46, steel, 18)
        tube((x, 0, 1.20), (x, 0, 1.223), 0.41, 0.41, black, 18)
        for angle in range(0, 180, 30):
            a = math.radians(angle)
            d = Vector((math.cos(a) * 0.40, math.sin(a) * 0.40, 0))
            mid = Vector((x, 0, 1.235))
            tube(mid - d, mid + d, 0.011, 0.011, steel, 6)
    for j in range(9):
        box((0, -0.761, 0.34 + j * 0.071), (2.10, 0.027, 0.02), steel, 0)
    tube((1.02, 0.52, 0.93), (1.02, 0.52, 2.03), 0.096, 0.096, steel, 10)
    tube((1.02, 0.52, 2.03), (1.02, 0.52, 2.09), 0.17, 0.13, steel, 10)


def entry():
    metal = material("Blackened bronze storefront trim", (0.07, 0.091, 0.089), 0.37, 0.51)
    frame = material("Cast stone surround", (0.48, 0.445, 0.37), 0.81)
    glass = material("Smoked lobby glass", (0.068, 0.109, 0.125), 0.22, 0.20)
    brass = material("Bronze pull handle", (0.35, 0.23, 0.089), 0.37, 0.67)
    box((0, 0, 1.54), (2.65, 0.16, 3.08), metal)
    for x in (-1.36, 1.36):
        box((x, -0.04, 1.52), (0.21, 0.22, 3.02), frame)
    box((0, -0.1, 3.0), (2.96, 0.31, 0.21), frame)
    box((0, -0.3, 2.77), (3.08, 0.74, 0.12), metal)
    for x in (-0.64, 0.64):
        box((x, -0.091, 1.46), (1.17, 0.04, 2.28), glass)
        box((x, -0.128, 0.44), (1.17, 0.065, 0.40), metal)
        tube((x * 0.36, -0.17, 1.00), (x * 0.36, -0.17, 1.48), 0.024, 0.024, brass, 8)


def traffic_signal():
    zinc = material("Galvanized signal post", (0.25, 0.27, 0.25), 0.54, 0.62)
    black = material("Signal housings", (0.027, 0.035, 0.028), 0.61)
    yellow = material("Ochre signal backing", (0.51, 0.31, 0.048), 0.52, 0.16)
    tube((0, 0, 0), (0, 0, 5.53), 0.113, 0.075, zinc, 12)
    tube((0, 0, 0), (0, 0, 0.29), 0.20, 0.16, zinc, 12)
    tube((0, 0, 5.42), (2.94, 0, 5.38), 0.085, 0.056, zinc, 12)
    tube((0, 0, 5.59), (2.47, 0, 5.39), 0.018, 0.018, zinc, 8)
    lenses = [
        material("Dark red signal lens", (0.20, 0.012, 0.008), 0.30),
        material("Dark amber signal lens", (0.33, 0.17, 0.012), 0.31),
        material("Green signal lens", (0.03, 0.37, 0.13), 0.27, glow=0.55),
    ]
    for x, z in ((2.80, 4.96), (0, 3.02)):
        box((x, 0, z), (0.42, 0.20, 1.01), yellow)
        box((x, -0.113, z), (0.35, 0.085, 0.94), black)
        for i, lens in enumerate(lenses):
            h = z + (1 - i) * 0.29
            tube((x, -0.155, h), (x, -0.27, h), 0.145, 0.137, black, 14)
            tube((x, -0.27, h), (x, -0.289, h), 0.113, 0.112, lens, 14)
    box((0, -0.104, 1.22), (0.18, 0.11, 0.26), black)


def drain():
    iron = material("Oxidized cast iron", (0.106, 0.090, 0.073), 0.53, 0.43)
    recess = material("Drain recess", (0.018, 0.016, 0.014), 0.98)
    box((0, 0, -0.004), (0.71, 0.34, 0.012), recess, 0)
    for x in (-0.347, 0.347):
        box((x, 0, 0.012), (0.025, 0.34, 0.022), iron, 0)
    for y in (-0.156, 0.156):
        box((0, y, 0.012), (0.72, 0.03, 0.022), iron, 0)
    for i in range(11):
        box(((i - 5) * 0.059, 0, 0.009), (0.018, 0.31, 0.018), iron, 0)


def wayfinding():
    metal = material("Brushed sign post", (0.32, 0.34, 0.33), 0.51, 0.45)
    enamel = material("Harbor wayfinding enamel", (0.046, 0.187, 0.145), 0.47)
    white = material("Reflective sign lettering", (0.76, 0.80, 0.71), 0.43)
    tube((0, 0, 0), (0, 0, 3.6), 0.056, 0.047, metal, 10)
    box((0, -0.057, 3.32), (1.75, 0.044, 0.43), enamel, 0.018)
    for height in (3.145, 3.495):
        box((0, -0.081, height), (1.65, 0.012, 0.014), white, 0)
    bpy.ops.object.text_add(location=(0, -0.087, 3.32), rotation=(math.pi / 2, 0, 0))
    obj = bpy.context.object
    obj.data.body = "HARBOR AVE"
    obj.data.align_x = "CENTER"
    obj.data.align_y = "CENTER"
    obj.data.size = 0.20
    obj.data.resolution_u = 2
    obj.data.materials.append(white)
    bpy.ops.object.convert(target="MESH")


def harbor_billboard():
    steel = material("Weathered billboard steel", (0.24, 0.26, 0.25), 0.54, 0.61)
    enamel = material("Deep harbor sign enamel", (0.035, 0.11, 0.13), 0.72)
    ivory = material("Screenprinted ivory", (0.77, 0.75, 0.57), 0.74)
    ochre = material("Screenprinted ochre", (0.68, 0.28, 0.067), 0.77)
    for x in (-2.22, 2.22):
        box((x, 0.04, 1.75), (0.15, 0.18, 3.5), steel)
        box((x, 0.05, 0.14), (0.39, 0.39, 0.28), steel)
    box((0, 0, 3.63), (6.0, 0.19, 1.62), steel, 0.024)
    box((0, -0.108, 3.63), (5.82, 0.044, 1.44), enamel)
    for z in (3.005, 4.245):
        box((0, -0.137, z), (5.63, 0.013, 0.030), ochre, 0)
    for z, label, size in ((3.76, "AURELIA BAY", 0.42), (3.30, "WATERFRONT  /  PUBLIC PARKING", 0.18)):
        bpy.ops.object.text_add(location=(0, -0.14, z), rotation=(math.pi / 2, 0, 0))
        obj = bpy.context.object
        obj.data.body = label
        obj.data.align_x = "CENTER"
        obj.data.align_y = "CENTER"
        obj.data.size = size
        obj.data.resolution_u = 2
        obj.data.materials.append(ivory)
        bpy.ops.object.convert(target="MESH")


def harbor_fence():
    enamel = material("Harbor rail powder coat", (0.055, 0.079, 0.072), 0.52, 0.54)
    for x in (-1.18, 1.18):
        box((x, 0, 0.64), (0.062, 0.062, 1.28), enamel, 0.006)
        box((x, 0, 0.045), (0.13, 0.13, 0.09), enamel, 0.009)
    for z in (0.21, 1.16):
        box((0, 0, z), (2.40, 0.052, 0.052), enamel, 0.006)
    for index in range(13):
        box(((index - 6) * 0.173, 0, 0.68), (0.022, 0.035, 0.98), enamel, 0)


def leaf_cluster(points, blade_count, size, rng, materials):
    vertices, faces, colors = [], [], []
    for center, spread in points:
        for _ in range(blade_count):
            origin = center + Vector(tuple(rng.uniform(-a, a) for a in spread))
            axis = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.62, 0.56))).normalized()
            side = axis.cross(Vector((0, 0, 1))).normalized()
            up = side.cross(axis)
            length = size * rng.uniform(0.7, 1.35)
            width = length * rng.uniform(0.17, 0.38)
            i = len(vertices)
            vertices += [origin, origin + axis * length * 0.4 + side * width,
                         origin + axis * length + up * length * 0.17,
                         origin + axis * length * 0.45 - side * width,
                         origin + axis * length * 0.48 + up * length * 0.035]
            faces += [(i, i + 1, i + 4), (i + 1, i + 2, i + 4),
                      (i + 2, i + 3, i + 4), (i + 3, i, i + 4)]
            colors.extend([rng.randrange(len(materials))] * 4)
    mesh = bpy.data.meshes.new("Folded foliage")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("Foliage", mesh)
    bpy.context.collection.objects.link(obj)
    for mat in materials:
        mesh.materials.append(mat)
    for face, index in zip(mesh.polygons, colors):
        face.material_index = index


def tree(near):
    rng = random.Random(289)
    bark = material("Coastal live oak bark", (0.125, 0.083, 0.050), 0.91)
    leaves = [
        material("Coastal waxy leaf", (0.155, 0.239, 0.077), 0.72),
        material("Fresh tips", (0.229, 0.297, 0.093), 0.78),
        material("Olive leaf underside", (0.089, 0.151, 0.041), 0.85),
    ]
    tube((0, 0, 0), (0.19, -0.08, 3.9), 0.28, 0.15, bark, 10)
    tube((0.19, -0.08, 3.8), (-0.23, -0.08, 7.05), 0.16, 0.035, bark, 9)
    points = []
    for limb in range(8):
        a = math.tau * limb / 8.0 + rng.uniform(-0.14, 0.14)
        reach = rng.uniform(1.9, 2.95)
        joint = Vector((math.cos(a) * reach * 0.51, math.sin(a) * reach * 0.51, rng.uniform(4.2, 4.9)))
        outer = Vector((math.cos(a) * reach, math.sin(a) * reach, rng.uniform(5.15, 6.6)))
        tube((0.08, -0.08, 3.06 + limb * 0.18), joint, 0.112, 0.065, bark, 8)
        tube(joint, outer, 0.065, 0.019, bark, 7)
        for twig in range(5):
            t = a + rng.uniform(-0.9, 0.9)
            end = outer + Vector((math.cos(t) * rng.uniform(0.28, 0.83),
                                  math.sin(t) * rng.uniform(0.3, 0.8), rng.uniform(-0.13, 1.1)))
            if near:
                tube(joint.lerp(outer, 0.62), end, 0.025, 0.006, bark, 5)
            points.append((end, (0.63, 0.63, 0.46)))
    for center in ((0, 0, 7.05), (-0.66, 0.38, 7.1), (0.28, -0.63, 7.38), (0.65, 0.3, 7.32)):
        points.append((Vector(center), (0.82, 0.76, 0.60)))
    leaf_cluster(points, 70 if near else 17, 0.37 if near else 0.64, rng, leaves)


def scrub():
    rng = random.Random(18)
    mats = [
        material("Dry coastal sage", (0.22, 0.27, 0.137), 0.89),
        material("Coastal sage underside", (0.126, 0.19, 0.105), 0.86),
    ]
    points = [(Vector((rng.uniform(-0.66, 0.66), rng.uniform(-0.56, 0.56),
                       rng.uniform(0.16, 0.68))), (0.25, 0.24, 0.28)) for _ in range(8)]
    leaf_cluster(points, 14, 0.21, rng, mats)


def coastal_rock():
    stone = material("Seaworn basalt", (0.23, 0.239, 0.22), 0.91)
    rng = random.Random(95)
    for x, y, z, size in ((0, 0, 0.51, 1.11), (-0.62, 0.27, 0.29, 0.58), (0.63, 0.5, 0.27, 0.53)):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, location=(x, y, z))
        obj = kit.finish(stone, True)
        obj.scale = (size, size * 0.69, size * 0.55)
        for vertex in obj.data.vertices:
            vertex.co *= rng.uniform(0.77, 1.19)
            vertex.co.z = max(vertex.co.z, -0.56)


if __name__ == "__main__":
    initial_scene = bpy.context.scene
    bpy.context.window.scene = bpy.data.scenes.new("Aurelia Bay City Detail")
    if {obj.name for obj in initial_scene.objects} == {"Camera", "Cube", "Light"}:
        bpy.data.scenes.remove(initial_scene)
    for idx, (name, build) in enumerate((
        ("window_frame", window_frame), ("balcony", balcony), ("condenser", condenser),
        ("roof_plant", roof_plant), ("entry", entry), ("traffic_signal", traffic_signal),
        ("drain", drain), ("wayfinding", wayfinding), ("harbor_billboard", harbor_billboard),
        ("harbor_fence", harbor_fence), ("street_tree_near", lambda: tree(True)),
        ("street_tree_far", lambda: tree(False)), ("coastal_scrub", scrub), ("coastal_rock", coastal_rock),
    )):
        kit.merge_asset(name, build, idx * 4)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "blender_source/environment/harbor_city_detail.blend"))

import bpy, math, os

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, color, roughness=0.35, metallic=0.5, emissive=None, emissive_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emissive is not None:
        bsdf.inputs["Emission Color"].default_value = (*emissive, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emissive_strength
    return m

def add_box(name, loc, size, mat, rot=(0,0,0), bevel=0.004):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        mod = o.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o

def add_cyl(name, loc, radius, depth, mat, rot=(0,0,0), segs=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o

def export_glb(rel_path):
    gp = os.path.join(ROOT, "assets", rel_path)
    os.makedirs(os.path.dirname(gp), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=gp, export_format='GLB', export_yup=True)
    print(f"EXPORTED {rel_path}: {os.path.getsize(gp)} bytes")

def build_pistol():
    reset_scene()
    m_metal = make_mat("GunMetal", (0.12, 0.13, 0.15), roughness=0.30, metallic=0.88)
    m_grip = make_mat("GunGrip", (0.08, 0.08, 0.09), roughness=0.82, metallic=0.05)
    m_accent = make_mat("SightCyan", (0.08, 0.88, 1.0), roughness=0.2, emissive=(0.08, 0.88, 1.0), emissive_strength=2.2)

    # Faces -Y in Blender -> +Z in Godot
    add_box("Slide", (0, -0.06, 0.075), (0.036, 0.22, 0.042), m_metal)
    add_box("Frame", (0, -0.04, 0.042), (0.032, 0.19, 0.028), m_grip)
    add_cyl("Barrel", (0, -0.18, 0.074), 0.011, 0.06, m_metal, rot=(math.radians(90), 0, 0))
    add_box("Grip", (0, 0.035, -0.025), (0.034, 0.052, 0.115), m_grip, rot=(math.radians(15), 0, 0))
    add_box("TriggerGuard", (0, -0.02, 0.012), (0.016, 0.06, 0.032), m_metal)
    add_box("RearSight", (0, 0.038, 0.102), (0.028, 0.014, 0.012), m_accent, bevel=0.0)
    add_box("FrontSight", (0, -0.158, 0.102), (0.008, 0.014, 0.012), m_accent, bevel=0.0)
    export_glb("weapons/weapon_pistol.glb")

def build_rifle():
    reset_scene()
    m_metal = make_mat("RifleMetal", (0.11, 0.12, 0.14), roughness=0.32, metallic=0.85)
    m_polymer = make_mat("RiflePolymer", (0.16, 0.18, 0.20), roughness=0.68, metallic=0.1)
    m_tan = make_mat("RifleAccent", (0.88, 0.68, 0.14), roughness=0.45, metallic=0.2)
    m_optic = make_mat("OpticGlass", (0.08, 0.88, 1.0), roughness=0.1, emissive=(0.08, 0.88, 1.0), emissive_strength=2.0)

    add_box("UpperReceiver", (0, -0.05, 0.065), (0.048, 0.28, 0.058), m_metal)
    add_box("LowerReceiver", (0, -0.02, 0.025), (0.044, 0.20, 0.042), m_polymer)
    add_box("Handguard", (0, -0.29, 0.058), (0.046, 0.24, 0.052), m_tan)
    add_cyl("Barrel", (0, -0.49, 0.062), 0.012, 0.22, m_metal, rot=(math.radians(90), 0, 0))
    add_cyl("Suppressor", (0, -0.60, 0.062), 0.020, 0.11, m_metal, rot=(math.radians(90), 0, 0))
    add_box("Magazine", (0, -0.10, -0.068), (0.030, 0.060, 0.145), m_polymer, rot=(math.radians(-12), 0, 0))
    add_box("PistolGrip", (0, 0.05, -0.045), (0.032, 0.046, 0.11), m_polymer, rot=(math.radians(18), 0, 0))
    add_box("StockTube", (0, 0.19, 0.060), (0.026, 0.20, 0.028), m_metal)
    add_box("ButtStock", (0, 0.30, 0.035), (0.036, 0.09, 0.11), m_polymer)
    add_box("OpticBody", (0, -0.04, 0.118), (0.036, 0.11, 0.042), m_metal)
    add_box("OpticLens", (0, -0.096, 0.118), (0.026, 0.008, 0.026), m_optic, bevel=0.0)
    export_glb("weapons/weapon_rifle.glb")

build_pistol()
build_rifle()
print("WEAPONS_DONE")

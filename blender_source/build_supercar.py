import bpy, math, os

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, color, roughness=0.35, metallic=0.0, emissive=None, emissive_strength=0.0, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs and coat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = coat
    if emissive is not None:
        bsdf.inputs["Emission Color"].default_value = (*emissive, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emissive_strength
    return m

def add_box(name, loc, size, mat, rot=(0,0,0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = o.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o

def add_cyl(name, loc, radius, depth, mat, rot=(0,0,0), segs=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o

def build_supercar():
    reset_scene()
    # Metallic electric red/crimson supercar paint with clearcoat + dark carbon aero
    m_paint = make_mat("BodyPaint", (0.86, 0.10, 0.12), roughness=0.18, metallic=0.72, coat=0.9)
    m_carbon = make_mat("CarbonAero", (0.07, 0.08, 0.10), roughness=0.35, metallic=0.35)
    m_glass = make_mat("CockpitGlass", (0.04, 0.07, 0.11), roughness=0.05, metallic=0.85)
    m_head = make_mat("HeadlightLED", (0.92, 0.96, 1.0), roughness=0.1, emissive=(0.85, 0.95, 1.0), emissive_strength=4.5)
    m_tail = make_mat("TaillightLED", (1.0, 0.08, 0.06), roughness=0.1, emissive=(1.0, 0.06, 0.04), emissive_strength=4.0)
    m_tire = make_mat("TireRubber", (0.06, 0.06, 0.07), roughness=0.86, metallic=0.0)
    m_rim = make_mat("AlloyRim", (0.76, 0.78, 0.82), roughness=0.22, metallic=0.95)
    m_caliper = make_mat("BrakeCaliper", (0.96, 0.76, 0.08), roughness=0.30, metallic=0.6)
    m_exhaust = make_mat("ExhaustChrome", (0.62, 0.64, 0.68), roughness=0.25, metallic=0.95)

    # Car faces -Y in Blender -> +Z forward in Godot!
    # Main lower chassis & side skirts
    add_box("ChassisCore", (0, 0.0, 0.44), (1.96, 4.30, 0.36), m_carbon, bevel=0.06)
    add_box("BodyMain", (0, 0.02, 0.64), (1.92, 4.18, 0.34), m_paint, bevel=0.09)
    # Sculpted sloped front hood
    add_box("FrontHood", (0, -1.28, 0.63), (1.72, 1.52, 0.24), m_paint, rot=(math.radians(-7), 0, 0), bevel=0.07)
    # Front aggressive nose & splitter
    add_box("FrontSplitter", (0, -2.14, 0.26), (2.02, 0.50, 0.09), m_carbon, bevel=0.03)
    add_box("FrontGrille", (0, -2.08, 0.42), (1.46, 0.14, 0.20), m_carbon)
    # Side wide fenders (muscular haunches)
    for sx in (-0.82, 0.82):
        add_box(f"FenderF_{sx}", (sx, -1.28, 0.66), (0.38, 1.25, 0.34), m_paint, bevel=0.08)
        add_box(f"FenderR_{sx}", (sx, 1.20, 0.74), (0.44, 1.48, 0.44), m_paint, bevel=0.09)
        add_box(f"SideSkirt_{sx}", (sx * 1.15, 0.0, 0.28), (0.18, 2.35, 0.11), m_carbon, bevel=0.03)
        add_box(f"SideIntake_{sx}", (sx * 1.12, 0.48, 0.60), (0.16, 0.68, 0.24), m_carbon)

    # Low-slung aerodynamic cockpit cabin
    add_box("CabinBase", (0, 0.14, 0.94), (1.50, 2.02, 0.42), m_glass, bevel=0.12)
    add_box("RoofCap", (0, 0.24, 1.12), (1.28, 1.08, 0.11), m_paint, bevel=0.04)
    # Engine deck louver cover
    add_box("EngineDeck", (0, 1.26, 0.82), (1.22, 1.22, 0.18), m_carbon, rot=(math.radians(5), 0, 0), bevel=0.04)
    # Rear diffuser & bumper
    add_box("RearDiffuser", (0, 2.12, 0.34), (1.88, 0.26, 0.26), m_carbon, bevel=0.04)
    # Aggressive Rear Wing Spoiler
    add_box("WingBlade", (0, 1.98, 1.18), (1.98, 0.38, 0.06), m_carbon, rot=(math.radians(8), 0, 0), bevel=0.02)
    for sx in (-0.56, 0.56):
        add_box(f"WingStrut_{sx}", (sx, 1.90, 0.98), (0.06, 0.24, 0.36), m_carbon)
        add_box(f"WingEndplate_{sx*1.76}", (sx * 1.76, 1.98, 1.18), (0.04, 0.46, 0.22), m_paint)

    # LED Headlights (slanted blades) & full-width LED Taillight bar
    for sx in (-0.64, 0.64):
        add_box(f"Headlight_{sx}", (sx, -1.99, 0.60), (0.44, 0.18, 0.08), m_head, rot=(0, 0, math.radians(-14 if sx < 0 else 14)))
    add_box("TaillightBar", (0, 2.11, 0.72), (1.76, 0.10, 0.09), m_tail)
    # Dual center-rear chrome exhausts
    for sx in (-0.28, 0.28):
        add_cyl(f"Exhaust_{sx}", (sx, 2.22, 0.36), 0.075, 0.18, m_exhaust, rot=(math.radians(90), 0, 0), segs=16)

    # Side mirrors
    for sx in (-0.98, 0.98):
        add_box(f"MirrorArm_{sx}", (sx * 0.92, -0.58, 0.86), (0.18, 0.07, 0.05), m_carbon)
        add_box(f"Mirror_{sx}", (sx, -0.56, 0.89), (0.18, 0.14, 0.09), m_paint, bevel=0.02)

    # Export chassis FIRST (without wheels) so VehicleWheel3D can spin/steer wheels cleanly in Godot!
    chassis_bp = os.path.join(ROOT, "blender_source", "vehicles", "supercar_apex.blend")
    chassis_gp = os.path.join(ROOT, "assets", "vehicles", "supercar_apex.glb")
    os.makedirs(os.path.dirname(chassis_bp), exist_ok=True)
    os.makedirs(os.path.dirname(chassis_gp), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=chassis_bp)
    bpy.ops.export_scene.gltf(filepath=chassis_gp, export_format='GLB', export_yup=True)
    print(f"EXPORTED supercar_apex.glb: {os.path.getsize(chassis_gp)} bytes")

    # Separate clean wheel mesh centered at origin for VehicleWheel3D
    reset_scene()
    m_tire = make_mat("TireRubber", (0.06, 0.06, 0.07), roughness=0.86)
    m_rim = make_mat("AlloyRim", (0.80, 0.82, 0.86), roughness=0.20, metallic=0.95)
    m_caliper = make_mat("BrakeCaliper", (0.96, 0.76, 0.08), roughness=0.30, metallic=0.6)
    add_cyl("Tire", (0, 0, 0), 0.36, 0.28, m_tire, rot=(0, math.radians(90), 0), segs=24)
    add_cyl("Rim", (0, 0, 0), 0.24, 0.29, m_rim, rot=(0, math.radians(90), 0), segs=20)
    for i in range(5):
        ang = i * (math.tau / 5.0)
        add_box(f"Spoke_{i}", (0.135, math.cos(ang)*0.11, math.sin(ang)*0.11), (0.04, 0.045, 0.22), m_rim, rot=(ang + math.pi*0.5, 0, 0))
        add_box(f"SpokeB_{i}", (-0.135, math.cos(ang)*0.11, math.sin(ang)*0.11), (0.04, 0.045, 0.22), m_rim, rot=(ang + math.pi*0.5, 0, 0))
    add_box("Hub", (0, 0, 0), (0.31, 0.09, 0.09), m_caliper)

    wheel_gp = os.path.join(ROOT, "assets", "vehicles", "supercar_wheel.glb")
    bpy.ops.export_scene.gltf(filepath=wheel_gp, export_format='GLB', export_yup=True)
    print(f"EXPORTED supercar_wheel.glb: {os.path.getsize(wheel_gp)} bytes")

build_supercar()
print("SUPERCAR_DONE")

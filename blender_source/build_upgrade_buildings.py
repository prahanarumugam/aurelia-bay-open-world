import bpy, math, os

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"
TEX_DIR = os.path.join(ROOT, "assets", "textures")

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def load_img(name, non_color=False):
    p = os.path.join(TEX_DIR, name)
    img = bpy.data.images.load(p, check_existing=True)
    if non_color:
        img.colorspace_settings.name = 'Non-Color'
    return img

def make_mat(name, color=(0.5,0.5,0.5), roughness=0.5, metallic=0.0,
             albedo_tex=None, rough_tex=None, normal_tex=None, emissive_tex=None,
             emissive_color=None, emissive_strength=0.0, uv_scale=(1.0, 1.0)):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic

    if any([albedo_tex, rough_tex, normal_tex, emissive_tex]):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        if albedo_tex:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = load_img(albedo_tex, False)
            nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
            nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
        if rough_tex:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = load_img(rough_tex, True)
            nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
            nt.links.new(t.outputs["Color"], bsdf.inputs["Roughness"])
        if normal_tex:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = load_img(normal_tex, True)
            nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
            nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.7
            nt.links.new(t.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        if emissive_tex:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = load_img(emissive_tex, False)
            nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
            nt.links.new(t.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emissive_strength
    elif emissive_color is not None:
        bsdf.inputs["Emission Color"].default_value = (*emissive_color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emissive_strength
    return m

def add_box(name, loc, size, mat, rot=(0,0,0), uv_s=0.22):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    me = o.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uvl = me.uv_layers.active.data
    for poly in me.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay: uvl[li].uv = (v.x * uv_s, v.y * uv_s)
            elif ax >= ay: uvl[li].uv = (v.y * uv_s, v.z * uv_s)
            else: uvl[li].uv = (v.x * uv_s, v.z * uv_s)
    return o

def add_cyl(name, loc, r, h, mat, rot=(0,0,0), segs=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o

def export_building(name):
    bp = os.path.join(ROOT, "blender_source", "buildings", f"{name}.blend")
    gp = os.path.join(ROOT, "assets", "buildings", f"{name}.glb")
    os.makedirs(os.path.dirname(bp), exist_ok=True)
    os.makedirs(os.path.dirname(gp), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=bp)
    bpy.ops.export_scene.gltf(filepath=gp, export_format='GLB', export_yup=True)
    print(f"EXPORTED {name}.glb: {os.path.getsize(gp)} bytes")

# 1. Stepped Modern Glass Office Tower with Helipad
def build_glass_tower():
    reset_scene()
    m_glass = make_mat("TealGlass", (0.14, 0.30, 0.42), roughness=0.10, metallic=0.72,
                       albedo_tex="glass_facade_albedo.png", rough_tex="glass_facade_rough.png",
                       normal_tex="glass_facade_normal.png", emissive_tex="glass_facade_emissive.png",
                       emissive_strength=0.22, uv_scale=(0.8, 0.8))
    m_alu = make_mat("AluFrame", (0.68, 0.72, 0.76), roughness=0.32, metallic=0.85)
    m_dark = make_mat("DarkBase", (0.13, 0.15, 0.18), roughness=0.55, metallic=0.6)
    m_helipad = make_mat("HeliYellow", (0.96, 0.78, 0.12), roughness=0.5)
    m_beacon = make_mat("BeaconRed", (1.0, 0.12, 0.10), emissive_color=(1.0, 0.12, 0.1), emissive_strength=3.5)

    # Podium
    add_box("Podium", (0, 0, 3.0), (20, 20, 6.0), m_dark)
    add_box("PodiumGlass", (0, 0, 2.8), (19.2, 19.2, 4.8), m_glass)
    # Stepped twin-wing main tower
    add_box("TowerMain", (0, 0, 26.0), (16.0, 14.0, 40.0), m_glass)
    add_box("WingSide", (4.5, -3.0, 32.0), (10.0, 11.0, 52.0), m_glass)
    # Horizontal aluminum fins
    for z in range(10, 48, 6):
        add_box(f"Fin_{z}", (0, 0, z), (16.6, 14.6, 0.35), m_alu)
    # Rooftop helipad on top wing
    add_box("RoofPad", (4.5, -3.0, 58.3), (10.4, 11.4, 0.6), m_dark)
    add_cyl("HeliRing", (4.5, -3.0, 58.65), 3.6, 0.12, m_helipad, segs=24)
    add_box("HeliH1", (3.5, -3.0, 58.72), (0.55, 3.2, 0.12), m_dark)
    add_box("HeliH2", (5.5, -3.0, 58.72), (0.55, 3.2, 0.12), m_dark)
    add_box("HeliH3", (4.5, -3.0, 58.72), (2.2, 0.55, 0.12), m_dark)
    add_cyl("Spire1", (-5.0, 4.0, 51.0), 0.16, 10.0, m_alu, segs=10)
    add_cyl("Beacon", (-5.0, 4.0, 56.2), 0.28, 0.4, m_beacon, segs=10)
    export_building("building_glass_tower")

# 2. Southern California Stucco Villa / Residential House
def build_house_socal():
    reset_scene()
    m_stucco = make_mat("WarmStucco", (0.86, 0.80, 0.70), roughness=0.84,
                        albedo_tex="concrete_albedo.png", normal_tex="concrete_normal.png")
    m_roof = make_mat("Terracotta", (0.64, 0.26, 0.15), roughness=0.76)
    m_wood = make_mat("CedarWood", (0.44, 0.27, 0.15), roughness=0.72)
    m_glass = make_mat("HomeGlass", (0.14, 0.26, 0.36), roughness=0.08, metallic=0.6)
    m_trim = make_mat("TrimWhite", (0.90, 0.90, 0.88), roughness=0.65)

    # Main 2-story body
    add_box("GroundBody", (0, 0, 2.0), (13.0, 10.0, 4.0), m_stucco)
    add_box("UpperBody", (-1.8, 0.4, 5.4), (9.2, 8.8, 3.2), m_stucco)
    # Pitched terracotta roofs (two sloped planes)
    add_box("RoofL", (-1.8, -1.9, 7.6), (10.0, 5.2, 0.35), m_roof, rot=(math.radians(20), 0, 0))
    add_box("RoofR", (-1.8,  2.7, 7.6), (10.0, 5.2, 0.35), m_roof, rot=(math.radians(-20), 0, 0))
    add_box("GarageRoof", (4.6, 0.0, 4.25), (4.8, 10.6, 0.45), m_roof)
    # Garage door & front entry
    add_box("GarageDoor", (4.2, -5.05, 1.4), (3.4, 0.18, 2.6), m_wood)
    add_box("FrontDoor", (-1.5, -5.05, 1.3), (1.3, 0.18, 2.5), m_wood)
    add_box("PorchCanopy", (-1.5, -5.8, 2.9), (3.2, 1.8, 0.22), m_trim)
    # Windows
    for wx in (-4.4, 1.0):
        add_box(f"WinG_{wx}", (wx, -5.05, 1.8), (2.2, 0.16, 1.5), m_glass)
    for wx in (-4.2, -0.2):
        add_box(f"WinU_{wx}", (wx, -4.05, 5.4), (2.2, 0.16, 1.5), m_glass)
        add_box(f"WinUB_{wx}", (wx,  4.85, 5.4), (2.2, 0.16, 1.5), m_glass)
    # Courtyard low wall
    add_box("YardWall", (0, -7.8, 0.55), (14.0, 0.4, 1.1), m_stucco)
    export_building("building_house_socal")

# 3. Contemporary Shopping Center / Retail Plaza
def build_shopping_mall():
    reset_scene()
    m_stucco = make_mat("PlazaStone", (0.78, 0.75, 0.70), roughness=0.78,
                        albedo_tex="concrete_albedo.png", normal_tex="concrete_normal.png")
    m_brick = make_mat("PlazaBrick", roughness=0.82,
                       albedo_tex="brick_albedo.png", normal_tex="brick_normal.png")
    m_glass = make_mat("MallGlass", (0.14, 0.28, 0.38), roughness=0.08, metallic=0.62,
                       albedo_tex="glass_facade_albedo.png", emissive_tex="glass_facade_emissive.png",
                       emissive_strength=0.25)
    m_accent = make_mat("MallGold", (0.95, 0.72, 0.12), roughness=0.38)
    m_dark = make_mat("MallDark", (0.14, 0.16, 0.20), roughness=0.55)

    add_box("MainHall", (0, 0, 5.0), (28.0, 18.0, 10.0), m_stucco)
    add_box("BrickWingL", (-11.0, -0.5, 5.6), (7.5, 19.2, 11.2), m_brick)
    add_box("BrickWingR", ( 11.0, -0.5, 5.6), (7.5, 19.2, 11.2), m_brick)
    # Glass atrium storefront
    add_box("AtriumGlass", (0, -9.08, 3.8), (16.5, 0.25, 6.8), m_glass)
    add_box("Canopy", (0, -10.8, 5.4), (20.0, 3.6, 0.4), m_dark)
    add_box("SignBand", (0, -9.2, 8.2), (18.0, 0.35, 1.4), m_accent)
    # Parapet & skylights
    add_box("Parapet", (0, 0, 10.4), (28.6, 18.6, 0.8), m_dark)
    for sx in (-6.0, 0.0, 6.0):
        add_box(f"Skylight_{sx}", (sx, 0, 10.65), (4.2, 10.0, 0.9), m_glass)
    export_building("building_shopping_mall")

# 4. Industrial Warehouse / Logistics Depot
def build_warehouse():
    reset_scene()
    m_steel = make_mat("WarehouseSteel", (0.46, 0.49, 0.52), roughness=0.55, metallic=0.65)
    m_conc = make_mat("DockConc", roughness=0.82,
                      albedo_tex="concrete_albedo.png", normal_tex="concrete_normal.png")
    m_door = make_mat("RollDoor", (0.20, 0.23, 0.26), roughness=0.45, metallic=0.7)
    m_yellow = make_mat("SafetyYellow", (0.95, 0.78, 0.10), roughness=0.45)

    add_box("BasePlinth", (0, 0, 1.4), (26.0, 18.0, 2.8), m_conc)
    add_box("Hall", (0, 0, 6.2), (25.6, 17.6, 7.2), m_steel)
    add_box("RoofEdge", (0, 0, 10.1), (26.2, 18.2, 0.6), m_door)
    # Loading bay roll-up doors
    for dx in (-8.0, -2.7, 2.7, 8.0):
        add_box(f"BayDoor_{dx}", (dx, -8.88, 2.4), (3.4, 0.18, 3.8), m_door)
        add_box(f"Bollard_{dx}", (dx - 2.0, -9.8, 0.55), (0.22, 0.22, 1.1), m_yellow)
    # Rooftop exhaust fans
    for fx in (-6.0, 0.0, 6.0):
        add_cyl(f"Vent_{fx}", (fx, 0, 10.8), 0.9, 1.2, m_door, segs=12)
    export_building("building_warehouse")

build_glass_tower()
build_house_socal()
build_shopping_mall()
build_warehouse()
print("ALL_UPGRADE_BUILDINGS_DONE")

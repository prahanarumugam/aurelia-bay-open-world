import bpy, bmesh, math, os
from mathutils import Vector, Euler

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"
TEX_DIR = os.path.join(ROOT, "assets", "textures")

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def load_img(name, non_color=False):
    path = os.path.join(TEX_DIR, name)
    img = bpy.data.images.load(path, check_existing=True)
    if non_color:
        img.colorspace_settings.name = 'Non-Color'
    return img

def make_pbr_mat(name, color=(0.5,0.5,0.5), roughness=0.5, metallic=0.0,
                 albedo_tex=None, rough_tex=None, normal_tex=None,
                 emissive_tex=None, emissive_color=None, emissive_strength=0.0,
                 uv_scale=(1.0, 1.0), normal_strength=0.8):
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
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img(albedo_tex, False)
            nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

        if rough_tex:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img(rough_tex, True)
            nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])

        if normal_tex:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img(normal_tex, True)
            nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = normal_strength
            nt.links.new(tex.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

        if emissive_tex:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img(emissive_tex, False)
            nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emissive_strength

    elif emissive_color is not None:
        bsdf.inputs["Emission Color"].default_value = (*emissive_color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emissive_strength

    return m

def add_box(name, loc, size, mat, rot=(0,0,0), uv_box=True):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if uv_box:
        # Simple world-proportioned cubic UV projection
        me = obj.data
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        uv_layer = me.uv_layers.active.data
        for poly in me.polygons:
            n = poly.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for li in poly.loop_indices:
                v = me.vertices[me.loops[li].vertex_index].co
                if az >= ax and az >= ay:
                    uv_layer[li].uv = (v.x * 0.25, v.y * 0.25)
                elif ax >= ay:
                    uv_layer[li].uv = (v.y * 0.25, v.z * 0.25)
                else:
                    uv_layer[li].uv = (v.x * 0.25, v.z * 0.25)
    return obj

def add_cyl(name, loc, radius, height, mat, rot=(0,0,0), segs=16, smooth=True):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=height, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if smooth:
        bpy.ops.object.shade_smooth()
    obj.data.materials.append(mat)
    return obj

def export_asset(blend_rel, glb_rel, anims=False):
    bp = os.path.join(ROOT, "blender_source", blend_rel)
    gp = os.path.join(ROOT, "assets", glb_rel)
    os.makedirs(os.path.dirname(bp), exist_ok=True)
    os.makedirs(os.path.dirname(gp), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    mesh_objects = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    for obj in mesh_objects:
        if not obj.data.uv_layers:
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.mode_set(mode='EDIT')
            bpy.ops.mesh.select_all(action='SELECT')
            bpy.ops.uv.smart_project(island_margin=0.02)
            bpy.ops.object.mode_set(mode='OBJECT')
            obj.select_set(False)
    bpy.ops.wm.save_as_mainfile(filepath=bp)
    bpy.ops.export_scene.gltf(
        filepath=gp,
        export_format='GLB',
        export_animations=anims,
        export_nla_strips=anims,
        export_yup=True,
        export_apply=False
    )
    print(f"EXPORTED {glb_rel}: {os.path.getsize(gp)} bytes")

# ---------------------------------------------------------------------------
# 1. RIGGED & ANIMATED PLAYER CHARACTER
# ---------------------------------------------------------------------------
def build_player():
    reset_scene()
    mat_skin = make_pbr_mat("Skin", (0.76, 0.56, 0.44), roughness=0.55)
    mat_hair = make_pbr_mat("Hair", (0.09, 0.07, 0.06), roughness=0.72)
    mat_glasses = make_pbr_mat("Sunglasses", (0.03, 0.03, 0.04), roughness=0.08, metallic=0.85)
    mat_jacket = make_pbr_mat("Jacket", (0.10, 0.13, 0.18), roughness=0.62)
    mat_accent = make_pbr_mat("JacketAccent", (0.94, 0.74, 0.12), roughness=0.45)
    mat_shirt = make_pbr_mat("Shirt", (0.86, 0.86, 0.88), roughness=0.82)
    mat_jeans = make_pbr_mat("Jeans", (0.14, 0.20, 0.30), roughness=0.85)
    mat_belt = make_pbr_mat("Belt", (0.08, 0.06, 0.05), roughness=0.45)
    mat_shoe = make_pbr_mat("Shoe", (0.92, 0.92, 0.94), roughness=0.52)
    mat_sole = make_pbr_mat("Sole", (0.14, 0.14, 0.15), roughness=0.82)

    bpy.ops.object.armature_add(enter_editmode=True, location=(0, 0, 0))
    arm_obj = bpy.context.active_object
    arm_obj.name = "PlayerArmature"
    arm = arm_obj.data
    for b in list(arm.edit_bones):
        arm.edit_bones.remove(b)

    def bone(name, head, tail, parent=None, connect=False):
        b = arm.edit_bones.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = parent
            b.use_connect = connect
        return b

    b_hips = bone("Hips", (0, 0, 0.94), (0, 0, 1.06))
    b_spine = bone("Spine", (0, 0, 1.06), (0, 0, 1.44), b_hips, True)
    b_neck = bone("Neck", (0, 0, 1.44), (0, 0, 1.54), b_spine, True)
    b_head = bone("Head", (0, 0, 1.54), (0, 0, 1.78), b_neck, True)
    b_lu = bone("LeftUpperArm", (0.21, 0, 1.40), (0.25, 0, 1.12), b_spine)
    b_lf = bone("LeftForeArm", (0.25, 0, 1.12), (0.27, -0.02, 0.84), b_lu, True)
    b_ru = bone("RightUpperArm", (-0.21, 0, 1.40), (-0.25, 0, 1.12), b_spine)
    b_rf = bone("RightForeArm", (-0.25, 0, 1.12), (-0.27, -0.02, 0.84), b_ru, True)
    b_lt = bone("LeftThigh", (0.105, 0, 0.94), (0.105, 0, 0.50), b_hips)
    b_ls = bone("LeftShin", (0.105, 0, 0.50), (0.105, 0.01, 0.10), b_lt, True)
    b_lfo = bone("LeftFoot", (0.105, 0.01, 0.10), (0.105, -0.14, 0.04), b_ls, True)
    b_rt = bone("RightThigh", (-0.105, 0, 0.94), (-0.105, 0, 0.50), b_hips)
    b_rs = bone("RightShin", (-0.105, 0, 0.50), (-0.105, 0.01, 0.10), b_rt, True)
    b_rfo = bone("RightFoot", (-0.105, 0.01, 0.10), (-0.105, -0.14, 0.04), b_rs, True)
    bpy.ops.object.mode_set(mode='OBJECT')

    def part(name, prim, loc, scale, mat, bname, smooth=True):
        if prim == 'cube':
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
        elif prim == 'sphere':
            bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.5, location=loc)
        else:
            bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.5, depth=1.0, location=loc)
        o = bpy.context.active_object
        o.name = name
        o.scale = scale
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        if smooth:
            bpy.ops.object.shade_smooth()
        o.data.materials.append(mat)
        vg = o.vertex_groups.new(name=bname)
        vg.add(list(range(len(o.data.vertices))), 1.0, 'REPLACE')
        mod = o.modifiers.new("Armature", 'ARMATURE')
        mod.object = arm_obj
        o.parent = arm_obj

    part("Pelvis", 'cyl', (0, 0, 0.96), (0.31, 0.21, 0.17), mat_jeans, "Hips")
    part("Belt", 'cyl', (0, 0, 1.03), (0.315, 0.215, 0.04), mat_belt, "Hips")
    part("Torso_Jacket", 'cyl', (0, 0, 1.24), (0.36, 0.22, 0.42), mat_jacket, "Spine")
    part("Shoulders", 'sphere', (0, 0, 1.40), (0.44, 0.23, 0.14), mat_jacket, "Spine")
    part("Chest_Shirt", 'cube', (0, -0.10, 1.25), (0.10, 0.05, 0.36), mat_shirt, "Spine", False)
    part("Collar", 'cyl', (0, 0.01, 1.45), (0.18, 0.16, 0.06), mat_jacket, "Spine")
    part("Stripe_L", 'cube', (0.17, -0.05, 1.25), (0.025, 0.03, 0.32), mat_accent, "Spine", False)
    part("Stripe_R", 'cube', (-0.17, -0.05, 1.25), (0.025, 0.03, 0.32), mat_accent, "Spine", False)

    part("Neck", 'cyl', (0, 0, 1.50), (0.11, 0.11, 0.12), mat_skin, "Neck")
    part("Head", 'sphere', (0, -0.005, 1.64), (0.20, 0.22, 0.25), mat_skin, "Head")
    part("Jaw", 'sphere', (0, -0.025, 1.565), (0.15, 0.17, 0.10), mat_skin, "Head")
    part("Hair_Top", 'sphere', (0, 0.012, 1.705), (0.21, 0.23, 0.15), mat_hair, "Head")
    part("Hair_Back", 'sphere', (0, 0.06, 1.64), (0.19, 0.15, 0.16), mat_hair, "Head")
    part("Sunglasses", 'cube', (0, -0.105, 1.65), (0.155, 0.04, 0.042), mat_glasses, "Head", False)

    for s, sg, ub, fb in [("L", 1, "LeftUpperArm", "LeftForeArm"), ("R", -1, "RightUpperArm", "RightForeArm")]:
        part(f"UpperArm_{s}", 'cyl', (0.23*sg, 0, 1.26), (0.105, 0.105, 0.30), mat_jacket, ub)
        part(f"Elbow_{s}", 'sphere', (0.25*sg, 0, 1.12), (0.10, 0.10, 0.10), mat_jacket, ub)
        part(f"ForeArm_{s}", 'cyl', (0.26*sg, -0.01, 0.99), (0.088, 0.088, 0.27), mat_jacket, fb)
        part(f"Hand_{s}", 'sphere', (0.27*sg, -0.02, 0.83), (0.075, 0.065, 0.10), mat_skin, fb)

    for s, sg, tb, sb, fb in [("L", 1, "LeftThigh", "LeftShin", "LeftFoot"), ("R", -1, "RightThigh", "RightShin", "RightFoot")]:
        part(f"Thigh_{s}", 'cyl', (0.105*sg, 0, 0.72), (0.138, 0.138, 0.44), mat_jeans, tb)
        part(f"Knee_{s}", 'sphere', (0.105*sg, 0, 0.50), (0.125, 0.125, 0.125), mat_jeans, tb)
        part(f"Shin_{s}", 'cyl', (0.105*sg, 0.005, 0.30), (0.112, 0.112, 0.40), mat_jeans, sb)
        part(f"Shoe_{s}", 'cube', (0.105*sg, -0.06, 0.065), (0.11, 0.24, 0.09), mat_shoe, fb, False)
        part(f"Sole_{s}", 'cube', (0.105*sg, -0.06, 0.018), (0.118, 0.25, 0.036), mat_sole, fb, False)

    # Skeletal Animations
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='POSE')
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = 'XYZ'

    def rot(bn, rx=0, ry=0, rz=0, f=1):
        pb = arm_obj.pose.bones[bn]
        pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ')
        pb.keyframe_insert(data_path="rotation_euler", frame=f)

    def loc_hips(z=0, f=1):
        pb = arm_obj.pose.bones["Hips"]
        pb.location = Vector((0, 0, z))
        pb.keyframe_insert(data_path="location", frame=f)

    def new_act(name):
        a = bpy.data.actions.new(name=name)
        arm_obj.animation_data_create()
        arm_obj.animation_data.action = a
        for pb in arm_obj.pose.bones:
            pb.rotation_euler = (0, 0, 0)
            pb.location = (0, 0, 0)
        return a

    def push_nla(a, name):
        t = arm_obj.animation_data.nla_tracks.new()
        t.name = name
        t.strips.new(name, int(a.frame_range[0]), a)

    # Idle
    a = new_act("Idle")
    for f, z, sp in [(1, 0.0, 0), (30, -0.012, 2.2), (60, 0.0, 0)]:
        loc_hips(z, f); rot("Spine", sp, 0, 0, f)
        rot("LeftUpperArm", -3, 0, -6, f); rot("RightUpperArm", -3, 0, 6, f)
        rot("LeftForeArm", -10, 0, 0, f); rot("RightForeArm", -10, 0, 0, f)
    push_nla(a, "Idle")

    # Walk
    a = new_act("Walk")
    for f, lt, rt, ls, rs, la, ra, z in [
        (1,  28, -28,  -8, -28, -26,  26,  0.00),
        (9,   0,   0, -18,  -5,   0,   0,  0.03),
        (17,-28,  28, -28,  -8,  26, -26,  0.00),
        (25,  0,   0,  -5, -18,   0,   0,  0.03),
        (33, 28, -28,  -8, -28, -26,  26,  0.00),
    ]:
        loc_hips(z, f)
        rot("Spine", 4, math.sin((f-1)/32*2*math.pi)*5, 0, f)
        rot("LeftThigh", lt, 0, 0, f); rot("RightThigh", rt, 0, 0, f)
        rot("LeftShin", ls, 0, 0, f); rot("RightShin", rs, 0, 0, f)
        rot("LeftUpperArm", la, 0, -5, f); rot("RightUpperArm", ra, 0, 5, f)
        rot("LeftForeArm", -18, 0, 0, f); rot("RightForeArm", -18, 0, 0, f)
    push_nla(a, "Walk")

    # Run
    a = new_act("Run")
    for f, lt, rt, ls, rs, la, ra, z in [
        (1,  48, -42, -16, -55, -48,  48,  0.04),
        (6,   0,   0, -45, -18,   0,   0,  0.09),
        (11,-42,  48, -55, -16,  48, -48,  0.04),
        (16,  0,   0, -18, -45,   0,   0,  0.09),
        (21, 48, -42, -16, -55, -48,  48,  0.04),
    ]:
        loc_hips(z, f)
        rot("Spine", 12, math.sin((f-1)/20*2*math.pi)*8, 0, f)
        rot("LeftThigh", lt, 0, 0, f); rot("RightThigh", rt, 0, 0, f)
        rot("LeftShin", ls, 0, 0, f); rot("RightShin", rs, 0, 0, f)
        rot("LeftUpperArm", la, 0, -8, f); rot("RightUpperArm", ra, 0, 8, f)
        rot("LeftForeArm", -65, 0, 0, f); rot("RightForeArm", -65, 0, 0, f)
    push_nla(a, "Run")

    # Jump
    a = new_act("Jump")
    for f, z, lt, rt, ls, rs, la, ra in [
        (1,  0.0,  22, -12, -32, -25, -45, -45),
        (10, 0.08, 30, -18, -42, -30, -60, -60),
        (20, 0.0,  22, -12, -32, -25, -45, -45),
    ]:
        loc_hips(z, f); rot("Spine", 8, 0, 0, f)
        rot("LeftThigh", lt, 0, 0, f); rot("RightThigh", rt, 0, 0, f)
        rot("LeftShin", ls, 0, 0, f); rot("RightShin", rs, 0, 0, f)
        rot("LeftUpperArm", la, 0, -16, f); rot("RightUpperArm", ra, 0, 16, f)
    push_nla(a, "Jump")

    arm_obj.animation_data.action = None
    bpy.ops.object.mode_set(mode='OBJECT')
    export_asset("characters/player_character.blend", "characters/player_character.glb", anims=True)

# ---------------------------------------------------------------------------
# 2. SKYSCRAPER (Glass & Steel Downtown Tower)
# ---------------------------------------------------------------------------
def build_skyscraper():
    reset_scene()
    m_glass = make_pbr_mat(
        "GlassCurtain", roughness=0.14, metallic=0.65,
        albedo_tex="glass_facade_albedo.png",
        rough_tex="glass_facade_rough.png",
        normal_tex="glass_facade_normal.png",
        emissive_tex="glass_facade_emissive.png",
        emissive_strength=0.18,
        uv_scale=(0.8, 0.8), normal_strength=0.7
    )
    m_steel = make_pbr_mat("DarkSteel", (0.14, 0.16, 0.20), roughness=0.38, metallic=0.8)
    m_conc = make_pbr_mat(
        "Concrete", roughness=0.78,
        albedo_tex="concrete_albedo.png",
        rough_tex="concrete_rough.png",
        normal_tex="concrete_normal.png",
        uv_scale=(0.7, 0.7)
    )
    m_lobby = make_pbr_mat("LobbyGlow", (0.95, 0.84, 0.62), roughness=0.15, emissive_color=(1.0, 0.85, 0.55), emissive_strength=0.35)

    # Podium base
    add_box("Podium", (0, 0, 2.5), (18, 18, 5.0), m_conc)
    add_box("LobbyGlass", (0, 0, 2.2), (17.2, 17.2, 4.0), m_lobby)
    # Corner structural columns
    for sx in (-8.6, 8.6):
        for sy in (-8.6, 8.6):
            add_box(f"Col_{sx}_{sy}", (sx, sy, 2.5), (1.0, 1.0, 5.1), m_steel)
    # Entrance canopy
    add_box("Canopy", (0, -9.8, 4.2), (8.0, 2.6, 0.35), m_steel)

    # Main tower shaft
    add_box("TowerLower", (0, 0, 20.0), (15.4, 15.4, 30.0), m_glass)
    # Steel belt bands
    for z in (12.0, 22.0, 32.0, 35.1):
        add_box(f"Belt_{z}", (0, 0, z), (15.9, 15.9, 0.55), m_steel)
    # Upper setback tier
    add_box("TowerUpper", (0, 0, 41.0), (11.6, 11.6, 12.0), m_glass)
    add_box("Crown", (0, 0, 47.3), (12.2, 12.2, 0.7), m_steel)
    # Vertical steel corner mullions
    for sx in (-7.75, 7.75):
        for sy in (-7.75, 7.75):
            add_box(f"Mullion_{sx}_{sy}", (sx, sy, 20.0), (0.5, 0.5, 30.4), m_steel)
    # Rooftop HVAC penthouse & antenna
    add_box("Penthouse", (0, 0, 49.0), (5.5, 5.5, 2.8), m_conc)
    add_cyl("Spire", (0, 0, 54.0), 0.14, 8.0, m_steel, segs=12)

    export_asset("buildings/building_skyscraper.blend", "buildings/building_skyscraper.glb")

# ---------------------------------------------------------------------------
# 3. COMMERCIAL OFFICE / RETAIL BUILDING
# ---------------------------------------------------------------------------
def build_commercial():
    reset_scene()
    m_brick = make_pbr_mat(
        "Brick", roughness=0.84,
        albedo_tex="brick_albedo.png",
        rough_tex="brick_rough.png",
        normal_tex="brick_normal.png",
        uv_scale=(0.9, 0.9)
    )
    m_conc = make_pbr_mat(
        "ConcreteTrim", roughness=0.75,
        albedo_tex="concrete_albedo.png",
        rough_tex="concrete_rough.png",
        normal_tex="concrete_normal.png"
    )
    m_glass = make_pbr_mat(
        "OfficeGlass", (0.14, 0.24, 0.34), roughness=0.10, metallic=0.6,
        albedo_tex="glass_facade_albedo.png",
        rough_tex="glass_facade_rough.png",
        emissive_tex="glass_facade_emissive.png",
        emissive_strength=0.12
    )
    m_awning = make_pbr_mat("Awning", (0.14, 0.16, 0.20), roughness=0.65)
    m_accent = make_pbr_mat("SignAccent", (0.94, 0.74, 0.12), roughness=0.4)

    # Main mass
    add_box("Body", (0, 0, 10.5), (16, 13, 21.0), m_brick)
    # Ground floor concrete plinth
    add_box("GroundFloor", (0, 0, 2.2), (16.4, 13.4, 4.4), m_conc)
    # Storefront windows
    add_box("StoreFrontGlass", (0, -6.72, 1.9), (12.6, 0.2, 3.0), m_glass)
    # Awning & signage bar
    add_box("Awning", (0, -7.6, 3.8), (13.4, 1.8, 0.25), m_awning)
    add_box("SignBar", (0, -6.85, 4.45), (10.0, 0.25, 0.6), m_accent)

    # Recessed upper window bands
    for fl in range(1, 5):
        z = 4.6 + fl * 3.4
        add_box(f"Ledge_{fl}", (0, 0, z - 1.35), (16.5, 13.5, 0.28), m_conc)
        for ix in (-5.0, -1.7, 1.7, 5.0):
            add_box(f"WinF_{fl}_{ix}", (ix, -6.52, z), (2.2, 0.18, 2.1), m_glass)
            add_box(f"WinB_{fl}_{ix}", (ix,  6.52, z), (2.2, 0.18, 2.1), m_glass)
    # Parapet & rooftop units
    add_box("Parapet", (0, 0, 21.35), (16.6, 13.6, 0.7), m_conc)
    add_box("HVAC_1", (-3.5, 1.5, 22.4), (3.0, 2.2, 1.5), m_awning)
    add_box("HVAC_2", (3.5, -1.0, 22.2), (2.2, 2.2, 1.1), m_awning)

    export_asset("buildings/building_commercial.blend", "buildings/building_commercial.glb")

# ---------------------------------------------------------------------------
# 4. MODERN APARTMENT BUILDING (with balconies)
# ---------------------------------------------------------------------------
def build_apartment():
    reset_scene()
    m_stucco = make_pbr_mat(
        "StuccoConcrete", roughness=0.78,
        albedo_tex="concrete_albedo.png",
        rough_tex="concrete_rough.png",
        normal_tex="concrete_normal.png"
    )
    m_trim = make_pbr_mat("DarkTrim", (0.18, 0.20, 0.23), roughness=0.55)
    m_glass = make_pbr_mat("AptGlass", (0.16, 0.28, 0.38), roughness=0.08, metallic=0.55)
    m_wood = make_pbr_mat("WarmWood", (0.48, 0.30, 0.18), roughness=0.70)

    add_box("Body", (0, 0, 8.0), (15.0, 12.0, 16.0), m_stucco)
    add_box("Base", (0, 0, 1.6), (15.4, 12.4, 3.2), m_trim)
    add_box("RoofCap", (0, 0, 16.3), (15.6, 12.6, 0.6), m_trim)

    # Entrance canopy
    add_box("EntryDoor", (0, -6.22, 1.3), (2.6, 0.2, 2.6), m_glass)
    add_box("EntryWood", (0, -6.25, 2.9), (4.2, 1.6, 0.22), m_wood)

    # Balconies on floors 2..4
    for fl in range(1, 4):
        z = 3.2 + fl * 3.6
        for ix in (-4.2, 4.2):
            add_box(f"BalSlab_{fl}_{ix}", (ix, -6.8, z - 1.1), (4.4, 1.7, 0.22), m_stucco)
            add_box(f"BalRail_{fl}_{ix}", (ix, -7.55, z - 0.5), (4.4, 0.08, 0.95), m_glass)
            add_box(f"BalTop_{fl}_{ix}", (ix, -7.55, z - 0.02), (4.45, 0.12, 0.08), m_trim)
            add_box(f"BalDoor_{fl}_{ix}", (ix, -6.02, z - 0.05), (3.0, 0.16, 2.2), m_glass)
            # Back windows
            add_box(f"BWin_{fl}_{ix}", (ix, 6.02, z - 0.05), (2.8, 0.16, 1.9), m_glass)

    export_asset("buildings/building_apartment.blend", "buildings/building_apartment.glb")

# ---------------------------------------------------------------------------
# 5. STREET LAMP
# ---------------------------------------------------------------------------
def build_street_lamp():
    reset_scene()
    m_metal = make_pbr_mat("LampMetal", (0.14, 0.16, 0.18), roughness=0.40, metallic=0.85)
    m_light = make_pbr_mat("LampEmissive", (1.0, 0.94, 0.78), roughness=0.2, emissive_color=(1.0, 0.90, 0.65), emissive_strength=3.5)

    add_cyl("Base", (0, 0, 0.35), 0.18, 0.7, m_metal, segs=12)
    add_cyl("Pole", (0, 0, 3.6), 0.085, 6.5, m_metal, segs=12)
    add_box("Arm", (0, -0.95, 6.75), (0.10, 2.0, 0.10), m_metal, rot=(math.radians(10), 0, 0))
    add_box("Head", (0, -1.9, 6.9), (0.42, 0.85, 0.14), m_metal)
    add_box("Bulb", (0, -1.9, 6.82), (0.30, 0.65, 0.05), m_light)

    export_asset("environment/street_lamp.blend", "environment/street_lamp.glb")

# ---------------------------------------------------------------------------
# 6. CITY TREE (Multi-cluster canopy, not a sphere/cone)
# ---------------------------------------------------------------------------
def build_city_tree():
    reset_scene()
    m_bark = make_pbr_mat("Bark", (0.28, 0.21, 0.15), roughness=0.92)
    m_leaf1 = make_pbr_mat("LeafDark", (0.15, 0.34, 0.12), roughness=0.82)
    m_leaf2 = make_pbr_mat("LeafLight", (0.22, 0.44, 0.16), roughness=0.78)

    add_cyl("Trunk", (0, 0, 1.8), 0.24, 3.6, m_bark, segs=10)
    # Primary limbs
    branches = [
        ((0.4, 0.2, 3.5), (0.4, -0.6, 0.2), 1.9),
        ((-0.45, 0.15, 3.6), (-0.5, 0.55, -0.1), 1.8),
        ((0.05, -0.45, 3.7), (0.6, 0.1, 0.0), 1.7),
    ]
    for i, (loc, rot, h) in enumerate(branches):
        add_cyl(f"Branch_{i}", loc, 0.11, h, m_bark, rot=rot, segs=8)

    # Organic overlapping foliage clusters
    clusters = [
        ((0.0, 0.0, 5.1), (2.2, 2.0, 1.4), m_leaf1),
        ((0.95, 0.35, 4.6), (1.7, 1.6, 1.2), m_leaf2),
        ((-0.9, 0.25, 4.5), (1.8, 1.5, 1.25), m_leaf1),
        ((0.2, -0.95, 4.7), (1.6, 1.6, 1.15), m_leaf2),
        ((-0.3, -0.5, 5.6), (1.5, 1.4, 1.1), m_leaf2),
        ((0.4, 0.7, 5.4), (1.5, 1.5, 1.0), m_leaf1),
    ]
    for i, (loc, scale, mat) in enumerate(clusters):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=loc)
        o = bpy.context.active_object
        o.name = f"Canopy_{i}"
        o.scale = scale
        bpy.ops.object.transform_apply(scale=True)
        bpy.ops.object.shade_smooth()
        o.data.materials.append(mat)

    export_asset("environment/tree_city.blend", "environment/tree_city.glb")

# ---------------------------------------------------------------------------
# 7. COASTAL PALM TREE
# ---------------------------------------------------------------------------
def build_palm_tree():
    reset_scene()
    m_trunk = make_pbr_mat("PalmTrunk", (0.38, 0.30, 0.22), roughness=0.90)
    m_frond = make_pbr_mat("PalmFrond", (0.20, 0.42, 0.16), roughness=0.72)

    segs = 8
    cur_x, cur_y, cur_z = 0.0, 0.0, 0.0
    for i in range(segs):
        t = i / segs
        lean = math.sin(t * 1.4) * 0.18
        h = 1.05
        r = 0.24 - t * 0.08
        cx = cur_x + math.sin(lean) * h * 0.5
        cz = cur_z + h * 0.5
        add_cyl(f"TrunkSeg_{i}", (cx, 0, cz), r, h * 1.08, m_trunk, rot=(0, lean, 0), segs=10)
        cur_x += math.sin(lean) * h
        cur_z += h * 0.96

    # 8 arching fronds
    for i in range(8):
        ang = (i / 8.0) * math.tau
        pitch = math.radians(58 if i % 2 == 0 else 42)
        fx = cur_x + math.cos(ang) * 1.55
        fy = math.sin(ang) * 1.55
        fz = cur_z - 0.15
        add_box(f"Frond_{i}", (fx, fy, fz), (3.4, 0.52, 0.08), m_frond, rot=(0, pitch * 0.35, ang))
        fx2 = cur_x + math.cos(ang) * 3.1
        fy2 = math.sin(ang) * 3.1
        fz2 = cur_z - 0.85
        add_box(f"FrondTip_{i}", (fx2, fy2, fz2), (1.8, 0.34, 0.06), m_frond, rot=(0, pitch * 0.85, ang))

    export_asset("environment/palm_tree.blend", "environment/palm_tree.glb")

# ---------------------------------------------------------------------------
# 8. TRAFFIC LIGHT
# ---------------------------------------------------------------------------
def build_traffic_light():
    reset_scene()
    m_metal = make_pbr_mat("TrafficMetal", (0.16, 0.17, 0.19), roughness=0.45, metallic=0.8)
    m_red = make_pbr_mat("LightRed", (0.95, 0.12, 0.10), emissive_color=(1.0, 0.1, 0.08), emissive_strength=2.2)
    m_amber = make_pbr_mat("LightAmber", (0.95, 0.65, 0.08), roughness=0.25)
    m_green = make_pbr_mat("LightGreen", (0.12, 0.92, 0.32), emissive_color=(0.1, 1.0, 0.3), emissive_strength=2.2)

    add_cyl("Pole", (0, 0, 2.9), 0.12, 5.8, m_metal, segs=12)
    add_box("Arm", (0, -2.1, 5.5), (0.14, 4.4, 0.14), m_metal)
    add_box("Housing", (0, -3.6, 5.1), (0.42, 0.38, 1.15), m_metal)
    add_cyl("Red", (0, -3.8, 5.42), 0.11, 0.08, m_red, rot=(math.radians(90), 0, 0), segs=12)
    add_cyl("Amber", (0, -3.8, 5.10), 0.11, 0.08, m_amber, rot=(math.radians(90), 0, 0), segs=12)
    add_cyl("Green", (0, -3.8, 4.78), 0.11, 0.08, m_green, rot=(math.radians(90), 0, 0), segs=12)

    export_asset("environment/traffic_light.blend", "environment/traffic_light.glb")

# ---------------------------------------------------------------------------
# 9. STREET BENCH
# ---------------------------------------------------------------------------
def build_bench():
    reset_scene()
    m_wood = make_pbr_mat("BenchWood", (0.46, 0.28, 0.15), roughness=0.72)
    m_iron = make_pbr_mat("CastIron", (0.12, 0.13, 0.14), roughness=0.45, metallic=0.85)

    for sx in (-0.82, 0.82):
        add_box(f"LegF_{sx}", (sx, -0.22, 0.22), (0.07, 0.07, 0.44), m_iron)
        add_box(f"LegB_{sx}", (sx,  0.22, 0.42), (0.07, 0.07, 0.84), m_iron)
        add_box(f"Arm_{sx}",  (sx,  0.00, 0.58), (0.07, 0.50, 0.06), m_iron)
    for y in (-0.18, -0.02, 0.14):
        add_box(f"Seat_{y}", (0, y, 0.45), (1.9, 0.13, 0.045), m_wood)
    for z in (0.64, 0.78):
        add_box(f"Back_{z}", (0, 0.24, z), (1.9, 0.045, 0.11), m_wood)

    export_asset("environment/street_bench.blend", "environment/street_bench.glb")

build_player()
build_skyscraper()
build_commercial()
build_apartment()
build_street_lamp()
build_city_tree()
build_palm_tree()
build_traffic_light()
build_bench()
print("ALL_PHASE1_ASSETS_DONE")

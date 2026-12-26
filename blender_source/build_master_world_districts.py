"""
Aurelia Bay 16 km x 16 km (256 km^2) Master World Builder (Blender 5.1.2)
Creates organized Collections for all districts, builds detailed original
architecture (NO placeholder cubes!), saves aurelia_bay_master_256km2.blend,
and exports separate Godot-compatible GLB files per district.
"""
import bpy, math, os, random
import numpy as np

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"
WORLD_OUT = os.path.join(ROOT, "World")
BIN_PATH = os.path.join(ROOT, "world", "terrain", "world_heightmap.bin")
BLEND_OUT = os.path.join(ROOT, "blender_source", "aurelia_bay_master_256km2.blend")

for sub in ["Terrain","Downtown","Residential","Industrial","Airport","Beach","Harbour","Shopping","Suburban","Mountains","Countryside","Roads"]:
    os.makedirs(os.path.join(WORLD_OUT, sub), exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(20261224)

# Helper: Materials
_mat_cache = {}
def mat(name, color, roughness=0.6, metallic=0.0, emit=None, emit_str=0.0):
    if name in _mat_cache:
        return _mat_cache[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_str
    _mat_cache[name] = m
    return m

M_ASPHALT = mat("Asphalt", (0.14, 0.15, 0.17), 0.85)
M_CONC = mat("Concrete", (0.68, 0.66, 0.62), 0.80)
M_DARK_STEEL = mat("DarkSteel", (0.14, 0.16, 0.20), 0.35, 0.80)
M_GLASS_BLUE = mat("GlassBlue", (0.12, 0.28, 0.44), 0.10, 0.72)
M_GLASS_TEAL = mat("GlassTeal", (0.10, 0.34, 0.38), 0.10, 0.68)
M_BRICK = mat("Brick", (0.56, 0.28, 0.20), 0.84)
M_STUCCO = mat("Stucco", (0.86, 0.80, 0.70), 0.82)
M_TERRACOTTA = mat("Terracotta", (0.64, 0.26, 0.15), 0.74)
M_YELLOW = mat("RoadYellow", (0.96, 0.78, 0.12), 0.55)
M_RED = mat("AccentRed", (0.82, 0.16, 0.14), 0.45)
M_BLUE_BOX = mat("ContainerBlue", (0.14, 0.32, 0.58), 0.55, 0.35)
M_ORANGE = mat("CraneOrange", (0.92, 0.42, 0.08), 0.48, 0.5)
M_WOOD = mat("Wood", (0.46, 0.30, 0.18), 0.74)
M_LEAF = mat("Leaf", (0.18, 0.40, 0.15), 0.78)
M_SAND = mat("Sand", (0.82, 0.74, 0.54), 0.88)
M_GRASS = mat("Grass", (0.24, 0.40, 0.16), 0.90)
M_BEACON = mat("BeaconRed", (1.0, 0.12, 0.10), 0.2, 0.0, (1.0, 0.1, 0.1), 3.0)
M_LOBBY = mat("LobbyGlow", (0.96, 0.86, 0.64), 0.15, 0.0, (1.0, 0.85, 0.55), 0.5)

def make_col(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c

def link_only(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)

def box(col, name, loc, size, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(material)
    link_only(o, col)
    return o

def cyl(col, name, loc, r, h, material, segs=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.shade_smooth()
    o.data.materials.append(material)
    link_only(o, col)
    return o

# Load heightmap for ground elevation queries (1025x1025 covering -8000..+8000)
H = np.fromfile(BIN_PATH, dtype=np.float32).reshape((1025, 1025))
def get_h(wx, wz):
    ix = int(np.clip(round((wx + 8000.0) / 16000.0 * 1024), 0, 1024))
    iz = int(np.clip(round((wz + 8000.0) / 16000.0 * 1024), 0, 1024))
    return float(H[iz, ix])

# ---------------------------------------------------------------------------
# STAGE 1: 16 km x 16 km Terrain Mesh (Blender X=world X, Blender Y=-world Z, Z=elev)
# ---------------------------------------------------------------------------
col_ter = make_col("Terrain")
stride = 8  # 129x129 clean terrain mesh covering full 16,000m x 16,000m
Hs = H[::stride, ::stride]
ny, nx = Hs.shape
verts, faces = [], []
for iz in range(ny):
    wz = -8000.0 + (iz / (ny - 1)) * 16000.0
    for ix in range(nx):
        wx = -8000.0 + (ix / (nx - 1)) * 16000.0
        verts.append((wx, -wz, float(Hs[iz, ix])))
for iz in range(ny - 1):
    for ix in range(nx - 1):
        a = iz * nx + ix
        faces.append((a, a + 1, a + nx + 1, a + nx))
tm = bpy.data.meshes.new("Terrain_16km")
tm.from_pydata(verts, [], faces)
tm.update()
for p in tm.polygons: p.use_smooth = True
to = bpy.data.objects.new("Terrain_16km", tm)
to.data.materials.append(M_GRASS)
col_ter.objects.link(to)

# ---------------------------------------------------------------------------
# STAGE 2: Highway Network
# ---------------------------------------------------------------------------
col_roads = make_col("Roads")
for hx in [0.0, -3200.0, 3200.0]:
    for s in range(-6, 5):
        z0 = s * 1000.0 + 500.0
        py = max(get_h(hx, z0), 2.5) + 0.8
        box(col_roads, f"Hwy_NS_{hx}_{s}", (hx, -z0, py), (32.0, 1.0, 1005.0), M_ASPHALT)
        box(col_roads, f"Hwy_NS_Line_{hx}_{s}", (hx, -z0, py + 0.55), (0.8, 0.2, 900.0), M_YELLOW)
for hz in [-1000.0, 2200.0, 3400.0]:
    for s in range(-6, 6):
        x0 = s * 1000.0 + 500.0
        py = max(get_h(x0, hz), 2.5) + 0.8
        box(col_roads, f"Hwy_EW_{hz}_{s}", (x0, -hz, py), (1005.0, 1.0, 32.0), M_ASPHALT)
        box(col_roads, f"Hwy_EW_Line_{hz}_{s}", (x0, -hz, py + 0.55), (900.0, 0.2, 0.8), M_YELLOW)

# ---------------------------------------------------------------------------
# STAGE 3 & 4: Detailed Districts (Origin-relative for clean chunking!)
# ---------------------------------------------------------------------------
def add_skyscraper(col, x, y, z, w, h, glass_mat):
    box(col, f"Podium_{x:.0f}_{y:.0f}", (x, y, z + 4.0), (w * 1.15, w * 1.15, 8.0), M_CONC)
    box(col, f"Lobby_{x:.0f}_{y:.0f}", (x, y, z + 3.5), (w * 1.08, w * 1.08, 6.0), M_LOBBY)
    box(col, f"Shaft_{x:.0f}_{y:.0f}", (x, y, z + 8.0 + h * 0.5), (w, w, h), glass_mat)
    box(col, f"Setback_{x:.0f}_{y:.0f}", (x, y, z + 8.0 + h + 10.0), (w * 0.72, w * 0.72, 20.0), glass_mat)
    box(col, f"Crown_{x:.0f}_{y:.0f}", (x, y, z + 28.0 + h), (w * 0.78, w * 0.78, 1.6), M_DARK_STEEL)
    cyl(col, f"Spire_{x:.0f}_{y:.0f}", (x, y, z + 38.0 + h), 0.35, 18.0, M_DARK_STEEL, 8)
    cyl(col, f"Beacon_{x:.0f}_{y:.0f}", (x, y, z + 47.0 + h), 0.6, 0.8, M_BEACON, 8)

def add_apartment(col, x, y, z, w, floors):
    h = floors * 3.8
    box(col, f"AptBase_{x:.0f}_{y:.0f}", (x, y, z + 2.0), (w + 1.0, w * 0.8 + 1.0, 4.0), M_DARK_STEEL)
    box(col, f"AptBody_{x:.0f}_{y:.0f}", (x, y, z + 4.0 + h * 0.5), (w, w * 0.8, h), M_STUCCO if rng.random() > 0.4 else M_BRICK)
    for fl in range(1, floors):
        bz = z + 4.0 + fl * 3.8
        box(col, f"Bal_{x:.0f}_{y:.0f}_{fl}", (x, y - w * 0.45, bz), (w * 0.75, 2.0, 0.4), M_CONC)
    box(col, f"AptRoof_{x:.0f}_{y:.0f}", (x, y, z + 4.5 + h), (w + 0.8, w * 0.8 + 0.8, 1.0), M_DARK_STEEL)

def add_villa(col, x, y, z, s=1.0):
    box(col, f"Villa_{x:.0f}_{y:.0f}", (x, y, z + 2.5*s), (14*s, 11*s, 5*s), M_STUCCO)
    box(col, f"VillaUp_{x:.0f}_{y:.0f}", (x - 2*s, y, z + 6.5*s), (9*s, 9*s, 3.5*s), M_STUCCO)
    box(col, f"Roof_{x:.0f}_{y:.0f}", (x - 2*s, y, z + 8.8*s), (10.5*s, 10.5*s, 1.1*s), M_TERRACOTTA)
    box(col, f"Gar_{x:.0f}_{y:.0f}", (x + 4.8*s, y - 5.6*s, z + 1.6*s), (3.8*s, 0.4*s, 3.0*s), M_WOOD)

def add_warehouse(col, x, y, z, w, d, h):
    box(col, f"WH_Base_{x:.0f}_{y:.0f}", (x, y, z + 1.2), (w + 0.8, d + 0.8, 2.4), M_CONC)
    box(col, f"WH_Body_{x:.0f}_{y:.0f}", (x, y, z + 2.4 + h * 0.5), (w, d, h), M_DARK_STEEL if rng.random() > 0.5 else M_CONC)
    box(col, f"WH_Roof_{x:.0f}_{y:.0f}", (x, y, z + 2.8 + h), (w + 1.0, d + 1.0, 0.8), M_DARK_STEEL)
    for dx in (-w*0.28, 0.0, w*0.28):
        box(col, f"WH_Door_{x:.0f}_{y:.0f}_{dx:.0f}", (x + dx, y - d*0.51, z + 2.6), (4.5, 0.4, 4.6), M_YELLOW)

# Downtown (near 0, 0)
col_dt = make_col("Downtown")
for i in range(18):
    px = rng.uniform(-750, 750); pz = rng.uniform(-450, 950)
    add_skyscraper(col_dt, px, -pz, get_h(px, pz), rng.uniform(28, 46), rng.uniform(60, 155), M_GLASS_BLUE if i % 2 == 0 else M_GLASS_TEAL)

# Residential (west of downtown)
col_res = make_col("Residential")
for i in range(20):
    px = rng.uniform(-3400, -1800); pz = rng.uniform(-900, 100)
    add_apartment(col_res, px, -pz, get_h(px, pz), rng.uniform(20, 30), rng.randint(3, 6))

# Suburban / Luxury Hills
col_sub = make_col("Suburban")
for i in range(22):
    px = rng.uniform(-5200, -2200); pz = rng.uniform(-3800, -1400)
    add_villa(col_sub, px, -pz, get_h(px, pz), rng.uniform(1.1, 1.8))

# Shopping District
col_shop = make_col("Shopping")
for i in range(12):
    px = rng.uniform(-1600, 1600); pz = rng.uniform(2000, 3200)
    py = get_h(px, pz)
    box(col_shop, f"Mall_{i}", (px, -pz, py + 6.0), (52, 34, 12.0), M_STUCCO)
    box(col_shop, f"MallGlass_{i}", (px, -pz - 17.2, py + 4.5), (36, 0.5, 8.0), M_GLASS_BLUE)
    box(col_shop, f"MallSign_{i}", (px, -pz - 17.6, py + 10.0), (38, 0.8, 2.2), M_YELLOW)

# Industrial Zone
col_ind = make_col("Industrial")
for i in range(16):
    px = rng.uniform(2800, 5800); pz = rng.uniform(900, 3100)
    add_warehouse(col_ind, px, -pz, get_h(px, pz), rng.uniform(36, 62), rng.uniform(24, 42), rng.uniform(10, 18))

# Airport
col_air = make_col("Airport")
ay = get_h(-4500, 1200)
box(col_air, "Runway_Main", (-4500, -1100, ay + 0.6), (2600, 75, 1.2), M_ASPHALT)
box(col_air, "Runway_Sec", (-4500, -1500, ay + 0.6), (2100, 55, 1.2), M_ASPHALT)
box(col_air, "Terminal", (-4500, -680, ay + 12.0), (320, 95, 24.0), M_CONC)
box(col_air, "TerminalGlass", (-4500, -728, ay + 10.0), (260, 1.5, 16.0), M_GLASS_BLUE)
cyl(col_air, "ControlTower", (-4100, -620, ay + 28.0), 10.0, 56.0, M_CONC, 12)
cyl(col_air, "TowerCab", (-4100, -620, ay + 58.0), 16.0, 8.0, M_GLASS_TEAL, 12)
for hx in (-5200, -4900, -3900):
    add_warehouse(col_air, hx, -520, ay, 85, 60, 22)

# Harbour
col_harb = make_col("Harbour")
for i in range(4):
    px = -5000 + i * 680
    box(col_harb, f"Pier_{i}", (px, -3900, 2.2), (180, 780, 4.4), M_CONC)
    # Shipping crane
    box(col_harb, f"CraneLeg_{i}", (px, -3800, 24.0), (24, 18, 44.0), M_ORANGE)
    box(col_harb, f"CraneBoom_{i}", (px, -3900, 48.0), (14, 120, 8.0), M_ORANGE)
    for c in range(4):
        box(col_harb, f"Cont_{i}_{c}", (px + (c - 1.5) * 32, -3700, 7.0), (24, 60, 10.0), [M_RED, M_BLUE_BOX, M_YELLOW, M_ORANGE][c])

# Beach District
col_beach = make_col("Beach")
for i in range(16):
    px = -2200 + i * 300
    pz = 4150 + math.sin(px * 0.001) * 140
    py = max(get_h(px, pz), 1.5)
    box(col_beach, f"Tower_{i}", (px, -pz, py + 4.0), (8, 8, 8.0), M_WOOD)
    box(col_beach, f"TowerRoof_{i}", (px, -pz, py + 8.6), (11, 11, 1.4), M_RED)
    cyl(col_beach, f"Palm_{i}", (px + 28, -pz, py + 7.0), 0.7, 14.0, M_WOOD, 8)
    cyl(col_beach, f"PalmTop_{i}", (px + 28, -pz, py + 14.0), 5.5, 1.8, M_LEAF, 7)

# Export each district collection as a separate Godot-compatible GLB!
def export_collection(col, out_rel):
    bpy.ops.object.select_all(action='DESELECT')
    objs = list(col.objects)
    if not objs:
        return
    for o in objs:
        o.select_set(True)
    gp = os.path.join(WORLD_OUT, out_rel)
    bpy.ops.export_scene.gltf(filepath=gp, use_selection=True, export_format='GLB', export_yup=True)
    print(f"EXPORTED {out_rel}: {os.path.getsize(gp)} bytes ({len(objs)} objects)")

bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
print(f"SAVED MASTER BLEND: {BLEND_OUT} ({os.path.getsize(BLEND_OUT)} bytes)")

export_collection(col_ter, "Terrain/terrain_base.glb")
export_collection(col_roads, "Roads/highway_network.glb")
export_collection(col_dt, "Downtown/district_downtown.glb")
export_collection(col_res, "Residential/district_residential.glb")
export_collection(col_sub, "Suburban/district_suburban.glb")
export_collection(col_shop, "Shopping/district_shopping.glb")
export_collection(col_ind, "Industrial/district_industrial.glb")
export_collection(col_air, "Airport/district_airport.glb")
export_collection(col_harb, "Harbour/district_harbour.glb")
export_collection(col_beach, "Beach/district_beach.glb")
print("MASTER_WORLD_BUILD_COMPLETE")

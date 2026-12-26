"""
Creates the editable Blender 5.1 source project for the 256 km^2 Aurelia Bay world
from world/terrain/world_heightmap.bin (overview mesh at 1:100 scale for smooth viewport navigation).
"""
import bpy, os, numpy as np

ROOT = r"c:\Users\Prahan\Documents\MyOffice\gta"
BIN_PATH = os.path.join(ROOT, "world", "terrain", "world_heightmap.bin")
BLEND_OUT = os.path.join(ROOT, "blender_source", "aurelia_bay_256km2.blend")

bpy.ops.wm.read_factory_settings(use_empty=True)

H = np.fromfile(BIN_PATH, dtype=np.float32).reshape((1025, 1025))
# Downsample 8x to 129x129 for responsive Blender viewport (scaled 1:100 so 160x160m in Blender)
stride = 8
Hs = H[::stride, ::stride]
ny, nx = Hs.shape
verts = []
faces = []
scale = 160.0 / (nx - 1)
for iz in range(ny):
    for ix in range(nx):
        x = (ix - (nx - 1) * 0.5) * scale
        y = ((ny - 1) * 0.5 - iz) * scale
        z = float(Hs[iz, ix]) * 0.01
        verts.append((x, y, z))

for iz in range(ny - 1):
    for ix in range(nx - 1):
        a = iz * nx + ix
        b = a + 1
        c = a + nx + 1
        d = a + nx
        faces.append((a, b, c, d))

mesh = bpy.data.meshes.new("AureliaBay_Overview_Terrain")
mesh.from_pydata(verts, [], faces)
mesh.update()
for p in mesh.polygons:
    p.use_smooth = True

obj = bpy.data.objects.new("AureliaBay_Overview_Terrain", mesh)
bpy.context.collection.objects.link(obj)

# Add sea level plane
bpy.ops.mesh.primitive_plane_add(size=165.0, location=(0, 0, 0))
sea = bpy.context.active_object
sea.name = "Pacific_Ocean_Level"
m_sea = bpy.data.materials.new("OceanMat")
m_sea.use_nodes = True
m_sea.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.04, 0.24, 0.42, 1.0)
m_sea.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.14
sea.data.materials.append(m_sea)

# Save terrain overview material
m_ter = bpy.data.materials.new("TerrainOverviewMat")
m_ter.use_nodes = True
m_ter.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.38, 0.44, 0.30, 1.0)
m_ter.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.88
obj.data.materials.append(m_ter)

bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
print(f"SAVED_BLENDER_WORLD: {BLEND_OUT} ({os.path.getsize(BLEND_OUT)} bytes)")

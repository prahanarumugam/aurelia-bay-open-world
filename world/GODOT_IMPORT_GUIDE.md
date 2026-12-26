# Aurelia Bay 16 × 16 km (256 km²) — Blender → Godot 4 Import & Streaming Report

## Master Blender Source
- [aurelia_bay_master_256km2.blend](../blender_source/aurelia_bay_master_256km2.blend) (`829 KB`, Blender 5.1.2, `1 unit = 1 m`)
- Built via [build_master_world_districts.py](../blender_source/build_master_world_districts.py)

## Exported District GLBs (`res://World/`)
| District | File | Size | Contents |
|---|---|---|---|
| Terrain | `World/Terrain/terrain_base.glb` | `597 KB` | Full 16 km × 16 km heightfield (`-37.7 m` to `+665.3 m`) |
| Roads | `World/Roads/highway_network.glb` | `196 KB` | N-S & E-W multi-lane highway network with yellow centerlines |
| Downtown | `World/Downtown/district_downtown.glb` | `196 KB` | Stepped glass skyscrapers, podium lobbies, crowns, spires, beacons |
| Residential | `World/Residential/district_residential.glb` | `190 KB` | Mid-rise stucco/brick apartments with balconies & roofs |
| Suburban | `World/Suburban/district_suburban.glb` | `128 KB` | SoCal villas with terracotta roofs & garages |
| Shopping | `World/Shopping/district_shopping.glb` | `52 KB` | Retail malls, glass atriums, signage bands |
| Industrial | `World/Industrial/district_industrial.glb` | `139 KB` | Warehouses, roll-up loading bays, concrete aprons |
| Airport | `World/Airport/district_airport.glb` | `37 KB` | Dual runways, terminal, control tower, hangars |
| Harbour | `World/Harbour/district_harbour.glb` | `39 KB` | 4 piers, gantry shipping cranes, multi-color containers |
| Beach | `World/Beach/district_beach.glb` | `102 KB` | Lifeguard towers & coastal palms |

## Streaming in Godot 4
- Keep `res://scenes/world/world_inspector.tscn` (`chunk_manager.gd`) for **3 × 3 chunk streaming** (`256` JSON chunks in `world/chunks/`, `0.000 m` edge seam error).
- To add collisions on any district `.glb`, select the imported `MeshInstance3D` nodes in Godot and use **Mesh → Create Trimesh Static Body** (or call `create_trimesh_collision()` in GDScript on load).
- All district coordinates share the exact global origin `(0, 0, 0)` matching `world_heightmap.bin` (`X, Z ∈ [-8000, +8000]`).

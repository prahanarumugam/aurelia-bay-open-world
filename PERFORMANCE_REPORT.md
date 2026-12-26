# PERFORMANCE_REPORT — Aurelia Bay
_Auto-generated on 2026-12-25 23:43:28_

## Target Hardware & Rendering Profile
- **GPU**: Intel(R) UHD Graphics (integrated)
- **RAM**: 16 GB | **OS**: Windows
- **Primary Renderer**: Godot 4.8 **Forward Mobile** (`1280×720`, FXAA, ETC2/ASTC texture compression, shadow atlas `2048`/`1024`, adaptive mobile resolution scaling in `MEDIUM` preset)
- **Optional High-End Path**: `harbor_atmosphere.gd` automatically enables `SSAO`, `SSIL`, `SSR`, `TAA`, and `ReflectionProbe` only when launched under `forward_plus`.

## Optimizations Applied
- `MultiMeshInstance3D` instancing for checkered road barrels, orange traffic cones, sandstone promenade balustrades, agave rosettes, and hibiscus bushes (`scripts/world/coastal_boulevard.gd`)
- `visibility_range_end` distance culling on buildings (`260 m`), streetlamps/bus stop (`185 m`), props/flora (`120–155 m`), and interior props (`95 m`)
- LOD mesh pairing: `street_tree_near.glb` / `street_tree_far.glb` + `car_luxury_gt_lod1.glb`
- 16×16 (`256 km²`) chunk streaming system preserved intact (`scenes/world/world_inspector.tscn`, `0.000000 m` seam delta across 480 borders)
- Lightweight procedural sky (`shaders/harbor_sky.gdshader`) updated incrementally (`2.0 s` radiance cadence) with dynamic streetlight pools limited to `2` local spotlights on Mobile (`6` on Forward+)

## Top 15 Highest-Triangle Models
| Asset | Category | Tris | Size | Used? |
|---|---|---:|---:|:---:|
| `assets/imported_ktm_world/models/basantapur_core.glb` | Environment/Prop | 1,019,575 | 71.78 MB | Yes |
| `assets/imported_open_assets/vehicles/mclaren_mcl35m/scene.gltf` | Vehicle | 954,093 | 121.8 KB | Yes |
| `assets/imported_ktm_world/models/nexperience/tundikhel.glb` | Environment/Prop | 506,888 | 49.23 MB | Yes |
| `assets/imported_ktm_world/models/nexperience/rani.glb` | Environment/Prop | 428,142 | 35.37 MB | Yes |
| `assets/imported_ktm_world/models/nexperience/ratna.glb` | Environment/Prop | 325,315 | 39.59 MB | Yes |
| `assets/imported_open_assets/vehicles/spacecraft/scene.gltf` | Vehicle | 300,513 | 18.1 KB | Yes |
| `assets/defy_assets/cars/porshe.glb` | Vehicle | 282,604 | 9.30 MB | Yes |
| `assets/characters/aurelia/harbor_driver.glb` | Character | 129,426 | 11.91 MB | Yes |
| `assets/characters/boy_rigged.glb` | Character | 97,917 | 8.24 MB | No |
| `assets/characters/urw6es6e.glb` | Character | 97,917 | 7.57 MB | No |
| `assets/defy_assets/heli/bell_429_helicopter.glb` | Vehicle | 83,322 | 2.92 MB | Yes |
| `assets/defy_assets/weapons/rpg-7.glb` | Weapon | 83,204 | 6.04 MB | No |
| `assets/imported_open_assets/characters/vip_suit/scene.gltf` | Character | 78,492 | 103.2 KB | Yes |
| `assets/defy_assets/maps/city_prisma_3d/city_prisma_3d.gltf` | World/Map | 60,338 | 23.9 KB | Yes |
| `assets/defy_assets/planes/plane1.glb` | Vehicle | 54,850 | 3.38 MB | No |

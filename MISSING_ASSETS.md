# MISSING_ASSETS — Aurelia Bay
_Auto-generated on 2026-12-25 23:43:28_

Truthful audit of requested categories not yet built or only partially covered:

## Characters & Animations
- [ ] Female playable character (rigged + clothing/hair variants)
- [ ] Role-specific NPCs beyond existing `bay_resident`, `bay_worker`, `harbor_contact`, `private_security`: Police officer, Shopkeeper, Taxi driver, Delivery worker, Restaurant staff, Paramedic/Firefighter
- [ ] Missing animations on active player rig (`assets/characters/aurelia/harbor_driver.glb`, currently `Idle, Walk, Run, Jump`): `Driving`, `Steering`, `EnterVehicle`, `ExitVehicle`, `Sitting`, `Talking`, `Interact`

## Vehicles
- [ ] Ambulance, Fire Engine, City Bus, Delivery Van, Heavy Truck, Classic Convertible, Hatchback
- [ ] Functional wheel-by-wheel steering/spin separation on newly exported unified chassis GLBs (currently chassis GLBs contain fixed sculpted wheels; dummy `VehicleWheel3D/Mesh` nodes are hidden to avoid duplication)
- [ ] LOD1/LOD2 meshes for vehicles other than `car_luxury_gt_lod1.glb`

## Buildings & Interiors
- [ ] Dedicated Hospital, Police Station, Hotel, and full multi-room enterable building interiors (current release provides `interior_furniture_pack.glb` showcased at the beach café veranda)
- [ ] Tunnels and suspension bridges integrated into the main boulevard

## Validation / Import Warnings Requiring Attention
- `assets/buildings/building_miami_deco.glb` (**WARN**): Missing TEXCOORD_0 UV coordinates
- `assets/defy_assets/cars/porshe.glb` (**WARN**): High poly count (282,604 tris) for Intel UHD
- `assets/environment/city_detail/coastal_scrub.glb` (**WARN**): Missing TEXCOORD_0 UV coordinates
- `assets/imported_ktm_world/models/basantapur_core.glb` (**WARN**): 1/378 primitives lack NORMAL; 3/378 primitives lack UV; High poly count (1,019,575 tris) for Intel UHD
- `assets/imported_ktm_world/models/nexperience/rani.glb` (**WARN**): High poly count (428,142 tris) for Intel UHD
- `assets/imported_ktm_world/models/nexperience/ratna.glb` (**WARN**): High poly count (325,315 tris) for Intel UHD
- `assets/imported_ktm_world/models/nexperience/tundikhel.glb` (**WARN**): High poly count (506,888 tris) for Intel UHD
- `assets/imported_open_assets/vehicles/mclaren_mcl35m/scene.gltf` (**WARN**): 95/97 primitives lack UV; High poly count (954,093 tris) for Intel UHD
- `assets/imported_open_assets/vehicles/spacecraft/scene.gltf` (**WARN**): High poly count (300,513 tris) for Intel UHD
- `assets/vehicles/yellow_cab.glb` (**WARN**): Missing TEXCOORD_0 UV coordinates
- `World/terrain/terrain_base.glb` (**WARN**): Missing TEXCOORD_0 UV coordinates; Unreferenced by scenes/scripts (library/reserve asset)

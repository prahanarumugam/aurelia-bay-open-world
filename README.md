# Aurelia Bay / Kathmandu Open World (Godot 4.8)

Native Windows PC 3D open-world prototype built with **Godot 4.8 (Forward Mobile)** and **Blender 5.1.2**, featuring:

- **Streamed Kathmandu Valley main world** (`scenes/main/main.tscn`) with OSM-derived terrain, roads, buildings, Newar architecture, walking NPCs, road-loop traffic, wet stone street shading, day/night cycle, and ambient soundscape.
- **Backed-up Aurelia Bay coastal boulevard** (`scenes/main/main_aurelia_backup.tscn`, press **`F8`** in-game) with custom Blender MCP coastal arcade buildings, beach café, gas station, Victorian lamps, feathered palms, agave, hibiscus bushes, promenade balustrade, checkered barrels, traffic cones, signage, banners, and interactive pigeon flock.
- **Playable Vehicle Fleet**: `LuxuryGT` (convertible GT), `SupercarApex`, `SportCoupe`, `CoastalSUV`, `CoastalPickup`, `VintageVan`, `PoliceCruiser`, and `YellowCab` — all running on `VehicleBody3D` physics with looping engine audio, nitro boost, handbrake drift, and flip recovery.
- **6-Weapon Arsenal**: `1` Unarmed · `2` Beretta 9mm · `3` AK-47 · `4` Remington 870 Shotgun · `5` UMP-45 SMG · `6` RPG-7 · `R` Reload.
- **Live GTA-Style Cheat Codes** (type while playing):
  - `HESOYAM` (Full HP + `Rs 25,000`) · `FULLCLIP` / `UZUMYMW` (Max ammo)
  - `SPAWNGT` · `SPAWNCAR` · `SPAWNSUV` · `SPAWNPICKUP` · `SPAWNPD` · `SPAWNCAB` · `SPAWNVAN` · `SPAWNAPEX`
  - `NITRO` / `SPEEDY` · `RAIN` / `ALOVEP` · `SUNNY` / `AFZLLQLL` · `NIGHT` / `DAY` · `MOON` · `FAST` · `KILLALL` / `BOOM`
- **Weather & Post-FX**: Press **`T`** for rain curtain, single-pass radial speed blur while driving fast, dynamic cerulean sky & cumulus clouds (`shaders/harbor_sky.gdshader`).
- **256 km² Chunk Streaming Inspector**: `scenes/world/world_inspector.tscn`.
- **Asset Self-Validation Reports**: See `tools/validate_assets.py`, `ASSET_MASTER_LIST.md`, `ASSET_VALIDATION_REPORT.md`, `CHARACTER_CATALOG.md`, `VEHICLE_CATALOG.md`, `ENVIRONMENT_CATALOG.md`, `MISSING_ASSETS.md`, and `PERFORMANCE_REPORT.md`.

## Requirements
- **Godot 4.8** (Forward Mobile renderer, optimized for Intel UHD Graphics & 16 GB RAM at `1280×720`)
- **Blender 5.1+** (optional, to edit `.blend` sources under `blender_source/`)

## Excluded Heavy Binaries (`> 25 MB`)
To keep this GitHub repository fast and lightweight, `.gitignore` excludes `.godot/`, `.venv/`, `backups/`, `OpenWorldProject/`, and 5 large assets (`> 25 MB`):
- `assets/imported_ktm_world/models/basantapur_core.glb` (`71.8 MB`)
- `assets/imported_ktm_world/models/nexperience/tundikhel.glb` (`49.2 MB`)
- `assets/imported_ktm_world/models/nexperience/ratna.glb` (`39.6 MB`)
- `assets/imported_ktm_world/models/nexperience/rani.glb` (`35.4 MB`)
- `assets/imported_open_assets/vehicles/mclaren_mcl35m/scene.bin` (`26.5 MB`)

## Controls
- `WASD` Move / Drive · `Shift` Sprint / Nitro · `Space` Jump / Handbrake Drift · `F` Enter/Exit Vehicle
- `X` Flip Car Upright · `E` Interact · `T` Toggle Rain · `F8` Toggle Coastal Backup Scene · `Esc` Pause

## Licences & Attribution
Preserve and review third-party attributions before any commercial or redistributed build:
- [assets/imported_ktm_world/models/CREDITS.md](assets/imported_ktm_world/models/CREDITS.md) *(includes CC BY-NC 4.0 note for `patan_lion.glb`)*
- [assets/imported_ktm_world/textures/CREDITS.md](assets/imported_ktm_world/textures/CREDITS.md) *(CC BY-SA 4.0 for `kal-bhairav-surface.jpg`)*
- [assets/textures/ktm_polyhaven/LICENSE.txt](assets/textures/ktm_polyhaven/LICENSE.txt) *(Poly Haven CC0)*
- OpenStreetMap-derived Kathmandu map data © OpenStreetMap contributors (`ODbL 1.0`).

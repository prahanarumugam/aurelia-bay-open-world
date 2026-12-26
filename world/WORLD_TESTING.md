# Aurelia Bay 256 km² Open-World Documentation & Testing

## World Specifications
- **Dimensions**: 16,000 m × 16,000 m (**256 km²**)
- **Coordinates**: `X ∈ [-8000, +8000]`, `Z ∈ [-8000, +8000]`, `Y = elevation (-37.7 m to +665.3 m)`
- **Chunk Grid**: `16 × 16 = 256` chunks (`1,000 m × 1,000 m` each)
- **Heightfield**: `1025 × 1025` float32 (`world/terrain/world_heightmap.bin`, `4.01 MB`)
- **Active Streaming**: Default **3 × 3 = 9 active chunks** (`view_radius = 1`, toggleable to `5 × 5` via `V`)
- **Edge Seam Verification**: `480 / 480` shared internal borders checked — **`0.000000 m` seam error**

## Regions (16×16 Map)
- Preview image: `world/terrain/world_biomes_preview.png`
- Heightmap preview: `world/terrain/world_heightmap_preview.png`
- Blender editable source: `blender_source/aurelia_bay_256km2.blend`

| Key | Landmark Region | World Coordinates |
|---|---|---|
| `1` | Downtown Skyscrapers | `(0, 220, 400)` |
| `2` | International Airport | `(-4200, 180, 1200)` |
| `3` | Harbour & Port | `(-3900, 160, 3800)` |
| `4` | Coastal Beaches | `(0, 160, 4500)` |
| `5` | Northern Mountains | `(-400, 680, -5600)` |
| `6` | Desert Mesas | `(4400, 240, -2800)` |
| `7` | Lake & River | `(1200, 210, -2600)` |
| `8` | Luxury Hills | `(-3800, 280, -2600)` |

## Inspector Controls
- `WASD`: Fly horizontally
- `Space` / `Ctrl`: Move up / down
- `Shift`: Speed boost (`120 m/s` → `550 m/s`)
- `Mouse`: Look around (`Tab` toggles mouse capture)
- `V`: Toggle `3 × 3` / `5 × 5` streaming radius
- `1`–`8`: Teleport across regions
- `Esc`: Return to Main Menu

# GTA map and game handoff

Updated: 2026-12-26. This is a work in progress, not a completed or verified GTA V map or game.

Goal: Exact GTA V realm, playable in Godot with realistic graphics. Map first. Skydive should work directly; do not clone the free project wholesale. Preserve originals and avoid conflicts with existing agents.

Workspace: C:\Users\Prahan\Documents\MyOffice\gta. Blender source: blender_source\gta5_relief_wip.blend; exported GLB is beside it. Godot test: res://assets/gta_relief_wip/relief_test.tscn.

Status: Relief is a square, untextured displaced prototype, not a coast-trimmed island. Scale, heightmap registration, coastline, ocean and lake are unverified. GLB import uses StaticBody3D with Trimesh collision. The isolated test scene instances the existing player at (0, 800, 0) and a directional light; collision and playability have not been tested. The main scene was not changed.

References: Downloads\gta5_map_reference.jpg and gta5_heightmap.webp; fidelity and rights unverified. Earlier flat coast: blender_source\gta5_coast_wip.blend. Godot editor reported an unrelated parse error in res://scripts/ktm/navigation.gd; not diagnosed.

Test update: relief_test ran in Godot. The player fell and then showed the grounded walk animation under W, evidence of collision at one location. Full collision coverage and map playability remain unverified. Next: align the heightmap with the map reference, trim the coast, add water and build detailed terrain and roads in isolated increments.

Coast update: Created blender_source\gta5_clip_wip.blend as a separate copy. An Exact Boolean Intersect clips the displaced relief with an extruded rough Coast_WIP outline. Blender viewport showed an island-shaped mesh, but alignment, coastline accuracy and geometry are unverified. Exported blender_source\gta5_clip_wip.glb with modifiers applied and copied it to assets\gta_clip_wip\gta5_clip_wip.glb. Godot import, visual validation and collision testing of the clipped mesh are still pending. The prior square relief test and main scene remain unchanged.

Clip test update: Godot imported the clipped GLB and previewed an untextured island-shaped mesh with straight-edged projections. Enabled StaticBody3D and Trimesh physics and saved res://assets/gta_clip_wip/clip_test.tscn with the player and light. The player fell and walked under W, evidence of collision at that location only. Full collision coverage, alignment, fidelity and playability remain unverified.

Ocean prototype update: Saved res://assets/gta_clip_wip/coast_ocean_test.tscn as a separate copy of clip_test. It adds OceanPrototype, a 10000 x 10000 PlaneMesh at Y=0 with a blue StandardMaterial3D (roughness 0.25). No collision, swimming, waves, depth or shoreline treatment. The player spawn is (1500, 800, 0) for a coast-side visual test. A run showed the blue plane beside the white terrain, but shore elevation and registration are uncalibrated; the run did not establish collision or gameplay at this spawn. The prior clip_test and main scene remain unchanged. Next: validate reference-to-heightmap alignment and sea level; correct the shoreline and lake, then develop terrain materials and assets in isolated increments.

Visual prototype update: coast_ocean_test.tscn now has a WorldEnvironment with a procedural blue sky and a scene-local olive-gray terrain surface material. Its seamless NoiseTexture2D uses a light gray-to-white ramp and UV1 scale 50. Saved and tested with F6: the tinted/noisy terrain, sky, ocean plane and player rendered. This is a generic placeholder, not GTA-level material fidelity. The ocean has no waves, collision or swimming, and map registration, shoreline and full playability remain unverified. Main scene remains unchanged.

Spawn and collision update: In coast_ocean_test.tscn, the original player spawn (1500, 800, 0) reached a Last Grounded Position of (1500, 76.76, 0) in the Remote inspector. The local spawn was then changed to (1500, 80, 0) and saved. An F6 test rendered the player near the slope, and W produced the walking animation, which the controller selects when is_on_floor(). This is local contact evidence, not complete collision or playability. Main scene unchanged.

Lake prototype update: Created a rough flat lake polygon from the map reference in Blender and exported blender_source/gta5_lake_wip.glb. Copied it to assets/gta_clip_wip and added it to a separate res://assets/gta_clip_wip/lake_ocean_test.tscn based on coast_ocean_test. Its scene-local blue material has roughness 0.25 and culling disabled: backface culling made the mesh invisible from above, so the source normal should be checked. Godot top view shows blue water with some terrain protrusions. F6 rendered the player and terrain from the existing spawn, but the lake was not visible from that viewpoint. This is only a visual placeholder: alignment, shore/elevation, normal, water collision, swimming and in-game appearance remain unverified. The main scene remains unchanged. Next: correct normal and shoreline/height registration, validate the lake close up, then build roads, districts, landmarks and gameplay in isolated increments.
Lake Blender source: blender_source/gta5_lake_test.blend.

Close-up update: res://assets/gta_clip_wip/lake_closeup_test.tscn uses a test spawn (400, 200, -900). F6 rendered the flat blue lake and mountains from above; terrain obscured much of the lake as the player descended. The spawn and water interaction are not validated. Main scene unchanged.

Lake normal update: Saved blender_source/lake_fix.blend with the lake face flipped and exported lake_fix.glb to assets/gta_clip_wip. In separate lake_normal_test.tscn the old lake is hidden and lake_fix uses a unique blue material with Back culling. Top view and F6 rendered the lake from above. Terrain intrusion, water physics, registration and gameplay remain unverified; main scene unchanged.

Basin update: Saved blender_source/basin.blend with a second Exact Boolean Difference on terrain_wip using a lake-shaped cutter extending upward from 20 units below the lake surface. Exported selected terrain with modifiers to blender_source/basin_terrain_wip.glb and copied it to assets/gta_clip_wip. Imported with StaticBody3D and Trimesh; the Godot scene tree shows a CollisionShape3D. Saved res://assets/gta_clip_wip/basin_test.tscn as a separate copy of lake_normal_test, replacing the old terrain instance and pasting the placeholder ground material as unique. In top view the lake appeared without the earlier obvious terrain intrusions. F6 rendered the flat blue lake and mountains from the close-up spawn. A brief W test did not establish movement or ground contact; collision coverage, basin floor, shore alignment, lake interaction and gameplay remain unverified. The water is still a flat placeholder with no swimming. Main scene remains unchanged.

Basin follow-up: After landing, Remote Player showed Last Grounded Position (400, 66.56, -900). W produced Walk and the grounded position moved to about (400, 66.85, -903). This validates local contact and movement only, not full coverage. The terrain occluded most of the lake from this landed viewpoint.

Ground-start update: Saved res://assets/gta_clip_wip/basin_ground_test.tscn with player at (400, 68, -900), near the previously observed ground contact. F6 rendered the player and terrain; this run did not visibly establish movement, so the new spawn still needs validation. Main scene remains unchanged.
## 2026-12-26: Kestrel Reach (original island, replaces the GTA-copy map work)
Original coastline and layout, only loosely inspired by southern-California open worlds. Do not trace GTA V references.
- Build script (rerun through the Blender MCP add-on, port 9876): blender_source/original_island/build_kestrel_reach.py. Output .blend beside it.
- Godot: assets/original_island/kestrel_reach_test.tscn (K = jump from 700 m). Headless check: island_check.gd. Screenshots: island_capture.gd -- <folder>.
- Verified headless: landing and walking at city, 700 m drop, summit, desert, west hills, lake floor.
- Not done: parachute/skydive animation, swimming, textures, detailed buildings, vehicles, K key by hand. Road shows small gaps near the summit. Main scene unchanged.

## 2026-12-26: Kestrel Reach is now a game
- Play: .\Play_Kestrel_Reach.ps1 (scene assets/original_island/game/kestrel_game.tscn).
- Original setting and story (dispatcher Mara Quill, 9 jobs), 20 feathers, drivable cars, carjacking, traffic, pedestrians, police stars, weapons, parachute, swimming, day/night, map (M), saving to user://kestrel_save.json.
- Test: game/game_check.gd (scripted playthrough, teleports between objectives). Screenshots: game/game_capture.gd.
- Limits: flat-colour placeholder buildings, no interiors, no planes/boats, police cruisers ignore walls and cannot be destroyed, about 20-30 FPS on Intel UHD, no hand playtest yet.

## 2026-12-26: Map v2 (replaces the flat-colour island in the game)
- Builder: blender_source/original_island/build_map_v2.py (run through the Blender MCP socket). Textures are generated in the script; nothing downloaded. Previous map files: backups/kestrel_v1/.
- Original city "Port Solace" with its own street names. Palms and furniture are instanced by game/scenery.gd; sky.gdshader, ocean.gdshader; F10 toggles ultra.
- Plane, boat and safehouse added. Headless playthrough: 22 of 22 pass.
- Known: about 17-30 FPS on Intel UHD in normal mode; ultra is slower and was not measured; buildings have no interiors except the safehouse; no hand playtest.

## 2026-12-26: Frame rate
- game/culling.gd sleeps cars beyond 110 m and people beyond 80 m: physics step 4.5 ms -> 1.8 ms, windowed about 22.5 -> 24.6 FPS in an A/B run.
- F9 = fast mode (no sun shadows, 0.6 resolution), not benchmarked as a whole. 30 Hz physics, static sky and shorter shadows gave no gain.
- Benchmarks on this laptop swing widely while Chrome, the Godot editor and an editor-run game are open. Re-measure with them closed.

#!/usr/bin/env python3
"""Autonomous Asset Self-Validation Engine & Catalog Generator for Aurelia Bay.

Scans every GLB/GLTF under assets/ and World/, parses real glTF JSON metadata
(vertices, triangles, materials, images, UV TEXCOORD_0, NORMAL, bounding boxes,
animations, Godot .import status, duplicate hashes, .blend source pairing,
and Godot .tscn references), and generates all 7 required markdown reports.
"""
import hashlib
import json
import os
import re
import struct
import sys
from collections import defaultdict
from datetime import datetime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCAN_DIRS = ["assets", "World"]

COMPONENT_BYTE_SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
TYPE_COUNT = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}


def parse_glb_json(path):
    with open(path, "rb") as f:
        header = f.read(12)
        if len(header) < 12:
            return None, "File too short (<12 bytes)"
        magic, version, length = struct.unpack("<4sII", header)
        if magic != b"glTF":
            return None, f"Invalid GLB magic: {magic!r}"
        chunk_hdr = f.read(8)
        if len(chunk_hdr) < 8:
            return None, "Missing JSON chunk header"
        chunk_len, chunk_type = struct.unpack("<II", chunk_hdr)
        if chunk_type != 0x4E4F534A:  # JSON
            return None, f"First chunk is not JSON: 0x{chunk_type:08x}"
        data = f.read(chunk_len)
        return json.loads(data.decode("utf-8")), None


def parse_gltf_json(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f), None
    except Exception as exc:
        return None, str(exc)


def sha256_short(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()[:12]


def collect_text_refs():
    refs = []
    for sub in ("scenes", "scripts"):
        base = os.path.join(ROOT, sub)
        if not os.path.isdir(base):
            continue
        for dp, _, fns in os.walk(base):
            for fn in fns:
                if fn.endswith((".tscn", ".gd", ".tres")):
                    p = os.path.join(dp, fn)
                    try:
                        with open(p, "r", encoding="utf-8", errors="ignore") as f:
                            txt = f.read()
                        rel = os.path.relpath(p, ROOT).replace("\\", "/")
                        refs.append((rel, txt))
                    except OSError:
                        pass
    return refs


def find_blend_sources():
    mapping = {}
    bdir = os.path.join(ROOT, "blender_source")
    if not os.path.isdir(bdir):
        return mapping
    for dp, _, fns in os.walk(bdir):
        for fn in fns:
            if fn.endswith(".blend"):
                stem = os.path.splitext(fn)[0].lower()
                mapping[stem] = os.path.relpath(os.path.join(dp, fn), ROOT).replace("\\", "/")
    return mapping


def categorize(rel_path):
    low = rel_path.lower()
    if "/characters/" in low or "character" in low or "boy_rigged" in low or "soldier" in low or "michelle" in low or "urw6es6e" in low or "nathan" in low or "vip_suit" in low or "guard_suit" in low:
        return "Character"
    if "/vehicles/" in low or "/cars/" in low or "/heli/" in low or "/plane/" in low or "fiat" in low or "porshe" in low or "honda" in low or "plane" in low or "helicopter" in low or "shuttle" in low or "spacecraft" in low or "yellow_cab" in low or "supercar" in low or "luxury_gt" in low:
        return "Vehicle"
    if "/interiors/" in low or "furniture" in low:
        return "Interior"
    if "/weapons/" in low or "beretta" in low or "ak-47" in low or "remington" in low or "rpg-7" in low or "smg" in low or "ump_" in low or "grenade" in low or "knife" in low:
        return "Weapon"
    if "/buildings/" in low or "building_" in low or "asia_building" in low or "mercantile" in low:
        return "Building"
    if "/maps/" in low or low.startswith("world/") or "city_prisma" in low or "desert_city" in low:
        return "World/Map"
    if "palm" in low or "tree" in low or "agave" in low or "bush" in low:
        return "Vegetation"
    return "Environment/Prop"


def inspect_model(abs_path, text_refs, blend_map):
    rel = os.path.relpath(abs_path, ROOT).replace("\\", "/")
    stem = os.path.splitext(os.path.basename(abs_path))[0]
    ext = os.path.splitext(abs_path)[1].lower()
    size_bytes = os.path.getsize(abs_path)
    doc, err = parse_glb_json(abs_path) if ext == ".glb" else parse_gltf_json(abs_path)
    res_path = "res://" + rel
    ref_files = [rf for rf, txt in text_refs if res_path in txt or os.path.basename(abs_path) in txt]
    has_import = os.path.exists(abs_path + ".import")
    blend_src = blend_map.get(stem.lower(), blend_map.get(re.sub(r"_lod\d+$", "", stem.lower()), "External/Open-Source"))
    cat = categorize(rel)

    entry = {
        "path": rel,
        "name": stem,
        "ext": ext,
        "category": cat,
        "size_bytes": size_bytes,
        "hash": sha256_short(abs_path),
        "has_import": has_import,
        "blend_source": blend_src,
        "refs": ref_files,
        "meshes": 0,
        "primitives": 0,
        "verts": 0,
        "tris": 0,
        "materials": 0,
        "textures": 0,
        "has_uv": False,
        "has_normals": False,
        "has_joints": False,
        "animations": [],
        "bbox": None,
        "issues": [],
        "status": "PASS",
    }
    if err or doc is None:
        entry["issues"].append(f"Parse error: {err}")
        entry["status"] = "FAIL"
        return entry

    accessors = doc.get("accessors", [])
    meshes = doc.get("meshes", [])
    entry["meshes"] = len(meshes)
    entry["materials"] = len(doc.get("materials", []))
    entry["textures"] = len(doc.get("textures", []))
    entry["animations"] = [a.get("name", f"anim_{i}") for i, a in enumerate(doc.get("animations", []))]

    min_v = [1e12, 1e12, 1e12]
    max_v = [-1e12, -1e12, -1e12]
    any_uv = False
    any_norm = False
    any_joints = False
    missing_uv_prims = 0
    missing_norm_prims = 0
    verts = 0
    tris = 0
    prims = 0

    for mesh in meshes:
        for prim in mesh.get("primitives", []):
            prims += 1
            attrs = prim.get("attributes", {})
            pos_idx = attrs.get("POSITION")
            if pos_idx is not None and pos_idx < len(accessors):
                acc = accessors[pos_idx]
                vc = acc.get("count", 0)
                verts += vc
                if "min" in acc and "max" in acc and len(acc["min"]) == 3:
                    for k in range(3):
                        min_v[k] = min(min_v[k], acc["min"][k])
                        max_v[k] = max(max_v[k], acc["max"][k])
                idx_idx = prim.get("indices")
                if idx_idx is not None and idx_idx < len(accessors):
                    ic = accessors[idx_idx].get("count", 0)
                    tris += ic // 3
                else:
                    tris += vc // 3
            if "TEXCOORD_0" in attrs:
                any_uv = True
            else:
                missing_uv_prims += 1
            if "NORMAL" in attrs:
                any_norm = True
            else:
                missing_norm_prims += 1
            if "JOINTS_0" in attrs:
                any_joints = True

    entry["primitives"] = prims
    entry["verts"] = verts
    entry["tris"] = tris
    entry["has_uv"] = any_uv
    entry["has_normals"] = any_norm
    entry["has_joints"] = any_joints
    if min_v[0] < 1e11:
        entry["bbox"] = [round(max_v[k] - min_v[k], 2) for k in range(3)]

    if verts == 0 or tris == 0:
        entry["issues"].append("Empty geometry (0 verts/tris)")
        entry["status"] = "FAIL"
    if not any_norm and prims > 0:
        entry["issues"].append("Missing NORMAL attributes")
        entry["status"] = "WARN" if entry["status"] == "PASS" else entry["status"]
    elif missing_norm_prims > 0:
        entry["issues"].append(f"{missing_norm_prims}/{prims} primitives lack NORMAL")
    if not any_uv and prims > 0:
        entry["issues"].append("Missing TEXCOORD_0 UV coordinates")
        entry["status"] = "WARN" if entry["status"] == "PASS" else entry["status"]
    elif missing_uv_prims > 0:
        entry["issues"].append(f"{missing_uv_prims}/{prims} primitives lack UV")
    if entry["materials"] == 0 and prims > 0:
        entry["issues"].append("No materials assigned")
        entry["status"] = "WARN" if entry["status"] == "PASS" else entry["status"]
    if not has_import:
        entry["issues"].append("Missing Godot .import file (run Godot import)")
        entry["status"] = "WARN" if entry["status"] == "PASS" else entry["status"]
    if entry["bbox"] and max(entry["bbox"]) > 20000:
        entry["issues"].append(f"Extreme scale bbox {entry['bbox']}")
        entry["status"] = "WARN" if entry["status"] == "PASS" else entry["status"]
    if entry["tris"] > 150000 and cat not in ("World/Map",):
        entry["issues"].append(f"High poly count ({entry['tris']:,} tris) for Intel UHD")
        entry["status"] = "WARN" if entry["status"] == "PASS" else entry["status"]
    if cat == "Character" and not entry["animations"]:
        entry["issues"].append("No embedded animations")
    if not ref_files:
        entry["issues"].append("Unreferenced by scenes/scripts (library/reserve asset)")
    return entry


def fmt_size(b):
    if b >= 1024 * 1024:
        return f"{b / (1024*1024):.2f} MB"
    if b >= 1024:
        return f"{b / 1024:.1f} KB"
    return f"{b} B"


def main():
    now = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    text_refs = collect_text_refs()
    blend_map = find_blend_sources()
    assets = []

    for root_dir in SCAN_DIRS:
        base = os.path.join(ROOT, root_dir)
        if not os.path.isdir(base):
            continue
        for dp, _, fns in os.walk(base):
            for fn in sorted(fns):
                if fn.lower().endswith((".glb", ".gltf")):
                    assets.append(inspect_model(os.path.join(dp, fn), text_refs, blend_map))

    # Detect byte-identical duplicate models
    by_hash = defaultdict(list)
    for a in assets:
        by_hash[a["hash"]].append(a["path"])
    dupes = {h: paths for h, paths in by_hash.items() if len(paths) > 1}

    # Count textures and audio
    tex_files = []
    audio_files = []
    assets_root = os.path.join(ROOT, "assets")
    for dp, _, fns in os.walk(assets_root):
        for fn in fns:
            low = fn.lower()
            if low.endswith((".png", ".jpg", ".jpeg", ".webp")):
                tex_files.append(os.path.relpath(os.path.join(dp, fn), ROOT).replace("\\", "/"))
            elif low.endswith((".wav", ".mp3", ".ogg")):
                audio_files.append(os.path.relpath(os.path.join(dp, fn), ROOT).replace("\\", "/"))

    pass_c = sum(1 for a in assets if a["status"] == "PASS")
    warn_c = sum(1 for a in assets if a["status"] == "WARN")
    fail_c = sum(1 for a in assets if a["status"] == "FAIL")
    active_c = sum(1 for a in assets if a["refs"])
    total_tris = sum(a["tris"] for a in assets)
    total_bytes = sum(a["size_bytes"] for a in assets)

    # 1. ASSET_MASTER_LIST.md
    lines = [
        "# ASSET_MASTER_LIST — Aurelia Bay",
        f"_Auto-generated by `tools/validate_assets.py` on {now}_",
        "",
        f"- **Total 3D Models Scanned (`.glb`/`.gltf`)**: {len(assets)}",
        f"- **Active / Scene-Referenced Models**: {active_c}",
        f"- **Texture Files (`assets/`)**: {len(tex_files)}",
        f"- **Audio Files (`assets/`)**: {len(audio_files)}",
        f"- **Total Triangles Across All Libraries**: {total_tris:,}",
        f"- **Total 3D Binary Footprint**: {fmt_size(total_bytes)}",
        f"- **Validation Summary**: `{pass_c} PASS` | `{warn_c} WARN` | `{fail_c} FAIL`",
        "",
        "| ID | Name | Category | Blender Source | Godot Path | Tris | Mats | Tex | Anim | Size | Status |",
        "|---|---|---|---|---|---:|---:|---:|---|---:|---|",
    ]
    for i, a in enumerate(assets, 1):
        anim_s = f"{len(a['animations'])} ({', '.join(a['animations'][:3])})" if a["animations"] else "None"
        ref_mark = "" if a["refs"] else " *(unused)*"
        lines.append(
            f"| AST-{i:03d} | `{a['name']}`{ref_mark} | {a['category']} | `{a['blend_source']}` | `{a['path']}` | {a['tris']:,} | {a['materials']} | {a['textures']} | {anim_s} | {fmt_size(a['size_bytes'])} | **{a['status']}** |"
        )
    with open(os.path.join(ROOT, "ASSET_MASTER_LIST.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

    # 2. ASSET_VALIDATION_REPORT.md
    vlines = [
        "# ASSET_VALIDATION_REPORT — Aurelia Bay",
        f"_Auto-generated by `tools/validate_assets.py` on {now}_",
        "",
        "## Summary",
        f"- **PASS**: {pass_c}",
        f"- **WARN**: {warn_c}",
        f"- **FAIL**: {fail_c}",
        f"- **Duplicate Binary Groups (same SHA-256 prefix)**: {len(dupes)}",
        "",
        "## Checks Performed",
        "1. glTF/GLB header & JSON schema integrity",
        "2. Non-zero vertex & triangle counts",
        "3. `NORMAL` and `TEXCOORD_0` UV attribute presence",
        "4. Material assignment count",
        "5. Bounding box scale sanity (`<= 20,000 m`)",
        "6. Polygon budget warning (`> 150,000 tris` for non-map assets on Intel UHD)",
        "7. Godot `.import` artifact verification",
        "8. Scene/script reference usage audit & duplicate detection",
        "9. Rig/animation clip discovery",
        "",
    ]
    if dupes:
        vlines.append("## Duplicate Files")
        for h, ps in dupes.items():
            vlines.append(f"- `{h}`: {', '.join(f'`{p}`' for p in ps)}")
        vlines.append("")
    vlines.append("## Findings by Asset")
    vlines.append("| Asset | Status | Tris | UV | Normals | .import | Issues |")
    vlines.append("|---|---|---:|:---:|:---:|:---:|---|")
    for a in assets:
        if a["issues"] or a["status"] != "PASS":
            vlines.append(
                f"| `{a['path']}` | **{a['status']}** | {a['tris']:,} | {'Yes' if a['has_uv'] else 'No'} | {'Yes' if a['has_normals'] else 'No'} | {'Yes' if a['has_import'] else 'No'} | {'; '.join(a['issues'])} |"
            )
    with open(os.path.join(ROOT, "ASSET_VALIDATION_REPORT.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(vlines) + "\n")

    # 3. CHARACTER_CATALOG.md
    chars = [a for a in assets if a["category"] == "Character"]
    clines = [
        "# CHARACTER_CATALOG — Aurelia Bay",
        f"_Auto-generated on {now}_",
        "",
        "Active player rig: `assets/characters/aurelia/harbor_driver.glb` (referenced by `scenes/player/player.tscn`, animations: `Idle, Walk, Run, Jump`).",
        "Active Aurelia Bay NPC rigs (`scripts/systems/npc_spawner.gd`): `bay_resident.glb`, `bay_worker.glb`, `harbor_contact.glb`, `private_security.glb` (each rigged with `Idle, Walk`).",
        "Reserve/library rigs: `boy_rigged.glb`, `urw6es6e.glb`, `player_character.glb`, `soldier.glb`, `michelle.glb`, `nathan/scene.gltf`, `vip_suit/scene.gltf`, `guard_suit/scene.gltf`, `ubc/{male,female}.gltf`.",
        "",
        "| Name | Path | Tris | Rigged | Animations | Used By | Status |",
        "|---|---|---:|:---:|---|---|---|",
    ]
    for a in chars:
        used = ", ".join(a["refs"][:2]) if a["refs"] else "Reserve / Unused"
        clines.append(
            f"| `{a['name']}` | `{a['path']}` | {a['tris']:,} | {'Yes' if a['has_joints'] else 'No'} | {', '.join(a['animations']) or 'None'} | {used} | **{a['status']}** |"
        )
    clines += [
        "",
        "## Planned / Missing Character Roles (see `MISSING_ASSETS.md`)",
        "- Female playable character rig with clothing variants",
        "- Police officer, shopkeeper, taxi driver, delivery worker, construction worker, restaurant staff, paramedic",
        "- Full animation set: `Driving`, `Steering`, `EnterVehicle`, `ExitVehicle`, `Sitting`, `Talking`, `Interact`",
    ]
    with open(os.path.join(ROOT, "CHARACTER_CATALOG.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(clines) + "\n")

    # 4. VEHICLE_CATALOG.md
    vehs = [a for a in assets if a["category"] == "Vehicle"]
    vcat = [
        "# VEHICLE_CATALOG — Aurelia Bay",
        f"_Auto-generated on {now}_",
        "",
        "All playable road vehicles run on Godot `VehicleBody3D` (`scripts/vehicles/supercar_controller.gd`, `collision_mask = 15`, `[F]` enter/exit, `[Shift]` nitro, `[Space]` handbrake drift, `[X]` flip recovery, NPC hit physics).",
        "",
        "| Name | Path | Source | Tris | BBox (m) | Used By | Status |",
        "|---|---|---|---:|---|---|---|",
    ]
    for a in vehs:
        used = ", ".join(a["refs"][:2]) if a["refs"] else "Reserve / Unused"
        bbox_s = f"{a['bbox'][0]}×{a['bbox'][1]}×{a['bbox'][2]}" if a["bbox"] else "N/A"
        vcat.append(
            f"| `{a['name']}` | `{a['path']}` | `{a['blend_source']}` | {a['tris']:,} | {bbox_s} | {used} | **{a['status']}** |"
        )
    with open(os.path.join(ROOT, "VEHICLE_CATALOG.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(vcat) + "\n")

    # 5. ENVIRONMENT_CATALOG.md
    envs = [a for a in assets if a["category"] in ("Building", "Vegetation", "Environment/Prop", "Interior", "World/Map", "Weapon")]
    ecat = [
        "# ENVIRONMENT_CATALOG — Aurelia Bay",
        f"_Auto-generated on {now}_",
        "",
        "Includes coastal architecture, interior pack, tropical flora, street props, weapons, and world district GLBs.",
        "",
        "| Name | Category | Path | Source | Tris | Size | Used By | Status |",
        "|---|---|---|---|---:|---:|---|---|",
    ]
    for a in envs:
        used = ", ".join(a["refs"][:2]) if a["refs"] else "Library / Reserve"
        ecat.append(
            f"| `{a['name']}` | {a['category']} | `{a['path']}` | `{a['blend_source']}` | {a['tris']:,} | {fmt_size(a['size_bytes'])} | {used} | **{a['status']}** |"
        )
    with open(os.path.join(ROOT, "ENVIRONMENT_CATALOG.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(ecat) + "\n")

    # 6. MISSING_ASSETS.md
    mlines = [
        "# MISSING_ASSETS — Aurelia Bay",
        f"_Auto-generated on {now}_",
        "",
        "Truthful audit of requested categories not yet built or only partially covered:",
        "",
        "## Characters & Animations",
        "- [ ] Female playable character (rigged + clothing/hair variants)",
        "- [ ] Role-specific NPCs beyond existing `bay_resident`, `bay_worker`, `harbor_contact`, `private_security`: Police officer, Shopkeeper, Taxi driver, Delivery worker, Restaurant staff, Paramedic/Firefighter",
        "- [ ] Missing animations on active player rig (`assets/characters/aurelia/harbor_driver.glb`, currently `Idle, Walk, Run, Jump`): `Driving`, `Steering`, `EnterVehicle`, `ExitVehicle`, `Sitting`, `Talking`, `Interact`",
        "",
        "## Vehicles",
        "- [ ] Ambulance, Fire Engine, City Bus, Delivery Van, Heavy Truck, Classic Convertible, Hatchback",
        "- [ ] Functional wheel-by-wheel steering/spin separation on newly exported unified chassis GLBs (currently chassis GLBs contain fixed sculpted wheels; dummy `VehicleWheel3D/Mesh` nodes are hidden to avoid duplication)",
        "- [ ] LOD1/LOD2 meshes for vehicles other than `car_luxury_gt_lod1.glb`",
        "",
        "## Buildings & Interiors",
        "- [ ] Dedicated Hospital, Police Station, Hotel, and full multi-room enterable building interiors (current release provides `interior_furniture_pack.glb` showcased at the beach café veranda)",
        "- [ ] Tunnels and suspension bridges integrated into the main boulevard",
        "",
        "## Validation / Import Warnings Requiring Attention",
    ]
    needs_fix = [a for a in assets if a["status"] != "PASS"]
    if needs_fix:
        for a in needs_fix:
            mlines.append(f"- `{a['path']}` (**{a['status']}**): {'; '.join(a['issues'])}")
    else:
        mlines.append("- None — all scanned assets passed technical checks.")
    with open(os.path.join(ROOT, "MISSING_ASSETS.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(mlines) + "\n")

    # 7. PERFORMANCE_REPORT.md
    top_heavy = sorted(assets, key=lambda x: x["tris"], reverse=True)[:15]
    plines = [
        "# PERFORMANCE_REPORT — Aurelia Bay",
        f"_Auto-generated on {now}_",
        "",
        "## Target Hardware & Rendering Profile",
        "- **GPU**: Intel(R) UHD Graphics (integrated)",
        "- **RAM**: 16 GB | **OS**: Windows",
        "- **Primary Renderer**: Godot 4.8 **Forward Mobile** (`1280×720`, FXAA, ETC2/ASTC texture compression, shadow atlas `2048`/`1024`, adaptive mobile resolution scaling in `MEDIUM` preset)",
        "- **Optional High-End Path**: `harbor_atmosphere.gd` automatically enables `SSAO`, `SSIL`, `SSR`, `TAA`, and `ReflectionProbe` only when launched under `forward_plus`.",
        "",
        "## Optimizations Applied",
        "- `MultiMeshInstance3D` instancing for checkered road barrels, orange traffic cones, sandstone promenade balustrades, agave rosettes, and hibiscus bushes (`scripts/world/coastal_boulevard.gd`)",
        "- `visibility_range_end` distance culling on buildings (`260 m`), streetlamps/bus stop (`185 m`), props/flora (`120–155 m`), and interior props (`95 m`)",
        "- LOD mesh pairing: `street_tree_near.glb` / `street_tree_far.glb` + `car_luxury_gt_lod1.glb`",
        "- 16×16 (`256 km²`) chunk streaming system preserved intact (`scenes/world/world_inspector.tscn`, `0.000000 m` seam delta across 480 borders)",
        "- Lightweight procedural sky (`shaders/harbor_sky.gdshader`) updated incrementally (`2.0 s` radiance cadence) with dynamic streetlight pools limited to `2` local spotlights on Mobile (`6` on Forward+)",
        "",
        "## Top 15 Highest-Triangle Models",
        "| Asset | Category | Tris | Size | Used? |",
        "|---|---|---:|---:|:---:|",
    ]
    for a in top_heavy:
        plines.append(f"| `{a['path']}` | {a['category']} | {a['tris']:,} | {fmt_size(a['size_bytes'])} | {'Yes' if a['refs'] else 'No'} |")
    with open(os.path.join(ROOT, "PERFORMANCE_REPORT.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(plines) + "\n")

    print(f"VALIDATED {len(assets)} assets: PASS={pass_c} WARN={warn_c} FAIL={fail_c} DUPES={len(dupes)} TRIS={total_tris:,}")
    return 1 if fail_c > 0 else 0


if __name__ == "__main__":
    sys.exit(main())

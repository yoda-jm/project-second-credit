# Nightbite textures

Surfaces and surroundings packed by `tools/art_nightbite_textures.py`, scanned objects by `tools/blender/nightbite_scans.py`.

| Files | Source | Licence |
|---|---|---|
| `brick_*` | Poly Haven, `red_brick_03` | CC0 1.0 |
| `sheet_*` | Poly Haven, `green_metal_rust` (its colour taken out) | CC0 1.0 |
| `street.hdr` | Poly Haven, `cobblestone_street_night` | CC0 1.0 |
| `iron_*`, `detail` | shared with Tinplate Turbo: see `godot/games/tinplate/art/textures/README.md` | as there |
| `scan_*` | pictures of the Poly Haven models below | CC0 1.0 |
| `mask_*` | baked by `tools/blender/nightbite_models.py` | CC BY-SA 4.0 |

The models `../models/set_*.glb` are Poly Haven models (CC0 1.0), thinned out and brought to the scale of the sign:
lamp (`industrial_wall_lamp`), power (`power_box_01`), hose (`garden_hose_wall_mounted_01`), cable_long, cable_mid and
cable_switch (`modular_electric_cables`), pipe_long (`modular_industrial_pipes_01`).

The other models (bulbs, globe, clip, bushing, bolt, hood, hero, spirits, fruit) are ours, CC BY-SA 4.0. The neon tubes are bent at
run time by `../../view3d/neon.gd`.

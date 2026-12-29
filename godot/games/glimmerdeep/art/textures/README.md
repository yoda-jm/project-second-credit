# Glimmerdeep textures

Surfaces packed by `tools/art_glimmerdeep_textures.py`, scanned models by `tools/blender/glimmerdeep_scans.py`; import options
set by `tools/slim_textures.py`.

| Files | Source | Licence |
|---|---|---|
| `soil_*` | Poly Haven, `red_mud_stones` | CC0 1.0 |
| `grit_*` | Poly Haven, `brown_mud_rocks_01` | CC0 1.0 |
| `rock_*` | Poly Haven, `rock_face_03` | CC0 1.0 |
| `rust_*` | Poly Haven, `rusty_metal_04` | CC0 1.0 |
| `brick_*` | Poly Haven, `red_brick_03`, its bricks cut out one by one into an atlas | CC0 1.0 |
| `plank_*`, `detail` | shared with Relic Run: see `godot/games/relic/art/textures/README.md` | CC0 1.0 |
| `cloth_denim_*`, `cloth_linen_*`, `cloth_leather_*` | Poly Haven, `denim_fabric`, `rough_linen`, `brown_leather` | CC0 1.0 |
| `cellar.hdr` | Poly Haven, `drachenfels_cellar` | CC0 1.0 |
| `skin` | MakeHuman, `middleage_lightskinned_male_diffuse` | CC0 1.0 |
| `scan_boulder_0..3`, `scan_pebble`, `scan_shovel`, `scan_lantern` | pictures of the Poly Haven models below | CC0 1.0 |
| `scan_trolley*` | Sketchfab `3912b1c58fab411f8f5d1f12efb4fa3a`, "Mining trolley" by shannen_art | CC BY 4.0 |
| `scan_helmet*` | Sketchfab `b557249907154c2cad05576a30390be9`, "Miners helmet with carbide lamp" by shannen_art | CC BY 4.0 |
| `scan_butterfly*` | Sketchfab `80f8d9a6dadc411e89ca366cb0cfb0d9`, "Animated Flying Fluttering Butterfly Loop" by LasquetiSpice; recoloured in the game | CC BY 4.0 |
| `scan_firefly*` | Sketchfab `111cc8dc99c84940a8bd4dc83a4f430a`, "Firefly" by 1catalogue | CC BY 4.0 |
| `cloud` | computed by `tools/art_lanternlinks_textures.py` | CC BY-SA 4.0 |
| `mask_*` | baked by `tools/blender/glimmerdeep_models.py` | CC BY-SA 4.0 |

The models in `../models/` named boulder_0 to boulder_3, pebble_*, shovel and lantern are Poly Haven models (CC0 1.0), thinned out and the
boulders rounded to fill a cell: `namaqualand_boulder_06`, `_04`, `moon_rock_02`, `namaqualand_boulder_03`, `namaqualand_stones_01`,
`rusted_spade_01`, `Lantern_01`. Trolley, helmet, butterfly and firefly are the CC BY models above, from the Objaverse mirror
(huggingface.co/datasets/allenai/objaverse). The miner is a MakeHuman body (CC0 1.0) dressed by `tools/blender/glimmerdeep_miner.py`; bricks,
iron lining, portal, door and gem are ours (`tools/blender/glimmerdeep_models.py`), CC BY-SA 4.0.

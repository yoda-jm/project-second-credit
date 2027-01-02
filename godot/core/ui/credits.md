# Credits

Second Credit stands on the work of many people. Everything below is free and open; thank you.

## Game 1 (rocks and diamonds)

- **GDash** by Czirkos Zoltan and contributors, MIT licence: <https://bitbucket.org/czirkoszoltan/gdash>
  (mirror used: <https://github.com/meonwax/gdash>). The rules engine, the BDCFF loader, the cave objects and the
  element table are ports of GDash; the notice is in `godot/games/glimmerdeep/engine/GDASH_LICENSE.txt`. GDash's
  replays are what prove our engine exact.
- **BDCFF**, the Boulder Dash Common File Format, designed by the Boulder Dash fan community, which also keeps
  thousands of caves alive.
- The original *Boulder Dash* (1984) by Peter Liepa and Chris Gray, First Star Software, which inspired it.
  None of its code, graphics, sounds or caves are in this repo.
- Published under CC BY 4.0, found through the Objaverse mirror of Sketchfab, then thinned and lit by us
  (`tools/blender/glimmerdeep_scans.py`): "Mining trolley" and "Miners helmet with carbide lamp" by shannen_art, "Animated Flying
  Fluttering Butterfly Loop" by LasquetiSpice (recoloured), "Firefly" by 1catalogue.
- Boulders, stones, spade, lantern, soil, rock, bricks, iron, cloth and the cellar's light are Poly Haven scans (CC0); the miner is a
  MakeHuman body (CC0) dressed by `tools/blender/glimmerdeep_miner.py`. Full list: `godot/games/glimmerdeep/art/textures/README.md`.

## Game 2 (Bastion Coast, working title)

- Inspired by *Rampart* (Atari Games, 1990). None of its code, graphics, sounds or maps are in this repo; the
  rules are rewritten from how the game plays.
- Models by `tools/blender/bastion_siege.py`; sea, ground, grass and flags written as shaders (`godot/games/bastion/shaders/`).
- Surfaces, leaves, boulders, trees and the room's light: CC0 scans from Poly Haven, prepared by
  `tools/art_bastion_textures.py`; the full list is in `godot/games/bastion/art/textures/README.md`.

## Game 3 (Fruitburrow, working title)

- Inspired by *Fruity Frank* (Kuma Computers, 1984), itself in the family of Universal's *Mr. Do!* (1982). None of
  its code, graphics, sounds or levels are in this repo; the rules are rewritten from how the game plays, and the
  gardens are our own (`godot/games/fruitburrow/gardens/`, CC BY-SA 4.0).
- The gardener, fruit and monsters are built by scripts in `tools/blender/` (the gardener is the collection's first
  rigged and animated character); sound effects and the garden theme are synthesised by `tools/audio/`.
- The trees, pines, bushes and grass round the garden (`art/models/decor/`) are copies of Bastion Coast's, made by
  `tools/blender/bastion_models.py` (CC BY-SA 4.0): each game ships as its own download.

## Game 4 (Whisker Alley, working title)

- Inspired by *Alley Cat* (Bill Williams, Synapse Software, 1984). None of its code, graphics, sounds or layouts are
  in this repo; the rules are rewritten from how the game plays. rhuizer/alleycat (GPL-3.0) was looked at as a
  behaviour reference; none of its code or data is used.
- The animals are other people's work, published under CC BY 4.0 unless noted, found through the Objaverse mirror of Sketchfab, then
  posed, rigged, thinned and lit by us (`tools/blender/whisker_bodies.py`, `whisker_animals.py`, `whisker_menagerie.py`):
  the cat's body and coat "3d modelling my cat: Fripouille" by guillaume.bolis (the white cat too); the bulldog
  "GD53_Ion Rodriguez_MOD2" by IonRodriguez; the goldfish "Ryukin" and "Comet" by somitsu; the parakeet "Cotorra argentina
  (Myiopsitta monachus)" by MUVHN; the mouse "House Mouse" by jc.sekinger; the castle in the tank "Cliffard's Tower in York"
  by chrisbibb; the eel "Giant Mottled Eel, A. marmorata" by ffishAsia-and-floraZia (CC0).
- The skeletons, the animations, the washing and the cheese are made by scripts in `tools/blender/`; fur, fins, eyes and water are our
  own shaders (`godot/games/whisker/shaders/`). Sound effects and the late-night swing are synthesised by `tools/audio/`.
- Furniture, street lamps, bins, frames, books, vases and plants are Poly Haven models, and brick, cobbles, planks, parquet,
  wallpaper and cloth are Poly Haven scans (CC0), trimmed by `tools/blender/whisker_scans.py` and
  `tools/art_whisker_textures.py`; the full list is in `godot/games/whisker/art/textures/README.md`.

## Game 5 (Frostpeak Games, working title)

- Inspired by *Winter Games* (Epyx, 1985). None of its code, graphics, sounds or anthems are in this repo; the
  events are rewritten from how they play, the nations are invented, the fanfare and the march are our own.
- Athletes (the biathlete with rifle and poles too) and venue props are built by `tools/blender/frostpeak_athletes.py`, `frostpeak_models.py` and
  `frostpeak_valley.py` (chalets, hotel, church, gondola, snow-cat, tent); the ice oval, the large hill (one shared
  FIS-style profile for the rules and the picture), the valley and the mountains are built in the game.
- Athletes and spectators stand on MakeHuman bodies and wear its skins (makehumancommunity.org, CC0) under clothes of our own
  (`frostpeak_dress.py`, `frostpeak_crowd.py`); the spruces are grown from the twigs of Poly Haven's `fir_tree_01`
  (`frostpeak_trees.py`); the mountains are weathered by `tools/frostpeak_mountains.py`.
- Snow is scanned by ambientCG; rock, concrete, sheet metal, slate, planks and the `winter_lake_01` sky come from Poly Haven
  (all CC0 1.0). The full list is in `godot/games/frostpeak/art/textures/README.md`.
- The ski jump's sounds (skis in the track, the suit in the wind, take-off, landing, the stop, leaving the bar) and the
  crowd are cut by `tools/audio/frostpeak_recorded.py` from recordings on Freesound, all CC0 1.0: "Ski passby"
  (cribbler, 592379), "skyiing.wav" (13FPanska_Marval_Lukas, 379331), "lofer_ski_001" (monosfera, 788587), "Fabric
  Flapping" (IENBA, 701647), "Avalanche Hit" (Breviceps, 457528), "Locking in skiing shoes" (13GPanska_Lakota_Jan,
  378358), "Crowd Cheer" (FoolBoyMedia, 397434), "Cow_bell_1" (AnimeRPG, 320796). The other effects are synthesised by
  `tools/audio/frostpeak_sfx.py`.
- The skating stride in the curves follows Yuda and Ae, "A comparison of the skating technique in the curve for elite
  and junior sprint speed skaters" (ISBS 2002).

## Game 6 (Muddy Boots, working title)

- Inspired by *Cannon Fodder* (Sensible Software, 1993). None of its code, graphics, sounds or maps are in this repo.
  The game reads the player's own original map files locally (`godot/games/boots/engine/cf_import.gd`).
- **Open Fodder** (GPL-3.0, <https://github.com/OpenFodder/openfodder>) documents the original map, sprite and
  terrain-table formats that the importer reads; no Open Fodder code is copied.
- Soldiers, huts, crates and the jungle are built by `tools/blender/boots_models.py` on the shared humanoid rig
  (`tools/blender/humanoid.py`); sound effects and the field march are synthesised by `tools/audio/`.

## Game 7 (Neon Knuckles, working title)

- Inspired by *Double Dragon* (Technōs Japan, 1987). None of its code, graphics, sounds, music or stage layouts are
  in this repo; the moves and the stages are rewritten from how the genre plays.
- The fighters are dressed by `tools/blender/knuckles_people.py` on MakeHuman bodies (CC0), with the moves of
  `tools/blender/knuckles_fighters.py`; the city (buildings, shop fronts, neon signs, docks, freighter, rooftops) is built by
  `tools/blender/knuckles_city.py`; the sign lettering uses Kenney Future (CC0). The shop and ship names are invented.
  Weapons and street furniture are CC0 scans from Poly Haven (`tools/blender/knuckles_scans.py`), as are the ground, the
  walls and the sky: see `godot/games/knuckles/art/textures/README.md`. Rain, puddles, glass and neon shaders are ours.
  Sound effects and the synthwave score are synthesised by `tools/audio/`.

## Game 8 (Iron Flags, working title)

- Inspired by *Z* (The Bitmap Brothers, 1996). None of its code, graphics, sounds, music or maps are in this repo;
  the rules are rewritten from how the game plays, and our campaign maps are generated by `tools/flags_maps.py`.
- **The Zod Engine** (GPL-3.0, <https://zod.sourceforge.net>, and the fenio fork <https://github.com/fenio/zod>)
  documents the map and tile-table formats that our importer reads from the player's own files
  (`godot/games/flags/engine/zod_import.gd`); no Zod Engine code, art or maps are copied or shipped.
- Robots, vehicles, guns, buildings and props are built by `tools/blender/flags_robots.py` and `flags_models.py`;
  sound effects and the battle theme are synthesised by `tools/audio/`.

## Game 9 (Blastyard, working title)

- Inspired by *Bomberman* (Hudson Soft, 1983). None of its code, graphics, sounds, music or stages are in this repo;
  the rules are rewritten from how the genre plays, and the arenas and solo stages are our own.
- Bombers, creatures, bombs, blocks, power-ups and arena dressing are built by `tools/blender/blastyard_bombers.py`
  and `blastyard_models.py`; sound effects and the party theme are synthesised by `tools/audio/`.

## Game 10 (Ingot Run, working title)

- Inspired by *Lode Runner* (Brøderbund, 1983). None of its code, graphics, sounds or levels are in this repo; our
  levels are our own. The game reads the plain-text tile format used by the free remakes, so players can load level
  sets they have, locally.
- The runner and the guards are MakeHuman bodies (CC0) dressed by `tools/blender/ingot_people.py` and moved by
  `tools/blender/ingot_characters.py`. Bricks, gold, safes and the vault door are built by `tools/blender/ingot_vault.py`.
- Walls, furniture, lamps and the harbour town come from Poly Haven scans and photographs (CC0 1.0); the full list is in
  `godot/games/ingot/art/textures/README.md`. Sound effects and the theme are synthesised by `tools/audio/`.

## Game 11 (Crate Keeper, working title)

- Inspired by *Sokoban* (Thinking Rabbit, 1982). None of its code, graphics or puzzles are in this repo; our puzzles
  are our own, proven solvable by a solver script. The game reads the standard Sokoban text format, so players can
  load the community collections they have, locally.
- The keeper is built on the shared humanoid rig by `tools/blender/crates_keeper.py`, the warehouse by
  `tools/blender/crates_models.py`; sound effects, the harbour ambience and the theme are synthesised by `tools/audio/`.
- Photographed surfaces (CC0 1.0, thank you): planks, floorboards, bricks, cobbles, stone, hessian, rust and the
  `small_harbour_sunset` HDRI from Poly Haven; iron, paint, leather, scratches, fingerprints and smears from ambientCG.
  The full list is in `godot/games/crates/art/textures/README.md`; packed by `tools/art_crates_textures.py`.

## Game 12 (Nightbite, working title)

- Inspired by *Pac-Man* (Namco, 1980) and the spirit of its *Championship Edition*. None of its code, graphics,
  sounds, music, mazes or characters are in this repo: our hero, our lantern spirits and their temperaments, our
  mazes and our sounds are original.
- The bulbs, sockets and glass creatures are built by `tools/blender/nightbite_models.py`, the neon tubes by the game itself; sound
  effects and both music loops are synthesised by `tools/audio/`.
- The photographed bricks, painted steel, street at night, wall lamp, breaker box, cables, pipe and hose come from Poly Haven, the iron
  and scratches from ambientCG (all CC0 1.0), prepared by `tools/art_nightbite_textures.py` and `tools/blender/nightbite_scans.py`; the
  full list is in `godot/games/nightbite/art/textures/README.md`.

## Game 13 (Prism Breaker, working title)

- Inspired by *Arkanoid* (Taito, 1986). None of its code, graphics, sounds, music or rounds are in this repo: our
  walls, capsules, drones and sounds are original. The game can also read level sets written for the free game
  LBreakout2 (layout only), from the player's own files, locally.
- The arena, crystal, paddle, drones and capsules are built by `tools/blender/prism_arena.py`; the city, the metal, the plasma and all light
  are worked out in the game's own shaders. One grain picture is shared with Nightbite (see its `art/textures/README.md`). Sound
  effects and the theme are synthesised by `tools/audio/prism_sfx.py` and `prism_music.py`.

## Game 14 (Inkstorm, working title)

- Inspired by *Qix* (Taito, 1981). None of its code, graphics, sounds or music are in this repo: the maps
  and their pieces, the storm, the sparks and the sounds are original.
- The table, the frame, the instruments, the pen and the carved pieces are built by `tools/blender/inkstorm_table.py`; the maps, the ink
  and the storm are shaders (`godot/games/inkstorm/shaders/`); the compass card and the wind rose are drawn by `tools/art_inkstorm_textures.py`.
- Scans, all CC0 1.0: ambientCG Metal007, Metal009, Paper001, Scratches003 and 005, Fingerprints002, Smear002; Poly Haven `dark_wood` and
  the `artist_workshop` HDRI (`godot/games/inkstorm/art/textures/README.md`).
- Sound effects and both music loops are synthesised by
  `tools/audio/inkstorm_sfx.py` and `inkstorm_music.py`.

## Game 15 (Mossfolk, working title)

- Inspired by *Lemmings* (DMA Design, 1991). None of its code, graphics, sounds, music or levels are in this repo:
  the mosslings, their caverns, our levels, sounds and music are original.
- The mosslings, hatch, burrow, traps and cave props are built by `tools/blender/mossfolk_models.py`; the terrain is
  a shader over the level's pixel mask; sound effects and the three themes are synthesised by
  `tools/audio/mossfolk_sfx.py` and `mossfolk_music.py`.

## Game 16 (Hopline, working title)

- Inspired by *Frogger* (Konami, 1981). None of its code, graphics, sounds or music are in this repo (nor the folk
  tune it used): the frog, the canal town, the lanes' tuning and the ragtime score are original.
- Models are built by `tools/blender/hopline_models.py`; sound effects, ambience and both music loops are
  synthesised by `tools/audio/hopline_sfx.py` and `hopline_music.py`.

## Game 17 (Slipfloe, working title)

- Inspired by *Pengo* (Coreland / Sega, 1982). None of its code, graphics, sounds or music (nor the classical piece
  it used) are in this repo: the look, the arena and the score are original.
- The otter's body is from ["otter"](https://sketchfab.com/3d-models/c02c4565e0be460686895c314637d53f) by sneakyracc and the crab from
  ["Dancing Crab - Uca Mjoebergi"](https://sketchfab.com/3d-models/280863886fee409ab3c8168f07caa89f) by ostapblendercg, both CC BY 4.0, straightened,
  rigged, coloured and animated by us (`tools/blender/slipfloe_bodies.py`, `slipfloe_animals.py`).
- The lamps are ["Rusty Kerosene Lamp"](https://sketchfab.com/3d-models/9b2f494cd0b542b49df065559d3c5be9) by SANKETPUSHKAR and
  ["Kerosene lamp"](https://sketchfab.com/3d-models/65239475ac9f400293b9f2cff7cc7cee) by IlyaMaksimov, the sled is
  ["Wooden Sled"](https://sketchfab.com/3d-models/d6e1788fac4145cea6c80a08f30958d1) by julialemke, all CC BY 4.0, thinned out and repacked.
- Ice and snow surfaces come from ambientCG, the sky, the barrels, crate, stump and lifebuoy from Poly Haven (CC0 1.0); the full list is in
  `godot/games/slipfloe/art/textures/README.md`. Blocks, snow and tools are built by `tools/blender/slipfloe_lake.py`; sound effects and both
  music loops are synthesised by `tools/audio/slipfloe_sfx.py` and `slipfloe_music.py`.

## Game 18 (Fizzlings, working title)

- Inspired by *Bubble Bobble* (Taito, 1986). None of its code, graphics, sounds, music or rounds are in this repo:
  the axolotls, the tin toys, the toybox levels and the score are original.
- Models are built by `tools/blender/fizzlings_models.py`; the levels by a script (in the scratchpad history) into
  `godot/games/fizzlings/levels/toybox.fizz`; sound effects and music are synthesised by
  `tools/audio/fizzlings_sfx.py` and `fizzlings_music.py`.

## Game 19 (Relic Run, working title)

- Inspired by *Rick Dangerous* (Core Design, 1989). None of its code, graphics, sounds, music or levels are in this
  repo: the explorer, the temple automatons, our levels and the score are original.
- The explorer is built on the shared humanoid rig; characters by `tools/blender/relic_models.py`; levels drawn by a
  script (in the scratchpad history) into `godot/games/relic/levels/temple.relic`; sound effects and music by
  `tools/audio/relic_sfx.py` and `relic_music.py`.
- The temple's stones, traps and treasures are built by `tools/blender/relic_stone.py`. Photographed surfaces, plants,
  mossy rocks and boxes (CC0 1.0, thank you) from Poly Haven, with the `castle_zavelstein_cellar` and `mossy_forest`
  HDRIs; iron, leather, scratches, fingerprints and smears from ambientCG. The full list is in
  `godot/games/relic/art/textures/README.md`; packed by `tools/art_relic_textures.py`.

## Game 20 (Henhouse Heist, working title)

- Inspired by *Chuckie Egg* (A&F Software, 1983). None of its code, graphics, sounds or levels are in this repo:
  the farmhand, the hens, the goose, our farm levels and the bluegrass score are original.
- Models by `tools/blender/henhouse_models.py` (the farmhand on the shared humanoid rig); levels drawn by a script
  (in the scratchpad history) into `godot/games/henhouse/levels/farm.hen`; sound effects and music by
  `tools/audio/henhouse_sfx.py` and `henhouse_music.py`.

## Game 21 (Deep Breath, working title)

- Inspired by *Manic Miner* (Bug-Byte / Software Projects, 1983). None of its code, graphics, sounds or caverns are
  in this repo: the miner, the guardians, our caverns and the music are original.
- Models by `tools/blender/deepbreath_models.py`; caverns drawn by a script (in the scratchpad history) into
  `godot/games/deepbreath/levels/caverns.deep`; sound effects and music by `tools/audio/deepbreath_sfx.py` and
  `deepbreath_music.py`.

## Game 22 (Tumbletop, working title)

- Inspired by *Q\*bert* (Gottlieb, 1982). None of its code, graphics, sounds or characters are in this repo: Pip, the
  serpent, the imps, the cloud-discs and the toybox score are original.
- Models by `tools/blender/tumbletop_automaton.py`; sound effects and music by `tools/audio/tumbletop_sfx.py` and
  `tumbletop_music.py`; slat and backcloth shaders written for the game. Wood, brass, steel, velvet and canvas are CC0 scans
  from Poly Haven and ambientCG, listed in `godot/games/tumbletop/art/textures/README.md`.

## Game 23 (Pop Voyage, working title)

- Inspired by *Pang* (Mitchell, 1989). None of its code, graphics, sounds or stages are in this repo: the traveller,
  the balloons, our eight stages and the landmark scenes (invented places, not copies of real buildings) are original.
- Models by `tools/blender/popvoyage_models.py`, backdrops by `tools/blender/popvoyage_backdrops.py` (with shaders
  in `godot/games/popvoyage/shaders/`); stages written by hand in `stages/voyage.pop`; sound effects and music by
  `tools/audio/popvoyage_sfx.py` and `popvoyage_music.py`.

## Game 24 (Jelly Spike, working title)

- Inspired by *Blobby Volley* (2000). None of its code, graphics or sounds are in this repo: the jelly blobs, the
  beach and the music are original.
- The beach by `tools/blender/jellyspike_beach.py` (with shaders in `godot/games/jellyspike/shaders/`), menu props
  by `tools/blender/jellyspike_props.py`; sound effects and music by `tools/audio/jellyspike_sfx.py` and
  `jellyspike_music.py`.

## Game 25 (Nova Wardens, working title)

- Inspired by *Space Invaders* (Taito, 1978). None of its code, graphics or sounds are in this repo: the three aliens,
  the cannon, the mothership, the arena and the march beat are our own designs.
- Models by `tools/blender/nova_fleet.py`; the glass, the light and the city are shaders (`godot/games/novawardens/shaders/`); sound effects and music by `tools/audio/novawardens_sfx.py` and
  `novawardens_music.py`.

## Game 26 (Lantern Links, working title)

- Inspired by the 80s mini-golf games *Mini-Putt* (Accolade, 1987) and *Zany Golf* (Electronic Arts, 1988). None of their
  holes, code, graphics or sounds are in this repo: the nine holes of the Lantern Garden, the garden and its props,
  the sounds and the music are our own.
- Props by `tools/blender/lanternlinks_models.py`; the course's felt, rails, beds, water, pipes and loop are built in
  the game from the hole files (`godot/games/lanternlinks/view3d/links_course.gd`), the
  grading of the sky and the lawn are shaders of ours; sound effects and music by `tools/audio/lanternlinks_sfx.py` and
  `lanternlinks_music.py`.
- Photographed surfaces, the park's panorama, trees, shrubs, flowers, rocks and the bench come from Poly Haven and
  ambientCG (all CC0 1.0), prepared by `tools/blender/lantern_garden.py` and `tools/art_lanternlinks_textures.py`; the
  full list is in `godot/games/lanternlinks/art/textures/README.md`.

## Game 27 (Marble Drift, working title)

- Inspired by *Marble Madness* (Atari Games, 1984). None of its code, graphics, sounds, music or courses are in this
  repo: the courses (made by `tools/marble_courses.py`), the marbles, the hoppers and the music are our own.
- Models by `tools/blender/marbledrift_models.py`; the course and the glass and steel marbles are shaders of ours
  (`godot/games/marbledrift/shaders/`); sound effects and music by `tools/audio/marbledrift_sfx.py` and
  `marbledrift_music.py`.
- Photographed veneers, cork, floors, surroundings and the objects standing round the courses come from Poly Haven and
  ambientCG (all CC0 1.0), prepared by `tools/art_marbledrift_textures.py` and `tools/blender/marbledrift_scans.py`; the
  full list is in `godot/games/marbledrift/art/textures/README.md`.

## Game 28 (Fuseflight, working title)

- Inspired by *Bomb Jack* (Tehkan, 1984). None of its code, graphics, sounds, music or stages are in this repo: the
  five festival stages (`godot/games/fuseflight/stages/festival.fuse`), the hero, the enemies and the music are our own.
- Models and backdrops by `tools/blender/fuseflight_models.py` and `fuseflight_backdrops.py`; skies and fireworks
  written as shaders (`godot/games/fuseflight/shaders/`); sound effects and music by `tools/audio/fuseflight_sfx.py`
  and `fuseflight_music.py`.

## Game 29 (Brassflow, working title)

- Inspired by *Pipe Mania* (The Assembly Line, 1989). None of its code, graphics, sounds, music or levels are in this
  repo: the pieces, the workshop, the rules' tuning and the music are our own.
- Models by `tools/blender/brassflow_models.py`; the glow written as a shader (`godot/games/brassflow/shaders/`);
  sound effects and music by `tools/audio/brassflow_sfx.py` and `brassflow_music.py`.
- Photographed surfaces (CC0 1.0, thank you): brass, copper, steel, iron, paint, leather, paper, scratches, fingerprints
  and smears from ambientCG; the bench wood, the bricks and the `artist_workshop` HDRI from Poly Haven. The full list is
  in `godot/games/brassflow/art/textures/README.md`; packed by `tools/art_brassflow_textures.py`.

## Game 30 (Ridgefire, working title)

- Inspired by *Scorched Earth* (Wendell Hicks, 1991). None of its code, graphics, sounds or music are in this repo:
  the tanks, the weapons, the landscapes and the music are our own.
- Models and landscapes by `tools/blender/ridgefire_models.py` and `ridgefire_backdrops.py`; the ground written as a
  shader (`godot/games/ridgefire/shaders/`); sound effects and music by `tools/audio/ridgefire_sfx.py` and
  `ridgefire_music.py`.

## Game 31 (Tinplate Turbo, working title)

- Inspired by *Super Sprint* (Atari Games, 1986). None of its code, graphics, sounds, music or tracks are in this
  repo: the six tracks (`tools/tinplate_tracks.py`), the tin cars, the dioramas and the music are our own.
- Models by `tools/blender/tinplate_models.py`; the road and barriers written as shaders
  (`godot/games/tinplate/shaders/`); sound effects and music by `tools/audio/tinplate_sfx.py` and `tinplate_music.py`.
- Photographed surfaces, the workshop's light, trees and boulders come from Poly Haven and ambientCG (all CC0 1.0),
  prepared by `tools/blender/tinplate_scans.py` and `tools/art_tinplate_textures.py`; the full list is in
  `godot/games/tinplate/art/textures/README.md`.

## Game 32 (Tunnel Pop, working title)

- Inspired by *Dig Dug* (Namco, 1982). None of its code, graphics, sounds, music or characters are in this repo: the
  digger, the puffers, the drakes, the garden and the music are our own; the levels are generated.
- Models by `tools/blender/tunnelpop_models.py`; the earth written as a shader (`godot/games/tunnelpop/shaders/`);
  sound effects and music by `tools/audio/tunnelpop_sfx.py` and `tunnelpop_music.py`.

## Game 33 (Bloomwand, working title)

- Inspired by *Rod Land* (Jaleco, 1990). None of its code, graphics, sounds, music, characters or levels are in this
  repo: the fairies, the creatures, the six levels (`tools/bloomwand_levels.py`), the backdrops and the music are our own.
- Models and backdrops by `tools/blender/bloomwand_models.py` and `bloomwand_backdrops.py`; shaders in
  `godot/games/bloomwand/shaders/`; sound effects and music by `tools/audio/bloomwand_sfx.py` and `bloomwand_music.py`.

## Game 34 (Biosurge, working title)

- Inspired by *Xenon 2: Megablast* (The Bitmap Brothers, 1989). None of its code, graphics, sounds, music or levels
  are in this repo: the ship, the machines, the bosses, the hive (generated) and the music are our own.
- Models by `tools/blender/biosurge_machines.py`; the hive, the metal and the light written as shaders and code
  (`godot/games/biosurge/view3d/bio_hive.gd`, `bio_look.gd`, `shaders/`); sound effects and music by
  `tools/audio/biosurge_sfx.py` and `biosurge_music.py`.

## Game 35 (Four Torches, working title)

- Inspired by *Gauntlet* (Atari Games, 1985). None of its code, graphics, sounds, music, characters or mazes are in
  this repo: the four heroes, the monsters, the dungeons (generated) and the music are our own.
- The four heroes are MakeHuman bodies (CC0) dressed by `tools/blender/fourtorches_heroes.py`, and so are the monsters (`fourtorches_monsters.py`). Other models by
  `tools/blender/fourtorches_models.py`, the stones of the walls and floors by `fourtorches_stone.py`; their surfaces
  are CC0 scans from Poly Haven and ambientCG, listed in `godot/games/fourtorches/art/textures/README.md`. Sound effects and
  music by `tools/audio/fourtorches_sfx.py` and `fourtorches_music.py`.

## Textures and fonts

- **ambientCG** by Lennart Demes, CC0 1.0: grass, sand, soil, rock, stone bricks, planks and metal PBR texture
  sets (<https://ambientcg.com>; the list is in `godot/core/art/textures/README.md`).
- **Kenney Fonts** by Kenney, CC0 1.0: Kenney Future and Kenney Future Narrow (<https://kenney.nl>).

## Engine and libraries

- **Godot Engine** 4.7, MIT: <https://godotengine.org>
- **GdUnit4** by Mike Schulze, MIT (unit tests): <https://github.com/godot-gdunit-labs/gdUnit4>
- **Godot AI** (hi-godot), MIT (editor MCP bridge): <https://github.com/hi-godot/godot-ai>
- **GLib**'s random number generator (GRand, Mersenne Twister by Makoto Matsumoto and Takuji Nishimura), ported
  so replays match GDash.

## Tools

- **Blender** 5.2, GPL-2.0-or-later: <https://www.blender.org>
- **Blender Lab MCP**, GPL-3.0-or-later: <https://projects.blender.org/lab/blender_mcp>
- **uv** by Astral, MIT or Apache-2.0: <https://github.com/astral-sh/uv>
- **GitHub CLI** and **Git LFS**, MIT
- **FluidSynth** (LGPL-2.1) and the **FluidR3_GM** SoundFont (MIT); **VICE** (GPL-2.0) for reference captures
- **Xvfb** (X.Org, MIT/X11 licence) for headless screenshots

## Made with

- **Claude Code** (Anthropic), which wrote most of the code, and the owner, who directed and tested it.

Everything else (all 3D models, sound effects, music, maps, caves, the water normal map) is original to this
project, made with the scripts in `tools/` (Blender, NumPy, FluidSynth), and licensed CC BY-SA 4.0. Each asset
folder has a README with its provenance.

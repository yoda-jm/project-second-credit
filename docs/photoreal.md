# The photographic look

Fifteen games are rebuilt this way: Glimmerdeep, Bastion Coast, Brassflow, Crate Keeper, Relic Run, Lantern Links, Tinplate Turbo,
Whisker Alley, Frostpeak Games, Marble Drift, Nightbite, Slipfloe, Ingot Run, Inkstorm, Four Torches, Tumbletop and Neon Knuckles. The rules, levels
and controls did not change; only what you see did.

## How it is made

1. **Our own models, scanned surfaces.** Shapes come from Blender scripts (`tools/blender/<game>_*.py`, helpers in
   `photoreal.py`). Their fine surface comes from tiling CC0 scans (Poly Haven, ambientCG), trimmed for the game by
   `tools/art_<game>_textures.py`. Each source is listed in `CREDITS.md`.
2. **One wear mask per model**, baked with Cycles: red is soft shade, green the edges that rub bright, blue the hollows
   where dirt gathers.
3. **One shared material**: `godot/core/art/shaders/photo_surface.gdshader`, used through `godot/core/art/photo.gd`. A game
   gives its kinds (`{"brass": {"scan": ..., "edge": ...}}`) and calls `dress()` on its models.
4. **Light from a photograph**: an HDRI with real shapes in it (a window, a skylight), so metal has something to mirror,
   and one strong sun or lamp for clear shadows.
5. **A close-up at the end of a level**, to show the objects. Any key skips it where the player would wait.
   If the action runs backwards first, say so: `core/ui/tape_osd.gd` writes REWIND, then REPLAY, like an old video recorder.

## How a game is reviewed

Take the same handful of pictures each round: two or three playing views and two close-ups, without the HUD. Give them to
a new agent that knows nothing of the work and ask what gives them away as computer pictures. Fix, repeat, four rounds.
Half a point up or down between rounds means little, since each critic is new. Then look at a film strip of the motion:
still pictures hide wheels turning on the wrong axis and things passing through each other.

Scores of the fourth critic, out of 10 (10 passes for a photograph):

| Game | Playing view | Close-ups | Weakest part |
|---|---|---|---|
| Brassflow | 4.5 | 5.5 | Bench wood from a single scan, even light, flat liquid |
| Crate Keeper | 6 | 4.5 | The docker |
| Relic Run | 6 | 4.5 | The explorer |
| Lantern Links | 4.5 | 6.5 | Trees and shrubs |
| Tinplate Turbo | 5.5 | 6.5 | Trees, canyon sand |
| Bastion Coast | 5 | 6 | Level turf seen from above, trees, sails |

Glimmerdeep got a single score for all its pictures: 5.5, 5.5, 5.5, then 6 from the fourth critic. Its weakest part is the miner's head.
Marble Drift, seen from above and close up, by its four critics: 5 and 6, 5.5 and 6, 5 and 5.5, then 5.5 and 6.5. Its weakest part is the board's edge.
Nightbite, the same way: 5.5 and 3.5, 5.5 and 4, 6 and 5, then 6 and 5. Its weakest part is the scanned things on the wall, soft beside the sign.
Prism Breaker: 5 and 5, 5.5 and 4.5, 5 and 5.5, then 5.5 and 6. That was a table game in the sun; the owner preferred
it futuristic, so it is now an arena of light and no longer part of this list.
Frostpeak Games was scored by event instead (before, fourth critic): speed skating 3, 5; ski jump 3, 5; biathlon 2.5, 5; bobsled 3, 6.
Its weakest part is people seen close up, then bare snow.

## Neon and metal instead

Abstract arcade games get another look: Prism Breaker, Nova Wardens and Biosurge. What they share:

- Every shader is `unshaded` and works out its own light: a small painted room to mirror (`env()`), a handful of lamps passed as uniforms, one
  `.gdshaderinc` per game that all its materials read. It costs 4 to 6 ms at 1080p and looks the same in the browser (`OUT` and `ADD` turn linear
  light into what that renderer wants).
- Dark metal with thin lines of light; two neon colours per level and a third for the enemy. A line's strength stays under 1, or it turns white.
- Models come from Blender with materials that are only names (`hull_dark`, `glow_a`); the game's `*_look.gd` gives them metal or light.
- Lights too small to be told apart at a distance fade to their mean (`fwidth`), or they flicker.
- A normal made from screen derivatives must survive a length of zero: one invalid pixel, spread by the glow, blackens the whole picture.
- Whatever appears later is shown once, tiny, behind the loading screen, and heavy work after an event goes to a thread: no stops.

## In the menu

The objects floating behind the launcher are the games' own models. A game's `"dress"` entry in `core/game_registry.gd` names
the script that gives them their scanned surfaces; the launcher loads them on a thread and draws a lighter version.

## Limits to keep

- 16.6 ms a frame at 1080p on the development GPU (`godot/tools/perf/perf_probe.tscn`), about 40 MB a pack.
- Signs of play come first: an oil slick or a goal must be seen at a glance, even if a real one would not be.
- Check the Compatibility renderer too: the web build uses it. It hands colours over as they show on screen, not as light: a shader
  that divides or multiplies by constants needs the `LIN` and `OUT` macros of the Glimmerdeep shaders, or it comes out washed or black.

## Learned on the way

- Small things that move fast smear under TAA: Tinplate Turbo uses MSAA 4x and FXAA.
- Value noise shows as rectangles on large surfaces: use a seamless cloud texture.
- Leaf cards need no specular, or tree crowns get a grey rim.
- A scan repeated over a wide floor is noticed at once: mix two scales or two scans, and vary each piece.
- A texture read several times a pixel must have mipmaps and be compressed: one without cost 7 ms a frame in Bastion Coast's sea.
- Water seen from above looks matt: give it something to mirror (Bastion Coast draws a soft window in its ripples).
- Masonry has to be modelled course by course, corners included; check that no plain block inside hides it.
- A miniature is easier to believe than a full-size landscape.
- Fur is the same body drawn 14 times, each time a little further out (`whisker/shaders/fur.gdshader`). What makes it hair: a
  strand map drawn out along the lay, a length for each part of the body (the vertex colour's alpha), and an even coat
  where the hairs are smaller than a pixel. Judge it under plain studio light, alone, before looking at it in the game.
- Animals built from blobs never got past 4 out of 10. What worked: a freely licensed model of a real animal
  (Objaverse mirrors Sketchfab with a licence per model; keep only CC0 and CC BY, and only what its author clearly made or scanned),
  put on our own skeleton and animations (`whisker_bodies.py`). Its painted coat goes under short, fine fur: long fur hides it.
- Turning a downloaded model's triangles back into quads must respect its texture seams, or specks of the wrong colour appear.
- A shader that contains ALPHA is drawn after everything solid: keep fins in a shader of their own, or water hides the fish.
- Hair shells must not use RIM or BACKLIGHT, nor cast shadows on each other: the tips light up over a dark skin and the animal
  looks like glass, or white fur turns to grey noise.
- A dark patch under each paw (`_paw_shadows` in Whisker Alley) does more to set an animal on its floor than one big shadow.
- Clear glass must be nearly invisible (alpha 0.03): a pale tint becomes a milky veil over all that stands behind it.
- An eye needs a dark lid, a shadow from it, and a highlight that is always there.
- The Compatibility renderer draws pieces black past 256 instances with per-piece parameters (`Photo.many` avoids it), and lights
  each object with eight lamps at most, lamps at zero energy included: hide those.
- A forest of thousands: one quad a tree with its photograph from 8 sides and 2 heights, a full tree only within 45 m
  (`frost_photo.gd`). At the hand-over each keeps the pixels the other leaves out, measured from the same point, or trees turn
  to ghosts. Past the shadow map's reach, lay the tree's own picture on the snow as its shadow.
- White ground shows every fault of the light: a low sun needs a large shadow normal bias, or the shadow map weaves a cloth
  pattern on the snow; one shadow colour everywhere, close to grey; and overlapping laid shadows must not add up.
- Before tuning a material, check that nothing lies behind it: "white shards" on the peaks were the valley floor running on below them.
- Cut cloth by what it follows (its bone weights), not by where it is: a wide coat's hips were taken for its sleeves, and its hem tore.
- Clothes need room: coats swelled 3 cm off the body looked painted on, 5 cm with a flared hem looks like down.
- MakeHuman's base mesh and weights (CC0) on our own skeleton (`mh_body.py`) beat every body we modelled.
- Clothes swelled off a body look inflated whatever noise is added. What worked: let them fall on it with Blender's cloth simulation,
  cut 7 to 10% too long and held at the shoulders, waist and cuffs (`drape()` in `glimmerdeep_miner.py`). The folds then
  follow every pose. Afterwards tuck the shirt under what covers it, or it comes through.
- Ground that is dug: one fine sheet pushed back and forth by a small map, one texel a cell (`glimmerdeep/shaders/earth.gdshader`).
  Read the map with a blurred cloud for its edges, or they look like the teeth of a comb.
- Cut stones are followed ray by ray in the shader (`gem.gdshader`). Keep what their skin mirrors dim, or facets turn to white paper.
- What is built for a last scene must be loaded with the level (`GlimmerFinale.warm()`), or the cut to it stutters.

## Clips and cards

On the capture scene, `--from=N` saves only the end of a demo, `--jpg=1` writes the frames much faster and `--nohud=1` hides the HUD. Cards are 480 x 360 PNG
(`godot/core/ui/cards/`), site posters 960 x 540 JPEG and loops 12 s of 960 x 540 VP9 at 30 fps (`site/media/`).
- A small glass ball is a shader, not a model (`marbledrift/shaders/marble.gdshader`): bend the ray in, bend it out, and look up
  what it meets on the course's own map and in the photograph of the place. What it shows must match the floor beside it square
  for square: one wrong chequer inside made the whole ball look false until the third critic traced it.
- When the map of the level is a texture, shadows, caustics and mirror images of a few balls can be worked out in the floor's shader. They are
  sharp where they touch and cost almost nothing.
- A pattern laid from above stretches on slopes: cut it along the slope.
- Haze on dark varnish is too much specular from an even sky. Lower SPECULAR before touching the roughness.
- A toy on a real floor needs its own shadow in view: raise the main light until it falls in the picture.
- A game whose look was already glowing lines asks "what real thing glows like that?" before anything else: Nightbite's maze became a
  neon sign, and glass, brass and brick did the rest. The first pictures were already believable.
- Neon: a line of light h above a sheet lights it as h² / (h² + d²). `nightbite/view3d/neon.gd` adds up blurred copies of the tubes in the
  right shares to get it, once per maze. Any other fall-off reads as a glow drawn by an image editor.
- A tube is gas inside glass: colour at its edge, near white in its middle only, a dark thin wall, black paint at both ends.
- A sharp cut in a shader (a light that stops counting past a plane, a cell or a distance) shows on glass as a hard contour: fade it.
- Keep the reflection of the surroundings very blurred on painted metal. Bright windows broken up by a bump map look like peeling paint.
- What glows needs something inside it to look at: a wound filament on two posts, worked out in the shader, did more for the hero
  than all changes to its glass.
- Glass that is a simple shape can be traced for real in its shader. Prism Breaker writes its bricks on a small map that crystal, metal and
  floor all read (`prism/shaders/arena.gdshaderinc`), so each shows the others where they are.
- Broken glass: describe each piece by a few planes and balls (the hollows), build the mesh from them and give the same numbers to the shader.
  Normals and refraction are then exact. Guessed inner facets looked like amethyst or foil to three critics.
- The shadow of a piece of glass is the piece itself, drawn again flattened along the sun's rays, tinted by the glass the light crossed.
- When few things stand on a plain floor, work out their shadows in the floor's shader: they beat any shadow map on a wide view.
- Clear ice is mostly what is behind it. Keep the ray that goes in smooth (almost the bare face, plus one large, slow bend): fine bumps
  tear the picture of the far walls into patches that look painted. Clouds, bubbles and cracks belong inside, at a depth, not on the face.
- A cloud texture for shaders should use its whole range evenly (sort the values: `tools/art_slipfloe_textures.py`). A dark, narrow one makes
  every threshold miss, and the shader looks flat for no visible reason.
- A downloaded animal is rarely straight: bring each slice of its body back to the middle, then mirror the good half (`even()` in
  `tools/blender/slipfloe_animals.py`). A bent head gave a third ear and eyes that looked two ways.
- Keep the belly off the leg bones when an animal sits up, and relax the weights a dozen times: folds and flaps go away.
- For a close-up of a hero, let the code pick the seat of the camera: nothing in the way, and the sun behind it.
- Lay a brick wall brick by brick (one MultiMesh, about forty triangles for those behind) and let plain boxes behind them throw the shadows:
  real joints, real holes when it is dug, and twice as many bricks cost nothing more. Small bricks matter: big ones turn a house into a toy.
- Read stains in the plane of the face they lie on. Sampled across it they smear into streaks, and every critic calls it "stretched texture".
- A light that helps a character stand out must light only them (`light_cull_mask`), or it washes their own shadow off the floor.
- A shade under someone's feet (`Decal`) must skip people (`cull_mask`): it painted a dark band on their shins.
- Cut a garment from new, even cloth thrown over the simulated one (`tailored()` in `tools/blender/ingot_people.py`), then bind the edge.
  Cutting the simulated mesh itself leaves a saw for a hem.
- A rim (fresnel) on cloth reads as a glowing outline. Outdoors at dusk, blue ambient and one warm lamp to the side did far more.
- Realism must not cost legibility. In play Slipfloe calms its floor, edges its blocks and reddens its crabs (`calm` in `lake.gdshaderinc`), and lets go
  of all that in close-ups; Ingot Run gives its gold a gleam and its bars bright steel.
- Slow motion that slows fixed ticks stutters: draw what moves between two ticks (`seen()` in `floe_game.gd`).
- A wet street is a mirror: a second camera under the ground (half size, without shadows) gives reflections that screen-space ones cannot;
  keep the water's edges soft and its pools large, or they read as camouflage (Neon Knuckles).
- An abstract game can ask "what machine would have played this?": Tumbletop became an automaton, and its rule (a cube changes colour) became
  something one wants to watch (slats that turn, like an old revolving sign). Find that object first, the rest follows.
- A material's kind is found by the first name it contains: "velvet_red" wore red gloss paint for an hour. Give such names a line in `names`.
- A curtain between rounds hides the change of scene, and the time to draw once, behind it, all that will appear later.
- Fire is a closed shape seen through, not a surface: bright where the eye crosses its middle, nothing at its rim, torn by a cloud that rises
  (`fourtorches/view3d/shaders/flame.gdshader`). The same shader with its rim lit instead makes a ghost.
- A horde can have real bodies: 6000 to 11,000 triangles each are enough when the cloth is one simple shape with a torn hem.
- From above, low walls and a steep camera come before any detail: people half hidden behind a parapet look like a fault.
- A freeze in a demo may be the CPU players all planning in the same tick: give each its turn, and cap the time a slow picture may owe the rules.

# Camp and world map: live 3D

## Decision 2 Dec 2026: live 3D

The camp moves to live 3D in Godot. The camp (then the soldiers, then the world map) is drawn by Godot from models, not from pre-rendered layers.

- **Camera:** fixed orthographic, 30 degrees down, 45 degrees round. The player pans and pinches; the view never rotates.
- **Models:** scripted in Blender (`apps/godot/tools/blender/`), exported as `.glb`. One building per level, as its own file.
- **Materials:** hand-painted swatches made with gpt-image-2 (`apps/godot/tools/iso/`), packed into one shared atlas. One toon and ink shader (`iso_toon`, `camp_3d_outline`).
- **Placement from data:** positions keyed by mechanical id in data files. Logic never names a background or a place.
- **HUD and labels:** Godot Control nodes anchored over 3D positions. The HUD mirrors in Arabic; the world does not. Tap areas use 3D picking.
- **Phases:** 1 style kit lock; 2 camp buildings and levels; 3 figures on a shared skeleton; 4 scaffolds and build states; 5 world map.
- **Budgets (from the stress test, 2 Dec 2026):** about 150 k triangles and about 170 draw calls in the main pass for a camp of 10 buildings, 20 pines, 40 soldiers (before shadows), with web FPS measured under software GL only. Targets for a phone: under 200 k triangles, under 250 draw calls, textures within 16 MB for the atlas and earth. Revisit once measured on the acceptance device.
- **Fallback:** if a low-end phone cannot keep up, pre-render the same models (same meshes, same camera) to layers, as the old plan did.
- **Before release:** check the image model's commercial-use terms and Google Play's AI-content disclosure.

## Style kit (locked 2 Dec 2026, phase 1)

Values from `apps/godot/scripts/dev/iso_test.gd`, `shaders/iso_toon.gdshader`, `shaders/camp_3d_outline.gdshader`, `shaders/iso_blob.gdshader` and `tools/blender/`. Change them only with a new measurement in this table.

- **Camera:** orthographic, 30 degrees down, 45 degrees round, fixed. Default view 30 m high, zoom 7 m to 46 m, 60 m back. Pan and pinch only.
- **Sun:** rotation (-52, -35, 0) degrees, colour #fff1d6, energy 1.0.
- **Ambient:** colour #f4e4c6, energy 0.5. Background #e6d7bb.
- **Light bands (toon):** lit above N.L 0.6 (full), half-lit above 0.2 (60 %), shadow below (shadow tint 0.82, 0.78, 0.76). Sunlit albedo pulled down 18 % before the light; sun strength 1.18.
- **Walls:** the wall swatch is pulled to warm cream at pack time (mean #e0d4bc), not yellow, not white.
- **Ink:** 2.4 px on screen at any zoom, colour #382417 (a dark warm brown), drawn as an inverted-hull back-face pass.
- **Atlas:** one 2048 x 1024 WebP, 4 x 2 cells of 512 px, in the order roof, wall, wood, canvas (top row); stone, foliage, cloth (bottom row). Texel density: one swatch tile is 4.5 m (canvas 9.0 m).
- **People:** 1.5 x the metre-true soldier. Blob shadow: 1.8 m disc, alpha 0.6 at the centre (phase 2a: 1.3 m and 0.32 were too faint on the phone); soldiers cast no shadow.
- **Shadows:** directional, orthogonal, one cascade, 3072 map, soft filter high, range 70 m, bias 0.05, normal bias 0.6, blur 3.5. The eave tiles are a separate mesh (`*_tiles`) that casts no shadow. 2048 showed steps on the eave edge; 3072 is clean at the default and zoomed views.
- **Repeated props:** pines, crates and sandbags are one `MultiMeshInstance3D` per mesh (one draw call per mesh per type).
- **Budgets (web, software GL, stress camp of 10 barracks, 20 pines, 40 soldiers, zoomed out):**

| Measure | Before (98c057a) | After (phase 1) | Target on a mid phone |
|---|---|---|---|
| Primitives in frame | 281 k | 142 k | under 200 k |
| Draw calls in frame | 237 | 116 | under 250 |
| Objects in frame | 247 | 126 | n/a |
| Barracks triangles (look 1) | 7 436 | 3 936 | 4 000 per building |
| Barracks file | 788 KB | 396 KB | n/a |
| Texture memory | n/a | 11.2 MB atlas (with mips) + 1.4 MB earth | 16 MB for both |

- **Frame rate:** not measured on a phone here (software GL in the browser gives 2 to 3 fps, so it does not count). Target: at least 30 fps on a mid phone with a full camp. Measure on the acceptance device with the dev corner (fps, primitives in k, draw calls, objects).

## Phase 2a (2 Dec 2026): the real camp as live 3D assets

The camp is exported as 3D models and placed from a generated layout, shown in the dev scene (`?scene=iso_test`, which now opens
`scenes/dev/camp_live.tscn`). The camp screen is not changed yet (phase 2b).

- **Export command** (run alone, about a minute): `blender -b --factory-startup --python apps/godot/tools/blender/camp_live_export.py`
  (numpy for Blender's Python as in `iso_export.py`). It writes `apps/godot/art/camp_live/` (`terrain/`, `buildings/<id>_<look>.glb`,
  `plots/<id>.glb`, `house/hq.glb`, `props/{pine,crate,barrel}.glb`) and `apps/godot/data/camp_live_layout.json`. Not in `pnpm godot:export`
  (it needs Blender). Commit both outputs; they are generated, not hand-edited.
- **Coordinates:** one px is 1/25 m (as `iso_export.py`). Positions in the layout are Godot metres (x right, z = -Blender y), `y` is the
  terrace height. Every building keeps one anchor for all its looks (the centre of its look-1 footprint), so an upgrade swaps the model in place.
- **Looks:** the same level-to-look mapping as the 2D camp (`CampArt.look_for`), through `CampLiveModel.building_model`. Level 0 is
  an empty plot (`plots/<id>`), and the HQ at level 0 is the house.
- **Budgets:** every building look is at most 4 000 triangles, eave tiles included. The walls of the looks over the budget were
  collapsed (`DECIMATE`), which blends the atlas cells at the merged edges; the canvas is its own object, smoothed over the folds.
  Terrain: 22 chunks of 30 m, each at most 3 500 triangles (70 k in total). Props are MultiMesh: pines 1 018 triangles, crates 80,
  barrels 352.
- **Dev scene numbers** (web build, software GL, 375 x 812 at 2x, whole camp at 130 m high, the fake base state of
  `DEV_LEVELS`): 184 k primitives in frame, 164 draw calls, 174 objects, 2 fps (software GL, not a phone figure). Under the phone targets
  (200 k, 250 draw calls).
- **Known gaps:** the blob shadows are still faint at full camp zoom; the dark roof stripes were not traced beyond the deck fix (the
  roof deck was an open quad that the exporter could turn face down, now a closed slab); the terrain's southern edge ends at the
  world's bottom with a visible cut; the scaffolds (phase 4) are not exported; the stress scene's soldier blobs use the same disc.
## Phase 2b (2 Dec 2026): the camp screen draws the live 3D camp

The base screen shows the 3D camp when `revolt/camp/live_3d` is on (project setting, on in this branch; off keeps the 2D camp exactly).
The phone build opens the real game (`revolt/dev/iso_test_on_start` is off).

- **Code:** `scripts/base/camp_live_view.gd` (the world, pick, anchors), `camp_live_math.gd` (pure pan and zoom limits, box pick, the
  fit from the 2D camp to the ground, the overlay scale; GUT in `test_camp_live_math.gd`), `camp_live_scaffold.gd` (poles and planks
  from boxes), and `BaseView` in live mode (labels, selection outline and progress bars in screen space over the 3D anchors).
- **Camera:** the same fixed orthographic camera. Default view 80 m high (the 2D camp's scale on a phone; the 30 m of the stress scene
  was too close), limits 12 m to 160 m and the terrain's own bounds, so the view never shows past the camp's edge.
- **Picking:** a ray from the camera against each building's box (its world AABB from the model); the nearest box wins. Level 0 taps
  its plot.
- **Labels and outlines:** Control labels at the roof anchor (`unproject_position`), kept the same size on the screen at any zoom. The
  outline is the building's footprint, projected.
- **Scaffold:** procedural boxes (no asset) round the box of the building being upgraded, with the timer bar kept.
- **Guide:** the loot piles, the arrows, the pointer, the home soldiers and the raiders are pinned to their camp points and re-placed
  every frame (`guide_scene.gd`, `_pin`), so they follow the camera. The points are the 2D camp's; they map to the ground through a
  least-squares fit over the nine building plots. The fit's error is a few metres, so the loot and the raid stand within a plot of
  where they should; the pointer and the house use the buildings' own 3D anchors.
- **Checked (web build, 375 x 812, en):** a new guest's camp (the guided opening's piles, the arrow over a pile, the labels, the
  soldiers on their yards); a developed base (levels 1 to 9 across the looks, the armory upgrading with its scaffold, the timer); a tap
  on the farm selects it (its footprint outlined, the Upgrade and Info ring); zoomed out (wheel) the whole camp reads without the
  terrain's edge. Not checked in this pass: a drag or pinch on the device, a plot's sheet (the watchtower at level 0), and the Arabic
  screens (the language switch in the web build did not take in the scripted run; see the report).
- **Known look issues:** the phase 2a terrain's deep cuts read as canyons at the default zoom; the raid's and loot's positions are
  about a plot off where they should be (the fit); the blob shadows are larger when zoomed out but not yet checked on a phone.
- **Not done in 2b:** the first-raid picture is still the 2D sprites (placed through the same mapping, not a 3D soldier scene); the
  camp life figures (the 2D walkers, the carts, the talking people) are not drawn in live mode, only the 20 soldiers on the yard loops;
  the modern (era 2) camp stays 2D.


## Phase 2c (2 Dec 2026): the guide, the plots, the camp's life, Arabic and the dev numbers

- **Guide in 3D, no fit.** The 2D camp's points (painting px) map to the ground with the kit's own projection (`ck.Kit.ground`,
  mirrored in `CampLiveMath.ground_of`). The painting's origin is the same in both (`CENTRE`), so the mapping is exact. The layout
  (`data/camp_live_layout.json`) carries the projection, a terrace height grid (`heights`, 48 px cells, bilinear in `height_at`),
  and every guide point (`guide.loot`, `guide.points`: the wall, the entries, the home troops and the raiders' stops) in 3D.
  The least-squares fit is gone. Its removal is tested: the layout's loot piles are checked against the projection (GUT).
- **Loot piles are 3D models** (`props/loot_{crates,sacks,strongbox}`, shared atlas, 1.6 times the camp's own still scale), tapped
  through the 3D pick (`CampLiveView.pick` returns `loot:<item>`; `BaseView.loot_tapped`), shown while they can be taken and hidden
  when collected. The arrows and the pointer stay Control nodes anchored by the projection, with a dark rim.
- **The guide's points moved to the plaza.** The 2b points (and the 2D ones) sat on the rock face: the piles floated over the cliff
  in both camps. The piles, the wall and the raiders' entry now stand on the open sand of the plaza (`LOOT_AT`, `WALL_CENTRE` in
  `guide_scene.gd`, mirrored in `camp_live_export.py`). The painted sandbag row is at about (650, 1235) on the painting, on the
  cliff's edge, so the wall was not put there.
- **Buildings sit on their painted plots.** The kit's placement (`camp_houses.PLACES`) was 0.9 to 3.5 m off each building's 2D plot
  centre (the old fit hid it). The layout now puts each building's anchor on its plot centre at the same height (`MOVED` lines in the
  export log); the models are centred on the anchor, so only the layout moved. The HQ house moves with the HQ.
- **Plots read as a building site:** a taut rope round the pegs, four stones, a small stack of planks (`export_plot`).
- **Camp life (cheap):** two soldiers walk the 2D camp's road route (faceless, the same model and `walk` animation); a cooking fire
  (`props/fire`, the 2D camp's own fire model) with a CPU smoke plume; the twenty yard soldiers drill as before. The yard soldiers
  now stand at their layout height (they used to stand at zero). Not done: mules and carts (no animated model in the kit; the 2D
  mule is a sprite sheet), the talkers and the wounded, the fire's people.
- **Dev corner:** fps, triangles, draw calls and objects top left, only in a debug build with `revolt/dev/show_stats` (on in
  `project.godot`). The release web build shows nothing.
- **Default view:** the view's middle moved to (-30, -14), so the guided piles and the barracks show at the opening.
- **Arabic:** `window.revoltLang('ar')` changes the language in the web build once the page is up with `?debug=fps` (the hooks are
  installed only with that flag). The screenshots were taken that way. The saved setting is not changed.
- **Checks:** GUT `test_camp_live_math.gd` (projection, derivative, height grid, layout piles); full GUT 1022 passing, typecheck and Vitest pass.
- **Budgets (debug web build, software GL, 375 x 812, the developed base):** developed base about 181 k triangles, 225 draw calls, 4 845 objects; zoomed out about 183 k triangles and 263 draw calls (over the 250 target, from the two walkers and the yard soldiers' body parts); fps is software GL, not a phone figure.
- **Open:** the phone check (fps, touch); the walkers and the yard soldiers are about 8 draw calls each (their body parts); merging
  the soldier meshes would free draw calls for more life. The 2D camp still has the same guide points (now the plaza) and was not
  rechecked; the modern (era 2) camp stays 2D.


## Phase 4a (6 Dec 2026): scaffold models

- **What:** the scaffold round a building being upgraded is a model now, not boxes: five-sided poles (a pole on every span over 170 px),
  plank decks every 4 m with rails, a diagonal brace on each face, a ladder to the first deck, a hanging canvas sheet on the front face
  (from the second deck's rail down to the first's, or, with one deck only, down to the ground), and a stack of planks and a crate at
  the foot. It uses the atlas's wood and canvas cells, so it takes the toon and ink like the buildings.
- **Files:** `art/camp_live/scaffolds/<id>_<look>.glb`, one per building look (36, 346 to 718 triangles each, budget 900), each centred
  on the same anchor as that building's own models, so the game places it on the building's anchor. Each look in
  `data/camp_live_layout.json` has a `scaffold` entry (`model`, `tris`).
- **Export:** `blender -b --factory-startup --python apps/godot/tools/blender/camp_scaffold_export.py` (a few seconds; geometry in
  `camp_scaffold.py`). It writes only the scaffolds and their layout entries, so it does not redo the camp export or touch its art.
- **Which scaffold:** the look being upgraded (`CampLiveModel.scaffold_model`); a plot, and the HQ's house, get the first look's, since
  the first build raises that look. `CampLiveView._make_scaffold` places it; when the file is missing it falls back to the box-built
  `CampLiveScaffold`, so a half-exported art folder still shows a scaffold.
- **Blender version:** the exporters need **Blender 4.0.x** (the Ubuntu package is 4.0.2). Blender 4.2 and later dropped the glTF
  exporter's `export_colors` option, so `iso_export.export` fails there with "keyword export_colors unrecognized".
- **Checks:** GUT (`test_camp_live_model.gd`: the look mapping, every scaffold exported and in the layout, and each scaffold's
  footprint holds the building's and its poles top it). Looked at in the real `CampLiveView` with `tools/camp_live_shot.gd` (a desktop
  render under xvfb, 720 x 1290, English only): the barracks and the armory at look 2 and the treasury's empty plot (look 1).
- **Not done:** staged build states (the building does not rise with the progress bar; only the scaffold stands round it), the
  Arabic screens (the scaffold is a 3D model: no text), the phone check, and a look at the scaffolds in the other looks (3 and 4).

## Phase 4b (6 Dec 2026): loot piles, the look and the tap

- **Look:** the three piles (`props/loot_{crates,sacks,strongbox}`) were rendered in the real `CampLiveView` on a new base
  (`tools/camp_live_shot.gd <out.png> loot:<item> 0 0 14 0`); they read in the camp's toon and ink style. The old `camp_still`
  builders are no longer used by the live camp.
- **Tap bug found and fixed:** the crates (the guided opening's first loot step) stand beside the barracks, whose box includes the
  eaves, and that box is met first along the ray through the pile. 119 of 121 sample points over the crates picked the barracks.
  `CampLiveMath.pick` now tests the shown loot piles first and the buildings only when no pile is hit (GUT: a pile wins over a
  building in front of it, a miss still picks the building, the nearer of two piles wins). After the fix 75 of 121 points over the
  crates' screen box pick the pile (the rest of that box is empty ground or barracks beside it); sacks (73) and strongbox (77) are
  unchanged, and a hidden pile picks nothing.
- **Tool:** `camp_live_shot.gd` has the `loot:<item>` mode, an argument for the level of the other buildings (0 is a new base) and
  prints `PICK` and `PICKGRID` lines for the tap check.
- **Checks:** GUT 1062 passing, Vitest 757 passing, typecheck clean. Desktop render under xvfb, English only: there is no text in
  the 3D view, and the HUD is untouched.
- **Not done:** the tap on a phone (touch size of a pile), the modern (era 2) camp, and the Arabic screen with the loot guide.

## Phase 4c (6 Dec 2026): light and shadow pass

- **Why it looked off** (measured in desktop renders): the sun (`sun_strength` 1.18) plus the ambient light (0.5) came to about 1.7 times the paint colour, so every sunlit surface that was not dark clipped to white. The toon's `light()` also multiplied the whole sun by the shadow map's value, so a cast shadow lost all direct light and fell to ambient alone, far darker than the toon's own shadow band, which made the shading binary (white or dark smudge). The shadow edge was blurred wide (`shadow_blur` 3.5) and still stair-stepped.
- **Change:** a cast shadow now joins the toon shadow band (`iso_toon.gdshader`: `cast = smoothstep(cast_edge, ATTENUATION)`, `sun = mix(shadow_tint, 1, lit * cast)`); `sun_strength` 0.9, `shadow_tint` 0.25, ambient 0.4, `shadow_blur` 1.5. Chosen from four renders of the whole camp and the scaffolded barracks.
- **Cliffs, part 1: smooth normals.** The terrain chunks were decimated after `build_mesh` set their smooth normals, and the decimate drops them, so the glb held one flat normal per triangle and every facet of the cliffs showed as a patch of light or dark (the old near-equal bands had hidden it). `terrain_chunks` now sets the normals again after the cut (`TERRAIN_SMOOTH_DEG` 65: the cliff faces round, the lip stays sharp). The 22 terrain glbs were re-exported; the triangle counts and the layout did not change.
- **Cliffs, part 2: triplanar earth.** The cliffs use the earth material, which sampled its texture on one plane seen from above, so on a wall it stretched into vertical streaks. `iso_toon.gdshader` now blends three planes by the slope (`world_pos`, `world_n`): three texture reads per ground pixel instead of one, so **check the frame rate on a phone**.
- **Re-export:** `blender -b --factory-startup --python apps/godot/tools/blender/camp_terrain_export.py` (about a minute, alone, Blender 4.0.x, then `godot --headless --import`). It rebuilds the ground like `camp_live_export.py` and rewrites only the terrain glbs and the layout's `terrain` list.
- **Also uses this shader:** the dev scene `scripts/dev/iso_test.gd` (its look shifts too).
- **Not done:** the stair-stepped shadow edges (shadow-map resolution, still there at a lower blur), the Arabic screens, and a look on a phone GPU: these renders are a software renderer (xvfb, llvmpipe), so the real device may differ.

## Phase 4d (6 Dec 2026): texture patch (shader only, no new art)

Samir: the textures look off. At 1:1 the faults were: the awning cloth showed a grid of blocks, the back wall behind the command post and the stair treads were white-grey and streaked, and the ground, cliffs and boulders were one flat orange-brown. Fixed in `iso_toon.gdshader`, with no change to any model or texture file:

- **Awning blocks:** the cloth is a thin double-sided sheet and shadowed itself in blocks of the shadow map's texel size. It is found by its atlas cell (`canvas_mark`, UV2 of the top-right cell) and takes the sun's shadow from nothing.
- **White wall and stairs:** the earth material multiplied the texture by the vertex colour over the earth's own colour (`COLOR / tint_ref`); a pale vertex colour (the plaster and quoin colours of the back wall and the stair treads) took that ratio to 2 or 3 and the surface to white. The ratio is held between 0.55 and 1.5. The ground's warm cast shifts a little (its blue ratio was above 1.5 in places).
- **Ground, cliffs, boulders:** large patches of lighter and darker ground (the earth tile again at 1/6 size, coarsest mip, `macro_amount`), and a cliff face (steep slope) is a little darker with faint bands up the wall (`cliff_dark`, `strata_*`). First settings (2.5 and 0.16) read as drips and gravel and were toned down.
- **Still wrong, needs the camp re-export:** the exporter gives each kit colour the nearest material by colour, so log piles (`camp_terrain.logs`) take the olive burlap cell (cloth), and the watchtower's brown beams and the table may land on cloth too. Fix: add anchor colours to `iso_export.KIND_OF` and re-export everything.
- **Not done:** one consistent hand-painted set of swatches (roof and wood are photographic, stone and cloth are blobs; the 'stone' cell has no stones in it) and a cliff-rock tile. Blocked: the image model's relay key returns 401 (invalid, expired or used up).

## Superseded: the 25 Nov 2026 plan (2D layers from Blender renders)

Kept for history. The decision above replaces it.


Decided 25 Nov 2026: assets are modelled in Blender (scripts only, our own art), drawn in the current inked style, seen from one fixed camera (30° up, 45° round), and shown in Godot as 2D layers the player can zoom.

**Status (25 Nov 2026):** all steps are in the game in draft quality (`DRAFT=1`). Open: the full-quality render, the phone check, a look at a marching column on the map, and the review of the looks below.

| Step | Done when |
|---|---|
| 1. Style: cliffs, trees, canvas, light | The whole camp renders and reads as one picture next to the old painting |
| 2. In the game: layers and pinch zoom | Ground tiles, building layers and figures draw in order; pinch, wheel and pan work and are tested; checked on a phone by the user |
| 3. All six buildings, the ground, four looks each and scaffolding | Every building at every level 1-10 resolves to files that load (GUT) |
| 4. People and mules, then map pieces | Walk cycles in 8 directions; the map draws bases, sites, posts and columns with the new art |

## How it fits together

- `apps/godot/tools/blender/`: `camp_kit.py` (parts), `camp_terrain.py`, `camp_houses.py`, `camp_figures.py`, `map_pieces.py` (models), `camp_ink.py` (the painted look), `camp_render.py` (renders).
- One Blender unit is one painting px (1536 x 2752); the world's origin shows at the painting's centre. Positions are painting px plus a height.
- The ground is rendered without buildings, in tiles at 1.5 px per painting px. A building look is two images: its body, and the shade it adds to the ground (the difference between the ground with it and without it).
- Looks: 1 from level 1, 2 from level 3, 3 from level 6, 4 from level 9. The mapping is art data in Godot, not a rule.

## Looks (for the user to review)

Plain mountain-farm building that grows; no flags, insignia, faces, vehicles or weapons as decoration. Nothing here claims a real place.

| Building | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| hq | tiled house, awning, mast | longer, sandbags | square lookout with a canvas roof | second wing, bigger yard canvas |
| barracks | tiled house with a canvas lean-to | longer, bunk canvas | upper storey | second house |
| armory | flat stone store | bigger, workbench awning | second store | forge chimney, upper room |
| hero_hall | open canvas pavilion | stone half walls | tiled roof | side room and taller roof |
| treasury | stone strong room | taller, iron door | second room | outer wall and stores |
| farm | tiled farmhouse, hay | bigger lean-to | round granary | barn |

## Phase 3 (status, 2 Dec 2026): people in 3D, not started in full

Done in this pass:
- The dev corner's object count reads `RENDER_TOTAL_OBJECTS_IN_FRAME` (render objects in the frame), not `OBJECT_COUNT` (all Objects).
- The guide card and its Skip label re-read their text on a language change (`GuideOverlay.refresh_language`, called from `_apply_language`). Starting in Arabic already built the card in Arabic (the card is built after the saved locale is set).

Not done (open): the shared skeleton (idle, walk, run, attack, fall, cheer, carry), merged skinned soldier bodies per troop type, the mules and carts, the camp life in 3D, the first raid in 3D, the 3D loot pile look (item c), the browser checks (loot tap, Arabic screenshots, 2D camp recheck) and the draw call and triangle numbers after the change.

## Phase 3a (3 Dec 2026): the people as figures on one skeleton

- **Export:** `blender -b --factory-startup --python apps/godot/tools/blender/figures_export.py` (numpy as in `iso_export.py`). It writes
  `apps/godot/art/camp_live/figures/{infantry,sniper,guard,farmer,raider}.glb`: one armature (hips, spine, head, upper and lower arms,
  upper and lower legs) and one rigidly skinned mesh per figure, faceless, on the shared atlas palette (`iso_export.build_mesh`, so the
  same material kinds, box UVs and texel density). Actions in every file: idle, walk, run, carry, cheer, attack, fall. 600 to 700
  triangles each (budget 1 500). Tanks and trucks are vehicles, so they are not figures; the legacy scouts, heavy and porters are gone.
- **Godot:** `scripts/base/figure_model.gd` (role to file, the walk or idle choice; GUT `test_figure_model.gd`). The yard soldiers and
  the two walkers are `infantry`; they walk while they move and idle when they stop. The old `iso_soldier` stays for the dev scene.
- **Finding:** the old soldier was already one skinned mesh (its bones were vertex groups), so merging did not cut draw calls.
  Measured zoomed out (debug web, software GL, 375 x 812): 280 draw calls and 172 k triangles, before and after alike (the triangles
  fell from 183 k, the figures' parts). The 250 target is not met: the rest is the terrain chunks, the buildings and the ink passes
  (every mesh draws twice). Next: fewer terrain chunks, or merging the building looks per camp.
- **Open:** the lineup still (`figures_export.py -- lineup <png>`) shows the poses; the arm and fall sign conventions were checked by
  eye only. Figures use the existing atlas cells (cloth, wood, stone) and no new generated swatch.

## Phase 3b (3 Dec 2026): the figures' look and the draw-call budget

- **Figures:** the packs sit on the back (the figures face +Y, so the back is -Y), slimmer and dark cloth brown; the farmer wears a small-brimmed straw hat; the coats taper at the waist and flare at the hem (still 620 to 720 triangles each); the sniper's coat is a dark olive, since the light khaki swatch reads orange on the atlas. The materials are the atlas kinds (cloth, wood, stone) by nearest colour, as before, with box UVs. No new swatch was generated. The raider's ash grey has no swatch and reads as dark olive-grey on the cloth cell (open).
- **Review:** `figures_export.py -- lineup <png>` renders the front and the `_back` view with the atlas cells and the vertex tone (the toon bands are not drawn in the still).
- **Draw calls:** static models (buildings, the HQ, loot piles, the fire) are merged per model into one mesh per material group, eave tiles apart (`_merge`). The terrain's rock and the small props (pines, crates, barrels, walkers' props) draw the toon without ink. The figures drop their ink pass when the view is zoomed out past 64 m (the default is 60 m). Merging the 22 terrain chunks cost about 60 k triangles in the frame (culling was not the cause, measured with 45 m and 90 m groups), so the terrain stays as chunks.
- **Numbers** (debug web build, software GL, 375 x 812 at 2x, the developed base of `dev-1`/`dev-3`; before is HEAD):

| View | Before: triangles / draw calls / objects | After |
|---|---|---|
| Default (60 m) | 169 k / 226 / 468 | 192 k / 200 / 442 |
| Zoomed out (max) | 177 k / 268 / 547 | 194 k / 216 / 495 |

  Targets: under 250 draw calls zoomed out (met), under 200 k triangles (met, narrowly). Software GL, not a phone figure.
- **Open:** the phone check (fps, touch); the figures are small next to a building at the default zoom; the ink of the figures is off at the zoomed-out view by design.

## Phase 3b, camp life (3 Dec 2026): the people in the camp, the mule and the cart

- **Who is in the camp** (`scripts/base/camp_life_model.gd`, pure, GUT in `test_camp_life_model.gd`): the drill squad (3 to 6 soldiers, by HQ level) marches a 4 m square and halts at its start; a guard at the HQ door (HQ level 1 or more); a guard on the watchtower and a sniper on its ledge (watchtower level 1 or more); farmers on the farm's front (1 to 3, by farm level); porters (armory and barracks built) who carry between them; three people by the cooking fire who cheer for 3 s every 15 s; the mule and the cart on the camp road loop. Every point and path comes from `data/camp_live_layout.json` (`life.points`, `life.paths`, metres, `[x, y, z]`), written by `camp_live_export.py` (`people()`) from the building plots, the fire, the drill line and the road. No coordinates are typed in GDScript.
- **Mule and cart:** `tools/blender/camp_mule_export.py` writes `figures/mule.glb` (a rigged mule: body, neck, head, tail, four legs; walk and idle; 280 triangles) and `props/cart.glb` (bed, sacks, two wheels on an axle, shafts; 264 triangles), on the same atlas, toon and ink. The mule walks the road at 1.1 m/s with the cart 2.5 m behind.
- **Raider swatch:** one new atlas cell (index 7, the free bottom-right slot, "ash"), from one gpt-image-2 generation (`gen_swatches.py ash`; one generation, one kept). The raider's wool names the kind exactly (`iso.EXACT_KIND`), so no kit colour changes its cell. The repack keeps every cell at its position; the re-encode moves the old cells by about 4 levels on average.
- **Layout export:** the mule and cart's road is the 2D camp's road (`ROUTES["road"]`) as metres, with the terrace height of each point. Farm rows run along the farm's front, from the projection's own frame, so the farmers do not walk through the house.
- **Scale:** the people grow with the HQ (drill) and the farm (farmers), and porters with the HQ; at the most, 6 drilling, 2 guards, 3 farmers, 2 porters, 3 by the fire and a sniper: 17 people, plus the mule and cart. The 20 yard soldiers and the 2 walkers of phase 2c are unchanged.
- **Numbers** (debug web build, software GL, 375 x 812 at 2x, the same developed base for both: HQ 10, farm 9, armory 4, barracks 4; before is HEAD without this phase's view):

| View | Before: triangles / draw calls / objects | After |
|---|---|---|
| Default (60 m) | 190 k / 198 / 431 | 197 k / 213 / 456 |
| Zoomed out | 189 k / 197 / 444 | 197 k / 212 / 459 |

  Targets: zoomed out under 250 draw calls (met: 212) and under 200 k triangles (met, narrowly: 197 k).
- **Checks:** GUT (full suite, 1044 passing, including the layout keys the plan uses and the mule's walk and idle), Vitest 95 and typecheck pass.
- **Open:** the mule and the cart were not caught in any screenshot (they load and have geometry, GUT checks that; their road starts on the upper terrace, which the shots did not frame); the drill square, the guards and the sniper's ledge are not checked close up; the farmers read small at the default zoom; the phone check (fps, touch) is still open.

## Phase 3c (2 Dec 2026): the first raid in 3D

- **Scope:** live mode only (`revolt/camp/live_3d`). The 2D raid is unchanged when it is off (checked once in the 2D build). The beats, the counts, the falls and held or lost still come from `GuideRaidModel` (the server's battle); nothing is decided on the client.
- **Code:** `scripts/base/camp_raid_view.gd` (the figures: raiders (`raider.glb`) run in from the layout's raid entries to its stops; the home soldiers (`infantry.glb`, at most `GuideRaidModel.MAX_HOME`) stand at the wall points; a strike on each fall; the falls stay down; the outcome) and `scripts/base/camp_raid_model.gd` (pure: beat to action, which side strikes, outcome actions, the clearing radius, a standing figure to strike). GUT: `test_camp_raid_model.gd`. `CampLiveView.play_raid` / `raid_outcome` / `end_raid` own the view; `GuideScene` routes the raid and the outcome to it in live mode.
- **Camera:** eases to the wall at 40 m high over 0.8 s, and back after the aftermath (6 s after the outcome).
- **The yard:** the camp's people and soldiers within 9 m of the wall step aside (hidden, their blobs off) while the raid plays, and come back after the aftermath.
- **Falls:** a fallen figure stays down, with no blood. A raider tips over at its feet from its idle pose (`CampRaidModel.fall_pose`): the `fall` clip in `raider.glb` sinks its hips and never tips them (every hips rotation key is the identity; `figures_export.py` writes the same file on a re-run), so the clip is not used for raiders. The defenders' `fall` clip (`infantry.glb`) lies down by itself.
- **Fixed during the check:** a strike's delayed "stand" reset a raider that had fallen a moment later, so it stood up again. A fallen figure now carries the meta `down`, and no later stand reaches it.
- **Outcome:** held: the defenders cheer and the raiders that still stand run back to their entries; lost: the defenders fall back (run) and the raiders cheer. The outcome line and the card are the existing Control nodes (`guide.raid.*`); the settlers and the 2D cheer are not drawn in live mode (the confetti stays).
- **Picture length:** about 30 s from the first step to the outcome card for a six-raider fight (the server's battle has several rounds at 1.1 s each).
- **Checks:** GUT (full suite, passing, including the new raid tests); typecheck and Vitest unchanged (no TypeScript change). Screenshots at 375 x 812, 2x, English and Arabic: the walk in, the fight at the wall, the falls, the outcome; a lost raid (no home soldiers) in English; the 2D raid with live off.
- **Open:** the fallen bodies leave with the aftermath (no fade yet); the raider's own `fall` clip in `raider.glb` should be fixed in the export (then the tip-over can go); the phone check (fps, touch) is still open; the raid's camera ease is not tuned on a phone.

## Phase 3d (3 Dec 2026): raid polish, the sandbag wall

- **Falls:** a fallen figure lies 1.5 s (`CampRaidModel.LIE_S`). A lost one (the server's `lostShare` of the killed, spread through the falls, `CampRaidModel.lost_fallen`) sinks 1.2 m and is hidden; a wounded defender gets up (the fall clip played backwards) and walks 10 m toward the barracks. No tip-over: the raiders' `fall` clip now moves the hips.
- **Export fix:** `figures_export.py` keyed every figure's actions on the first rig, so the raider's fall had identity hips. Each role's actions are now keyed on its own rig and exported with it (`clear_actions`).
- **Yard:** the raid clears the box round its points (wall, entries, stops, home troops) with a 4 m margin, for the whole raid (`CampRaidModel.raid_area`). The old 9 m circle missed most of it.
- **Sandbag wall:** `props/sandbag_wall.glb` (the kit's sandbags, three courses, 192 px long, on the wall point). Layout `guide.wall`. Shown from the watchtower step on (`GuideScene.show_guide` to `BaseView.set_wall_shown`).
- **Checks:** GUT 1056 passing; browser (debug web, 375 x 812, en and ar): the raid's wall, the fallen figures heaped then gone, the yard clear by the wall.
- **Not done:** the loot piles' look (still the old `camp_still` builders), the loot tap check, the Arabic start from the saved language, the 2D opening with `live_3d` off.

### 4e. Colour grade against the painted camp

Rendered the 2D painted camp (`tools/camp2d_shot.gd`) and the 3D camp at the same framing and compared colour statistics on the ground area. Painted: mean saturation 0.48, luminance p5/p50/p95 0.13/0.44/0.70. 3D before: saturation 0.61, p5/p50/p95 0.18/0.40/0.70 (more orange, flatter darks). `iso_toon` got a `saturation` uniform (0.8) and the sun and ambient colours were cooled slightly (sun fff6e8, ambient e9e3d6): saturation now 0.48, mean colour much closer. Still different from the painting and not a grade problem: the painting has ink outlines and strata on every rock face, outlined boulders, a mountain and sky backdrop, pines, and deeper darks.

### 4f. Backdrop

`tools/iso/make_backdrop.py` paints a sky with four hazy ridges of blue mountains (`art/camp_live/backdrop.webp`, 1024 x 1536, seeded). `CampLiveView` draws it on a canvas layer behind the 3D scene (`Environment.BG_CANVAS`, layer -10; works in gl_compatibility), locked to the screen, so it shows where the terrain ends: past the command post's rim (the painted camp's top-left corner has the same mountains) and at the east edge. The 12 pines were already in the camp (props.pine) and look right up close, so none were added.

Found while doing it: the camera clamp (`CampLiveMath.clamp_target`) works on the world's axis-aligned bounding box, but the terrain is a rectangle turned 45 degrees, so the view can still reach empty corners (the east edge shows the terrain cut off dead straight against the backdrop). The fix is to clamp in the terrain's own turned frame. Not done yet.

### 5. Paused (2026-12-06)

The painted 2D camp and the live 3D camp were compared side by side (phases 4e and 4f) and the painted camp is clearly the better looking one; the owner decided it stays as the game's look. `revolt/camp/live_3d` is now false in `project.godot`, so the game draws the painted camp. The live 3D code, models, shaders, tools and tests stay as they are (the shot tools build `CampLiveView` directly and still work); nothing here is deleted. Do not merge this branch to `main` without the owner's yes. If live 3D is picked up again, the gap is the rock faces and boulders (inked outlines, strata, cracks), stone-by-stone walls and a consistent painted texture set (the image relay key was invalid, see 4d).

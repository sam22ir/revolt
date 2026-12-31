# The camp's pictures

All rendered from our own Blender models by `apps/godot/tools/blender/` (plan and how it fits together: `docs/camp-3d-plan.md`). Change the scripts, not the pictures. From `apps/godot`, one at a time:

```
blender -b -P tools/blender/camp_render.py -- ground again     ground/<col>_<row>.webp, 3 x 4 tiles, 1.5 px per painting px
blender -b -P tools/blender/camp_render.py -- water            water.webp, where the ground shows water, right after `ground again` (the game moves it there)
blender -b -P tools/blender/camp_render.py -- looks [id:look]  buildings/ (body, shade, scaffold), cards/, data/camp-art.json
blender -b -P tools/blender/camp_render.py -- plots [id]       plots/<id>.webp, each building's place before the building, with its tap outline in data/camp-art.json; after `ground again`
blender -b -P tools/blender/camp_render.py -- supplies [id]    supplies/<id>.webp, the three stacks the villages sent (the guided opening), set into the ground where they will be used; position and place in data/camp-art.json; after `ground again`
blender -b -P tools/blender/camp_growth.py -- [id]             growth/<id>_<look>_<n>.webp, what a building gains at levels 2 to 10; after the ground and the looks
blender -b -P tools/blender/camp_scenery.py --                 scenery/, the boats and the mill's sails of a far land (LAND=vietnam or LAND=island)
blender -b -P tools/blender/camp_render.py -- stills [name]    still/: tent, fire, the loot piles (sacks, crates, chest, small and big) and `plot`, the modern town's plain plot
```

## The ground (new camp, 27 Dec 2026)

One sculpted piece of mountain, not sheets and hung cliffs:

- `tools/blender/camp_valley.py`: the land. `LEVELS` are the terraces (an outline, a height, how steep the rock is), `PATHS` the ramps, `STREAM` and `POOLS` the water, `WORN` and `TRACKS` where feet have worn the grass off. Layers, ledges, grass and colours follow from those.
- `tools/blender/camp_dress.py`: what stands on it: bridges, walls, trees, plants, gear. `at(x, y, LEVEL)` finds the real ground.
- `tools/blender/camp_houses.py`: the buildings. Their places (`PLACES`) have not moved.

## The places before the buildings (29 Dec 2026)

At level 0 a building is not a stone ring with nothing in it: its place says what will stand there. `tools/blender/camp_plots.py` holds all nine:

| Place | What is there |
|---|---|
| hq | an old farmhouse: one room keeps its roof, the other walls have fallen |
| barracks | the trenches of the walls, first stones, people's bedrolls round a cold fire |
| armory | a recess cut into the cliff, timbers, a patched cover, crates |
| hero_hall | a paved round with rugs, cushions and tea, and the hall's four posts |
| treasury | a stone-lined shaft with a windlass and ladder, two strongboxes |
| farm | the first ploughed field, the plough, seed, a heap of cleared stones |
| watchtower | four post holes, the tower's timbers and ladder on the ground, the lookout's cairn |
| infirmary | a canvas shelter over two stretchers, water jars, cloths on a line |
| academy | a blackboard and two benches in the open air |

`dig_<id>` works the land itself (trenches, furrows, a shaft), `<id>` puts the things on it, both in the building's own corner's x and y. The picture
keeps only what differs from the bare ground, so it melts into it: render it again whenever the ground changes. All nine take about four minutes.

To try a change, look at it first: `camp_render.py -- preview /tmp/look.png 0,0,1536,2752 0.7 hq:3,farm:2` (about a minute and a half), or a part of it larger (`560,380,620,560 1.7`). People are drawn over this picture: put nothing tall just in front of where they walk (`CampLayout.ROUTES`), and move the spots in `camp_layout.gd` when the ground under them changes.

## Every upgrade shows (31 Dec 2026)

A building has four looks, at levels 1, 3, 6 and 9. At every other level it gains something small, and keeps it: `GAINS` in
`tools/blender/camp_growth.py` says what comes when (a lamp, a bed of flowers, a cart, pennants on the roof, banners in the land's colours).
Each thing finds its own spot by the walls: level, dry, in sight, clear of the building in all its later looks, of its door and name plate, and
of the ways people walk (`scripts/base/camp_places.gd`, so render again after moving those near a building). `-- plan` prints the spots
without rendering; `-- preview /tmp/look.png hq:10 1.2` shows one building.

## What moves by itself

The boats at their moorings, the boat that comes and goes and the old mill's sails are left out of the painted ground (`left_out` in the
`camp_plan_*` files) and drawn by the game: `scripts/base/camp_scenery.gd` says where they are at any time, `camp_scenery_layer.gd` draws them.
The birds and the rain are `camp_sky.gd`; when it rains is `camp_weather.gd` (a few minutes now and then, the same for everyone in a land).

`camp_terrain.py` is the old camp. The live 3D camp still uses it, and it holds the terraces' heights.

`camp_render.py` needs Blender 5 with OpenImageIO; without it, run it from the `bpy` Python module with `tools/blender/bpy_run.py` (see its header). `DRAFT=1` in the environment is about four times quicker and rougher. Render the looks after the ground, since each look's shade is the difference from it. After new files, import, then set `mipmaps/generate=true` and `compress/mode=1` (quality 0.92) in their `.import` files: the pictures show smaller than they are.

The game draws them with `scripts/base/camp_picture.gd`; places and outlines come from `data/camp-art.json`, names and routes from `scripts/base/camp_layout.gd`.

The people, the animals, the cooking fire and the buildings' moving parts are in `visuals/` (see its README).

After moving anything in a camp, or changing a building, run `[LAND=vietnam|island] blender -b -P tools/blender/camp_check.py` from
`apps/godot`: it names what is sunk, hanging, in the water, inside something else or inside the hill. When a building's picture changes size,
its scene (`visuals/buildings/<id>/look_<n>.tscn`) needs the new place: `building_scenes.py -- <id>:<look> again`.

# The camp's pictures

All rendered from our own Blender models by `apps/godot/tools/blender/` (plan and how it fits together: `docs/camp-3d-plan.md`). Change the scripts, not the pictures. From `apps/godot`, one at a time:

```
blender -b -P tools/blender/camp_render.py -- ground again     ground/<col>_<row>.webp, 3 x 4 tiles, 1.5 px per painting px
blender -b -P tools/blender/camp_render.py -- water            water.webp, where the ground shows water, right after `ground again` (the game moves it there)
blender -b -P tools/blender/camp_render.py -- looks [id:look]  buildings/ (body, shade, scaffold), cards/, data/camp-art.json
blender -b -P tools/blender/camp_render.py -- stills [name]    still/: tent, fire, the loot piles (sacks, crates, chest, small and big) and `plot`, the empty building plot
blender -b -P tools/blender/camp_render.py -- pieces [name]    art/map/, data/map-art.json
blender -b -P tools/blender/camp_render.py -- nature [atlas]   art/terrain/props-*.webp, in the manifest's frames
blender -b -P tools/blender/camp_render.py -- guide [name]    art/guide/hq_house.webp, the command post at level 0 (a hut on a smaller plot pad), data/guide-art.json
```

## The ground (new camp, 27 Dec 2026)

One sculpted piece of mountain, not sheets and hung cliffs:

- `tools/blender/camp_valley.py`: the land. `LEVELS` are the terraces (an outline, a height, how steep the rock is), `PATHS` the ramps, `STREAM` and `POOLS` the water, `WORN` and `TRACKS` where feet have worn the grass off. Layers, ledges, grass and colours follow from those.
- `tools/blender/camp_dress.py`: what stands on it: bridges, walls, trees, plants, gear. `at(x, y, LEVEL)` finds the real ground.
- `tools/blender/camp_houses.py`: the buildings. Their places (`PLACES`) have not moved.

To try a change, look at it first: `camp_render.py -- preview /tmp/look.png 0,0,1536,2752 0.7 hq:3,farm:2` (about a minute and a half), or a part of it larger (`560,380,620,560 1.7`). People are drawn over this picture: put nothing tall just in front of where they walk (`CampLayout.ROUTES`), and move the spots in `camp_layout.gd` when the ground under them changes.

`camp_terrain.py` is the old camp. The live 3D camp still uses it, and it holds the terraces' heights.

`camp_render.py` needs Blender 5 with OpenImageIO; without it, run it from the `bpy` Python module with `tools/blender/bpy_run.py` (see its header). `DRAFT=1` in the environment is about four times quicker and rougher. Render the looks after the ground, since each look's shade is the difference from it. After new files, import, then set `mipmaps/generate=true` and `compress/mode=1` (quality 0.92) in their `.import` files: the pictures show smaller than they are.

The game draws them with `scripts/base/camp_picture.gd`; places and outlines come from `data/camp-art.json`, names and routes from `scripts/base/camp_layout.gd`.

The people, the animals, the cooking fire and the buildings' moving parts are in `visuals/` (see its README).

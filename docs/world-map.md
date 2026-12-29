# The world map

29 Dec 2026. The map made anew, at the quality of the camp: one painted country between the sea and the desert. **Looks only.** Terrain, regions, roads, rivers, oases, bases, targets and distances come from the same seed and the same rules as before, tile for tile.

## What is drawn, from the ground up

1. **The land** (`shaders/map_ground.gdshader`, one quad). Six painted grounds that meet along ragged edges; hills with a low bank; mountains in terraces of the camp's layered rock; running rivers, pools, roads, stone bridges where a road crosses a river; region borders; and past the edges the sea (north) and the desert (south). It reads two small pictures made by `GroundField`: `land` (height, terraces, fertility, rocks and groves) and `feature` (distance to roads, rivers, pools).
2. **Past the edges** (`Shores`, `ShoreView`): fishing boats, desert palms and rocks.
3. **What stands on the land** (`LandPlan`, `PropLayer`): woods of cedar or oak, olive groves, poplars, reeds and oleanders by the water, farms with their plots, wells, shrines, old columns, flocks. One batch in painter's order.
4. **Places** (`MapOverlay`, `MapArt`): camps, posts, villages, fields and quarries, alliance halls, drawn from the back of the map to the front.
5. **People and flags** (`MapLife`), **lamps after dark** (`MapLights`), then levels, needs and names over all of them (`MapOverlay` in `BADGES` mode), then the marching columns.

## Heights

`LandRelief` holds the one set of numbers the shader and the plan share. A mountain climbs one terrace for each tile of its depth, up to three above the hills, and is only as high as it is deep, so its rock faces stand on its own tiles: they never hide a road, a river or a base behind them. A row of mountain in front of a road or the sea stays low. A lone mountain tile does not rise; it is a rocky place.

- `LandRelief.LIFT` (GDScript) and `HILL`, `LIFT_2..4` (shader) must be the same.
- A tree on a terrace is drawn `lift` px up the screen, but keeps its place in the drawing order. `Sampler.seen` leaves out what a mountain hides.

## North and south

`GroundField.with_latitude` makes the land greener towards the sea and drier towards the desert. The plan follows: cedars and poplars in the north, palms and prickly pears in the south. Farms (`LandPlan.FARMS`) are at most one in 9 x 9 tiles, only on fertile plain, and look nothing like the fields a player can hold: those have a wall, a store and a level.

## The art

All from our own Blender models, in the camp's scale and paint (2.5 camp units to a map px). From `apps/godot`:

```
blender -b -P tools/blender/world_render.py -- land              cliff, noise and the six grounds (world_land.py)
blender -b -P tools/blender/world_render.py -- pieces [name]     props (world_props.py) and places (world_places.py), into $WORK (/tmp/world-pieces)
blender -b -P tools/blender/world_render.py -- look out.png name look at some of them
blender -b -P tools/blender/world_render.py -- pack              art/world/props.webp + data/world-art.json, art/map/*.webp + data/map-art.json
```

`DRAFT=1` is several times quicker and rougher. To add a thing: a builder in `PROPS` under `<group>_<n>`, render, pack; the plan asks for groups, so another number is only more variety. The later era's places (`*_modern`) come from `tools/town/map_pieces.py` and stand on the same land.

To look at the map: `tools/map_shot.gd` (a place, zoom, seed, size, era), `tools/map_pieces_shot.gd` (every kind of place).

## Limits

- GLES 3 (compatibility): at most 8 texture units in the ground shader (6 used). The walk up a mountain's face runs only where there is one near.
- No work per frame in script for the ground. The boats are redrawn only while one is in view, the lamps only at night.
- Colonial posts: no flag, emblem or person in the picture, and no named barrier (GDD §6).

## A bug found on the way

`sprite_batch.gdshader` multiplied each picture by itself, so every tree and rock on the old map was drawn far too dark. In a canvas shader `COLOR` already holds the texture.

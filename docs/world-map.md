# The world map

29 Dec 2026. The map made anew, at the quality of the camp: one painted country between the sea and the desert. **Looks only.** Terrain, regions, roads, rivers, oases, bases, targets and distances come from the same seed and the same rules as before, tile for tile.

## Three lands on one map (30 Dec 2026)

The map holds Tamoura, Lanrei and Cimarela side by side. A region belongs to one land (`balance.json` `lands.regions`, from the rules); `LandLook.at(x, y)` and `LandLook.of_region(id)` say which.

- **Pictures.** Each land's grounds, rock and plants are rendered by itself (`LAND=vietnam|island` before `tools/blender/world_render.py`: `land_kit.py`, `land_lanrei.py`, `land_isla.py`) into
  `tools/blender/world_lands/<land>/`. `python3 tools/pack_lands.py` then puts the three together for the game: `art/world/grounds.webp` (18 slices, 6 for each land), `cliff.webp` (3 slices), `props.webp` and
  `data/world-art.json` (frames named `<land>/<group>_<n>`). Run it after rendering any of them. Places are `art/map/<piece>_<land>.webp`.
- **The border.** `LandField` makes one small picture of the map: how much of a place is Lanrei (r) and Cimarela (g), softened over a few tiles, and how deep in the lagoon it is (b). The shader reads it at a place shaken by
  noise, so a border frays instead of running straight, and gives each land its own light: Tamoura gold and dry, Lanrei jade, Cimarela lime over red earth. `GroundField.with_weather` makes Tamoura drier towards the
  desert and the other two green all over.
- **The lagoon.** Its tiles come from the server with the landmarks (`Geography.GEO_LAGOON`); beach, foam and turquoise water are the sea's own code in the shader. `LandField.islets` are islets only the picture knows. Palms
  stand along its shore, boats and rocks in it (`LandPlan`).
- **The edges.** The sea is past the two upper edges and the lower right one, the desert past the last row (`Coast.SIDES`).
- **Moving and tents.** The card of a free tile offers both (`TilePanel.ground`), `MoveSheet` asks, `main.gd` sends `POST /v1/land/move {x, y}` and `/v1/expedition {x, y, troops}`. Tents come as `outposts` and are laid
  among the camps (`ExpeditionModel.with_tents`). A camp far from home keeps its look among local plants (`LandLook.of_camp`, `MapOverlay._draw_settled`).

The **camp screen** follows the same way: `LAND=... camp_render.py` draws each land's own camp into `art/camp_<land>/`: `camp_lands.py` has its colours and the way it builds, `camp_plan_lanrei.py` (a river camp) and `camp_plan_isla.py` (a cove camp) its ground, water, paths and the places of its buildings. In the game `CampPlaces` has one table per land for where people walk and stand; `CampArt.home` says whose camp is shown. A camp that moves away keeps its own ground.

## What is drawn, from the ground up

1. **The land** (`shaders/map_ground.gdshader`, painted into tiles by `GroundSurface`; see "Speed"). Six painted grounds that meet along ragged edges; hills that swell softly out of the ground; mountains in terraces of the camp's layered rock; running rivers, pools, roads, stone bridges where a road crosses a river; region borders; and past the edges the sea (north) and the desert (south). It reads two small pictures made by `GroundField`: `land` (height, terraces, fertility, rocks and groves) and `feature` (distance to roads, rivers, pools).
2. **Past the edges** (`Shores`, `ShoreView`): fishing boats, desert palms and rocks.
3. **What stands on the land** (`LandPlan`, `PropLayer`): woods of cedar or oak, olive groves, poplars, reeds and oleanders by the water, farms with their plots, wells, shrines, old columns, flocks. One batch in painter's order.
4. **Places** (`MapOverlay`, `MapArt`): camps, posts, villages, fields and quarries, alliance halls and the sights, drawn from the back of the map to the front.
5. **People, flags and smoke** (`MapLife`), **lamps and searchlights after dark** (`MapLights`), then levels, needs and names over all of them (`MapOverlay` in `BADGES` mode), the chart (`WarMap`, far out only), the marching bands (`MarchMarkers`), and birds (`SkyLife`).

## The chart: the whole country (29 Dec 2026)

Below a view zoom of about 0.27 the map becomes a chart. The shader (`far`) turns the land to old paper, washes each region in the colour of who holds it (hatched red along the borders of what the army holds, green where it is free) and draws the borders from the points the regions grew from (`region_sites`), so they are smooth at any size. `WarMap` writes the regions' names, the strongholds and the larger forts, the sights, the other camps as small houses, and the player's own under its flag. The chart is always in daylight. The round map button flies there and back; a tap on the chart flies to that place.

**Names.** The countries are invented (GDD §2), and so are their names, each a picture of its land: `background.<land>.region.r<id>`, the id row by row from the top corner, in the words of the land the region belongs to (`Country.name_of`). Each land has all 36, so the borders can move. The name also stands over the coordinates and in a tile's card.

**Sights** (`Sights`, `tools/blender/world_sights.py`): the City of Columns, the Hanging Bridge, the Lamp of the Cape, the Fishermen's Port, the White Peak, the Spring of a Thousand Palms, the Hill Town. All in Tamoura, one each, in its own region, on ground where nothing stood when the map was built; it is not drawn while something stands there. Looks only: the server does not know them. A tap tells what it is (`background.algeria.sight.*`). No real place is named.

## Strength and growth, seen

`MapArt.npc_piece(kind, level)` picks one of three pictures (levels 1-5, 6-10, 11-15; `tools/blender/world_posts.py`), and the level 15 fort is the largest thing the army has built. `MapArt.camp_piece(look)` shows a camp at one of four looks by its command post (`campLook` in the rules: from levels 4, 7 and 10). The server sends other players' `look` with the snapshot (1 to 4, not their level); it learns it when a player loads the map.

## The fortress, the neighbours and what is selected (29 Dec 2026)

- **One description of every place:** `MapPlaces.all(snapshot, sights)` says what stands where, with which picture, how wide its ground is and which tiles it covers. The drawing order
  (`MapOverlay`), the tap (`MapPicker`: anywhere on the picture, the nearest first), the outline (`MapSelection`: corners as wide as the picture) and the ground kept free of trees all
  read it. A new kind of place is added there.
- **The fortress** (`tools/blender/world_fortress.py`, `fortress` and `fortress_free`): `FortressAura` draws its light under the places (scorched ground, a beat like a heart, rings, glowing
  cracks) and its fire, smoke, embers and ravens over them. Only for those in view. Its tile is the middle of its five by five.
- **Neighbours** (`NeighbourModel`): camps in their alliance's colour with a ring on the ground, columns in `MarchMarkers`, a red call over raiders in `MapLife`, a call among the news, their sheet from the round button over Find (`NeighboursSheet`).
- **Only what is near is drawn:** `MapOverlay.window` follows the camera. At the start view the map went from about 5,000 draw calls a frame to under 1,000.

## The alliance's village (30 Dec 2026)

`tools/blender/world_alliance.py`: the headquarters in three sizes (`MapArt.hq_piece` by the alliance's level, which the server sends with every headquarters), the five buildings in two looks
(levels 1-2 and 3-5, `MapArt.ally_piece`) and marked ground for one being built. The player's own alliance's buildings come with the alliance's view:
`WorldMap.set_alliance_zone` lays them into the snapshot as `ally`, so they are places like any other (drawing order, tap, selection, clear ground). Everyone else's come with the snapshot as `allied`.
Each stands in the middle of its squares (`AllianceBuildingsModel.ground_of`, `hq_ground`; 2×2, 3×3, a lantern 1×1), which are drawn under it; placing one shows the same squares round the finger. The alliance's ground has a line round it.
`VillagePicture` on the alliance page draws the same pictures as one village, on a ground of its own (`tools/village_ground.py`): a layer of the map's texture array cannot be read on a phone.
Soldiers on their way are columns like any march (`AllianceBuildingsModel.work_marches`, laid in through `MarchMarkers.set_extra`); while they build, `MapLife` draws three of them at the site, dust and a bar.
Lantern posts (`ally_lantern_1`, `_2`) light the ground they make the alliance's after dark (`MapLights`); the one the army is coming for has red rings out to where a victory helps
(`MapLife._draw_lantern_raid`, `WorldMap.lantern_raid`).

## Everything stands on real squares (1 Jan 2027)

Every picture was measured against the tiles (96 world px wide) and given the squares it needs: `rules/data/footprints.ts` and `data/map.ts`, exported in `balance.json` (`map.spans`, `map.npcSpans`).

| Place | Squares |
| --- | --- |
| Camp (a player's or a neighbour's) | 2 x 2 |
| Expedition tents | 1 x 1 |
| Village | 2 x 2 |
| Field or quarry | 1 x 1 |
| Patrol | 1 x 1, and 2 x 2 from level 11 |
| Convoy, outpost | 1 x 1, and 2 x 2 from level 6 |
| Garrison | 2 x 2, and 3 x 3 from level 11 |
| A region's fortress (taken or not) | 5 x 5 |
| Headquarters, alliance building, lantern | 3 x 3, 2 x 2, 1 x 1 |
| A sight inland | 4 x 4 (the lighthouse and the port stand in the sea, past the map) |

- **One rule for which squares** (`squaresOf`, `MapGround.squares`): the tile that names a place is its middle, or the first of the middle ones.
- **One rule for free ground** on the server (`MapService.roomFor` over `standing()`): every square on good, dry land, one free square to anything else, two to a fortress. Targets and new
  players' camps try for two first. `upkeep` sets an older map right once: targets that touch something go and come back elsewhere; a player's camp moves only if it shares a square with something.
- **Sights are the server's now** (`rules/sights.ts`): placed after the fortresses, kept in the map's `meta`, sent with the landmarks, and nothing can be put on them.
- **Villages** keep their number and trust; those whose four squares met a road, a rock or a river stepped aside, at most five tiles.
- **The client** draws each picture to fit its squares (`MapArt.fit`), rules the squares on the ground in the owner's or the danger's colour (quietly for what is nobody's), selects and taps by them, says them on
  the card, and lets columns go round what stands in their way and halt at its edge (`RoutePath.go_round`, `MarchMarkers.to_edge`). A rally reaches a fortress when the alliance's ground touches any of its squares.
- A new kind of place needs a span in `data/footprints.ts`, a footprint in `map-footprint.ts`, a line in `standing()` and one in `MapGround.span_of`.

## A march that is tapped (1 Jan 2027)

A tap asks `MarchMarkers.pick` first: a column of the player's own under the finger opens its card (`MarchTokens`) and stands in a ring of light with its road bright (`MarchMarkers.chosen`). `MarchesModel.own`
puts the camp's marches, its soldiers at the alliance's buildings and the expedition in one list. The expedition's road is a march `tents:<id>` on the server's map; its tents show once it is there.

## Mood

`MapDay`: moonlit nights and mist at daybreak. Forts, strongholds and the larger outposts sweep their searchlights, the lighthouse turns. Clouds, blowing sand and mist are in the shader; birds, camp and village smoke, and the desert's caravans are drawn in script, only what the camera sees. The coast has capes and bays (`Coast`, the same line in the shader and in script).

## Heights

`LandRelief` holds the one set of numbers the shader and the plan share. A mountain climbs one terrace for each tile of its depth, up to three above the hills, and is only as high as it is deep, so its rock faces stand on its own tiles: they never hide a road, a river or a base behind them. A row of mountain in front of a road or the sea stays low. A lone mountain tile does not rise; it is a rocky place.

- A hill has no rock face: the shader lights the side towards the sun and shades the other (`mound`). Bare rock is for mountains.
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

To look at the map: `tools/map_shot.gd` (a place, zoom, seed, size, era); in the real game set `MapCamera.css_width` to a phone's (392), or everything looks half as large as on a phone, `tools/map_pieces_shot.gd` (every kind of place).

## Speed (31 Dec 2026)

The map looks as it did, but a phone does far less for each frame. Keep it so:

- **The ground is painted once.** A pixel of the land takes some thirty looks at pictures. `GroundSurface` paints it into tiles of 512 device pixels (`map_ground_bake.gdshader`), at exactly the size it is seen at, one or two a frame and a little ahead of the camera. Each frame `map_ground_live.gdshader` draws the tiles and adds what moves: water, clouds, dust, mist. What has no tile yet is worked out in place (`map_ground.gdshader`), so nothing is ever missing. A new zoom, a freed region or newly drawn roads get a new sheet of tiles; the old one stays until the new one is whole, then fades out. All three shaders share `map_ground.gdshaderinc` and `map_ground_all.gdshaderinc`: whatever moves belongs in the live one too.
- **Two shared pictures** (`tools/map_sheet.py`, `pnpm art:sheet`): `places.webp` holds every place, disc, plate, letter and need icon; `life.webp` smoke, fire, flags, birds and light as frames. Things drawn one after the other from one picture reach the graphics card as one order; every `draw_circle`, `draw_polygon` or picture of its own costs one each. Draw with `MapSheet`. Run `pnpm art:sheet` after a picture in `art/map` changed (a test says so).
- **Each place has canvas items of its own** (`MapOverlay`), so moving the camera or a live snapshot draws only what is new or changed.
- **Small moving things are drawn thirty times a second, in turns** (`MapBeat`), however fast the screen is.
- **Trees and rocks are worked out on another thread** where there is one (`WorldMap._dress_in_background`); the web page does it in slices.

Before and after on the same machine without a graphics card (720 x 1560, so only the comparison counts): a frame while panning 356 ms and 114 ms, on the country chart 337 ms and 79 ms; drawing orders 1,900 to 4,400 and about 300; the game's own code 6.4 ms and 1.3 ms a frame standing still.

## Limits

- GLES 3 (compatibility): at most 8 texture units in the ground shader (7 used). The walk up a mountain's face runs only where there is one near.
- No work per frame in script for the ground. The boats are redrawn only while one is in view, the lamps only at night.
- Colonial posts: no flag, emblem or person in the picture, and no named barrier (GDD §6).

## A bug found on the way

`sprite_batch.gdshader` multiplied each picture by itself, so every tree and rock on the old map was drawn far too dark. In a canvas shader `COLOR` already holds the texture.

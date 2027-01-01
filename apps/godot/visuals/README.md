# Visuals: how to add or change something you see in the camp

Two kinds of folder. The game finds them by itself: there is no list to add them to.

## A person, an animal or a thing that moves: `figures/<name>/`

1. Copy a folder that is close (`figures/pack`) and give it your name.
2. Edit its `figure.json`.
3. Render it, from the repo root: `pnpm art:figure <name>` (Blender 5 on the PATH; about a minute).

To try things out first, `pnpm art:figure draft /tmp/look.png <name> walk 0,5,6` makes one quick picture: time runs to the right, a row
per direction.

```json
{
	"about": "A porter with a pack on his back.",
	"wears": {"coat": "olive", "trousers": "dark_wool", "scarf": "sand", "head": "cheche", "hem": "short", "carries": "pack"},
	"clips": {"walk": {"motion": "Walking_A", "frames": 16}},
	"shadow": 17,
	"talk": "carry"
}
```

- **wears**: `head` is `cheche`, `cap`, `hood`, `straw` or `bandage`; `hem` is `short`, `long` or `none`; `carries` is `pack`, `crate`,
  `staff`, `shoulder_staff`, `hammer`, `hoe`, `sling` or nothing. Colours are the words in `CLOTH` (`tools/blender/figure_parts.py`) or a hex code.
  New clothes and tools are added there. No faces or insignia; weapons only in the
  battle picture, plain rifles of no army (GDD §4.6, §6 and §7).
- **clips**: `walk` for moving about, `work` or `idle` for staying put.
  - `motion`: any clip in `tools/blender/motion/library.json` (76 of them: `Running_A`, `Cheer`, `PickUp`, `Lie_Idle`, `Sit_Chair_Idle`...).
  - `frames`: more is smoother and takes more memory. `fps`: how fast (a walk needs none: its steps follow the distance walked).
  - `ways`: the directions to render, 0 right, 2 away, 4 left, 6 towards you. Leave it out for all eight. Someone who never turns needs one or two.
  - `ease` (0 to 1 for `legs`, `shins`, `arms`): how much calmer than the clip the limbs move. `calm` under 1 quietens the whole clip.
  - `once`: `true` for what is done once (a shot, a fall): it ends on its last picture. `from` and `to` take a part of the motion, `lean` bends them forward, `flat` lays the fallen on the
    ground, `gun` puts a rifle in their hands (`port`, `trail`, `hands`, `high`). Movements the library has not (behind cover, aiming, a blow, a cheer) are `fight:<name>`, built in
    `tools/blender/figure_fight.py`. `wears` in a clip changes what they wear in it.
- **detail** draws the sheets finer than the camp's (1.7 in the battle), **turn** turns every direction by so many degrees, **room** is the room each picture is drawn in (smaller is quicker).
- **lazy**: `true` for someone seen only now and then (the battle, a homecoming): loaded when first drawn.
- **wears** also takes `dress` with `border` and `apron`, `cloak`, `satchel`; `head` also `shawl`; `carries` also `jar`, `basket`; `size` beside it for a child.
- **talk**: whose lines it says when tapped (`CampTalk.COUNT`), or leave it out.

`sheets.json` and the `.webp` files are written by the renderer: don't edit them. A test fails when they are out of date, when one figure
takes more than 11 MB, or when all of them take more than 84 MB (the six of the battle picture have 58 MB of their own: it lets go of them when it closes).

**Where it stands** is in `scripts/base/camp_layout.gd` (`WALKERS`, `STANDING`), or `camp_cast.gd` when it depends on the player's game.

**More motions:** `python3 tools/blender/motion/import_motion.py <file.glb> [clip ...]` adds the clips of any humanoid file.

### The people of the other lands

The same people do the same things in every land; only their clothes differ. `figures_vietnam/wears.json` and `figures_island/wears.json` say what each of them wears there (an empty word takes a piece
off), and `LAND=vietnam pnpm art:figure [names]` renders them beside it. A figure without an entry is the first land's. `head` also knows `cone`, `palm`, `hair`, `bun` and `wrap`.

## A building: `buildings/<id>/look_<n>.tscn`

Open the scene in Godot. What you see is what the game shows, and the parts move in the editor.

- `Body` is the painted picture. Leave it where it is: the tap outline goes with it.
- Drop in parts from `parts/`: `flag/flag.tscn`, `smoke/smoke.tscn`. Move, scale and copy them freely. Smoke in the group `hearth` stops when
  food runs low.
- **Sways** on the root are boxes where cloth moves in the wind, and **Wind** is how much.
- The flag is Tamoura's; in the other lands the same part flies `parts/flag/flag_<land>.webp`.
- What a building gains between its looks is not in these scenes: see "Every upgrade shows" in `art/camp/README.md`.
- For anything else, add sprites and an `AnimationPlayer` set to autoplay.

`pnpm art:buildings` makes the scenes that are missing and leaves the others alone. A new part is a scene in `parts/`; if its root script
has `show_time(now_ms)`, it is told the time and also moves in the editor when its script starts with `@tool`.

## Where the motions come from

`tools/blender/motion/library.json` holds joint positions from the KayKit Adventurers pack by Kay Lousberg (www.kaylousberg.com),
[CC0](https://creativecommons.org/publicdomain/zero/1.0/): free to use, no credit required. No KayKit model is used.

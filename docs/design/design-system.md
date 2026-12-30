# Design system: daylight camp and bronze

*Decided 3 Nov 2026. Replaces "night and lamp" (kept for history in `rejected-night-and-lamp.md`). Supersedes `docs/art-direction-v2.md` where they disagree.*

**The one reference is [`concepts/daylight-camp.jpg`](concepts/daylight-camp.jpg)**, for its look only. When this doc and the image disagree on content (faces, vehicles, flags, the real organisation names and the resource names shown in it), this doc and GDD §6 and §7 win. Every other file in `concepts/` is a rejected exploration.

## 1. The idea

A hidden mountain camp in full daylight, seen from above: sunlit sandstone, packed earth, whitewash and terracotta, dense enough to feel lived in. The interface is plain warm surfaces in simple rounded borders, so the buttons, icons and the busy painting are what stand out.

## 2. Decisions

| Topic | Decision (3 Nov) |
|---|---|
| Lighting | Daylight everywhere: base camp and world map |
| Base | One painting of the whole camp with every building and prop in it, so everything matches, shown in 3D: the buildings are blocks with the painting projected onto them. See §5 |
| Animated things | Left out of the painting: people and animals stand among the 3D buildings (hidden when behind one); smoke and flags are drawn on top |
| HUD and every screen | Plain, calm surfaces (24 Nov, the user wanted simple backgrounds): flat warm browns and paper, no planks, nails, stitches or engraving. Rounded borders in the buttons' shape (fat outline, lit top edge, lip), and rough poles lashed with rope round what opens over the game: a building's card, a tile's sheet, a dialog. A whole page has no poles, only dark cloth with lighter cards on it, so its content gets the room (29 Dec). No gold. No text baked in |
| Buttons | Chunky game buttons with a lip they sink into. Green goes, wood is neutral, blue is a tool, red leaves or closes, amber is the chosen tab, grey is off (`HudTheme.dress`) |
| Map's edge | The country's own borders (29 Dec): the sea with its beaches, surf and fishing boats along the two upper edges, the desert with dunes and palms along the two lower ones. The iron fence and towers are gone |
| Top bar | One wooden beam across the screen carries the four resources; everything else hangs from it (`HudTop`, art in `art/bar/`): the player's medallion at the start edge (portrait, level, name on a ribbon, power; a tap opens Settings) and four small signs at the end (`SignModel`: both teams of builders, the barracks, the marches). A sign says "Ready" and swings when nobody has given its people an order, shows the time left, or offers to ask the alliance for help; a tap goes to the work. Over a page only the beam stays. |
| Tab bar | One plain rounded board with five even tabs: Missions, Heroes, the green Base/Map switch in the middle, Alliance, Reports (mirrored in Arabic). Settings is behind the medallion. Big icons over their names; the open page's tab is raised. On every screen (`NavTab`) |
| One voice | Everything that wants the player's attention goes through the messenger (`scripts/news/`): a small portrait under the top bar with how many pieces wait. A slip of paper unrolls beside it once, for a few seconds, only for what matters now (an army, a battle's end, a freed region); an army's countdown hangs under it; the rest waits on his sheet. He is silent but for one drum when an army is coming. What the player just did gets a short word low on the screen (`NewsDesk.say`). Never add a pop-up or a bar: add a kind of news to `NewsModel`. |
| No dead ends | A button that cannot be pressed because of something else is replaced by the way there (`AdviceModel.held_by`, `GoalModel`). |
| The camp is the menu | What waits for the player is seen in the camp before it is a red dot: Rabah with a letter, fighters in line, full sacks, Zohra calling (`CampMarks`). |
| Rows and sheets | One look for each job (`UiKit`, 29 Dec): costs are pills on one line, rewards and loot are quiet `amounts` with no box, a fact is an icon and a sentence, a `note` is calm and only a real refusal is red. A place on the map shows its own picture (`PlacePicture`). A button that cannot work yet is left out when a price or a badge already says so; greyed when it is the sheet's main action, with the reason beside it |
| Camp buttons | Gifts and Story in one bottom corner; Store, Rankings and Events stacked in the other. Names stand on dark plates |
| Fire | On colonial targets only (GDD §5, §6) |

## 3. Color tokens

The constants in `apps/godot/scripts/hud/hud_theme.gd` are the source of truth.

| Constant | Hex | Use |
|---|---|---|
| `PANEL` | `#282723` at 92% | The brightness the materials stay near |
| `BRASS` | `#A8834F` | Bronze hairlines |
| `RING` | `#E2C07A` | A hairline that marks something active |
| `TEXT` | `#E8D5B0` | Body text, numbers |
| `TEXT_SECOND` | `#BFA77C` | Labels, rates |
| `GOLD` | `#F0C060` | A full store, the chosen troop's name |
| `BUTTON_TEXT` | `#FFF3D6` | Text on every game button, with a dark outline |
| `LACKING` | `#F0795C` | A cost the player can't pay |
| `ALERT` | `#D9462B` | Attention dots only, with a light ring |

### Contrast (WCAG, on `PANEL`)

| Pair | Ratio | Verdict |
|---|---|---|
| `TEXT` | 10.4 | Body text, all sizes |
| `TEXT_SECOND` | 6.4 | Labels |
| `GOLD` | 8.8 | Status text |
| `LACKING` | 5.4 | Status text |
| `BUTTON_TEXT` on the button faces | 3 or more | Large bold labels with an outline (`test_hud_theme.gd`) |
| `ALERT` | 3.5 | Fails for text: dots only |
| `TEXT` on `BRASS` | 2.4 | Fails: never put text on a bronze rim |

Rules: Arabic at 11 to 13 px uses `TEXT`, not `TEXT_SECOND`. Names over the painting sit on dark plates, because the painting has no calm ground to read against.

## 4. Type

IBM Plex Sans Arabic for Arabic and Latin, regular and bold (`apps/godot/fonts`). Sizes at the 375 pt design width, scaled by `HudTheme.SCALE`: 11 small labels, 13 body, 15 titles and numbers, 18 page titles.

## 5. The base painting

Art and its limits: `apps/godot/art/camp/README.md`. Tap outlines and name positions: `apps/godot/scripts/base/camp_layout.gd`. The 3D blocks and where they stand: `apps/godot/tools/blender/camp_buildings.py` and `apps/godot/scripts/base/camp_models.gd`.

- **3D (21 Nov 2026):** each building is a rough Blender block placed where it is painted; the painting is projected onto the blocks and the ground from the camera it was painted from (30° up, 45° round), so at rest the base looks exactly like the painting and figures can walk behind buildings.

- **Making one:** Google Flow (Nano Banana 2.1) with the reference attached, listing every building and where it stands, and asking for no people, animals, vehicles, flags, smoke, fire or text. Download the 2K upscale.
- **Limits:** upgrades don't change a building's look yet (each level needs its own painting of that building), new buildings need a repaint and a new block, and each base skin is a whole painting.
- **Before launch:** repaint with all planned buildings (GDD §4.1), so the layout changes only once.
- **Vietnam** uses the Algerian painting until it has its own.

## 6. HUD art

Icons (29 Dec 2026): painted pictures with a thick dark outline and one warm light from the top left, one clear object each, readable at 20 px. The sheets they came from are in `apps/godot/tools/icons/source/`; `tools/icons/cut_icons.py` cuts them into `apps/godot/art/icons/*.webp` (256 px) and makes the app's own icon in `art/app_icon/`. Change a sheet and cut again, never edit a cut icon. They are never tinted. No gold star on red (it reads as a flag); the banner icon carries Tamoura's flag, the globe shows invented islands.

Pieces: `apps/godot/art/kit/`, made by our own scripts (`apps/godot/tools/ui/build_fills.py` for the seamless materials, `build_frames.py` for the borders and buttons; `build_frontier.py` for the map's fence and tower in `art/frontier/`); change the scripts, not the files. `HudTheme` hands them out as `FrameBox`es, which tile the material and repeat the frame's edges, so nothing is stretched; full pages stand on a `PageBackdrop`. `test_hud_theme.gd` checks text contrast on every material. Frames must look right mirrored for Arabic, so no one-sided detail.

Pages that are places (29 Dec 2026): a page may stand in a painted place instead of on the plain wall (`PageFrame.new(icon, place)`, `PlaceBackdrop`, art in `art/places/`). Missions are papers pinned to the notice board, reports lie on the table under the lamp, the story is a page of an open book (it turns over in Arabic), and the heroes sit round the fire (`CampfireView`: those who joined lit by it, the others shapes in the dark). A kit section becomes paper with `Paper.dress`, which turns its light words to ink; pills, badges and buttons keep their own ground. The papers are made by `tools/paper/make_paper.py`, the rest is cut by `tools/places/cut_places.py`.

The front page (`scripts/paper/`): a first win at a level, a garrison, a win against greater numbers or a camp held against the army is printed by the movement's secret newspaper. `PaperModel` decides and writes, `FrontPage` lays it out once at 1080 x 1500, `PaperScene` spins it in and shares it (`SharePicture`: the phone's own share menu). Fonts: Playfair Display and Amiri (OFL), only there.

Danger (`DangerModel`): the ring round a target is whole and green when the player should beat it, broken and amber for a hard fight, red with thorns when it is too strong, so it is never told by colour alone.

Marches (`MarchTokens`): one round token each in a short column at the reading start, never a card across the map. The leader's face (or what a harvest brings in), the target on a badge, a ring that fills along the way (gold going out, red in a fight, blue at a site, green coming home from a win) and the time left. A tap opens a small card beside it with Look and Recall.

A chosen building (`CampSpotlight`, `BuildingDock`): the camp goes dark, the building stands over the dark with a gold edge round its own shape, and one board comes up over the tab bar: what it gives, the work in it with a bar and Speed up, the next level's cost, and its buttons. Upgrade is sent at once when everything is there. Nothing floats over the camp's name plates, and the side buttons step aside.

Work in the camp (`CampJobs`): every building with something under way has a bar over its name, with a picture and the time left: gold for an upgrade, green for training, red for healing, blue for a lesson.

How long a free region holds is told on its freed fortress only, and on the player's camp when the army is less than 12 hours away. Not on every card.

## 7. Content rules for art

- **No faces:** people are small, with no readable faces (GDD §7). This rules out the portrait in the reference.
- **Vehicles:** none on player columns until a historian has checked them. Player columns are foot and mules.
- **Red on the map** means colonial-held land, not rival alliances.
- **Flags and real organisation names** go to the historian review (GDD §6) before they appear.

## 8. Motion

Everything animated is cosmetic and computed from the clock, so it can't drift from the server's numbers. Slow and subtle: no bouncing or flashing rewards.

## 9. Open questions

- Who reviews flags, vehicles and organisation names (GDD §12).
- Vietnam's painting and palette.

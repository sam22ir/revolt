# Game Design Document

*Code name: **revolt** (working title; final name TBD). Version 0.1 — 18 October 2026.*

This document is the source of truth for design. `docs/original-plan.md` is the earlier brainstorm and is superseded wherever it disagrees.

---

## 1. Vision

A free-to-play mobile MMO strategy game in the genre of *Z Day: Hearts of Heroes* — build a base, gather resources, train troops, recruit heroes, march across a shared world map with an alliance — about an **anti-colonial revolution in an invented country** (decided 29 Dec 2026; before that the setting was real).

The player is not a warlord conquering neighbors. They are an organizer building a liberation movement against a colonial empire, alongside other players.

### Pillars

1. **Proven genre loop.** Keep the mechanics players of the genre already know. Innovation is in setting and tone, not in reinventing timers.
2. **Fiction with respect.** Countries, wars, flags and people are invented; the treatment is serious. Tragedy is context, never a reward.
3. **Cooperation over predation.** The main enemy is the shared NPC empire. Alliances win together.
4. **Fair to free players.** Money buys time and looks, not unlimited power.
5. **Local first.** Arabic (RTL), French and English from day one; players in North Africa should feel the game was made for them.

---

## 2. Backgrounds

The player picks one background at account creation. It decides their server, story, buildings, units, heroes and art set. **Mechanics are shared** across backgrounds; only names, art, story and balance tables differ.

**Everything is fictional (decided 29 Dec 2026).** No text or picture names or shows a real country, region, town, date, party, flag or person. The mechanical ids `algeria` and `vietnam` stay in the code, the database and the folders, where players never see them.

### 2.1 Tamoura (id `algeria`) — launch

- **The country:** a rugged land between a bright sea and a wide desert, ruled by the Iron Crown. 36 regions with invented names (`docs/world-map.md`); the capital is Port of Lanterns.
- **Its flag:** saffron over clay, with a cream star of eight points near the pole (`FlagCloth`).
- **The movement:** the Lantern, named after the light left in the window for those who come home at night.
- **Start:** hidden mountain camp. **Structure:** the player's movement grows into one of the country's commands.
- **NPC enemies:** colonial outposts, patrols, supply convoys, fortified lines.
- **Strategic theme:** holding the supply routes over the border.

### 2.2 Lanrei (id `vietnam`) — milestone 6

- **Start:** a jungle base area in the highlands. **Structure:** tunnel networks and hidden bases.
- **Logistics:** supplies carried by bicycle and porter columns.
- **Major event:** a large siege campaign.

### 2.3 Resources

Four mechanical resources, themed per background:

| Mechanic | Role | Tamoura | Lanrei |
|---|---|---|---|
| `food` | Troop upkeep, training | Provisions | Rice |
| `materiel` | Weapons, troop training | Arms | Arms |
| `funds` | Construction, research | Funds | Funds |
| `support` | Gates expansion and hero recruitment; grows from missions and buildings | Popular support | Popular support |

A premium currency (`gems`, themed name TBD) exists for speed-ups and cosmetics only (see §8).

### 2.4 One map, three lands (built 30 Dec 2026; the lands that open are the `LANDS` var of the server)

The player chooses a land when the journey starts, and it is their home for good: Tamoura (id `algeria`), Lanrei (id `vietnam`) or Cimarela (id `island`). All three lie **side by side on the one world map**, like biomes: the
ground changes along the borders of the regions, roads and rivers cross, armies walk from one land into the next. Players of all lands meet, and they are brothers in one war against the Iron Crown. This replaces
"one server per background" (§5).

- **Which land a place is in** goes by its region (`rules/data/lands.ts`, `REGION_LANDS`): twelve regions each. Cimarela lies at the top round its **lagoon** (`rules/lagoon.ts`), a bay of warm water that opens to the sea:
  nothing is built on it and armies walk round it. Lanrei lies on the right-hand coast, Tamoura at the bottom left by the desert.
- **Camps keep the look of their land** (houses and flag). A camp may move to any free tile of the map (tap a tile, "Move my camp here"; it takes the nearest free ground within seven tiles), for supplies, once in
  twelve hours; on foreign ground what is round its houses changes to suit the land.
- **Away from home** production is 20% slower, marches 15% slower and healing 15% slower. **On the ground of the player's own alliance, in any land, there is no penalty.** Fighting strength never
  changes. The price is shown before the move, and there is a day of grace when the ground is lost. A camp that stood on the map before it had three lands pays nothing until it moves.
- **Expedition camp** (`rules/expedition.ts`): from command post level 5 fighters walk to a tapped tile (as long as any march needs; the expedition is one of the marches) and set up a few tents, from which they fight nearby; one at a time, no levels. The home
  stays where it is. Survivors return to the tents, wounded and spoils go home. A march leaves from the tents when they are nearer than the camp; the player may choose the other.
- **Alliances mix all lands.** A new player's camp is placed in their home land.

### 2.5 Seasons (`rules/season.ts`, `rules/data/season.ts`)

Seven weeks that end the war once, the same dates for every world, the first from Monday 4 January 2027. Points come from every victory (what the target is worth) and every attack on the capital.

- **Weeks 1 to 5: free the regions.** Each region held takes 1% off the capital's walls, up to 30%.
- **Weeks 6 and 7: the capital.** All alliances against one wall, sized by how many played. A camp attacks every four hours; the garrison stands another way each day, so other fighters and plans
  suit it; the harm grows with the square root of the strength, so many hands count for more than one large army. Every victory in the country shakes the walls too.
- **It falls:** a parade for everyone, the name of whoever struck the last blow. It holds: a truce, and the next one. Either way the best ten fighters and alliances are kept for good, and the
  points are paid by steps.
- **A new season** finds every region occupied again. Camps, heroes and alliances keep everything.

**The race of the alliances** (`rules/contest.ts`): every week the alliances are ranked by the harm their ten best members did to the great fort. They never fight each other. Prizes for everyone who took part.

### 2.6 Future backgrounds

Other invented countries. Each needs its own server population, so add one only when there are enough players to fill it.

---

## 3. Core loop

```
collect resources → spend on buildings / troops / research
        ↑                                   ↓
   rewards from NPC targets  ←  march heroes + troops on the world map
        ↑                                   ↓
   alliance events & story missions  ←  grow power, unlock regions
```

- **Session (2–5 min):** collect production, start upgrades and training, send a march, claim mission rewards.
- **Day:** finish several timers, do daily missions, contribute to the alliance.
- **Season (weeks):** liberate regions on the server map; server-wide historical campaign events.

---

## 4. Systems

### 4.1 Base and buildings

- Isometric grid base. Buildings are placed on fixed plots at first (free placement later if needed).
- Each building has levels 1..N. Upgrading costs resources and time, and is gated by the HQ level.
- **Two teams of builders (29 Dec 2026):** the second comes with command post level 4 (about the second day), earned by playing and never sold. One building
  each, never the same one. Levels 6 to 10 were made longer with it: a careful player keeps building for about five weeks (`packages/rules/tools/progress-sim.ts`).
- An upgrade the stores cannot pay for says how long until they can, and leads to the map.
- Building set (mechanical id → Tamoura name, both TBD in content):
  - `hq` — Command post. Caps all other levels.
  - `farm`, `armory`, `treasury` — produce `food`, `materiel`, `funds`.
  - `storehouse` — raises storage caps and protects part of the stock from raids.
  - `barracks` — trains troops.
  - `infirmary` — heals wounded troops.
  - `academy` — research tree.
  - `hero_hall` — hero recruitment and upgrades.
  - `watchtower` — scouting: a battle forecast before a march, more detailed at higher levels; incoming-attack warnings once anything can attack a base.
  - `liaison_office` — alliance features (help speeds up timers).

### 4.2 Production and timers

- **All production and timers are computed from timestamps**, never from ticking counters:
  `amount(now) = min(cap, stored + rate × (now − lastCollected))`.
- Completed timers are resolved lazily when state is read at a given `now`.
- This makes the offline prototype and the future server use the same code.

### 4.3 Troops

**Three kinds of fighters** (30 Dec 2026), each at its best against one way an enemy stands (`KIND_AGAINST`): **mountain fighters** (id `infantry`, from the start) surprise camps and are never bad,
**scouts** (barracks level 3) are fast and catch what is on the road but break against walls, **saboteurs** (level 6) are slow, cost more and open walls and fortresses. Every land has its own names for them.
Heroes strengthen all three. The lookouts pick the right mix. The modern era folds them into its own infantry.

- **Liberation era: infantry only** (decided 2026-11-28, for historical accuracy). Infantry fight and carry the loot home;
  there is no counter triangle and no porters. Saved scouts, heavy troops and porters were folded into infantry one for one.
- **The modern era is hidden until the colonial era is finished** (decided 2026-12-28). Every server stays in the liberation era
  with no countdown, jump, raids, modern troops, buildings, missions or chapters, and no Hall of Heroes tab. The code and art stay.
  One switch opens it: the `MODERN_ERA` var of the server (`apps/server/wrangler.jsonc`, read by `apps/server/src/era.ts`).
  Before setting it to `"1"`: servers older than 14 days would jump at once with no countdown, so give them a new date first.
  To work on it meanwhile: `pnpm dev:mock --var MODERN_ERA:1`, or the admin's private preview server, which always has it.
- **Modern era (built, hidden; see the era plan):** combat units infantry, snipers and tanks (snipers > infantry, tanks > snipers,
  infantry > tanks); internal and external transport trucks are logistics and take over carrying. Air defense, aircraft and
  helicopters come later. Troop tables stay keyed by mechanical id so each era adds its own types.
- **Server eras (when the modern era is open):** each server records when it opened (`servers` table). `eraTimeline` in
  `packages/rules` gives the era from that date: liberation until day 14, a notice from day 11, then modern.
  `GET /v1/state` returns it as `era`; the client reads it (`EraModel`) and changes its look at the jump.
- Tiers 1–5 unlocked by barracks level and research.
- Training costs resources and time; troops have food upkeep.
- Losses in battle are mostly **wounded** (go to the infirmary), with a small share lost.

### 4.4 Heroes

- Heroes are **inspired by** real roles and people, not named real figures (for now). Real figures may appear in story missions only after historian review.
- Each hero has: rarity, level, 1 command skill + 2–3 passives, and a troop-type specialty.
- Heroes lead marches; a march = 1 lead hero + up to 2 deputies + troops.
- **Ten for Tamoura (29 Dec 2026)**, each with a job of their own: attack, care (the fallen come home wounded), speed, carry, or one battle plan (§4.6). Lanrei keeps
  its four until Tamoura is finished. Portraits are painted (`art/heroes`); nobody real is shown.
- Hero duplicates/shards for upgrades, obtained mostly through play; recruitment draws exist but have published odds and a pity counter.

**Equipment** (30 Dec 2026, `rules/gear.ts`): five places (dagger: attack, cloak: defence, boots: speed, satchel: carrying, compass: the lost come home wounded), five grades. Pieces are found: about a third of
the victories leave one, garrisons always do. Three of a kind are sewn into one of the next grade. Never sold.

### 4.5 World map

- Tile grid with coordinates, one map per server (one server = one background, see §5).
- Map contents: player bases, NPC targets with levels (outposts, patrols, convoys, fortified positions), resource sites, alliance HQs, region borders.
- **Everything takes real squares (1 Jan 2027):** from one (a field, a patrol, tents) to five by five (a region's fortress); a stronger post is larger, and nothing else can stand on those squares. Sizes in `docs/world-map.md`.
- Regions start under colonial control; alliances liberate them by clearing NPC strongholds, and liberated regions give server-wide bonuses.
- **The army comes back (29 Dec 2026):** a freed region is held for four days; every victory in it adds eight hours. When nobody fights there it is lost again and can be
  freed again. A freed region flies a flag, its land greens and no patrol walks its roads; the tile sheet says how long it holds.
- People, mules and (on land still held) patrols walk the roads, and a sentry walks round every colonial post. All cosmetic, worked out from the time (`MapLifeModel`).
- **A country, not a board (29 Dec 2026):** the map lies between the sea (upper edges) and the desert (lower edges), greener in the north. Mountains climb in terraces of layered
  rock, rivers run under stone bridges, farms, olive groves, shrines and flocks lie between the targets. All of it is scenery from the terrain seed: tiles, distances and rules are
  as before (`docs/world-map.md`).
- **The ladder (29 Dec 2026):** fifteen levels of targets a player beats alone, a walled garrison at every fifth. The first victory at each level pays once (supplies,
  popular support, hero shards for outposts and garrisons). The search on the map shows the levels beaten and the next one. What a target is worth to events and to
  the great fort grows slower than its level. The strongholds that hold the regions are not on the ladder: 500 defenders, a rally, no number. Numbers in `data/npcs.ts`.
- **The regions' fortresses (29 Dec 2026):** the place that holds a region is the largest thing on the map, five tiles by five: a dark citadel under an iron crown with a fire in
  it. While it burns the land round it is scorched and lit red. Freed, it stays where it is, open, roofed and planted, under the flag of whoever holds it.
- **Dry ground (29 Dec 2026):** no camp, post, village, site or fortress stands on a river or a pool, nor against one (`water.ts`). What stood there before was moved once.
- Moving across the map uses **marches** with travel time based on distance and troop speed.

### 4.6 Marches and battles

- A march is sent to a target, travels, resolves a battle on arrival, then returns.
- **Up to four at once (1 Jan 2027):** two from the first command post, three from level 4, four from level 7 (`MARCH_PLACES_FROM_HQ`). Whatever leaves the camp takes a place: a battle, a
  harvest, help for a village, soldiers building for the alliance, and an expedition with its tents. Only fighters lent to a friend take none.
- **Orders on the road (`march-orders.ts`):** a tap on a column, or on its round token, opens its card: who leads, how many walk, how long. It can be called back (it is home after as long as
  it walked; one at its goal leaves it) or hurried with the **march speed-up**, which halves the way still ahead. That item is very rare: one in the seventh daily gift, one in the parcel of a
  freed fortress, and one a day for many sparks in the alliance's shop from level 4. It is never sold. A rally, a strike on the capital and lent fighters take no orders on their way out.
- Battles are resolved by a **deterministic** simulation in the shared rules package (seeded random), so the server and client agree and replays are possible.
- **A report can be watched as a firefight (1 Jan 2027, `scripts/battle`, about a quarter of a minute).** Both sides take cover (rocks, sandbags, crates, a wall, logs, whatever the ground has), rise,
  fire, reload, move up from cover to cover, and charge. **What is seen is what was sent:** every kind of fighter in its own clothes and in its share of the army, every hero who went, the larger army
  larger, and exactly those hurt or lost in the report go down; the wounded get up when it is over. Scouts fire from the flanks, saboteurs carry the bundles, and a gate is blown open only when
  saboteurs were there and it was won. The plan shows: an ambush lies in wait for a column that walks into it, a night attack creeps up to their torches, a dug-in enemy is behind cover from the start, and in an
  army sweep it is ours who hold the wall. Eight battlegrounds by what was fought and where, in the look of the land it lies in: real land like the camp's and
  the map's, with steps of rock, water that runs, trees and grass that move in the wind and bend from a blast; a bundle leaves a crater, a gate is blown in, a truck burns. It can run twice as fast, be skipped, or be seen again.
- **Rifles are drawn (the user's decision, 1 Jan 2027).** Plain ones of no army. Still never a wound, blood, a face or insignia: a hit is a puff of dust, and who does not get up is not shown for long.
- **On the world map** the same fight is seen small for a few seconds when a column arrives: ours take cover, fire and charge, or are thrown back; a beaten post falls only then, with our flag over it. A sign over
  it opens the fight to watch. **A march that helps a village never fights:** the loads are set down, the people are glad, and for labour they are seen at work until they leave.
- **Battle plans (29 Dec 2026):** a target is on the road, resting or dug in, as the lookouts see. A march goes as an ambush, a night attack (a minute's wait for the dark)
  or an assault; each beats one posture (+30% attack, 25% less damage), is even with another and is met by the third (−15%, +15%). Numbers in `data/tactics.ts`.
- **Army sweeps (29 Dec 2026):** from command post level 3 the army may come for the camp, at most once a day, seen two hours ahead (more with a higher watchtower). The
  player orders a defence among the camp's own rocks, hiding in the caves (nobody is hurt, some stores are lost) or moving the camp (a price, a new place on the map, three
  quiet days). No order means hiding. Fighters are never lost by not looking. Numbers in `data/sweeps.ts`.
- **The best march (29 Dec 2026):** the march sheet opens filled in by the lookouts (`bestMarch`): the plan the target is weakest to, the strongest heroes at home and enough
  fighters to win with few losses. "Best" fills it again; anything can be changed. A target that is too strong says how many fighters it takes.
- Every battle produces a battle report: forces, losses, hero performance, loot.

### 4.7 Alliances

- Create/join, ranks (leader, officers, members), alliance chat, alliance HQ on the map.
- Help: members tap to shorten each other's timers.
- Rallies: several members join one march against a large NPC target. While a rally gathers, everyone's fighters wait inside their own camp; they take the road together when the gathering ends.
- **The great fort (29 Dec 2026):** one fort a week for the whole alliance. Every battle a member wins wears it down by the target's level (half more with the right plan), and
  each of its three parts pays every member who struck that week.
- **The alliance's village (30 Dec 2026):** the headquarters stands on the map and grows with the alliance's level (three sizes); round it members raise six buildings, each once, to level 5
  at most and never above the alliance's own level. What a building gives reaches every member wherever their camp is: field hospital (healing), training camp (training), command post
  (rallies), shared store (storage), watchtower (cover against sweeps). Every level is donated and worked for by the members; a building being raised keeps working. Data in `data/alliance-buildings.ts`.
- **Real ground (1 Jan 2027, `alliance-footprint.ts`):** the headquarters stands on three by three squares, a building on two by two, a lantern post on one; a free square stays between any two, and
  none stands on a mountain or in water. Nothing else can take those squares. Every alliance's buildings are seen by everyone on the map.
- **Soldiers build (1 Jan 2027, `alliance-work.ts`, `alliance-crew.ts`):** once its supplies are in, members send soldiers from their camps, each group one of their marches. The work starts when
  the first arrive. A level is so many soldiers for 5, 10, 20, 40 or 60 minutes; up to three times as many may come, and it is done sooner by as much. No speed-up works on it: only more
  soldiers. They go home when it is done, or when they are called (what they did stays).
- **Lantern posts (31 Dec 2026):** the one building an alliance has many of (`lantern_1` to `lantern_15`), and how its ground grows: each lights the ground round it, and the next must touch
  that ground. They take no building slot; how many there may be follows the alliance's level and the lesson "far lights". Three levels, each shining a tile further. A chain cut in the
  middle goes out behind the cut. Every other evening the army comes for the last light of a chain, seen seven hours before; victories won within 12 tiles of it turn it back and leave a
  chest for everyone, else the post loses a level or goes dark and has to be lit again. An alliance with fewer than two posts is left alone (`lantern-raid.ts`, `data/lanterns.ts`).
- **The academy and its lessons:** a building of the village. Each member gives five times a day at most; ten lessons of five levels in three rooms (people, ground, war) count for everyone
  (`data/alliance-lessons.ts`). Without an academy a lesson stops at level 1; each level of the academy opens one more. The leader or an officer marks one lesson as first (20% more from
  every giving). Buildings and lessons are added up into `perks`, which the server keeps on each member's base, so the same rules read them as a village's lessons; what the alliance itself
  gains (places for members, lantern posts, building time, places in a rally) is not a perk (`allianceStat`).
- **Ten levels:** 30 members at first, 60 at the top with "open tents"; each level asks more points and gives a slot, a post, a wider light or a larger hall.
- **Sparks and the shop:** giving to a lesson, a building or a post earns the giver sparks; they are the player's own and buy speed-ups, supplies and hero shards in the alliance's shop, with
  daily limits. Money never buys them (`data/alliance-shop.ts`).
- **Moving the headquarters** keeps every building its new place still holds together; only what is left outside is lost.
- **Help:** a minute for every hour of the job (never less than a minute), ten helps, healing included, and one button that helps everyone.
- **What members send each other** (`alliance-aid.ts`): supplies (a parcel in the friend's gifts, within a daily limit for both) and fighters who guard the friend's camp for 8 hours, fight
  beside its own when the army comes, and always come home whole. They take no march's place.
- **Chests:** a rally won, a fortress taken, or a post of level 5 or more beaten alone leaves a small chest for every member, kept a day.
- **Never alone:** an alliance of fewer than five players is kept company by the nearest computer-run camps (4.14), always marked as such: they help at once and march with its rallies.

### 4.8 Missions and story

- **Story missions:** a chapter-based campaign per background, told with short illustrated scenes (text first; voice narration deferred).
- **Ten chapters for Tamoura (29 Dec 2026)**, from the first autumn to the day of freedom, each with a painting. The Album under the story keeps the lived ones with the camp's own numbers;
  after the tenth the last day plays (`FinaleScene`).
- **Daily/weekly missions:** the daily ones change with the day; three weekly goals start each Sunday.
- **Camp stories (29 Dec 2026):** once a day one of the camp's people comes with something small (a lost mule, a wedding, a deserter) and two ways to answer. Twelve stories,
  invented, with no real event or person in them (`data/tales.ts`).
- **How it is told (27 Dec 2026):** a chapter begins when Ammi Kaddour walks out to the player with news, and ends when he calls them back. The Story page keeps every chapter for reading.
- Every story chapter is reviewed against the sensitivity rules (§6).
- **Planned: the camp moves.** Real camps moved often to stay hidden; a story chapter moves the player's camp to a new site (new ground rendered in Blender, a short scene of the column leaving). Needs its own chapter text. See `docs/camp-life-plan.md`.

### 4.10 Camp life

- The camp shows the player's game state with zero extra taps: workers at an upgrading building, fighters drilling while troops train, wounded resting, piles at full producers, columns leaving and coming back, cold chimneys when food runs low.
- The camp grows: tents with the HQ level, more people round the fire with support.
- **The camp's own people (27 Dec 2026):** five invented people live in it, each with a name, a trade and a voice in Darija: Khalti Yamina the cook, Ammi Kaddour
  the old guide, Zohra the nurse, Rabah the messenger and Ammi Salah the carpenter. They come as the camp is built, follow the time of day, and speak up about what
  happens: a building started or done, a column leaving, the wounded, food running low. A column that comes home is cheered; when some did not come back, the camp
  stands in silence. The village (women carrying water, children) comes by day; children have no part in anything military.
- **The day:** a camp day lasts 24 minutes, the same for everyone, mostly in the sun; evening, then a night with lanterns, windows and the fire.
- Tapping any other figure gives one short everyday line. All cosmetic, worked out from `(state, now)`. Plan: `docs/camp-life-plan.md`.

### 4.9 Events and leaderboards

- Timed server-wide events: e.g. a "supply route" event, convoy hunts, a seasonal historical campaign (Lanrei: the siege campaign).
- The Events page (29 Dec 2026) holds the running events and the season's pass; its button on the camp carries a dot when a reward waits.
- Leaderboards: player power, regions liberated, alliance ranking, event score.

### 4.11 First session (first 10 and 30 minutes)

Goal: by minute 10 the player knows the loop they will repeat for months (tap, pay, wait seconds, collect), has built a camp and won a fight. By minute 30 they have used the world map. Every step goes through the real rules; the server owns every number (no free instant level-ups, no client-decided fights).

**Start state (new bases only).** Every building is at level 0, drawn as its own place before the building (`art/camp/README.md`): the HQ is a half-fallen old farmhouse, the academy a blackboard and benches in the open air, and so on. Resources start near zero; no troops. Existing bases are untouched and their opening is marked done, so returning players never see it. The opening can be skipped at any step (the same hand-off follows).

**Who guides (decided 29 Dec 2026).** Ammi Kaddour, the camp's old guide, speaks every step on one card: a title that says what to do, his line under it. No wall of text comes first. While the opening runs the camp has the screen to itself: no tab bar, no round buttons, only the name of the building it is about, which wears a gold arrow and a glow; a tap on it opens its card directly, and other buildings wait. The language is chosen on the launch screen, before the first word.

| Beat | Mechanic |
|---|---|
| Collect three loot piles, as small as the camp's own things and each where it will be used: sacks (food) by the cave's mouth, crates (materiel) beside the armory's place, a strongbox (funds) before the old house | Server grant, once per pile, sized to pay exactly for the builds below |
| The old house becomes the command post | Real HQ build 0→1 (~5 s) |
| Farm, then armory | Real 0→1 builds (~10 s each) through the one build queue; production starts |
| Barracks, and ten recruits | Barracks 0→1 (~15 s), then one order for exactly ten infantry. Recruits still in training pass the step |
| The watchtower, while they train | Watchtower 0→1 (~15 s). When it stands the recruits are ready (`recruitsReady`), so nobody watches a timer |
| The first fight: a colonial patrol at the pass | The server resolves a real battle (`resolveBattle`, fixed seed) against about 6 infantry, sized so the player wins, watched in the battle scene like every other fight. A lost one still pays the same supplies, with a gentler line; the opening ends either way, with no retry |
| Hand-off | The camp cheers, the player gives a name, and Kaddour opens Missions, whose first step is the farm to level 2. Then he calls the player to the first chapter |
| 10–30 minutes | Farm, armory, treasury to level 2; hero hall and first hero; a first march to a level-1 patrol; first victory; alliance invitation. Level 1→2 timers stay at 30–120 s |

Played through without stopping to read, launch to Missions takes about three minutes (measured 29 Dec, movie included).

The well is a modern-era building and is not part of the opening. Infirmary, academy, treasury, hero hall and oil depot stay unbuilt after the opening; the missions lead the player to build them.

Balance: 0→1 builds cost a little and take seconds (instead of free and instant); these numbers live in `packages/rules/src/data/` like all others. Level 0 is a real state in the rules: it produces nothing and only allows building to level 1.

### 4.12 Opening movie and title picture

- **Decided 6 Dec 2026:** a new player sees a ~40 second movie once, right after choosing Play (or signing up), while the account and the camp load under it. It is skippable from the first second (Skip, top corner). A returning player never sees it. **Decided 1 Jan 2027:** every start opens with the studio's film (Fennec): all 15 seconds on a phone's first start, the last 4 on every other, skippable by a tap. The sign-in / guest screen shows its last shot (the camp at dawn) as its picture, so the movie dissolves straight into it.
- **Story: a fictional hidden camp at dawn.** Six shots, one line each: the mountain at night; a fire in the hidden camp; a plan drawn on a map under a lamp; a column of fighters with packs and a mule walking a ridge before dawn; the hut with its flag; the camp at first light, "Now the movement is yours to build." **Nameless fighters, no faces, no real event, place or person** (§6). The player is the organizer of a movement, not a warlord (§1).
- **How it is made:** six paintings in the style of the story's chapters, made with Lamsa Studio on 29 December 2026 (they replace the first renders of the Blender camp model), then moved in Godot like a motion comic: slow camera, flickering light, embers, smoke and dust (`CinematicModel`, `CinematicScene`). The sound bed is synthesised (`tools/cinematic_bed.py`), so nothing to license. **Narration (decided 6 Dec 2026):** each shot's line is spoken in English or Arabic by an old, deep storyteller voice (ElevenLabs, one clip per shot and language in `audio/vo/`), starting with its subtitle while the bed steps back; French stays subtitles only. The voices are library voices, so the plan's commercial licence and the store's AI-content disclosure must be checked before release.
- **Still to do:** the Arabic and French lines want a native read. Settings has a "Watch the opening again" button.

---

---

### 4.13 Gifts and speed-ups

- **Speed-ups are things in the bag** (`data/items.ts`): 1 minute to 8 hours, for everything or for building, training, healing or study only. "Speed up" stands under everything
  that takes time; "Best choice" picks what finishes the job with the least waste, and what a job does not need is not spent. They are earned, so they work on everything, the
  command post too, with no daily limit. The store's own tokens keep theirs (§8), and nothing here is sold.
- **Gifts** (`data/gifts.ts`): one a day on a strip of seven, where a missed day loses nothing; a crate the villages fill every four hours; and parcels: a welcome, the thanks
  of a neighbour who was helped, and a share for everyone who marched on a fortress that fell. Missions, events, the free pass and the great fort pay speed-ups too.
- No random draws: what is inside is written on the outside.

### 4.14 The neighbours

- **Why:** the country must feel lived in while there are few players. So the game runs some camps and four small alliances of the movement itself: Cedar Brothers, Lamp Keepers,
  Dune Riders, Olive Guard. Their sheet says plainly that the game runs them, and they are never counted as players or put on a ranking.
- They grow from level 1 to 10, march on the army's posts in columns of their own colour, and now and then take a region's fortress and hold it (one region an alliance at most).
- **They call for help:** near each player, about every half hour while somebody plays, raiders of a level that player can beat come to a neighbour's gate and it holds for 45
  minutes. Driving them off earns the camp's thanks (a parcel) and standing with its alliance: strangers, known, friends, brothers in arms, family. Friends send their nearest
  camps along when the player starts a rally. If nobody comes the camp loses a little and smokes for three hours; the player loses nothing.
- **They never touch a player**, and no player can attack them (cooperation over predation). As real camps arrive there are fewer of them (40 down to 10).
- Numbers in `data/neighbours.ts`. They act only while someone is looking at the map.

### 4.15 The secret newspaper

- **Why:** a win worth remembering should look like one, and be worth showing to a friend. "The Free Mountain" is the movement's own paper, printed in a cellar somewhere.
- It writes about four things: the first win ever at a level, a garrison, a win against greater numbers, and a camp held against the army. Not about every fight, or nobody would read it.
- The page has the player's name in the headline, the hero who led, the numbers and what was taken. Our losses are always on it. No wound, no weapon, no boast over the dead.
- It can be shared as a picture through the phone's own menu. The game sends nothing by itself.

## 5. Server model (decision: mix)

- **One server per background.** A Tamoura server contains only Tamoura players; same for Lanrei. Players of different backgrounds never fight each other.
- **The main loop is PvE** against the colonial NPC empire, which all players on a server face together.
- While the modern day is hidden no server moves on, so everyone joins the newest one instead of opening another (`stayTogether`).
- **PvP exists only inside a server**, and only in clearly fictional modes:
  - *Training exercises* — opt-in sparring with no permanent losses.
  - *Contested neutral zones* — marked map areas where alliances compete for resource sites. No base burning outside these zones.
- Players compete mainly through leaderboards, liberated territory and event scores.

---

## 6. Historical sensitivity rules

These are hard rules for all content:

- Players **cannot choose the colonial side**.
- Violence against people is treated with respect, as story context, **never as gameplay rewards** or mechanics.
- **No real country, place, date, party, flag or person** in any text or picture (decided 29 Dec 2026). Heroes are invented roles; their texts do not say "inspired by".
- **A native read (Arabic, Darija, French) and a sensitivity read** come before release. The historian gate went with the real setting.
- Colonial NPCs are an institution and an army, not a people. No content mocks or targets present-day nationalities.

---

## 7. Art and audio

- **Style (decided 3 Nov 2026):** a sunlit hidden mountain camp in hand-inked linework with warm painted color: sandstone, packed earth, whitewash and terracotta, dense and lived in. UI is painted dark metal with bronze edges and no baked-in text. Full spec, tokens and the single reference image: docs/design/design-system.md. (Replaces "night and lamp" of 28 Oct.)
- **No faces:** people appear small and without readable faces in art; heroes follow §6.
- **Sources (decided 2 Dec 2026):** the camp, then soldiers, then the world map move to live 3D in Godot (fixed orthographic camera, 30 degrees down, 45 round). Models are Blender-scripted (tools/blender); materials are hand-painted swatches made with gpt-image-2 and packed into one shared atlas (tools/iso); one toon and ink shader. Check the image model's commercial-use terms and Google Play's AI-content disclosure before release. Plan: docs/camp-3d-plan.md.
- **Budget:** under $500 in year one. Use generated art, free asset packs (Kenney.nl) and code-drawn placeholders. Hire artists only if the budget grows; the first hires would be a building/unit artist, then a hero portrait artist.
- Each land has its own camp, not one plan in other colours: Tamoura a mountain camp on terraces over a stream, Lanrei a river camp (flooded rice, a wide bend of water, a bamboo bridge, houses on posts), Cimarela a cove camp (command post on a green hill, cane and an old mill, a street, a beach with boats). Its ground, the places of its buildings, its ways and where its people stand are all its own (`camp_plan_*.py`, `camp_places.gd`).
- **Audio:** free/CC music and SFX packs. The opening movie's bed is synthesised in-repo and its narration (en, ar) is ElevenLabs text to speech, an old deep storyteller voice (§4.12, `audio/vo/README.md`). Music (a gasba-like flute and a bendir) and interface sounds are composed in code; the camp's sounds and its people's Darija lines are ElevenLabs (`apps/godot/audio/README.md`). Story-mission narration stays deferred until there is budget.

---

## 8. Monetization (decision: fair free-to-play)

- **Sell:** battle pass (free + paid tracks), cosmetics (base skins, banners, march skins, hero outfits), speed-ups, and modest value bundles.
- **Power cap:** paid power is limited. Paid speed-ups and resources cannot push a player past the progression gates (HQ level, research) that free players reach through play.
- No paid-only heroes at launch. Draw odds are published, and draws have a pity counter.
- No VIP levels that give large combat bonuses.
- Payments via Google Play Billing through RevenueCat (free tier) at milestone 7.

---

## 9. Language and accessibility

- Arabic (RTL), French and English from milestone 1.
- **Default language follows the device** when it is `ar`, `fr` or `en`; otherwise English. Changeable in settings.
- Numbers and timers are formatted per locale.
- UI must mirror correctly in RTL.

---

## 10. Technical summary

Details and conventions live in `CLAUDE.md`. Summary:

| Layer | Choice |
|---|---|
| Client | Phaser + TypeScript + Vite (versions: see `package.json`) |
| UI text | DOM overlay above the canvas for menus/HUD (proper Arabic shaping and RTL); canvas text only for short map labels |
| Mobile | Capacitor (Android first, iOS later) |
| Shared rules | One TypeScript package used by client and server; pure functions of `(state, now)` |
| Backend (M2+) | Cloudflare: Workers (game actions), D1 (accounts and persistent state), Durable Objects (map regions, alliances, chat via WebSockets; alarms for timers and events), Cron Triggers (daily resets, events) |
| Auth | Guest account per device first; link a Google account to move devices. Self-hosted on Workers + D1: opaque guest tokens plus verified Google ID tokens (`jose`), chosen over Better Auth at M2 (see `docs/server-dev.md`); no paid auth service |
| Tests | Vitest (rules, client logic, server); UI checked by eye in the dev server at phone size |
| i18n | i18next |
| Analytics/crashes | Sentry Godot SDK for crashes (free tier, opt-in), milestone 7; analytics later |
| Payments | RevenueCat (free tier), milestone 7 |

**Server owns all numbers** from milestone 2: the client sends intents (upgrade, train, march), the server validates them with the shared rules and returns the new state.

---

## 11. Milestones

Each milestone is done only when its acceptance criteria pass **on a real Android phone**. Exception: M1 was accepted on emulated phone tests (Playwright, Pixel 7 profile, en/ar/fr); its real-device check happens together with the Capacitor Android shell setup.

### M1 — Single-player prototype
Base screen, resources, buildings, upgrade timers, offline with local save.
- Done when: an isometric base shows the HQ and the three producer buildings; resources accrue over real time, including while the app is closed; upgrades cost resources, show a countdown and complete correctly after an app restart; the UI works in Arabic (RTL), French and English; shared rules have Vitest coverage for production, costs and timers.

### M2 — Accounts and cloud saves
- Done when: a new player gets a guest account automatically and can link a Google account; state is stored server-side; the server computes all resources and timers; signing in with the linked Google account on a second device loads the same base; tampering with local state has no effect.

### M3 — Shared world map
- Done when: two accounts on one server see each other's bases on a scrollable map with coordinates; NPC targets of several levels exist; a march travels, fights a deterministic battle and returns; a battle report is delivered.

### M4 — Alliances
- Done when: players can create/join an alliance, chat in real time, place an alliance HQ, help each other's timers, and launch a rally.

### M5 — Tamoura story and heroes
- Done when: the first story chapters are playable, heroes can be recruited, leveled and assigned to marches, and the chapters have passed historian review.
- **Status (M5):** code-complete, NOT accepted. Playable: 3 placeholder chapters, 6 role-only heroes, the `hero_hall` building, heroes on marches and rallies, shard drops. Still open: historian review (`docs/story-review.md`), Arabic review, a real-phone check. Recruitment draws are built: published odds (70% common, 22% rare, 8% legendary, from `packages/rules/src/data/hero-progression.ts`) and a pity counter (the 10th draw after 9 commons is rare or better), drawn on the server (see `docs/server-dev.md`). Still open for draws: the monetisation review.

### M6 — Lanrei background
- Done when: a new player can choose Lanrei, lands on a Lanrei server with its own buildings, units, heroes and first chapters, with no mixing with Tamoura servers.
- **Status (M6):** code-complete, NOT accepted. A new player picks Tamoura or Lanrei on first launch (permanent); Lanrei plays on `vietnam-1` with its own names for the shared building, troop and rice ids, its own 6 role-only heroes and 3 placeholder chapters. Still open: historian review of the Lanrei chapters (`docs/story-review.md`), Arabic review, the Lanrei-language question (GDD §5/§12: `vi` is not in the ar/fr/en set; decide whether a `vi` locale is in scope before accepting M6), real Lanrei art (placeholder sprites are the Tamoura ones, `docs/art.md`), a real-phone check.

### M7 — Live features and release
- Done when: events, leaderboards, battle pass and store work end to end; analytics and crash reporting are live; the app passes Google Play review.
- **Status (M7):** code-complete, NOT accepted. Built: events (supply route, convoy hunt, two placeholder seasonal campaigns), four leaderboards, a 30-tier battle pass, store with speed-up tokens (daily cap, never the HQ), cosmetics and bundles, all behind fair-F2P rules and tests; billing, analytics and crash reporting behind interfaces with no-op/test implementations. Billing (Play Billing plugin + RevenueCat verification on the Worker) and opt-in Sentry crash reporting are built but need accounts, plugins and a phone check. The Godot store page (offers, wardrobe) is built. Still open: analytics, Play review, a real-phone check, historian review of the seasonal campaign text (Lanrei siege campaign is a placeholder id), design pass on all placeholder numbers, equipped base skin art. See `docs/release.md`.

---

## 12. Open questions

- [ ] **Game name.** Code name `revolt` until decided. Candidates to consider: *Free Lands*, an Arabic title (e.g. based on *Thawra*). Avoid names that echo current political parties or slogans (e.g. "Liberation Front" ≈ FLN, "Long March").
- [ ] **Scale path:** whether Durable Objects are enough at thousands of players, or a dedicated game server (e.g. Nakama) is needed later.
- [ ] **Art hire trigger:** what budget or player count justifies the first artist.
- [ ] **Premium currency name** and themed names for all buildings and units.
- [ ] **Readers:** who does the native read and the sensitivity read of the story.

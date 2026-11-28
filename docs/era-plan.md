# Era plan: from liberation to the modern era

Source: Samir's plan "خطة العصور: من التحرير إلى العصر الحديث" (PDF, 2026-11-28), written down here so the repo holds it.
Status marks: ✅ done and merged, 🟡 in progress, ⬜ not started, ❓ waiting on a decision.

## Core decisions

- A server lives **14 days** in the liberation era (`liberation`), then the whole server moves to the modern era (`modern`).
  The server clock decides, not the player. The scenario is announced **3 days** before (day 11).
- Everything carries over at the same level: buildings, heroes, resources, army, alliances and purchases.
- Later, a new server opens every 14 days, but there is only one server until players grow. New players join the newest
  server; a server that is already modern gives them a small base and a short summary of the liberation story.
- The day-14 reward depends on each server's liberation percentage (for example resources, or a stronger story ending). ❓
- Vietnam waits until after the beta.
- The enemy of the modern era is an imaginary militia, with its story written later. ❓ (name)

## Server lifecycle

1. Day 0: the server opens in the liberation era; its opening date is stored (`servers` table). ✅
2. Days 0–11: the current game (build, train, raid, campaigns, story). ✅
3. Day 11: notice of the new scenario. ✅
4. Day 14: the server is modern, and every rule reads the era from then on. ✅
   *Difference from the PDF:* the PDF has a Cron task flip the server. The code instead derives the era from the opening
   date and `now` (`eraTimeline` in `packages/rules`), which keeps rules pure (CLAUDE.md rule 1) and needs no job.
5. After day 14: the modern era has no end date yet.

## Liberation era: infantry only ✅

- No counter triangle. Infantry carry the loot (carry 20); the weavers' Academy lesson boosts carry for every unit.
- Saved scouts, heavy troops and porters folded into infantry one for one; NPC garrisons are infantry only.
- Heroes lose their troop specialty (all specialise in infantry).
- Texts in `ar`, `fr`, `en` updated.
- Code: `era` field plus the server's opening date; era tables in `packages/rules`. ⬜ The server rejecting building
  types outside the server's era waits until era-only buildings exist (batch A).

## The jump: same ids, modern names ✅

Mechanical ids stay; the client shows modern names over them (`modern.*` locale overrides), so levels carry over.

| Liberation | Modern |
|---|---|
| `hq` | Main building |
| `farm` | Farm |
| `armory` | Supply store |
| `treasury` | Market |
| `barracks` | Infantry / rifle building |
| hero hall | Hero hall |
| `watchtower` | Watchtower / radar |
| `infirmary` | Hospital |
| `academy` | Science building |
| infantry | Modern infantry (one for one) |

Resources: food → wheat, ammo → crates, money → money, popular support → population ❓ (needs confirmation).
Water and oil are new and start with small storage (batch A).

## Modern era content (about 25 buildings in 3 batches)

**Batch A — enough for the beta** ⬜
- Buildings: tank factory, truck depot (internal and external trucks), water wells, oil wells and storage, housing.
- Units: infantry, snipers, tanks, internal trucks, external trucks; militia enemies on the map.
- Counter triangle: snipers > infantry, tanks > snipers (armor), infantry > tanks (anti-armor weapons). ✅ rules
  (2026-11-28): `sniper` and `tank` in `TROOP_IDS`, placeholder stats with equal strength for equal cost so the counter
  decides; `ERA_TROOPS` lets the liberation era train infantry only, and the server refuses the others with
  `era_locked` until the server is modern. Old saves load with 0 of each. Godot lists only the era's types (plus any
  held) and borrows the infantry icon for both. Still to come: their own art and icons, a tank factory to train tanks in,
  NPC/militia garrisons that use them, and tuning.
- Trucks replace porters: combat units carry very little; trucks carry a lot and do not fight.
  - Internal trucks move goods from production buildings to storage, computed from time (no player action).
  - External trucks gather resources on the map; unescorted trucks can be looted, so escorts matter.
  - Trucks burn oil per trip.

**Batch B — later** ⬜ Train station and army assembly yard; no new units (trains speed up long-distance transport).

**Batch C — later** ⬜ Airport, aircraft factory, air defense; planes, helicopters, air defense units.

Deferred but possible: armored vehicles, rocket launchers, missile factories.

## UI for the modern era 🟡

Same structure per era, a different kit (`art/kit_modern/`, gold frames, nine-slice pieces instead of hand drawing). ✅
- Top bar: resources, plus, store, mail, settings.
- Side bar: tasks, achievements, alliance.
- Bottom bar: build, army, heroes, map (+ one more item, unclear in the scan). 🟡 being decided in another session
  (the bag screen and which buttons the bottom bar keeps).
- Flag: a game-only flag that does not resemble a real national flag (the white eagle on red is too close). ⬜

## Art pipeline (Blender)

- One template for every building: orthographic camera at the game's 2:1 view, sun light, transparent film,
  the building centred on its base (2×2 or 3×3 footprint).
- Output 1024 px PNG into `art/raw/modern/`, turned into WebP by `pnpm art:process`.
- 3 looks per building (levels 1, 5, 10). Vehicles and units in 8 directions. Smoke and effects later.
- Rendered headless (`blender -b` or the `bpy` module); Claude writes the bpy scripts; sources stay in Git.
- Style: stylized low poly. No photoreal crowds.
- Review: Samir approves one building as the style board first, then each batch is checked in game on the phone.
- Design of the modern army: Claude proposes it in Blender, Samir approves (decided 2026-11-28).
  First style board (not approved yet): `apps/godot/tools/blender/modern_units.py` renders infantry, sniper, tank,
  both trucks and the tank factory at levels 1/5/10 (`docs/design/concepts/modern-style-board.jpg`), and any unit in
  8 directions (`modern-tank-8-directions.jpg`).
- Paint-over (tried 2026-11-28 on the main building, works): `modern_buildings.py` renders the shape at the game's angle;
  Samir repaints it in Google Flow (Nano Banana) at **1:1** with a prompt that forbids cropping, stretching and new parts;
  `paintover_cut.py` checks the outline (`--overlay`) and cuts the painting out with a `NOSHADOW=1` mask of the same
  render, keeping Blender's shadow. The first one matched the outline almost exactly (`modern-hq-painted*.jpg`).
  A 9:16 output stretches the building and cannot be used.

## Work order

Each PR small, tested, merged after CI; the next one starts after the previous one is checked on a phone.

1. Foundation: rules, server, Godot, texts. ✅
2. Era field and opening date. ✅
3. Liberation tuning (infantry only). ✅
4. Countdown and the jump. ✅
5. Modern UI. 🟡 (kit and icons done; bottom bar and bag in progress)
6. Batch A (beta). ⬜ needs the enemy's name first.
7. Batches B and C. ⬜
8. A new server every 14 days. ⬜

## Open questions

- [ ] Popular support → population?
- [ ] The day-14 reward: which resource, or which story ending?
- [x] Modern army design: Claude designs in Blender, Samir approves.
- [ ] The imaginary enemy's name (before step 6).
- [ ] The text of the last 3 scenario days.

import { expect, test } from "vitest";
import {
  BASE_SPAN, campFootprint, footprintGap, footprintTiles, geographyOf, groundOk, hqFootprint, MAP_SIZE, NPC_LEVELS, npcFootprint, npcSpan, placeSights, placeSites, placeVillages, SIGHT_IDS, sightFootprint,
  siteFootprint, squaresOf, STRONGHOLD_LEVEL, STRONGHOLD_SPAN, tentsFootprint, villageFootprint,
} from "../src/index.ts";

test("one rule from the tile that names a place to its squares", () => {
  const at = { x: 10, y: 20 };
  expect([1, 2, 3, 4, 5].map((span) => squaresOf(at, span))).toEqual([
    { x: 10, y: 20, span: 1 }, { x: 10, y: 20, span: 2 }, { x: 9, y: 19, span: 3 }, { x: 9, y: 19, span: 4 }, { x: 8, y: 18, span: 5 },
  ]);
  expect([campFootprint(at), hqFootprint(at), tentsFootprint(at), villageFootprint(at), siteFootprint(at), sightFootprint(at)].map((f) => f.span)).toEqual([BASE_SPAN, 3, 1, 2, 1, 4]);
});

test("a target's squares grow with the ladder, and the fortress is the largest thing on the map", () => {
  expect(NPC_LEVELS.map((d) => npcSpan(d.level))).toEqual([1, 1, 1, 1, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 3, STRONGHOLD_SPAN]);
  expect(npcFootprint({ x: 9, y: 9, level: STRONGHOLD_LEVEL })).toEqual({ x: 7, y: 7, span: 5 });
  expect(npcSpan(99), "a level nobody knows").toBe(1);
});

// A test for each map: making one takes half a second, and three in one test ran out of time on a busy machine.
test.each([1, 7, 1234567])("villages, sites and sights share no square and stand on dry, open ground (map %i)", (seed) => {
  const g = geographyOf(seed, MAP_SIZE);
  const sites = placeSites(seed, g);
  const villages = placeVillages(seed, g, sites);
  const fixed = [...sites.map(siteFootprint), ...villages.map(villageFootprint)];
  const sights = placeSights(seed, g, fixed);
  expect(sights.map((s) => s.id)).toEqual([...SIGHT_IDS]);
  expect(placeSights(seed, g, fixed), "always the same").toEqual(sights);
  for (const v of villages) expect(groundOk(seed, villageFootprint(v)), v.id).toBe(true);
  const all = [...fixed, ...sights.map(sightFootprint)];
  // One check for all the pairs: there are hundreds of thousands.
  const close: unknown[] = [];
  for (let i = 0; i < all.length; i++) for (let j = i + 1; j < all.length; j++) if (footprintGap(all[i]!, all[j]!) < 1) close.push([all[i], all[j]]);
  expect(close).toEqual([]);
  for (const s of sights) for (const t of footprintTiles(sightFootprint(s))) expect(g.flags[t.y * MAP_SIZE + t.x]! & (1 | 2 | 4 | 64), s.id).toBe(0);
});

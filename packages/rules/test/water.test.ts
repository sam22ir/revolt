import { test } from "vitest";
import {
  dryGround,
  GEO_OASIS,
  GEO_WADI,
  geographyOf,
  isDry,
  MAP_SIZE,
  placeSites,
  placeVillages,
  regionAt,
  regionsOf,
  STRONGHOLD_SPAN,
  strongholdTile,
  terrainAt,
} from "../src/index.ts";
import { ex } from "./helpers.ts";

test("nothing stands in the water: sites, villages and the regions' fortresses keep off rivers and pools", { timeout: 60_000 }, () => {
  for (const seed of [1954, 12345, 135_664_451]) {
    const e = ex(`seed ${seed}`);
    const g = geographyOf(seed, MAP_SIZE);
    const wet = (x: number, y: number): boolean => ((g.flags[y * MAP_SIZE + x] ?? 0) & (GEO_WADI | GEO_OASIS)) !== 0;
    const sites = placeSites(seed, g);
    const villages = placeVillages(seed, g, sites);
    for (const p of [...sites, ...villages]) for (const dx of [-1, 0, 1]) for (const dy of [-1, 0, 1]) e(wet(p.x + dx, p.y + dy), `${p.id} at ${p.x},${p.y}`).toBe(false);
    e(new Set(sites.map((s) => s.id)).size, "ids are unique").toBe(sites.length);
    let whole = 0;
    const regions = regionsOf(seed);
    for (const { id } of regions) {
      const at = strongholdTile(seed, id, [...sites, ...villages], 5)!;
      e(regionAt(seed, at.x, at.y), `region ${id}`).toBe(id);
      const half = (STRONGHOLD_SPAN - 1) / 2;
      let flat = true;
      for (let y = at.y - half; y <= at.y + half; y++) for (let x = at.x - half; x <= at.x + half; x++) flat = flat && terrainAt(seed, x, y) !== "mountain";
      if (flat && dryGround(seed, at.x - half, at.y - half, STRONGHOLD_SPAN, 1)) whole++;
    }
    e(whole, "nearly every fortress has its whole ground").toBeGreaterThanOrEqual(regions.length - 2);
  }
});

test("dry ground: a river one tile away is too near at reach 1, and the map's edge is no river", () => {
  const g = geographyOf(7, 64);
  const t = g.wadis[0]![20]!;
  const e = ex("one river");
  e(isDry(g, t.x, t.y, 1, 0), "on it").toBe(false);
  e(isDry(g, t.x - 1, t.y - 1, 1, 1), "beside it").toBe(false);
  e(isDry({ ...g, flags: new Uint8Array(64 * 64) }, 0, 0, 5, 3), "no water at the corner").toBe(true);
});

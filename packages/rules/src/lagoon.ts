import { LAGOON_MARGIN, LAGOON_MAX, LAGOON_MIN, LAGOON_MOUTH, MAP_SIZE } from "./data/map.ts";
import { landAt } from "./lands.ts";
import { regionsOf } from "./regions.ts";
import { hash32 } from "./rng.ts";
import { valueNoise } from "./terrain.ts";
import { zonesOf } from "./zones.ts";

/**
 * Cimarela's lagoon: warm water that comes in from the open sea through a mouth in the coast (the map's edge at y 0) and widens inland between
 * the fortresses and clear of the contested zones. A pure function of the map seed. Nothing stands on it and roads go round it. 
 */
export const lagoonOf = (seed: number, size: number): readonly number[] => {
  // Which land a region belongs to is only said for the map's own size.
  if (size !== MAP_SIZE) return [];
  const zones = zonesOf(seed, size);
  const zoneNear = (x: number, y: number): number => Math.min(...zones.map((z) => Math.hypot((z.x - x) / 1.25, z.y - y) - z.radius));
  const sites = regionsOf(seed, size).map((r) => r.site);
  let best: { x: number; y: number; r: number } | null = null;
  for (let y = 9; y <= 30; y++)
    for (let x = 24; x < size - 24; x++) {
      if (landAt(seed, x, y, size) !== "island") continue;
      const room = Math.min(zoneNear(x, y) + 2, ...sites.map((s) => Math.hypot((s.x - x) / 1.25, s.y - y))) - LAGOON_MARGIN;
      const r = Math.min(LAGOON_MAX, room, y - 2);
      // The widest place wins; among equals the one a hash picks, so it is not always the first.
      if (r >= LAGOON_MIN && (best === null || r > best.r + 0.01 || (Math.abs(r - best.r) <= 0.01 && hash32(seed, 70, x, y) > hash32(seed, 70, best.x, best.y)))) best = { x, y, r };
    }
  if (best === null) return [];
  const { x: cx, y: cy, r } = best;
  const bend = (hash32(seed, 71) / 0xffffffff - 0.5) * 8;
  const tiles: number[] = [];
  for (let y = 0; y <= cy + r + 3; y++)
    for (let x = Math.floor(cx - r * 1.6 - 2); x <= cx + r * 1.6 + 2; x++) {
      if (x < 2 || x >= size - 2) continue;
      const shake = (valueNoise(seed + 72, x, y, 6) - 0.5) * 0.7;
      const body = Math.hypot((x + 0.5 - cx) / (r * 1.25), (y + 0.5 - cy) / r) + shake < 1;
      const t = y / cy;
      const mouth = y < cy && Math.abs(x + 0.5 - cx - bend * Math.sin(t * Math.PI)) < LAGOON_MOUTH * (1 + 0.5 * (1 - t)) + shake * 3;
      if ((body || mouth) && zones.every((z) => Math.hypot(z.x - x, z.y - y) > z.radius + 3) && landAt(seed, x, y, size) === "island") tiles.push(y * size + x);
    }
  return tiles;
};

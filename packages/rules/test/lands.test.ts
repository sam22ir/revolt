import { describe, expect, test } from "vitest";
import {
  ABROAD_PRODUCTION, advance, BACKGROUND_IDS, baseSiteOk, checkLandMove, createBaseState, GEO_ROAD, geographyOf, isAbroad, isBaseState, LAND_MOVE_REST_MS, landAt, landMoveCost, landOfRegion,
  lessonBonus, MAP_SIZE, NO_WORLD, placeSites, placeVillages, productionFor, REGION_CELL, regionAt, regionNeighbors, type BaseState,
} from "../src/index.ts";

const T0 = Date.UTC(2026, 5, 1);
const HOUR = 3_600_000;
const rich = (over: Partial<BaseState> = {}): BaseState => {
  const s = createBaseState(T0);
  return { ...s, levels: { ...s.levels, hq: 3, farm: 3 }, resources: { ...s.resources, food: 600, funds: 600 }, ...over };
};

describe("one map, three lands", () => {
  test("every region belongs to one land, twelve to each, and each land is in one piece", () => {
    const ids = Array.from({ length: (MAP_SIZE / REGION_CELL) ** 2 }, (_, id) => id);
    for (const land of BACKGROUND_IDS) expect(ids.filter((id) => landOfRegion(id) === land), land).toHaveLength(12);
    for (const seed of [1, 77, 4_000_000_000]) {
      const next = regionNeighbors(seed);
      for (const land of BACKGROUND_IDS) {
        const own = ids.filter((id) => landOfRegion(id) === land);
        const seen = new Set([own[0]!]);
        for (const id of seen) for (const n of next.get(id) ?? []) if (landOfRegion(n) === land) seen.add(n);
        expect(seen.size, `${land} of ${seed}`).toBe(12);
      }
    }
  }, 20_000);

  test("a tile lies in the land of its region, and every land has room for camps", () => {
    const seed = 77;
    const room = new Map<string, number>();
    for (let y = 1; y < MAP_SIZE; y += 5)
      for (let x = 1; x < MAP_SIZE; x += 5) {
        expect(landAt(seed, x, y)).toBe(landOfRegion(regionAt(seed, x, y)));
        if (baseSiteOk(seed, x, y)) room.set(landAt(seed, x, y), (room.get(landAt(seed, x, y)) ?? 0) + 1);
      }
    for (const land of BACKGROUND_IDS) expect(room.get(land) ?? 0, land).toBeGreaterThan(60);
  });

  test("the lagoon is the palm coast's: open to the sea, dry-shod roads, nothing standing on it", () => {
    for (const seed of [1, 77, 4_000_000_000]) {
      const g = geographyOf(seed, MAP_SIZE);
      expect(g.lagoon.length, `${seed}`).toBeGreaterThan(300);
      expect(g.lagoon.some((t) => t.y === 0)).toBe(true);
      for (const t of g.lagoon) {
        expect(landAt(seed, t.x, t.y)).toBe("island");
        expect(g.flags[t.y * g.size + t.x]! & GEO_ROAD).toBe(0);
        expect(baseSiteOk(seed, t.x, t.y)).toBe(false);
      }
      const wet = new Set(g.lagoon.map((t) => `${t.x},${t.y}`));
      for (const p of [...placeSites(seed, g), ...placeVillages(seed, g, placeSites(seed, g))]) expect(wet.has(`${p.x},${p.y}`), p.id).toBe(false);
    }
    expect(geographyOf(77, 64).lagoon, "a small map has none").toEqual([]);
  }, 30_000);
});

describe("living abroad", () => {
  test("costs output, speed and healing, and nothing in battle", () => {
    const home = rich();
    const away = rich({ abroad: true });
    expect(isBaseState(away)).toBe(true);
    expect(productionFor(away, 1).food).toBeCloseTo(productionFor(home, 1).food * (1 - ABROAD_PRODUCTION));
    expect([lessonBonus(away, "march_speed"), lessonBonus(away, "heal_time"), lessonBonus(away, "carry")]).toEqual([-0.15, -0.15, 0]);
    expect(lessonBonus({ ...away, perks: { march_speed: 0.15 } }, "march_speed")).toBeCloseTo(0);
    const grown = (s: BaseState) => advance(s, T0 + HOUR, NO_WORLD).resources.food - s.resources.food;
    expect(grown(away)).toBeCloseTo(grown(home) * 0.8);
  });

  test("only in another land, and only once the alliance's ground no longer shelters", () => {
    const p = { home: "algeria", land: "vietnam", shelterUntil: T0 } as const;
    expect([isAbroad(p, T0 - 1), isAbroad(p, T0), isAbroad({ ...p, land: "algeria" }, T0)]).toEqual([false, true, false]);
  });

  test("a camp leaves with everyone home, supplies paid, and rests between moves", () => {
    expect(landMoveCost(3)).toMatchObject({ food: 450, funds: 450, materiel: 0 });
    expect(checkLandMove(rich(), null, T0)).toBeNull();
    expect(checkLandMove(rich(), T0 - 1, T0)).toBe("moved_lately");
    expect(checkLandMove(rich(), T0 - LAND_MOVE_REST_MS, T0)).toBeNull();
    expect(checkLandMove(rich({ marches: [{}] as never }), null, T0)).toBe("marches_out");
    expect(checkLandMove({ ...rich(), resources: { ...rich().resources, food: 10 } }, null, T0)).toBe("insufficient");
  });
});

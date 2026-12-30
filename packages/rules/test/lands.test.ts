import { describe, expect, test } from "vitest";
import {
  ABROAD_PRODUCTION, advance, baseSiteOk, checkLandMove, createBaseState, isAbroad, isBaseState, LAND_MOVE_REST_MS, landingTile, landMoveCost, landServer, lessonBonus, NO_WORLD, productionFor,
  sameWorld, serverToJoin, worldServers, type BaseState,
} from "../src/index.ts";

const T0 = Date.UTC(2026, 5, 1);
const HOUR = 3_600_000;
const rich = (over: Partial<BaseState> = {}): BaseState => {
  const s = createBaseState(T0);
  return { ...s, levels: { ...s.levels, hq: 3, farm: 3 }, resources: { ...s.resources, food: 600, funds: 600 }, ...over };
};

describe("one world, several lands", () => {
  test("the same number is the same world; a preview is a world of its own", () => {
    expect(landServer("algeria-3", "vietnam")).toBe("vietnam-3");
    expect(sameWorld("algeria-3", "vietnam-3")).toBe(true);
    expect(sameWorld("algeria-3", "vietnam-2")).toBe(false);
    expect(worldServers("vietnam-2")).toContain("algeria-2");
    expect(worldServers("preview-algeria-1")).toEqual(["preview-algeria-1"]);
    expect(sameWorld("preview-algeria-1", "algeria-1")).toBe(false);
  });

  test("a new player joins the newest world of any land, so friends meet", () => {
    expect(serverToJoin("vietnam", [{ id: "algeria-2", openedAt: T0 }, { id: "vietnam-1", openedAt: T0 }], T0, true)).toBe("vietnam-2");
  });

  test("boats land on free ground near the top corner", () => {
    for (const seed of [1, 77, 4_000_000_000]) {
      const at = landingTile(seed);
      expect(baseSiteOk(seed, at.x, at.y)).toBe(true);
      expect(at.x + at.y).toBeLessThan(60);
      expect(landingTile(seed)).toEqual(at);
    }
  });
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
    const p = { home: "algeria", server: "vietnam-1", shelterUntil: T0 } as const;
    expect([isAbroad(p, T0 - 1), isAbroad(p, T0), isAbroad({ ...p, server: "algeria-1" }, T0)]).toEqual([false, true, false]);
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

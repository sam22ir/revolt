import { describe, expect, test } from "vitest";
import {
  battleOdds,
  bestMarch,
  carryCapacity,
  checkTraining,
  FIGHTER_IDS,
  heroBattleModifier,
  kindModifier,
  kindsAgainst,
  marchSpeed,
  migrateTroops,
  NO_BATTLE_MODIFIER,
  POSTURES,
  resolveBattle,
  TROOPS,
  ZERO_RESOURCES,
  ZERO_TROOPS,
  type Posture,
  type TroopId,
  type Troops,
} from "../src/index.ts";
import { base, rich } from "./helpers.ts";

const of = (id: TroopId, n: number): Troops => ({ ...ZERO_TROOPS, [id]: n });
const unit = (id: TroopId): number => TROOPS[id].cost.food + TROOPS[id].cost.materiel + TROOPS[id].cost.funds;

describe("three kinds of fighters", () => {
  test("each kind is the best buy against one way of standing", () => {
    // The same spending against the first garrison's 125.
    const budget = 118 * unit("infantry");
    const best = (p: Posture) =>
      [...FIGHTER_IDS].map((id) => ({ id, won: battleOdds(of(id, Math.floor(budget / unit(id))), 5, kindModifier(p))! })).sort((a, b) => b.won.winRate - a.won.winRate || a.won.avgLost + a.won.avgWounded - b.won.avgLost - b.won.avgWounded)[0]!.id;
    expect(POSTURES.map(best)).toEqual(["scout", "infantry", "saboteur"]);
    expect(POSTURES.map((p) => kindsAgainst(p)[0])).toEqual(["scout", "infantry", "saboteur"]);
  });

  test("mountain fighters alone fight exactly as before the others came", () => {
    const plain = resolveBattle(of("infantry", 100), of("infantry", 60), ZERO_RESOURCES, 7);
    expect(plain).toEqual(resolveBattle(of("infantry", 100), of("infantry", 60), ZERO_RESOURCES, 7, kindModifier("moving")));
  });

  test("scouts are the fast ones, and a mixed column goes at its slowest pace", () => {
    expect(marchSpeed(of("scout", 1))).toBeGreaterThan(marchSpeed(of("infantry", 1)));
    expect(marchSpeed({ ...of("scout", 5), saboteur: 1 })).toBe(TROOPS.saboteur.speed);
    expect(carryCapacity(of("scout", 10))).toBeLessThan(carryCapacity(of("infantry", 10)));
  });

  test("the barracks teaches them as it grows", () => {
    const at = (barracks: number) => base({ ...rich(), levels: { ...base().levels, barracks } });
    expect(checkTraining(at(TROOPS.scout.tier - 1), "scout", 1)).toBe("barracks_level");
    expect(checkTraining(at(TROOPS.scout.tier), "scout", 1)).toBeNull();
    expect(checkTraining(at(TROOPS.saboteur.tier), "saboteur", 1)).toBeNull();
  });

  test("a hero strengthens all three", () => {
    const m = heroBattleModifier({ lead: "trail_scout", deputies: [], levels: { trail_scout: 5 } });
    expect(m.attack.scout).toBe(m.attack.infantry);
    expect(m.attack.saboteur).toBe(m.attack.infantry);
    expect(NO_BATTLE_MODIFIER.attack.scout).toBe(1);
  });

  test("the lookouts send the right people first, and fill up with the others", () => {
    const s = base({ ...rich(), troops: { ...ZERO_TROOPS, infantry: 300, scout: 30, saboteur: 50 } });
    const onTheMove = bestMarch(s, "algeria", 5, "moving")!;
    expect(onTheMove.troops.scout).toBe(30);
    expect(onTheMove.troops.infantry).toBeGreaterThan(0);
    expect(onTheMove.troops.saboteur).toBe(0);
    expect(bestMarch(s, "algeria", 2, "dug_in")!.troops).toMatchObject({ infantry: 0, scout: 0 });
    const alone = base({ ...rich(), troops: of("infantry", 300) });
    expect(bestMarch(alone, "algeria", 5, "moving")!.needed).toBeGreaterThan(onTheMove.needed);
  });

  test("counts saved before they existed read as none", () => {
    expect(migrateTroops({ infantry: 4, sniper: 0, tank: 0, truck: 0 })).toEqual(of("infantry", 4));
    expect(migrateTroops({ infantry: 4, scouts: 3 }), "the first draft's scouts became mountain fighters").toEqual(of("infantry", 7));
  });
});

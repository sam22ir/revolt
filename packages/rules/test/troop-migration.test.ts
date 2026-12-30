import { expect, test } from "vitest";
import { ZERO_TROOPS } from "../src/index.ts";
import { isBaseState, migrateBaseState, migrateTroops, type BaseState } from "../src/index.ts";
import { base, HOUR, T0 } from "./helpers.ts";

const LOOT = { food: 300, materiel: 0, funds: 0, support: 0 };

test("migrateTroops: legacy scouts, heavy and porters fold into infantry one for one", () => {
  expect(migrateTroops({ infantry: 3, scouts: 2, heavy: 1, porters: 4 })).toEqual({ ...ZERO_TROOPS, infantry: 10 });
  expect(migrateTroops({ infantry: 0, scouts: 0, heavy: 0, porters: 0 })).toEqual({ ...ZERO_TROOPS });
  expect(migrateTroops({ infantry: 5, porters: 0 })).toEqual({ ...ZERO_TROOPS, infantry: 5 });
});

test("migrateTroops: already migrated data comes back unchanged", () => {
  const v = { ...ZERO_TROOPS, infantry: 7 };
  expect(migrateTroops(v)).toBe(v);
});

test("migrateTroops: anything that is not a plain record comes back unchanged", () => {
  for (const bad of [null, undefined, 5, "troops", [1, 2], true]) expect(migrateTroops(bad)).toBe(bad);
});

test("migrateBaseState: legacy troop keys are folded everywhere they appear", () => {
  const legacy = {
    ...base(),
    troops: { infantry: 10, scouts: 5, heavy: 0, porters: 2 },
    wounded: { infantry: 1, scouts: 2, heavy: 0, porters: 0 },
    training: { troop: "scouts", count: 3, startedAt: T0, endsAt: T0 + HOUR },
    healing: { troops: { infantry: 0, porters: 4 }, startedAt: T0, endsAt: T0 + HOUR },
    marches: [
      {
        id: "m1",
        target: { npcId: "n1", level: 1, x: 1, y: 1 },
        from: { x: 0, y: 0 },
        troops: { infantry: 6, scouts: 2 },
        departAt: T0,
        arriveAt: T0 + HOUR,
        returnAt: T0 + 2 * HOUR,
        outcome: {
          result: "victory",
          survivors: { infantry: 5, scouts: 1 },
          wounded: { infantry: 0, heavy: 1 },
          lost: { infantry: 0, porters: 0 },
          loot: LOOT,
        },
      },
    ],
  };
  const v = migrateBaseState(legacy);
  expect(isBaseState(v)).toBe(true);
  const m = v as BaseState;
  expect(m.troops).toEqual({ ...ZERO_TROOPS, infantry: 17 });
  expect(m.wounded).toEqual({ ...ZERO_TROOPS, infantry: 3 });
  expect(m.training).toEqual({ troop: "infantry", count: 3, startedAt: T0, endsAt: T0 + HOUR });
  expect(m.healing?.troops).toEqual({ ...ZERO_TROOPS, infantry: 4 });
  expect(m.marches[0]?.troops).toEqual({ ...ZERO_TROOPS, infantry: 8 });
  expect(m.marches[0]?.outcome).toMatchObject({
    survivors: { ...ZERO_TROOPS, infantry: 6 },
    wounded: { ...ZERO_TROOPS, infantry: 1 },
    lost: { ...ZERO_TROOPS, infantry: 0 },
  });
});

test("migrateBaseState: a legacy training job of scouts or porters becomes infantry", () => {
  for (const troop of ["scouts", "porters", "heavy"]) {
    const v = migrateBaseState({ ...base(), training: { troop, count: 2, startedAt: T0, endsAt: T0 + HOUR } }) as BaseState;
    expect(v.training).toMatchObject({ troop: "infantry", count: 2 });
  }
});

test("migrateBaseState: already-migrated data is unchanged", () => {
  const s = base({ troops: { ...ZERO_TROOPS, infantry: 5 }, training: { troop: "infantry", count: 1, startedAt: T0, endsAt: T0 + HOUR } });
  expect(migrateBaseState(s)).toEqual(s);
});

test("migrateBaseState: a save from before the newest kind of fighters loads, wherever fighters are", () => {
  const old = (infantry: number) => ({ infantry, sniper: 0, tank: 0, truck: 0 });
  const march = { id: "m", target: { npcId: "n", level: 1, x: 1, y: 1 }, from: { x: 0, y: 0 }, troops: old(5), departAt: T0, arriveAt: T0, returnAt: T0, outcome: { result: "victory", survivors: old(4), wounded: old(1), lost: old(0), loot: LOOT } };
  const saved = {
    ...base(), troops: old(9), wounded: old(1), healing: { troops: old(2), startedAt: T0, endsAt: T0 + HOUR }, marches: [march],
    guards: [{ id: "g", handle: "a", troops: old(3), from: T0, until: T0 + HOUR }],
    expedition: { land: "island", at: { x: 1, y: 1 }, troops: old(7), sentAt: T0, arriveAt: T0 },
  };
  expect(isBaseState(saved)).toBe(false);
  const now = migrateBaseState(JSON.parse(JSON.stringify(saved))) as BaseState;
  expect(isBaseState(now)).toBe(true);
  expect([now.guards![0]!.troops.infantry, now.expedition!.troops.scout, now.marches[0]!.outcome!.survivors.saboteur]).toEqual([3, 0, 0]);
});

import { expect, test } from "vitest";
import { isBaseState, migrateBaseState, migrateTroops, type BaseState } from "../src/index.ts";
import { base, HOUR, T0 } from "./helpers.ts";

const LOOT = { food: 300, materiel: 0, funds: 0, support: 0 };

test("migrateTroops: legacy scouts, heavy and porters fold into infantry one for one", () => {
  expect(migrateTroops({ infantry: 3, scouts: 2, heavy: 1, porters: 4 })).toEqual({ infantry: 10, sniper: 0, tank: 0 });
  expect(migrateTroops({ infantry: 0, scouts: 0, heavy: 0, porters: 0 })).toEqual({ infantry: 0, sniper: 0, tank: 0 });
  expect(migrateTroops({ infantry: 5, porters: 0 })).toEqual({ infantry: 5, sniper: 0, tank: 0 });
});

test("migrateTroops: already migrated data comes back unchanged", () => {
  const v = { infantry: 7, sniper: 0, tank: 0 };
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
  expect(m.troops).toEqual({ infantry: 17, sniper: 0, tank: 0 });
  expect(m.wounded).toEqual({ infantry: 3, sniper: 0, tank: 0 });
  expect(m.training).toEqual({ troop: "infantry", count: 3, startedAt: T0, endsAt: T0 + HOUR });
  expect(m.healing?.troops).toEqual({ infantry: 4, sniper: 0, tank: 0 });
  expect(m.marches[0]?.troops).toEqual({ infantry: 8, sniper: 0, tank: 0 });
  expect(m.marches[0]?.outcome).toMatchObject({
    survivors: { infantry: 6, sniper: 0, tank: 0 },
    wounded: { infantry: 1, sniper: 0, tank: 0 },
    lost: { infantry: 0, sniper: 0, tank: 0 },
  });
});

test("migrateBaseState: a legacy training job of scouts or porters becomes infantry", () => {
  for (const troop of ["scouts", "porters", "heavy"]) {
    const v = migrateBaseState({ ...base(), training: { troop, count: 2, startedAt: T0, endsAt: T0 + HOUR } }) as BaseState;
    expect(v.training).toMatchObject({ troop: "infantry", count: 2 });
  }
});

test("migrateBaseState: already-migrated data is unchanged", () => {
  const s = base({ troops: { infantry: 5, sniper: 0, tank: 0 }, training: { troop: "infantry", count: 1, startedAt: T0, endsAt: T0 + HOUR } });
  expect(migrateBaseState(s)).toEqual(s);
});

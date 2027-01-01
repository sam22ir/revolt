import { expect, test } from "vitest";
import {
  allianceTerritoryOf,
  capturedZoneOf,
  checkTransport,
  checkZoneAttack,
  claimedTiles,
  moveHq,
  tileKey,
  ZERO_TROOPS,
  type AllianceBuildings,
  type CapturedZone,
} from "../src/index.ts";
import { base } from "./helpers.ts";

/** An alliance whose HQ sits at (20, 20): at level 1 its disc reaches 5 tiles, so it covers x 15..25. */
const state = (zones: readonly CapturedZone[]): AllianceBuildings => ({ hq: { x: 20, y: 20 }, donationPoints: 0, builds: [], zones });

/** Zones 1 and 2 chain out from the HQ (1 reaches it, 2 reaches 1); zone 3 is out on its own. */
const chain = [capturedZoneOf(1, 26, 20), capturedZoneOf(2, 30, 20), capturedZoneOf(3, 50, 50)];

test("a zone is attackable only where its stronghold touches the alliance's territory", () => {
  const s = state([]);
  expect(checkZoneAttack(s, 29, 20), "two tiles between the HQ disc and the fortress's nearest square").toEqual({ ok: false, reason: "not_connected" });
  expect(checkZoneAttack(s, 28, 20), "its nearest square touches the disc edge").toEqual({ ok: true });
  expect(checkZoneAttack(s, 40, 20, new Set([tileKey(40, 20)])), "held by another alliance").toEqual({ ok: false, reason: "tile_taken" });
  expect(checkZoneAttack(s, -1, 20), "off the map").toEqual({ ok: false, reason: "off_map" });
});

test("captured zones join the territory and chain through each other", () => {
  const t = allianceTerritoryOf(state(chain));
  expect(t.zonesHeld, "the chain is held").toEqual([1, 2]);
  expect(t.zonesCut, "the far zone is cut off").toEqual([3]);
  expect(t.tiles.has(tileKey(33, 20)), "zone 2's far edge is territory").toBe(true);
  expect(checkZoneAttack(state(chain), 36, 20), "next to the chain's end").toEqual({ ok: true });
  expect(checkZoneAttack(state(chain), 40, 20), "beyond the chain").toEqual({ ok: false, reason: "not_connected" });
  expect(claimedTiles([state(chain)]).has(tileKey(33, 20)), "other alliances see the zone's tiles as claimed").toBe(true);
});

test("an HQ move keeps the zones that still connect to the new HQ and returns the rest", () => {
  const kept = moveHq({ x: 20, y: 20, radius: 5 }, ["field_hospital"], chain, new Set());
  expect(kept, "same HQ spot").toMatchObject({ ok: true, buildingsLost: ["field_hospital"], zonesKept: [1, 2], zonesReturned: [3] });
  const away = moveHq({ x: 5, y: 5, radius: 5 }, [], chain, new Set());
  expect(away, "far HQ spot").toMatchObject({ ok: true, zonesKept: [], zonesReturned: [1, 2, 3] });
});

test("a truck or any other unit sent to work needs its troops at home and the fuel it burns", () => {
  const trucks = { ...ZERO_TROOPS, truck: 4 };
  const fuel = (f: number) => base({ troops: { ...ZERO_TROOPS, truck: 10, infantry: 5 }, resources: { food: 0, materiel: 0, funds: 0, support: 0, water: 0, fuel: f } });
  expect(checkTransport(fuel(3), trucks), "short of fuel").toBe("not_enough_fuel");
  expect(checkTransport(fuel(4), trucks), "exact fuel is enough").toBeNull();
  expect(checkTransport(fuel(4), { ...ZERO_TROOPS, truck: 11 }), "more trucks than at home").toBe("not_enough_troops");
  expect(checkTransport(fuel(4), ZERO_TROOPS), "nothing sent").toBe("no_troops");
  expect(checkTransport(fuel(0), { ...ZERO_TROOPS, infantry: 5 }), "troops on foot need no fuel").toBeNull();
});

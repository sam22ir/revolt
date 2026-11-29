import { createBaseState, ZERO_TROOPS } from "@revolt/rules";
import { expect } from "vitest";
import { carryCapacity, ownBase, previewMarch, tileInfo } from "../src/tile-info.ts";
import { SNAPSHOT } from "./fixtures.ts";
import { test } from "vitest";
import { rows, type Row } from "./rows.ts";
const RA: Row[] = [];

const troops = (infantry: number) => ({ ...ZERO_TROOPS, infantry });

RA.push(["tells own camp, other camp, NPC and empty land apart", () => {
  expect(tileInfo(SNAPSHOT, 10, 12).kind).toBe("own");
  expect(tileInfo(SNAPSHOT, 30, 8).kind).toBe("camp");
  const npc = tileInfo(SNAPSHOT, 14, 16);
  expect(npc.kind === "npc" && npc.def?.defenders.infantry).toBe(6);
  const empty = tileInfo(SNAPSHOT, 1, 1);
  expect(empty.kind).toBe("empty");
  expect(["plain", "hills", "forest", "mountain"]).toContain(empty.terrain);
}]);

RA.push(["finds the player's own base", () => {
  expect(ownBase(SNAPSHOT)).toMatchObject({ x: 10, y: 12 });
  expect(ownBase(null)).toBeNull();
}]);

const state = createBaseState(0);

RA.push(["no troops chosen: no travel time and a reason", () => {
  expect(previewMarch(state, { x: 0, y: 0 }, { x: 3, y: 4 }, troops(0))).toEqual({ travelMs: null, carry: 0, reason: "no_troops" });
}]);

RA.push(["a valid march has travel time and carry capacity", () => {
  const p = previewMarch(state, { x: 0, y: 0 }, { x: 3, y: 4 }, troops(5));
  expect(p.reason).toBeNull();
  // 5 tiles at 2 tiles/min would be 150 s, capped at 30 s.
  expect(p.travelMs).toBe(30_000);
  expect(p.carry).toBe(100);
}]);

RA.push(["more troops than at home is refused", () => {
  expect(previewMarch(state, { x: 0, y: 0 }, { x: 3, y: 4 }, troops(11)).reason).toBe("not_enough_troops");
}]);

RA.push(["every infantry unit carries 20", () => {
  expect(carryCapacity(troops(2))).toBe(40);
}]);


test("tile info and march preview", () => rows(RA));

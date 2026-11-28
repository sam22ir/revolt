/**
 * Golden data for the Godot alliance members tab: which of the four member actions (`memberActions` in
 * `ui/alliance-members.ts`) each viewer rank is offered on each member, for every viewer rank, member rank and the viewer's own
 * row. Written by `pnpm godot:export` (GODOT_EXPORT=1); otherwise the committed file is compared, so a stale file fails the tests.
 */
import { readFileSync, writeFileSync } from "node:fs";
import { describe, expect, test } from "vitest";
import { ALLIANCE_RANKS, checkBuildingSpot, discTiles, MAP_SIZE, type TileKey } from "@revolt/rules";
import { compactJson } from "../../rules/src/export/compact-json.ts";
import { memberActions } from "../src/alliance-actions.ts";

const godot = (rel: string): URL => new URL(`../../../apps/godot/${rel}`, import.meta.url);

/** A territory of radius 2 around (10, 10), and the spot checks run against it (the map tile rules, `checkBuildingSpot`). */
const TERRITORY_CENTRE = { x: 10, y: 10, radius: 2 };
const SPOT_CASES: readonly { readonly x: number; readonly y: number; readonly blocked?: readonly (readonly [number, number])[] }[] = [
  { x: 10, y: 10 },
  { x: 13, y: 10 },
  { x: 9, y: 7 },
  { x: 14, y: 10 },
  { x: 10, y: 10, blocked: [[10, 10]] },
  { x: 13, y: 10, blocked: [[13, 10]] },
  { x: -1, y: 10 },
  { x: MAP_SIZE, y: 10 },
  { x: 0, y: 0 },
];

const spotFixtures = (): unknown[] => {
  const territory: TileKey[] = discTiles(TERRITORY_CENTRE);
  return SPOT_CASES.map((c) => {
    const blocked = (c.blocked ?? []).map(([x, y]) => `${x},${y}`);
    const set = new Set<TileKey>(territory);
    const check = checkBuildingSpot(c.x, c.y, set, new Set(blocked));
    return {
      x: c.x,
      y: c.y,
      size: MAP_SIZE,
      territory: territory.map((k) => k.split(",").map(Number)),
      blocked: c.blocked ?? [],
      reason: check.ok ? "" : check.reason,
    };
  });
};

const buildFixtures = (): unknown => ({
  member_actions: ALLIANCE_RANKS.flatMap((viewer) =>
    ALLIANCE_RANKS.flatMap((rank) =>
      [false, true].map((me) => ({
        viewer,
        rank,
        me,
        actions: memberActions(viewer, { handle: "x", rank, joinedAt: 0, me }),
      })),
    ),
  ),
  spot_checks: spotFixtures(),
});

describe("Godot alliance fixtures", () => {
  test("data/alliance-fixtures.json is up to date (run `pnpm godot:export`)", () => {
    const fixtures = buildFixtures();
    if (process.env.GODOT_EXPORT === "1") {
      writeFileSync(godot("data/alliance-fixtures.json"), `${compactJson(fixtures)}\n`);
      return;
    }
    const committed = JSON.parse(readFileSync(godot("data/alliance-fixtures.json"), "utf8"));
    expect(committed).toEqual(JSON.parse(JSON.stringify(fixtures)));
  });
});

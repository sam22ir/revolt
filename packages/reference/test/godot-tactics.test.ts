/**
 * Golden data for the Godot battle plans (`TacticModel`, `HeroesModel.loadout_stat`): how a target stands, which only its id decides, and what
 * the heroes of a march add up to per skill. Written by `pnpm godot:export` (GODOT_EXPORT=1); otherwise the committed file is compared.
 */
import { readFileSync, writeFileSync } from "node:fs";
import { createBaseState, HERO_STATS, heroStat, NPC_KINDS, postureOf, snapshotHeroes, tacticMatch, TACTICS, type HeroId, type HeroLoadout } from "@revolt/rules";
import { expect, test } from "vitest";
import { compactJson } from "../../rules/src/export/compact-json.ts";

const file = new URL("../../../apps/godot/data/tactics-fixtures.json", import.meta.url);

const IDS = ["npc:0", "npc:1", "npc:12", "npc:407", "a", "8f1c2d3e-77aa-4b1f-9c0d-1234567890ab", "patrol-19-3", "z9"];
const LOADOUTS: [HeroLoadout, Partial<Record<HeroId, number>>][] = [
  [{ lead: "city_messenger", deputies: [] }, { city_messenger: 1 }],
  [{ lead: "border_smuggler", deputies: ["city_messenger", "shepherd_lookout"] }, { border_smuggler: 4, city_messenger: 7, shepherd_lookout: 2 }],
  [{ lead: "mountain_nurse", deputies: ["radio_operator"] }, { mountain_nurse: 10, radio_operator: 3 }],
  [{ lead: "line_breaker", deputies: ["hill_commander", "mountain_nurse"] }, { line_breaker: 5, hill_commander: 5, mountain_nurse: 5 }],
];

const fixtures = () => ({
  postures: IDS.flatMap((id) => NPC_KINDS.map((kind) => ({ id, kind, posture: postureOf(id, kind) }))),
  matches: TACTICS.flatMap((tactic) => (["moving", "camped", "dug_in"] as const).map((posture) => ({ tactic, posture, match: tacticMatch(tactic, posture) }))),
  stats: LOADOUTS.map(([loadout, levels]) => {
    const owned = Object.fromEntries(Object.entries(levels).map(([id, level]) => [id, { level, shards: 0 }]));
    const roster = { ...createBaseState(0).heroes, owned };
    const heroes = snapshotHeroes(roster, loadout);
    return { loadout, owned, stats: Object.fromEntries(HERO_STATS.map((s) => [s, heroStat(heroes, s)])) };
  }),
});

test("data/tactics-fixtures.json is fresh", () => {
  const text = compactJson(fixtures());
  if (process.env.GODOT_EXPORT === "1") writeFileSync(file, text);
  expect(readFileSync(file, "utf8")).toBe(text);
});

/**
 * Golden data for the guided opening's build steps (`GuideModel.requirement_met`): whether the real `applyGuideIntent` (packages/rules/src/guide.ts)
 * passes `guide_next` for each build step, over every combination of the buildings the steps check (hq, farm, armory, barracks, watchtower held at
 * level 0 or 1) and infantry held (below, at and above the recruits the train step needs). Only `ok` and the reason are written.
 * Written by `pnpm godot:export` (GODOT_EXPORT=1); otherwise the committed file is compared, so a stale file fails the tests.
 */
import { readFileSync, writeFileSync } from "node:fs";
import { applyGuideIntent, createBaseState, GUIDE_LOOT_IDS, GUIDE_RECRUITS, NO_WORLD, type BaseState, type GuideStep } from "@revolt/rules";
import { describe, expect, test } from "vitest";
import { compactJson } from "../../rules/src/export/compact-json.ts";

const godot = (rel: string): URL => new URL(`../../../apps/godot/${rel}`, import.meta.url);

const NOW = 1_800_000_000_000;
const STEPS: GuideStep[] = ["hq", "supplies", "barracks", "train", "wall"];
const CHECKED = ["hq", "farm", "armory", "barracks", "watchtower"] as const;
const INFANTRY = [0, GUIDE_RECRUITS - 1, GUIDE_RECRUITS];
/** Infantry in the running batch: none, or the recruits. */
const TRAINING = [0, GUIDE_RECRUITS];

const baseWith = (levels: Record<string, number>, infantry: number, training: number): BaseState => {
  const base = createBaseState(NOW);
  return { ...base, levels: { ...base.levels, ...levels }, troops: { ...base.troops, infantry }, training: training > 0 ? { troop: "infantry", count: training, startedAt: NOW, endsAt: NOW + 60_000 } : null } as BaseState;
};

const buildFixtures = (): unknown => ({
  recruits: GUIDE_RECRUITS,
  cases: STEPS.flatMap((step) =>
    levelCombos().flatMap((levels) =>
      INFANTRY.flatMap((infantry) => TRAINING.map((training) => {
        // The guide is on `step` (the one a real account is on when it sends guide_next for it).
        const r = applyGuideIntent(baseWith(levels, infantry, training), { stage: step, loot: [...GUIDE_LOOT_IDS] }, { type: "guide_next", step }, NOW, NO_WORLD);
        return { step, levels, infantry, training, ok: r.ok, reason: r.ok ? "" : r.reason };
      })),
    ),
  ),
});

/** Every 0/1 combination of the checked buildings. */
const levelCombos = (): Record<string, number>[] => {
  const out: Record<string, number>[] = [];
  for (let mask = 0; mask < 1 << CHECKED.length; mask++) {
    const levels: Record<string, number> = {};
    CHECKED.forEach((id, i) => (levels[id] = (mask >> i) & 1));
    out.push(levels);
  }
  return out;
};

describe("Godot guide step fixtures", () => {
  test("data/guide-fixtures.json is up to date (run `pnpm godot:export`)", () => {
    const fixtures = buildFixtures();
    if (process.env.GODOT_EXPORT === "1") {
      writeFileSync(godot("data/guide-fixtures.json"), `${compactJson(fixtures)}\n`);
      return;
    }
    const committed = JSON.parse(readFileSync(godot("data/guide-fixtures.json"), "utf8"));
    expect(committed).toEqual(JSON.parse(JSON.stringify(fixtures)));
  });
});

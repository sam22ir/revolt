/**
 * Battle simulator for balancing the modern troops (infantry, sniper, tank).
 * Run: node packages/rules/tools/battle-sim.ts [budget] [seeds]
 * It fields two armies of equal resource cost and fights them with the real `resolveBattle`, in both roles, over many seeds.
 */
import { resolveBattle } from "../src/battle.ts";
import { TROOPS } from "../src/data/troops.ts";
import { RESOURCE_IDS } from "../src/resource-id.ts";
import { ZERO_RESOURCES } from "../src/resources.ts";
import { COMBAT_TROOP_IDS, type CombatTroopId } from "../src/troop-id.ts";
import { ZERO_TROOPS, type Troops } from "../src/troops.ts";

/** Total resource cost of one unit (every resource counts 1; training time is reported separately). */
export const unitCost = (id: CombatTroopId): number => RESOURCE_IDS.reduce((n, r) => n + TROOPS[id].cost[r], 0);

/** An army of one type spending `budget`. */
export const armyFor = (id: CombatTroopId, budget: number): Troops => ({ ...ZERO_TROOPS, [id]: Math.floor(budget / unitCost(id)) });

export interface Matchup {
  readonly a: CombatTroopId;
  readonly b: CombatTroopId;
  /** Share of fights A wins, counting both roles (attacking: clears B; defending: B fails to clear A). */
  readonly aWinRate: number;
  /** Average share of A's starting hp left, as attacker, when A wins. */
  readonly seeds: number;
}

export const matchup = (a: CombatTroopId, b: CombatTroopId, budget: number, seeds: number): Matchup => {
  const armyA = armyFor(a, budget);
  const armyB = armyFor(b, budget);
  let wins = 0;
  for (let s = 1; s <= seeds; s++) {
    if (resolveBattle(armyA, armyB, ZERO_RESOURCES, s).victory) wins++;
    if (!resolveBattle(armyB, armyA, ZERO_RESOURCES, s + 100000).victory) wins++;
  }
  return { a, b, aWinRate: wins / (2 * seeds), seeds };
};

/** A mixed army: `share` of the budget per type. */
export const mixedArmy = (share: Readonly<Record<CombatTroopId, number>>, budget: number): Troops => ({
  ...ZERO_TROOPS,
  ...Object.fromEntries(COMBAT_TROOP_IDS.map((id) => [id, Math.floor((budget * share[id]) / unitCost(id))])),
});

/** Win rate of army A over army B (both roles) at equal budget. */
export const fight = (armyA: Troops, armyB: Troops, seeds: number): number => {
  let wins = 0;
  for (let s = 1; s <= seeds; s++) {
    if (resolveBattle(armyA, armyB, ZERO_RESOURCES, s).victory) wins++;
    if (!resolveBattle(armyB, armyA, ZERO_RESOURCES, s + 100000).victory) wins++;
  }
  return wins / (2 * seeds);
};

export const table = (budget: number, seeds: number): Matchup[] => {
  const out: Matchup[] = [];
  for (const a of COMBAT_TROOP_IDS) for (const b of COMBAT_TROOP_IDS) if (a !== b) out.push(matchup(a, b, budget, seeds));
  return out;
};

if (process.argv[1]?.endsWith("battle-sim.ts")) {
  const budget = Number(process.argv[2] ?? 5000);
  const seeds = Number(process.argv[3] ?? 500);
  console.log("unit cost / train s:", COMBAT_TROOP_IDS.map((id) => `${id} ${unitCost(id)}/${TROOPS[id].trainSecPerUnit}`).join(", "));
  for (const m of table(budget, seeds)) console.log(`${m.a} vs ${m.b}: ${(m.aWinRate * 100).toFixed(1)}%`);
  const even = mixedArmy({ infantry: 1 / 3, scout: 0, saboteur: 0, sniper: 1 / 3, tank: 1 / 3 }, budget);
  for (const id of COMBAT_TROOP_IDS) console.log(`even mix vs ${id}: ${(fight(even, armyFor(id, budget), seeds) * 100).toFixed(1)}%`);
}

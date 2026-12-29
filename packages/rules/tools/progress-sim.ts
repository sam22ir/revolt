/**
 * How long the game lasts: plays a careful, not obsessive, player day by day on the real tables.
 * Run: node packages/rules/tools/progress-sim.ts [visits a day] [fights a visit]
 * They keep both teams of builders busy (stores first, then the command post, then the rest), train when they can pay, try the next rung of the
 * ladder as soon as it is safe with the right plan and a middling hero, and otherwise fight where they lose few, while
 * the stores have room. A visit lasts ten minutes.
 */
import { battleOdds } from "../src/scout.ts";
import { builderCount } from "../src/builders.ts";
import { BUILDINGS } from "../src/data/buildings.ts";
import { MAX_TARGET_LEVEL, NPC_LEVELS } from "../src/data/npcs.ts";
import { STORAGE_CAPS } from "../src/data/storage.ts";
import { LOST_SHARE, TRAINING_BATCH_PER_LEVEL, TROOPS } from "../src/data/troops.ts";
import { TACTIC_EFFECT } from "../src/data/tactics.ts";
import { ZERO_TROOPS } from "../src/troops.ts";
import type { BuildingId } from "../src/building-id.ts";
import type { BattleModifier } from "../src/battle.ts";

const visits = Number(process.argv[2] ?? 3);
const fights = Number(process.argv[3] ?? 4);
const IDS: readonly BuildingId[] = ["hq", "farm", "armory", "treasury", "barracks", "hero_hall", "watchtower", "infirmary", "academy"];
const STORES: readonly BuildingId[] = ["treasury", "farm", "armory"];
const KEYS = ["food", "materiel", "funds", "support"] as const;
const hero = 1.2;
const mod: BattleModifier = { attack: { infantry: TACTIC_EFFECT.strong.attack * hero, sniper: 1, tank: 1, truck: 1 }, damageTaken: TACTIC_EFFECT.strong.damageTaken * 0.95 };
const need = NPC_LEVELS.slice(0, MAX_TARGET_LEVEL).map((d) => {
  let n = 1;
  while ((battleOdds({ ...ZERO_TROOPS, infantry: n }, d.level, mod)?.winRate ?? 0) < 0.9) n += Math.max(1, Math.floor(n / 40));
  return n;
});
const level = Object.fromEntries(IDS.map((id) => [id, ["treasury", "hero_hall", "infirmary", "academy"].includes(id) ? 0 : 1])) as Record<BuildingId, number>;
const stock = { food: 100, materiel: 100, funds: 100, support: 0 };
let jobs: { id: BuildingId; end: number }[] = [];
let training: { n: number; end: number } | null = null;
let army = 10;
let beaten = 0;
let t = 0;
let idle = 0;
let slots = 0;
const log: string[] = [];
const cap = () => STORAGE_CAPS[Math.max(1, level.hq) - 1]!;
const grow = (to: number): void => {
  const next = Math.min(to, ...jobs.map((j) => j.end), training?.end ?? Infinity);
  const dt = next - t;
  slots += dt * builderCount({ levels: level });
  idle += dt * Math.max(0, builderCount({ levels: level }) - jobs.length);
  for (const id of IDS) {
    const what = BUILDINGS[id].produces as (typeof KEYS)[number] | null;
    if (what !== null && level[id] > 0) stock[what] = Math.max(stock[what], Math.min(cap()[what], stock[what] + BUILDINGS[id].levels[level[id] - 1]!.ratePerHour * dt));
  }
  t = next;
  for (const j of jobs.filter((x) => x.end <= t)) {
    level[j.id] += 1;
    if (j.id === "hq") log.push(`command post ${level.hq}: day ${(t / 24).toFixed(1)}`);
  }
  jobs = jobs.filter((x) => x.end > t);
  if (training !== null && training.end <= t) {
    army += training.n;
    training = null;
  }
  if (t < to) grow(to);
};
const build = (): void => {
  while (jobs.length < builderCount({ levels: level })) {
    const open = IDS.filter((id) => level[id] < 10 && !jobs.some((j) => j.id === id) && (id === "hq" || level[id] < level.hq));
    const rank = (id: BuildingId): number => (STORES.includes(id) ? 0 : id === "hq" ? 1 : 2);
    const pick = open
      .map((id) => ({ id, row: BUILDINGS[id].levels[level[id]]! }))
      .sort((a, b) => rank(a.id) - rank(b.id) || a.row.durationSec - b.row.durationSec)
      .find(({ row }) => KEYS.every((k) => row.cost[k] <= stock[k]));
    if (pick === undefined) return;
    for (const k of KEYS) stock[k] -= pick.row.cost[k];
    jobs.push({ id: pick.id, end: t + pick.row.durationSec / 3600 });
  }
};
const train = (): void => {
  if (training !== null) return;
  const c = TROOPS.infantry.cost;
  // Half of what is there goes to fighters, the rest to building.
  const n = Math.floor(Math.min(level.barracks * TRAINING_BATCH_PER_LEVEL, (stock.food * 0.5) / c.food, (stock.materiel * 0.5) / c.materiel, (stock.funds * 0.3) / c.funds));
  if (n < 5) return;
  stock.food -= n * c.food;
  stock.materiel -= n * c.materiel;
  stock.funds -= n * c.funds;
  training = { n, end: t + (n * TROOPS.infantry.trainSecPerUnit) / 3600 };
};
const fight = (): void => {
  const top = Math.min(MAX_TARGET_LEVEL, beaten + 1);
  // The next rung as soon as it is safe; otherwise a level where twice the fighters it takes keep the losses low.
  const full = (["food", "materiel", "funds"] as const).every((k) => stock[k] > cap()[k] * 0.6);
  const ready = top > beaten && need[top - 1]! * 1.1 <= army;
  // Nobody spends fighters on supplies they have no room for.
  if (!ready && full) return;
  let l = ready ? top : need.filter((n) => n * 2 <= army).length;
  if (l === 0) return;
  l = Math.min(l, top);
  const def = NPC_LEVELS[l - 1]!;
  const sent = Math.min(army, Math.ceil(need[l - 1]! * (l > beaten ? 1.4 : 2)));
  const o = battleOdds({ ...ZERO_TROOPS, infantry: sent }, l, mod)!;
  army -= o.avgLost;
  // Healing costs like LOST_SHARE of a new fighter's price, roughly; left out of the stores to stay careful.
  army -= o.avgWounded * LOST_SHARE * 0.1;
  const total = def.loot.food + def.loot.materiel + def.loot.funds;
  const share = Math.min(1, (sent * TROOPS.infantry.carry) / total);
  for (const k of KEYS) stock[k] = Math.max(stock[k], Math.min(cap()[k], stock[k] + def.loot[k] * share));
  if (l > beaten) {
    beaten = l;
    log.push(`LEVEL ${l}: day ${(t / 24).toFixed(1)} with ${Math.round(army)}`);
    for (const k of KEYS) stock[k] = Math.max(stock[k], Math.min(cap()[k], stock[k] + def.firstWin!.resources[k]));
  }
};
for (let day = 0; day < 200 && !(IDS.every((id) => level[id] >= 10) && beaten >= MAX_TARGET_LEVEL); day++) {
  for (let v = 0; v < visits; v++) {
    const at = day * 24 + 8 + (v * 14) / Math.max(1, visits - 1);
    for (let m = 0; m <= 10; m++) {
      grow(at + m / 60);
      if (m % Math.max(1, Math.floor(10 / fights)) === 0 && m / Math.floor(10 / fights) < fights) fight();
      build();
      train();
    }
  }
}
console.log(`fighters each level takes: ${need.join(" ")}`);
console.log(log.join("\n"));
console.log(`everything done: day ${(t / 24).toFixed(1)}, builders idle ${Math.round((100 * idle) / slots)}% of the time`);

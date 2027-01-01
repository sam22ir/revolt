import { parseGearId } from "./gear.ts";
import { isBackgroundId } from "./background.ts";
import { isPerkStat } from "./alliance-perks.ts";
import { isShopOfferId } from "./data/alliance-shop.ts";
import { MARCH_RESULTS, type BaseState } from "./base-state.ts";
import { BUILDING_IDS } from "./building-id.ts";
import { MAX_BUILDING_LEVEL } from "./data/buildings.ts";
import { RESOURCE_IDS } from "./resource-id.ts";
import { TROOP_IDS } from "./troop-id.ts";
import { isTroops, type Troops } from "./troops.ts";
import { HERO_IDS } from "./hero-id.ts";
import { isTactic } from "./data/tactics.ts";
import { isTaleId } from "./data/tales.ts";
import { isSweepChoice } from "./sweep-state.ts";
import { isHeroEntry } from "./hero-roster.ts";
import { PARCEL_FROM } from "./data/gifts.ts";
import { isItemId } from "./data/items.ts";
import { isLessonId, MAX_TRUST_LEVEL, NEED_KINDS, TRUST_MAX } from "./data/villages.ts";

const isFiniteNumber = (v: unknown): v is number => typeof v === "number" && Number.isFinite(v);

const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null;

const isLevel = (v: unknown): boolean => isFiniteNumber(v) && Number.isInteger(v) && v >= 1 && v <= MAX_BUILDING_LEVEL;
/** A building's level: 0 is a plot not built yet (GDD §4.11). */
const isBuildingLevel = (v: unknown): boolean => isFiniteNumber(v) && Number.isInteger(v) && v >= 0 && v <= MAX_BUILDING_LEVEL;

const isResources = (v: unknown): boolean => isRecord(v) && RESOURCE_IDS.every((id) => isFiniteNumber(v[id]) && v[id] >= 0);

const isPoint = (v: unknown): boolean => isRecord(v) && isFiniteNumber(v.x) && isFiniteNumber(v.y);

const isQueue = (q: unknown): boolean =>
  q === null ||
  (isRecord(q) &&
    BUILDING_IDS.some((id) => id === q.building) &&
    isLevel(q.toLevel) &&
    isFiniteNumber(q.startedAt) &&
    isFiniteNumber(q.endsAt));

const isTraining = (j: unknown): boolean =>
  j === null ||
  (isRecord(j) &&
    TROOP_IDS.some((id) => id === j.troop) &&
    isFiniteNumber(j.count) &&
    Number.isInteger(j.count) &&
    j.count > 0 &&
    isFiniteNumber(j.startedAt) &&
    isFiniteNumber(j.endsAt));

const isHealing = (j: unknown): boolean =>
  j === null ||
  (isRecord(j) && isTroops(j.troops) && TROOP_IDS.some((id) => (j.troops as Troops)[id] > 0) && isFiniteNumber(j.startedAt) && isFiniteNumber(j.endsAt));

const isOutcome = (o: unknown): boolean =>
  o === null ||
  (isRecord(o) &&
    MARCH_RESULTS.some((r) => r === o.result) &&
    isTroops(o.survivors) &&
    isTroops(o.wounded) &&
    isTroops(o.lost) &&
    isResources(o.loot));

const isHeroIdValue = (v: unknown): boolean => HERO_IDS.some((id) => id === v);

/** Who wears what: known heroes, known places, known grades. */
const isWornBy = (v: unknown): boolean =>
  isRecord(v) && Object.entries(v).every(([hero, w]) => isHeroIdValue(hero) && isRecord(w) && Object.entries(w).every(([slot, grade]) => parseGearId(`${slot}_${String(grade)}`) !== null && typeof grade === "number"));

const isHeroes = (h: unknown): boolean =>
  h === undefined ||
  (isRecord(h) &&
    isHeroIdValue(h.lead) &&
    Array.isArray(h.deputies) &&
    h.deputies.every(isHeroIdValue) &&
    isRecord(h.levels) &&
    Object.values(h.levels).every((l) => isFiniteNumber(l) && Number.isInteger(l) && l >= 1) &&
    (h.gear === undefined || isWornBy(h.gear)));

const isCounts = (v: unknown, key: (k: string) => boolean): boolean =>
  v === undefined || (isRecord(v) && Object.entries(v).every(([k, n]) => key(k) && isFiniteNumber(n) && Number.isInteger(n) && n >= 0));

const isParcel = (p: unknown): boolean =>
  isRecord(p) && typeof p.id === "string" && PARCEL_FROM.some((f) => f === p.from) && isFiniteNumber(p.at) && isRecord(p.reward) && (p.camp === undefined || isFiniteNumber(p.camp)) && (p.ally === undefined || isFiniteNumber(p.ally)) && (p.who === undefined || typeof p.who === "string");

const isPerks = (v: unknown): boolean => v === undefined || (isRecord(v) && Object.entries(v).every(([k, n]) => isPerkStat(k) && isFiniteNumber(n) && n >= 0 && n <= 10));

const isGuards = (v: unknown): boolean =>
  v === undefined ||
  (Array.isArray(v) && v.every((g) => isRecord(g) && typeof g.id === "string" && typeof g.handle === "string" && isTroops(g.troops) && isFiniteNumber(g.from) && isFiniteNumber(g.until)));

const isGifts = (v: unknown): boolean =>
  v === undefined ||
  (isRecord(v) && isFiniteNumber(v.day) && isFiniteNumber(v.days) && isFiniteNumber(v.crateAt) && isFiniteNumber(v.crates) && Array.isArray(v.parcels) && v.parcels.every(isParcel));

const isStory = (v: unknown): boolean =>
  isRecord(v) &&
  isFiniteNumber(v.chapter) && Number.isInteger(v.chapter) && v.chapter >= 0 && v.chapter <= 1000 &&
  isFiniteNumber(v.victories) && Number.isInteger(v.victories) && v.victories >= 0 && v.victories <= 1_000_000_000;

const isHeroRoster = (r: unknown): boolean =>
  isRecord(r) &&
  isFiniteNumber(r.pity) &&
  Number.isInteger(r.pity) &&
  r.pity >= 0 &&
  isRecord(r.owned) &&
  Object.entries(r.owned).every(([id, e]) => isHeroIdValue(id) && isHeroEntry(e)) &&
  (r.gear === undefined || (isRecord(r.gear) && r.gear.chest !== undefined && isCounts(r.gear.chest, (k) => parseGearId(k) !== null) && isWornBy(r.gear.worn)));

const isTrust = (t: unknown): boolean =>
  isRecord(t) &&
  isFiniteNumber(t.trust) && t.trust >= 0 && t.trust <= TRUST_MAX &&
  isFiniteNumber(t.at) &&
  isFiniteNumber(t.taught) && Number.isInteger(t.taught) && t.taught >= 0 && t.taught <= MAX_TRUST_LEVEL &&
  isFiniteNumber(t.helpedDay) && Number.isInteger(t.helpedDay);

const isAid = (a: unknown): boolean =>
  a === undefined ||
  (isRecord(a) && typeof a.village === "string" && NEED_KINDS.some((n) => n === a.need) && isFiniteNumber(a.day) && Number.isInteger(a.day) && isResources(a.cost));

const isMarch = (m: unknown): boolean =>
  isRecord(m) &&
  typeof m.id === "string" &&
  isRecord(m.target) &&
  typeof m.target.npcId === "string" &&
  isFiniteNumber(m.target.level) &&
  isPoint(m.target) &&
  isPoint(m.from) &&
  isTroops(m.troops) &&
  isFiniteNumber(m.departAt) &&
  isFiniteNumber(m.arriveAt) &&
  isFiniteNumber(m.returnAt) &&
  (m.rallyId === undefined || typeof m.rallyId === "string") &&
  (m.siteId === undefined || typeof m.siteId === "string") &&
  (m.tactic === undefined || isTactic(m.tactic)) &&
  isHeroes(m.heroes) &&
  isAid(m.aid) &&
  (m.guard === undefined || (isRecord(m.guard) && typeof m.guard.handle === "string" && isFiniteNumber(m.guard.until))) &&
  (m.work === undefined || (isRecord(m.work) && typeof m.work.building === "string")) &&
  (m.leaveSiteAt === undefined || isFiniteNumber(m.leaveSiteAt)) &&
  (m.turned === undefined || m.turned === true) &&
  (m.expedition === undefined || m.expedition === true) &&
  (m.capital === undefined || m.capital === true) &&
  isOutcome(m.outcome);

const isExpedition = (v: unknown): boolean =>
  v === undefined ||
  (isRecord(v) && isPoint(v.at) && isTroops(v.troops) && isFiniteNumber(v.sentAt) && isFiniteNumber(v.arriveAt) && (v.homeAt === undefined || isFiniteNumber(v.homeAt)) && (v.from === undefined || isPoint(v.from)) && (v.march === undefined || typeof v.march === "string"));

const isSweep = (v: unknown): boolean =>
  v === undefined ||
  (isRecord(v) &&
    isFiniteNumber(v.settledWindow) &&
    isFiniteNumber(v.calmUntil) &&
    isFiniteNumber(v.survived) &&
    isFiniteNumber(v.beaten) &&
    (v.order === null || (isRecord(v.order) && isFiniteNumber(v.order.window) && isSweepChoice(v.order.choice))));

const isSparks = (v: unknown): boolean =>
  v === undefined || (isRecord(v) && isFiniteNumber(v.have) && v.have >= 0 && isFiniteNumber(v.day) && isFiniteNumber(v.donated) && v.bought !== undefined && isCounts(v.bought, isShopOfferId));

const isTale = (v: unknown): boolean =>
  v === undefined || (isRecord(v) && isFiniteNumber(v.day) && isTaleId(v.id) && typeof v.option === "string" && typeof v.outcome === "string" && isFiniteNumber(v.told));

/**
 * Shape check for untrusted data (a local save, a stored row), in the current shape: run
 * `migrateBaseState` first for older data. Says nothing about plausibility.
 */
export const isBaseState = (v: unknown): v is BaseState => {
  if (!isRecord(v) || !isResources(v.resources) || !isRecord(v.levels) || !isFiniteNumber(v.lastUpdated)) return false;
  const { levels } = v;
  if (!BUILDING_IDS.every((id) => isBuildingLevel(levels[id]))) return false;
  return (
    isHeroRoster(v.heroes) &&
    isStory(v.story) &&
    (v.raid === undefined || (isRecord(v.raid) && isFiniteNumber(v.raid.settledWindow) && isFiniteNumber(v.raid.shieldUntil))) &&
    (v.eraJump === undefined || (isRecord(v.eraJump) && isFiniteNumber(v.eraJump.at) && isFiniteNumber(v.eraJump.veterans) && typeof v.eraJump.catchUp === "boolean" && (v.eraJump.victories === undefined || isFiniteNumber(v.eraJump.victories)))) &&
    isSweep(v.sweep) &&
    isTale(v.tale) &&
    (v.beaten === undefined || (Array.isArray(v.beaten) && v.beaten.every(isFiniteNumber))) &&
    isCounts(v.items, isItemId) &&
    isGifts(v.gifts) &&
    isCounts(v.friends, (k) => /^\d$/.test(k)) &&
    isPerks(v.perks) &&
    isGuards(v.guards) &&
    isSparks(v.sparks) &&
    (v.abroad === undefined || v.abroad === true) &&
    isExpedition(v.expedition) &&
    (v.assaultAt === undefined || isFiniteNumber(v.assaultAt)) &&
    isQueue(v.queue) &&
    (v.queue2 === undefined || isQueue(v.queue2)) &&
    isTroops(v.troops) &&
    isTroops(v.wounded) &&
    isTraining(v.training) &&
    isHealing(v.healing) &&
    Array.isArray(v.marches) &&
    v.marches.every(isMarch) &&
    isRecord(v.villages) &&
    Object.values(v.villages).every(isTrust) &&
    Array.isArray(v.lessonsTaught) &&
    v.lessonsTaught.every(isLessonId) &&
    Array.isArray(v.lessons) &&
    v.lessons.every(isLessonId) &&
    (v.study === null || (isRecord(v.study) && isLessonId(v.study.lesson) && isFiniteNumber(v.study.startedAt) && isFiniteNumber(v.study.endsAt)))
  );
};

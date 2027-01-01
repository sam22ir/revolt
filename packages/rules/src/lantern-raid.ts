import type { AllianceBuildings, AllianceBuildSite } from "./alliance-build.ts";
import { allianceLevelFor, allianceTerritoryOf } from "./alliance-build.ts";
import { isLantern, type LanternId } from "./alliance-building-id.ts";
import { siteLevel } from "./alliance-site.ts";
import type { BackgroundId } from "./background.ts";
import type { MapPoint } from "./base-state.ts";
import { DARK_EVERY_DAYS, DARK_FIRST_HOUR, DARK_FROM_POSTS, DARK_HOURS, DARK_SEEN_MS, LANTERN_WATCH_RADIUS, LANTERN_WINS, LANTERN_WINS_PER_LEVELS } from "./data/lanterns.ts";
import { missionDayStart } from "./missions.ts";
import { ZERO_RESOURCES } from "./resources.ts";
import { hash32 } from "./rng.ts";

/** The army coming for one lantern post: when it is first seen, when it is there, and the victories near the post that turn it back. */
export interface LanternRaid extends MapPoint {
  readonly day: number;
  readonly post: LanternId;
  readonly seenAt: number;
  readonly at: number;
  readonly winsNeeded: number;
}

const textHash = (s: string): number => hash32(...[...s].map((c) => c.charCodeAt(0)));

export const lanternWinsNeeded = (allianceLevel: number): number => LANTERN_WINS + Math.floor(allianceLevel / LANTERN_WINS_PER_LEVELS);

const distance = (a: MapPoint, b: MapPoint): number => Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y));

/** Whether a victory at `spot` was won near enough to a post to count for it. */
export const nearLantern = (post: MapPoint, spot: MapPoint): boolean => distance(post, spot) <= LANTERN_WATCH_RADIUS;

/**
 * The army's visit to the alliance on `day`, or null when it stays away. It wants the lit post furthest from the headquarters among those
 * that stood when it set out, so the end of the chain is what has to be watched. The same for everyone who works it out.
 */
export const lanternRaidOn = (allianceId: string, state: AllianceBuildings, day: number, background: BackgroundId): LanternRaid | null => {
  const h = hash32(textHash(allianceId), day);
  if ((day + (textHash(allianceId) % DARK_EVERY_DAYS)) % DARK_EVERY_DAYS !== 0) return null;
  const at = missionDayStart(day, background) + (DARK_FIRST_HOUR * 60 + (h % (DARK_HOURS * 60))) * 60_000;
  const seenAt = at - DARK_SEEN_MS;
  const linked = new Set(allianceTerritoryOf(state).active.map((b) => b.building));
  const lit = state.builds.filter((b) => isLantern(b.building) && b.completedAt !== null && b.completedAt <= seenAt && linked.has(b.building));
  if (lit.length < DARK_FROM_POSTS) return null;
  const post = [...lit].sort((a, b) => distance(b, state.hq) - distance(a, state.hq) || a.building.localeCompare(b.building))[0]!;
  return { day, post: post.building as LanternId, x: post.x, y: post.y, seenAt, at, winsNeeded: lanternWinsNeeded(allianceLevelFor(state.donationPoints)) };
};

/** The post after the army reached it: a high one loses a level, a low one goes dark and has to be lit again like a new one. */
export const strikeLantern = (state: AllianceBuildings, raid: LanternRaid): AllianceBuildings => ({
  ...state,
  builds: state.builds.map((b): AllianceBuildSite => {
    if (b.building !== raid.post || b.completedAt === null) return b;
    const level = siteLevel(b) - 1;
    return level > 0 ? { ...b, level } : { ...b, level: 0, donated: ZERO_RESOURCES, workers: 0, workDone: 0, workAt: null, startedAt: raid.at, finishAt: null, completedAt: null };
  }),
});

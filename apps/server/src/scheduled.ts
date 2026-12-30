import { freezeHall, hallFrozenAt } from "./db/hall.ts";
import { serverTimeline } from "./era.ts";
import { CLEANUP_MAX_ACCOUNTS, missingAlliances, runCleanup, type OnDeleted } from "./cleanup.ts";
import { recordStats } from "./db/stats.ts";
import { pruneLive } from "./db/live-prune.ts";
import { backgroundOfServer, worldServers } from "@revolt/rules";
import type { Deps, Env } from "./env.ts";
import { openLands } from "./handlers/lands.ts";

/** Takes deleted players' camps off the map, and closes the chat and the ground of alliances that end with them. */
export const removeFromWorld =
  (env: Env, deps: Pick<Deps, "map" | "room">, now: number): OnDeleted =>
  async (server, ids, endedAlliances) => {
    await deps.map(env, server).removeAccounts(ids, now);
    // Their expeditions stood in the other lands of the world.
    for (const other of worldServers(server)) if (other !== server && openLands(env).includes(backgroundOfServer(other))) await deps.map(env, other).removeAccounts(ids, now);
    for (const id of endedAlliances) {
      await deps.room(env, id).disband();
      await deps.map(env, server).releaseZones(id, null, now);
      await deps.map(env, server).removeAlliance(id, now);
    }
  };

/** Cron Trigger (wrangler.jsonc `triggers.crons`): daily cleanup at the trigger's scheduled time. */
export const scheduled = async (scheduledTime: number, env: Env, deps: Pick<Deps, "map" | "room">): Promise<void> => {
  try {
    console.log("stats:", JSON.stringify(await recordStats(env.DB, scheduledTime)));
  } catch (e) {
    console.error("cleanup: stats failed", e);
  }
  const r = await runCleanup(env.DB, scheduledTime, CLEANUP_MAX_ACCOUNTS, removeFromWorld(env, deps, scheduledTime));
  // Leave, kick and disband write D1 first and tell the map best effort; if that call failed, an HQ of an alliance that
  // no longer exists stays on the map. Drop those here (removing an alliance is idempotent).
  const servers = await env.DB.prepare("SELECT DISTINCT server FROM accounts").all<{ server: string }>();
  for (const { server } of servers.results) {
    try {
      const map = deps.map(env, server);
      for (const id of await missingAlliances(env.DB, await map.hqAllianceIds())) {
        await map.releaseZones(id, null, scheduledTime);
        await map.removeAlliance(id, scheduledTime);
      }
    } catch (e) {
      console.error(`cleanup: ghost HQ sweep failed for ${server}`, e);
    }
  }
  // Servers that have left the colonial era get their Hall of Heroes frozen even if nobody opened it.
  for (const { server } of servers.results) {
    try {
      if ((await serverTimeline(env, server, scheduledTime)).era === "modern" && (await hallFrozenAt(env.DB, server)) === null) await freezeHall(env.DB, server, scheduledTime);
    } catch (e) {
      console.error(`cleanup: hall freeze failed for ${server}`, e);
    }
  }
  const live = await pruneLive(env.DB, scheduledTime);
  console.log(`cleanup: pruned ${live.awards} awards, ${live.claims} claims, ${live.premium} old pass unlocks`);
  console.log(`cleanup: ${r.guests} stale guests, ${r.rateWindows} rate windows, ${r.helpRequests} help requests deleted`);
};

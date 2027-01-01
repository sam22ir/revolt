import { checkZoneAttack, claimedTiles, type AllianceBlockReason, type AllianceBuildBlockReason, type MapSnapshot } from "@revolt/rules";
import { buildingsOf, loadServerBuildings, settledVillage } from "../db/alliance-buildings.ts";
import { loadWorld } from "../db/liberations.ts";
import type { Account } from "../db/accounts.ts";
import type { Membership } from "../db/alliances.ts";
import type { Ctx } from "./context.ts";
import { hqOfAlliance, hqsOfServer } from "./alliance-view.ts";

/**
 * Why a rally cannot start on `target` because it is a colonial zone's stronghold and the alliance cannot reach it, or null
 * when it may start (also null for any target that is not a stronghold). An attacked zone must touch the alliance's
 * territory, which counts the zones it already holds.
 */
export const zoneAttackRefusal = async (
  ctx: Ctx,
  account: Account,
  m: Membership,
  snap: MapSnapshot,
  target: string,
): Promise<AllianceBlockReason | AllianceBuildBlockReason | null> => {
  const npc = snap.npcs.find((n) => n.id === target);
  if (npc === undefined || npc.region === null) return null;
  const hq = await hqOfAlliance(ctx, m.allianceServer, m.allianceId);
  if (hq === null) return "no_hq";
  const db = ctx.env.DB;
  const [{ village }, all] = await Promise.all([settledVillage(db, m.allianceId, hq, ctx.now), hqsOfServer(ctx, m.allianceServer).then((hqs) => loadServerBuildings(db, m.allianceServer, hqs))]);
  const own = buildingsOf(village, hq);
  const others = [...all]
    .filter(([k]) => k !== m.allianceId)
    .map(([, v]) => v);
  const r = checkZoneAttack(own, npc.x, npc.y, claimedTiles(others));
  return r.ok ? null : r.reason;
};

import type { Deps, Env } from "./env.ts";
import { errorResponse, HttpError, withCors } from "./http.ts";
import type { Ctx } from "./handlers/context.ts";
import { getFort, postFortClaim } from "./handlers/fort.ts";
import { postEraPreview } from "./handlers/admin.ts";
import { postPushRegister } from "./handlers/push.ts";
import { postGoogle, postGoogleCheck } from "./handlers/google.ts";
import { createGuest } from "./handlers/guest.ts";
import { postIntent } from "./handlers/intent.ts";
import { postLogout } from "./handlers/logout.ts";
import {
  connectAlliance,
  getAlliance,
  getAlliances,
  postCreateAlliance,
  postDemote,
  postDisband,
  postHq,
  postJoinAlliance,
  postKick,
  postLeaveAlliance,
  postPromote,
  postTransfer,
} from "./handlers/alliance.ts";
import { postBuildDonate, postBuildRaise, postBuildStart, postBuildWorkers } from "./handlers/alliance-buildings.ts";
import { postChests, postFirstLesson, postGive, postShop, postGuard, postSend } from "./handlers/alliance-together.ts";
import { postHelpAll, postHelpGive, postHelpRequest } from "./handlers/help.ts";
import { connectMap, getMap, getReports } from "./handlers/map.ts";
import { getState } from "./handlers/state.ts";
import { getContest, postContestClaim } from "./handlers/contest.ts";
import { getSeason, postAssault, postSeasonClaim } from "./handlers/season.ts";
import { getLands, postExpedition, postExpeditionHome, postLandMove } from "./handlers/lands.ts";
import { postName } from "./handlers/name.ts";
import { postAccountDelete } from "./handlers/account-delete.ts";
import { postChatBlock, postChatReport } from "./handlers/chat-safety.ts";
import { getEvents, postEventClaim } from "./handlers/events.ts";
import { getLeaderboard } from "./handlers/leaderboard.ts";
import { getHall } from "./handlers/hall.ts";
import { getMissions, postMissionClaim, postQuestClaim } from "./handlers/missions.ts";
import { postScout, postScoutBest } from "./handlers/scout.ts";
import { getPass, postPassClaim } from "./handlers/pass.ts";
import { getStore, postEquip, postRedeem } from "./handlers/store.ts";

type Handler = (ctx: Ctx) => Promise<Response>;

const ROUTES: Record<string, Handler> = {
  "POST /v1/guest": createGuest,
  "GET /v1/state": getState,
  "POST /v1/account/name": postName,
  "POST /v1/account/delete": postAccountDelete,
  "POST /v1/chat/block": postChatBlock,
  "POST /v1/chat/report": postChatReport,
  "POST /v1/intent": postIntent,
  "POST /v1/auth/google": postGoogle,
  "POST /v1/auth/google/check": postGoogleCheck,
  "POST /v1/logout": postLogout,
  "GET /v1/map": getMap,
  "GET /v1/lands": getLands,
  "POST /v1/land/move": postLandMove,
  "POST /v1/expedition": postExpedition,
  "GET /v1/season": getSeason,
  "POST /v1/season/assault": postAssault,
  "POST /v1/season/claim": postSeasonClaim,
  "GET /v1/alliance/contest": getContest,
  "POST /v1/alliance/contest/claim": postContestClaim,
  "POST /v1/expedition/home": postExpeditionHome,
  "GET /v1/reports": getReports,
  "GET /v1/alliances": getAlliances,
  "GET /v1/alliance": getAlliance,
  "POST /v1/alliance": postCreateAlliance,
  "POST /v1/alliance/join": postJoinAlliance,
  "POST /v1/alliance/leave": postLeaveAlliance,
  "POST /v1/alliance/kick": postKick,
  "POST /v1/alliance/promote": postPromote,
  "POST /v1/alliance/demote": postDemote,
  "POST /v1/alliance/transfer": postTransfer,
  "POST /v1/alliance/hq": postHq,
  "POST /v1/alliance/disband": postDisband,
  "POST /v1/alliance/building/start": postBuildStart,
  "POST /v1/alliance/building/donate": postBuildDonate,
  "POST /v1/alliance/building/workers": postBuildWorkers,
  "POST /v1/alliance/building/raise": postBuildRaise,
  "POST /v1/alliance/give": postGive,
  "POST /v1/alliance/first": postFirstLesson,
  "POST /v1/alliance/shop": postShop,
  "POST /v1/alliance/send": postSend,
  "POST /v1/alliance/guard": postGuard,
  "POST /v1/alliance/chests": postChests,
  "GET /v1/alliance/fort": getFort,
  "POST /v1/alliance/fort/claim": postFortClaim,
  "POST /v1/help/request": postHelpRequest,
  "POST /v1/help/give": postHelpGive,
  "POST /v1/help/all": postHelpAll,
  "GET /v1/events": getEvents,
  "POST /v1/events/claim": postEventClaim,
  "GET /v1/leaderboard": getLeaderboard,
  "GET /v1/hall": getHall,
  "GET /v1/pass": getPass,
  "POST /v1/pass/claim": postPassClaim,
  "GET /v1/store": getStore,
  "POST /v1/store/redeem": postRedeem,
  "POST /v1/cosmetics/equip": postEquip,
  "GET /v1/missions": getMissions,
  "POST /v1/missions/claim": postMissionClaim,
  "POST /v1/quests/claim": postQuestClaim,
  "POST /v1/scout": postScout,
  "POST /v1/scout/best": postScoutBest,
  "POST /v1/push/register": postPushRegister,
  "POST /v1/admin/era-preview": postEraPreview,
};

/** Keeps the Worker alive for work whose answer nobody waits for (Cloudflare's `waitUntil`). */
export type KeepAlive = (work: Promise<unknown>) => void;

/** What a request reads once: its moment, and where it leaves what can wait until the player has their answer. */
const contextOf = (req: Request, env: Env, deps: Deps, keep: KeepAlive): Ctx => ({
  req,
  env,
  deps,
  now: deps.now(),
  later: (label, work) => keep(work().catch((e: unknown) => console.error(`${label} failed`, e))),
});

const route = async (req: Request, env: Env, deps: Deps, keep: KeepAlive): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204 });
  const handler = ROUTES[`${req.method} ${new URL(req.url).pathname}`];
  if (handler === undefined) return errorResponse("not_found");
  try {
    return await handler(contextOf(req, env, deps, keep));
  } catch (e) {
    if (e instanceof HttpError) return errorResponse(e.code);
    deps.crash.capture(e, { path: new URL(req.url).pathname });
    throw e;
  }
};

/** The WebSockets: their 101 answers go back untouched (no CORS for WebSockets). */
const SOCKETS: Record<string, Handler> = { "/v1/map/ws": connectMap, "/v1/alliance/ws": connectAlliance };

/** The whole API. Entry modules supply the clock, Google keys and the map, and `keep` for work that outlives the answer (without it, it is waited for). */
export const handle = async (req: Request, env: Env, deps: Deps, keep?: KeepAlive): Promise<Response> => {
  const later: Promise<unknown>[] = [];
  const res = await answer(req, env, deps, keep ?? ((work) => void later.push(work)));
  await Promise.all(later);
  return res;
};

const answer = async (req: Request, env: Env, deps: Deps, keep: KeepAlive): Promise<Response> => {
  const socket = req.method === "GET" ? SOCKETS[new URL(req.url).pathname] : undefined;
  if (socket !== undefined) {
    try {
      return await socket(contextOf(req, env, deps, keep));
    } catch (e) {
      if (e instanceof HttpError) return errorResponse(e.code);
      throw e;
    }
  }
  return withCors(req, env, await route(req, env, deps, keep));
};

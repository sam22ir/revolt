import { campLook, landAt } from "@revolt/rules";
import { protocolToken } from "../auth/tokens.ts";
import { loadBase } from "../db/bases.ts";
import { latestReports } from "../db/reports.ts";
import { csv } from "../env.ts";
import { HttpError, json } from "../http.ts";
import { noteLand } from "./lands.ts";
import { authenticate, authenticateMember, authenticateToken, type Ctx } from "./context.ts";
import { bestEffort, viewerFor, viewerOf } from "./viewer.ts";

/** GET /v1/map — the account's server map as they see it. Places their base on first visit. */
export const getMap = async (ctx: Ctx): Promise<Response> => {
  const { account, membership } = await authenticateMember(ctx);
  const viewer = viewerOf(account, membership);
  const stored = await loadBase(ctx.env.DB, account.id);
  const seen = stored === null ? viewer : { ...viewer, look: campLook(stored.state.levels.hq) };
  // The first load carries the landmarks; the socket's snapshots never do.
  const map = await ctx.deps.map(ctx.env, account.server).view(seen, ctx.now, true);
  const own = map.bases.find((b) => b.mine);
  if (own !== undefined) await bestEffort("land", () => noteLand(ctx, account, landAt(map.terrainSeed, own.x, own.y, map.size)));
  return json(map);
};

/** GET /v1/reports — the latest battle reports, newest first. */
export const getReports = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  return json({ reports: await latestReports(ctx.env.DB, account.id), now: ctx.now });
};

/**
 * GET /v1/map/ws — the live map. The token comes as a subprotocol (see `protocolToken`).
 * CORS does not apply to WebSockets, so a browser Origin is checked here; native clients send none.
 */
export const connectMap = async (ctx: Ctx): Promise<Response> => {
  if (ctx.req.headers.get("upgrade")?.toLowerCase() !== "websocket") throw new HttpError("upgrade_required");
  const origin = ctx.req.headers.get("origin");
  if (origin !== null && !csv(ctx.env.ALLOWED_ORIGINS).includes(origin)) throw new HttpError("forbidden");
  const { account } = await authenticateToken(ctx, protocolToken(ctx.req));
  const { viewer } = await viewerFor(ctx, account);
  return ctx.deps.map(ctx.env, account.server).connect(ctx.req, viewer, ctx.now);
};

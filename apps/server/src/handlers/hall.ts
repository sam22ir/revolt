import { eraTimeline, HALL_BOARDS, type HallEntryView, type HallResponse } from "@revolt/rules";
import { badgesOf, freezeHall, hallFrozenAt, loadHall } from "../db/hall.ts";
import { serverOpenedAt } from "../db/servers.ts";
import { json } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";

/**
 * GET /v1/hall — the Hall of Heroes: who led each board when the viewer's server left the colonial era, and the viewer's
 * badges from earlier servers. Closed until the server is in the modern era; the first request after that freezes the
 * lists (the daily cleanup does it too, for servers nobody opens).
 */
export const getHall = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const db = ctx.env.DB;
  const timeline = eraTimeline(await serverOpenedAt(db, account.server), ctx.now);
  const myBadges = await badgesOf(db, account.id);
  if (timeline.era !== "modern") return json({ open: false, frozenAt: null, boards: {}, myBadges, now: ctx.now } satisfies HallResponse);
  let frozenAt = await hallFrozenAt(db, account.server);
  if (frozenAt === null) {
    await freezeHall(db, account.server, ctx.now);
    frozenAt = await hallFrozenAt(db, account.server);
  }
  const rows = await loadHall(db, account.server);
  const boards: Record<string, HallEntryView[]> = {};
  for (const b of HALL_BOARDS) boards[b] = rows.filter((r) => r.board === b).map((r) => ({ rank: r.rank, name: r.name, score: r.score, mine: b !== "alliance" && b !== "territory" && r.name === account.handle }));
  return json({ open: true, frozenAt, boards, myBadges: await badgesOf(db, account.id), now: ctx.now } satisfies HallResponse);
};

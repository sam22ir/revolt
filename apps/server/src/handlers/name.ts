import { canChangeName, nextNameChangeAt, validatePlayerName, type PlayerNameReason } from "@revolt/rules";
import { findAccountById, renameAccount } from "../db/accounts.ts";
import { HttpError, json, readJson } from "../http.ts";
import { accountView, authenticate, type Ctx } from "./context.ts";
import { bestEffort, viewerFor } from "./viewer.ts";

const refuse = (ctx: Ctx, reason: PlayerNameReason, nameChangeAt?: number): Response =>
  json({ ok: false, reason, ...(nameChangeAt === undefined ? {} : { nameChangeAt }), now: ctx.now });

/**
 * POST /v1/account/name `{ name }` — the player chooses their public name, which replaces their random handle
 * everywhere (map, alliance, leaderboards). The first choice is free; then one change a week. Choosing the name the
 * player already has (same spelling) changes nothing and costs nothing.
 */
export const postName = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const checked = validatePlayerName((await readJson(ctx.req)).name);
  if (!checked.ok) return refuse(ctx, checked.reason);
  if (checked.name === account.handle) return json({ ok: true, account: accountView(account), now: ctx.now });
  if (!canChangeName(account.nameChangedAt, ctx.now)) return refuse(ctx, "too_soon", nextNameChangeAt(account.nameChangedAt));
  const r = await renameAccount(ctx.env.DB, { id: account.id, name: checked.name, now: ctx.now, prevChangedAt: account.nameChangedAt });
  if (r === "taken") return refuse(ctx, "name_taken");
  const renamed = await findAccountById(ctx.env.DB, account.id);
  if (renamed === null) throw new HttpError("unauthorized");
  if (r === "stale") return refuse(ctx, "too_soon", nextNameChangeAt(renamed.nameChangedAt));
  // The database is the truth; the map's copy of the name and the open chat sockets follow, best effort.
  const { viewer, membership } = await viewerFor(ctx, renamed);
  await bestEffort("map rename", () => ctx.deps.map(ctx.env, renamed.server).setAlliance(viewer, ctx.now));
  if (membership !== null) {
    const room = ctx.deps.room(ctx.env, membership.allianceId);
    await bestEffort("room rename", () => room.renamed(renamed.id, renamed.handle));
    await bestEffort("room notify", () => room.notify("members_changed"));
  }
  return json({ ok: true, account: accountView(renamed), now: ctx.now });
};

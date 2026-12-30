import { findAccountByHandle } from "../db/accounts.ts";
import { findMembership } from "../db/alliances.ts";
import { blockStatement, loadBlocked, reportStatements, unblockStatement } from "../db/chat-safety.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";

const answer = async (ctx: Ctx, accountId: string): Promise<Response> => json({ ok: true, blocked: await loadBlocked(ctx.env.DB, accountId), now: ctx.now });

/** POST /v1/chat/block `{ handle, block }` — stops (or starts again) showing a player's messages to this one. The other is not told. */
export const postChatBlock = async (ctx: Ctx): Promise<Response> => {
  const { handle, block } = await readJson(ctx.req);
  if (typeof handle !== "string" || handle.length === 0 || handle.length > 32 || typeof block !== "boolean") throw new HttpError("bad_request");
  const { account } = await authenticate(ctx);
  const other = await findAccountByHandle(ctx.env.DB, account.server, handle);
  if (other === null || other.id === account.id) return json({ ok: false, reason: "target_not_found", now: ctx.now });
  const db = ctx.env.DB;
  await db.batch([block ? blockStatement(db, account.id, other.id, ctx.now) : unblockStatement(db, account.id, other.id)]);
  return answer(ctx, account.id);
};

/**
 * POST /v1/chat/report `{ id }` — reports a message of the player's own alliance chat. Its words come from the room, never from the phone.
 * The author is then also blocked for the reporter; enough different reporters silence them for a while.
 */
export const postChatReport = async (ctx: Ctx): Promise<Response> => {
  const { id } = await readJson(ctx.req);
  if (typeof id !== "number" || !Number.isInteger(id) || id < 1) throw new HttpError("bad_request");
  const { account } = await authenticate(ctx);
  const db = ctx.env.DB;
  const m = await findMembership(db, account.id);
  if (m === null) return json({ ok: false, reason: "not_member", now: ctx.now });
  const message = await ctx.deps.room(ctx.env, m.allianceId).message(id);
  const author = message === null ? null : await findAccountByHandle(db, account.server, message.handle);
  if (message === null || author === null || author.id === account.id) return json({ ok: false, reason: "message_gone", now: ctx.now });
  await db.batch([...reportStatements(db, { reporterId: account.id, allianceId: m.allianceId, messageId: id, authorId: author.id, text: message.text, now: ctx.now }), blockStatement(db, account.id, author.id, ctx.now)]);
  return answer(ctx, account.id);
};

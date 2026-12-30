import { deleteAccount } from "../cleanup.ts";
import { HttpError, json, readJson } from "../http.ts";
import { removeFromWorld } from "../scheduled.ts";
import { authenticate, type Ctx } from "./context.ts";

/**
 * POST /v1/account/delete `{ confirm: "delete" }` — the player deletes their account: the camp on the map, the base, heroes, purchases,
 * messages' reports and blocks, the Google link and every session. An alliance they led passes to its next member, or ends with them.
 * It cannot be undone.
 */
export const postAccountDelete = async (ctx: Ctx): Promise<Response> => {
  if ((await readJson(ctx.req)).confirm !== "delete") throw new HttpError("bad_request");
  const { account } = await authenticate(ctx);
  await deleteAccount(ctx.env.DB, account, removeFromWorld(ctx.env, ctx.deps, ctx.now));
  return json({ ok: true, now: ctx.now });
};

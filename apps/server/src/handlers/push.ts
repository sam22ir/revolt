import { saveToken } from "../db/push.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";

const MAX_TOKEN = 4096;
const LOCALES = ["en", "fr", "ar"];

/** POST /v1/push/register `{ token, locale }` — the device's push token, so the era announcements can reach it. */
export const postPushRegister = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const b = await readJson(ctx.req);
  if (typeof b.token !== "string" || b.token.length === 0 || b.token.length > MAX_TOKEN) throw new HttpError("bad_request");
  const locale = typeof b.locale === "string" && LOCALES.includes(b.locale) ? b.locale : "en";
  await saveToken(ctx.env.DB, b.token, account.id, account.server, locale, ctx.now);
  return json({ ok: true, now: ctx.now });
};

import { DEFAULT_BACKGROUND, ERA_TRANSITION_MS, isBackgroundId, PREVIEW_SERVER_PREFIX } from "@revolt/rules";
import { forgetAnnouncements } from "../db/push.ts";
import { HttpError, json, readJson } from "../http.ts";
import type { Ctx } from "./context.ts";
import { newGuest } from "./guest.ts";

const DEFAULT_JUMP_IN_MS = 2 * 60_000;
const MAX_JUMP_IN_MS = 30 * 86_400_000;

const sameToken = (a: string, b: string): boolean => {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
};

/**
 * POST /v1/admin/era-preview `{ background?, slot?, jumpInMs? }` with `Authorization: Bearer <ADMIN_TOKEN>`.
 * A safe way to watch the era jump: it (re)opens the private server `preview-<background>-<slot>` so that its jump comes
 * `jumpInMs` from now (2 minutes by default; 0 = already jumped), forgets what that server announced, and creates a fresh
 * guest account on it. Players are never placed on a preview server and a real server's date cannot be changed here.
 * Without `ADMIN_TOKEN` configured the route does not exist (404).
 */
export const postEraPreview = async (ctx: Ctx): Promise<Response> => {
  const secret = ctx.env.ADMIN_TOKEN;
  if (secret === undefined || secret.length < 16) throw new HttpError("not_found");
  const given = /^Bearer (.+)$/.exec(ctx.req.headers.get("authorization") ?? "")?.[1] ?? "";
  if (!sameToken(given, secret)) throw new HttpError("unauthorized");
  const b = await readJson(ctx.req);
  const background = b.background === undefined ? DEFAULT_BACKGROUND : b.background;
  if (!isBackgroundId(background)) throw new HttpError("bad_request");
  const slot = b.slot === undefined ? 1 : b.slot;
  if (typeof slot !== "number" || !Number.isInteger(slot) || slot < 1 || slot > 99) throw new HttpError("bad_request");
  const jumpInMs = b.jumpInMs === undefined ? DEFAULT_JUMP_IN_MS : b.jumpInMs;
  if (typeof jumpInMs !== "number" || !Number.isFinite(jumpInMs) || jumpInMs < -MAX_JUMP_IN_MS || jumpInMs > MAX_JUMP_IN_MS) throw new HttpError("bad_request");
  const server = `${PREVIEW_SERVER_PREFIX}${background}-${slot}`;
  const openedAt = Math.floor(ctx.now + jumpInMs - ERA_TRANSITION_MS);
  await ctx.env.DB.prepare("INSERT INTO servers (id, opened_at) VALUES (?, ?) ON CONFLICT (id) DO UPDATE SET opened_at = excluded.opened_at").bind(server, openedAt).run();
  await forgetAnnouncements(ctx.env.DB, server);
  const guest = await newGuest(ctx, background, server, {});
  const made = (await guest.json()) as Record<string, unknown>;
  return json({ ...made, server, openedAt, transitionAt: openedAt + ERA_TRANSITION_MS }, 201);
};

import { createNewBaseState, DEFAULT_BACKGROUND, FINISHED_GUIDE, importM1Save, isBackgroundId, isBaseState, isPreviewServer, migrateBaseState, START_GUIDE, type BackgroundId } from "@revolt/rules";
import { hashToken, newToken } from "../auth/tokens.ts";
import { ipBucket } from "../client-ip.ts";
import { insertAccount, withNewHandle } from "../db/accounts.ts";
import { insertBase } from "../db/bases.ts";
import { takeGuestSlot } from "../db/guest-rate.ts";
import { recordServerOpened, serverForNewAccount } from "../db/servers.ts";
import { insertSession } from "../db/sessions.ts";
import { guestLimitPerHour } from "../env.ts";
import { modernEraOpen } from "../era.ts";
import { HttpError, json, readJson } from "../http.ts";
import { accountView, type Ctx } from "./context.ts";
import { openLands } from "./lands.ts";

/**
 * POST /v1/guest — `{ background?, importSave? }` creates a guest account and session for a new device.
 * `background` ("algeria" by default) picks the revolution and the land the camp starts in, once and for good (GDD §2.2).
 * A pre-M2 local save may be imported here, and only here, and only into Algeria (it predates Vietnam);
 * it is bounded by `importM1Save`.
 * Limited per client IP per hour, checked before the body is read.
 */
export const createGuest = async (ctx: Ctx): Promise<Response> => {
  const bucket = await hashToken(`guest:${ipBucket(ctx.req)}`);
  if (!(await takeGuestSlot(ctx.env.DB, bucket, ctx.now, guestLimitPerHour(ctx.env)))) throw new HttpError("rate_limited");
  const body = await readJson(ctx.req);
  const background = body.background === undefined ? DEFAULT_BACKGROUND : body.background;
  if (!isBackgroundId(background) || !openLands(ctx.env).includes(background)) throw new HttpError("bad_request");
  const server = await serverForNewAccount(ctx.env.DB, ctx.now, !modernEraOpen(ctx.env, background));
  return newGuest(ctx, background, server, body);
};

/** Creates the guest account, base and session on `server` and answers 201. `body` may carry an `importSave` (Algeria's first server only). */
export const newGuest = async (ctx: Ctx, background: BackgroundId, server: string, body: Record<string, unknown>): Promise<Response> => {
  // Saves from M1 predate the barracks and troops; migrate before the shape check.
  const imported = background === DEFAULT_BACKGROUND && !isPreviewServer(server) && "importSave" in body && isBaseState(migrateBaseState(body.importSave));
  const state = imported ? importM1Save(body.importSave, ctx.now) : createNewBaseState(ctx.now);
  const id = crypto.randomUUID();
  const token = newToken();
  const db = ctx.env.DB;
  const session = await insertSession(db, token, id, ctx.now);
  const handle = await withNewHandle(async (h) => {
    await db.batch([insertAccount(db, { id, handle: h, now: ctx.now, server, home: background, importedM1: imported }), insertBase(db, id, state, ctx.now, imported ? FINISHED_GUIDE : START_GUIDE), session, recordServerOpened(db, server, ctx.now)]);
    return h;
  });
  ctx.deps.analytics.track("guest_created", { background });
  const account = accountView({ id, googleSub: null, googleEmail: null, server, home: background, land: background, shelterUntil: 0, landMovedAt: null, handle, nameChangedAt: null });
  return json({ token, account, state, guide: imported ? FINISHED_GUIDE : START_GUIDE, now: ctx.now, imported }, 201);
};

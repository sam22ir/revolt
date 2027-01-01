import { loadWorld } from "../db/liberations.ts";
import {
  advance,
  lessonBonus,
  helpMs,
  missionTick,
  helpableJob,
  isHelpKind,
  MAX_HELPS_PER_REQUEST,
  reduceJob,
  type AllianceBlockReason,
  type BaseState,
  type HelpKind,
  type HelpRequestView,
  type World,
} from "@revolt/rules";
import { findAccountById, type Account } from "../db/accounts.ts";
import { memberCount, type Membership } from "../db/alliances.ts";
import { loadBase, saveBaseStatement } from "../db/bases.ts";
import { isUniqueViolation } from "../db/db.ts";
import { findRequest, listOpenRequests } from "../db/help.ts";
import { writeTicks } from "../db/missions.ts";
import { HttpError, json, readJson } from "../http.ts";
import { companionsOf } from "./alliance-view.ts";
import { authenticateMember, type Ctx } from "./context.ts";
import { bestEffort } from "./viewer.ts";

const refuse = (ctx: Ctx, reason: AllianceBlockReason): Response => json({ ok: false, reason, now: ctx.now });

const ATTEMPTS = 3;
/** Requests one "help everyone" answers: each takes several queries, and one Worker call may only make so many. The phone asks again for the rest. */
const HELP_ALL_MAX = 5;

/** A failed CHECK on `batch_assert` is how a batch says "a condition I rely on changed": nothing was written. */
const isAssertFailure = (e: unknown): boolean => e instanceof Error && /CHECK constraint failed/i.test(e.message);

const notifyHelp = (ctx: Ctx, allianceId: string): Promise<void> =>
  bestEffort("room notify", () => ctx.deps.room(ctx.env, allianceId).notify("help_changed"));

/** One help on the running job, stronger with the helped player's messengers and their alliance's many hands. */
const helpOnce = (state: BaseState, kind: HelpKind, now: number): { state: BaseState; changed: boolean } => {
  const job = helpableJob(state, kind, now);
  return job === null ? { state, changed: false } : reduceJob(state, kind, helpMs(job, lessonBonus(state, "help_time")), now);
};

/**
 * POST /v1/help/request `{ kind }` — asks the alliance to speed up a running job. The computer-run camps that keep a small alliance
 * company lend their hand at once, in the same batch.
 */
export const postHelpRequest = async (ctx: Ctx): Promise<Response> => {
  const { kind } = await readJson(ctx.req);
  const { account, membership: m } = await authenticateMember(ctx);
  if (!isHelpKind(kind)) throw new HttpError("bad_request");
  const db = ctx.env.DB;
  if (m === null) return refuse(ctx, "not_member");
  const [world, companions, first] = await Promise.all([
    loadWorld(db, account.server),
    memberCount(db, m.allianceId).then(async (n) => (await companionsOf(ctx, account, m, n)).length),
    loadBase(db, account.id),
  ]);
  for (let attempt = 0; attempt < ATTEMPTS; attempt++) {
    const stored = attempt === 0 ? first : await loadBase(db, account.id);
    if (stored === null) throw new HttpError("not_found");
    let state = advance(stored.state, ctx.now, world);
    const job = helpableJob(state, kind, ctx.now);
    if (job === null) return refuse(ctx, "no_job");
    let helps = 0;
    for (let i = 0; i < Math.min(companions, MAX_HELPS_PER_REQUEST); i++) {
      const r = helpOnce(state, kind, ctx.now);
      if (!r.changed) break;
      state = r.state;
      helps += 1;
    }
    const endsAt = helpableJob(state, kind, 0)?.endsAt ?? job.endsAt;
    const id = crypto.randomUUID();
    try {
      await db.batch([
        db.prepare("INSERT INTO help_requests (id, account_id, kind, job_started_at, ends_at, created_at, helps) VALUES (?, ?, ?, ?, ?, ?, ?)").bind(id, account.id, kind, job.startedAt, endsAt, ctx.now, helps),
        ...(helps === 0
          ? []
          : [
              saveBaseStatement(db, account.id, state, stored.version, ctx.now),
              db.prepare("INSERT INTO batch_assert (ok) SELECT 0 WHERE (SELECT version FROM bases WHERE account_id = ?) IS NOT ?").bind(account.id, stored.version + 1),
            ]),
      ]);
    } catch (e) {
      if (isUniqueViolation(e)) return refuse(ctx, "already_requested");
      if (isAssertFailure(e)) continue;
      throw e;
    }
    ctx.later("room notify", () => notifyHelp(ctx, m.allianceId));
    const request: HelpRequestView = { id, handle: account.handle, kind, endsAt, helps, maxHelps: MAX_HELPS_PER_REQUEST, mine: true, helped: false };
    return json({ ok: true, request, ...(helps === 0 ? {} : { state }), now: ctx.now });
  }
  throw new HttpError("conflict");
};

type Given = { readonly ok: true; readonly request: Omit<HelpRequestView, "handle"> & { readonly accountId: string } } | { readonly ok: false; readonly reason: AllianceBlockReason };

/**
 * Shortens a member's running job by one help, once per helper.
 * The helper's record, the request's count and the requester's base change in one D1 batch. An UPDATE that matches no
 * row does not abort a batch, so a final assertion rolls everything back unless BOTH updates were this batch's own
 * (not merely values another concurrent batch happened to produce). On such a conflict the request is read again.
 */
const give = async (ctx: Ctx, account: Account, m: Membership, world: World, requestId: string): Promise<Given> => {
  const db = ctx.env.DB;
  const no = (reason: AllianceBlockReason): Given => ({ ok: false, reason });

  for (let attempt = 0; attempt < ATTEMPTS; attempt++) {
    const req = await findRequest(db, requestId);
    // Another alliance's request, or one whose owner left, is "gone" to this player.
    if (req === null || req.allianceId !== m.allianceId || req.endsAt <= ctx.now) return no("request_gone");
    if (req.accountId === account.id) return no("own_request");
    if (req.helps >= MAX_HELPS_PER_REQUEST) return no("help_full");
    const base = await loadBase(db, req.accountId);
    if (base === null) return no("request_gone");
    const advanced = advance(base.state, ctx.now, world);
    const job = helpableJob(advanced, req.kind, ctx.now);
    // The job the request was made for must still be the running one.
    if (job === null || job.startedAt !== req.jobStartedAt) return no("request_gone");
    const reduced = helpOnce(advanced, req.kind, ctx.now);
    if (!reduced.changed) return no("request_gone");
    const endsAt = helpableJob(reduced.state, req.kind, 0)?.endsAt ?? req.endsAt;
    try {
      await db.batch([
        // A second help from the same player violates the primary key, which aborts the batch.
        db.prepare("INSERT INTO help_given (request_id, helper_id) VALUES (?, ?)").bind(req.id, account.id),
        // Wins only if nobody else helped since we read `helps`; marks the request as ours.
        db
          .prepare("UPDATE help_requests SET helps = helps + 1, ends_at = ?, last_helper = ? WHERE id = ? AND helps = ?")
          .bind(endsAt, account.id, req.id, req.helps),
        // Applies only if the request update above was ours, and only to the version of the base we read.
        db
          .prepare(
            `UPDATE bases SET state = ?, version = version + 1, updated_at = ?
             WHERE account_id = ? AND version = ? AND (SELECT last_helper FROM help_requests WHERE id = ?) = ?`,
          )
          .bind(JSON.stringify(reduced.state), ctx.now, req.accountId, base.version, req.id, account.id),
        // All or nothing: `changes()` is the base update just above, and the marker proves the request update was ours.
        // A row is written only when this fails (and the CHECK then rolls the batch back), so the table stays empty.
        // `IS NOT 1` counts a missing row (NULL) as a failure too, which `NOT (...)` would not.
        db
          .prepare(`INSERT INTO batch_assert (ok) SELECT 0 WHERE (changes() = 1 AND (SELECT last_helper FROM help_requests WHERE id = ?) = ?) IS NOT 1`)
          .bind(req.id, account.id),
      ]);
    } catch (e) {
      if (isUniqueViolation(e)) return no("already_helped");
      if (isAssertFailure(e)) continue;
      throw e;
    }
    ctx.later("mission ticks", () =>
      writeTicks(db, account.id, [missionTick(account.home, ctx.now, "helps_given", `help:${req.id}`, 1)], ctx.now),
    );
    return { ok: true, request: { id: req.id, accountId: req.accountId, kind: req.kind, endsAt, helps: req.helps + 1, maxHelps: MAX_HELPS_PER_REQUEST, mine: false, helped: true } };
  }
  throw new HttpError("conflict");
};

/** POST /v1/help/give `{ requestId }` — one help for one member's job. */
export const postHelpGive = async (ctx: Ctx): Promise<Response> => {
  const requestId = (await readJson(ctx.req)).requestId;
  const { account, membership: m } = await authenticateMember(ctx);
  if (typeof requestId !== "string" || requestId.length === 0 || requestId.length > 64) throw new HttpError("bad_request");
  if (m === null) return refuse(ctx, "not_member");
  const r = await give(ctx, account, m, await loadWorld(ctx.env.DB, account.server), requestId);
  if (!r.ok) return refuse(ctx, r.reason);
  ctx.later("room notify", () => notifyHelp(ctx, m.allianceId));
  const { accountId, ...request } = r.request;
  return json({ ok: true, request: { ...request, handle: (await findAccountById(ctx.env.DB, accountId))?.handle ?? "" }, now: ctx.now });
};

/** POST /v1/help/all — helps every open request the player has not helped yet, HELP_ALL_MAX at a time. `left` says how many still wait. */
export const postHelpAll = async (ctx: Ctx): Promise<Response> => {
  const { account, membership: m } = await authenticateMember(ctx);
  const db = ctx.env.DB;
  if (m === null) return refuse(ctx, "not_member");
  const [all, world] = await Promise.all([listOpenRequests(db, m.allianceId, account.id, ctx.now), loadWorld(db, account.server)]);
  const open = all.filter((r) => !r.mine && !r.helped && r.helps < r.maxHelps);
  if (open.length === 0) return refuse(ctx, "no_help_open");
  let helped = 0;
  // One after the other: two requests can be the same member's, and each changes their base.
  for (const r of open.slice(0, HELP_ALL_MAX)) if ((await give(ctx, account, m, world, r.id)).ok) helped += 1;
  if (helped > 0) ctx.later("room notify", () => notifyHelp(ctx, m.allianceId));
  return json({ ok: true, helped, left: Math.max(0, open.length - HELP_ALL_MAX), help: await listOpenRequests(db, m.allianceId, account.id, ctx.now), now: ctx.now });
};

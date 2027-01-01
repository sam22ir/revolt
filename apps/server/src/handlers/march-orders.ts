import { crewLeaves, hastenMarch, NO_WORLD, turnMarch, withdrawWorkers, type BaseState, type MarchState } from "@revolt/rules";
import type { Account } from "../db/accounts.ts";
import type { Membership } from "../db/alliances.ts";
import { BaseLedger, buildingsOf, commitPlanned, crewStatements, loadVillage } from "../db/alliance-buildings.ts";
import { loadBase } from "../db/bases.ts";
import type { DbStatement } from "../db/db.ts";
import { HttpError, json } from "../http.ts";
import { notifyBuildings } from "./alliance-view.ts";
import type { Ctx } from "./context.ts";
import { viewerOf } from "./viewer.ts";

export type MarchOrder = "hasten" | "recall";

/**
 * An order to one of the player's marches that is already out: hurry (it spends the rare speed-up), or come home. Most marches are the
 * map's to move; soldiers building for the alliance are kept with its buildings until the work is done, so their order is carried out here.
 */
export const marchOrder = async (ctx: Ctx, account: Account, m: Membership | null, order: MarchOrder, id: string): Promise<Response> => {
  const stored = await loadBase(ctx.env.DB, account.id);
  if (stored === null) throw new HttpError("not_found");
  const march = stored.state.marches.find((x) => x.id === id);
  if (march?.work !== undefined && march.outcome === null && m !== null) return crewOrder(ctx, account, m, order, march);
  const map = ctx.deps.map(ctx.env, account.server);
  const r = await (order === "hasten" ? map.hasten(viewerOf(account, m), id, ctx.now) : map.turn(viewerOf(account, m), id, ctx.now));
  if ("error" in r) throw new HttpError(r.error);
  return json({ ...r, now: ctx.now });
};

const crewOrder = async (ctx: Ctx, account: Account, m: Membership, order: MarchOrder, march: MarchState): Promise<Response> => {
  const db = ctx.env.DB;
  const { id } = march;
  let answer: { readonly ok: boolean; readonly reason?: string; readonly state: BaseState } | null = null;
  await commitPlanned(async () => {
    const ledger = new BaseLedger(db, ctx.now, { [account.id]: account.server });
    const [base, village] = await Promise.all([ledger.get(account.id), loadVillage(db, m.allianceId)]);
    if (base === null) throw new HttpError("not_found");
    const change = async (r: { readonly ok: true; readonly state: BaseState } | { readonly ok: false; readonly reason: string; readonly state: BaseState }, rows: () => DbStatement[]): Promise<DbStatement[]> => {
      answer = r;
      if (!r.ok) return [];
      await ledger.change(account.id, () => r.state);
      return [...rows(), ...ledger.statements()];
    };
    if (order === "hasten") {
      const r = hastenMarch(base, id, ctx.now, NO_WORLD);
      return change(r, () => (r.ok && r.march !== null ? [db.prepare("UPDATE alliance_worker_marches SET depart_at = ?, arrive_at = ? WHERE id = ? AND delivered = 0").bind(r.march.departAt, r.march.arriveAt, id)] : []));
    }
    const gone = db.prepare("DELETE FROM alliance_worker_marches WHERE id = ?").bind(id);
    const crew = village.crews.find((c) => c.id === id);
    if (crew === undefined || !crew.delivered) return change(turnMarch(base, id, ctx.now, NO_WORLD), () => [gone]);
    // At work: they leave what they did behind them, and the building waits for the next ones.
    const before = village.builds.find((b) => b.building === crew.building);
    const after = withdrawWorkers(buildingsOf(village, { x: 0, y: 0 }), crew.building, crew.count, ctx.now).builds.find((b) => b.building === crew.building);
    return change({ ok: true, state: crewLeaves(base, id, ctx.now) }, () => [gone, ...(before === undefined || after === undefined || before === after ? [] : crewStatements(db, m.allianceId, before, after))]);
  }, db);
  if (answer === null) throw new HttpError("conflict");
  notifyBuildings(ctx, m.allianceId);
  return json({ ...(answer as object), now: ctx.now });
};

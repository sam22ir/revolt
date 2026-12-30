import { kindModifier, expeditionTroops, bestMarch, isTactic, NO_BATTLE_MODIFIER, npcLevel, postureOf, tacticModifier, advance, combineModifiers, lessonBonus, battleOdds, checkLoadout, forecastFor, heroBattleModifier, parseHeroLoadout, parseTroops, snapshotHeroes, veteranModifier, type BestMarchView, type ScoutView } from "@revolt/rules";
import { loadBase } from "../db/bases.ts";
import { loadWorld } from "../db/liberations.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";

/**
 * POST /v1/scout `{ level, troops, heroes?, target?, tactic? }` — the watchtower's forecast for sending `troops` (and heroes the player owns) at an NPC
 * of `level`. NPC strength by level is public data, so the level is taken from the request; nothing here changes any state. Heroes
 * the player does not own, or that are away, are refused like a march would refuse them.
 */
export const postScout = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const b = await readJson(ctx.req);
  const troops = parseTroops(b.troops);
  const rawHeroes = b.heroes ?? null;
  const tactic = isTactic(b.tactic) ? b.tactic : undefined;
  // The target's id says how it stands (public, like its level); without one the forecast is for an even fight.
  const kind = typeof b.level === "number" ? npcLevel(b.level)?.kind : undefined;
  const posture = typeof b.target === "string" && b.target.length <= 64 && kind !== undefined ? postureOf(b.target, kind) : undefined;
  const loadout = rawHeroes === null ? null : parseHeroLoadout(rawHeroes);
  if (typeof b.level !== "number" || !Number.isInteger(b.level) || troops === null || (rawHeroes !== null && loadout === null)) throw new HttpError("bad_request");
  const stored = await loadBase(ctx.env.DB, account.id);
  if (stored === null) throw new HttpError("not_found");
  const state = advance(stored.state, ctx.now, await loadWorld(ctx.env.DB, account.server));
  if (loadout !== null) {
    const reason = checkLoadout(state, loadout);
    if (reason !== null) return json({ ok: false, reason, now: ctx.now });
  }
  const heroes = heroBattleModifier(loadout === null ? undefined : snapshotHeroes(state.heroes, loadout), tactic);
  const modifier = combineModifiers(combineModifiers(heroes, posture === undefined ? NO_BATTLE_MODIFIER : combineModifiers(tacticModifier(tactic, posture), kindModifier(posture))), veteranModifier(state, troops.infantry));
  const odds = battleOdds(troops, b.level, modifier);
  const body: ScoutView = { forecast: odds === null ? null : forecastFor(odds, state.levels.watchtower + lessonBonus(state, "forecast_levels")), watchtower: state.levels.watchtower, now: ctx.now };
  return json(body);
};

/**
 * POST /v1/scout/best `{ level, target }` — the march the lookouts advise against that target (rules `bestMarch`): the plan, the heroes at
 * home and how many fighters, with the watchtower's forecast for it. Advice only: nothing changes, and the march is checked again when sent.
 */
export const postScoutBest = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const b = await readJson(ctx.req);
  const kind = typeof b.level === "number" && Number.isInteger(b.level) ? npcLevel(b.level)?.kind : undefined;
  if (typeof b.level !== "number" || kind === undefined || typeof b.target !== "string" || b.target.length > 64) throw new HttpError("bad_request");
  const stored = await loadBase(ctx.env.DB, account.id);
  if (stored === null) throw new HttpError("not_found");
  const camp = advance(stored.state, ctx.now, await loadWorld(ctx.env.DB, account.server));
  // From the expedition camp, only those in its tents can go.
  const state = b.tents === true ? { ...camp, troops: expeditionTroops(camp) } : camp;
  const best = bestMarch(state, account.home, b.level, postureOf(b.target, kind));
  if (best === null) throw new HttpError("bad_request");
  const tower = state.levels.watchtower;
  const body: BestMarchView = {
    tactic: best.tactic,
    heroes: best.heroes,
    troops: best.troops,
    needed: best.needed,
    forecast: best.odds === null ? null : forecastFor(best.odds, tower + lessonBonus(state, "forecast_levels")),
    watchtower: tower,
    now: ctx.now,
  };
  return json(body);
};

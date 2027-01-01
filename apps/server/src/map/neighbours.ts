import {
  CALL_EVERY_MS,
  CALL_FIRST_MS,
  CALL_REACH,
  CALL_WAITS_MS,
  callLevel,
  FRIEND_CAMPS,
  FRIEND_FROM,
  FRIEND_REACH,
  FRIEND_SHARE,
  grownAt,
  GROWTH_PER_RESCUE,
  GROWTH_PER_WIN,
  helpsGiven,
  HURT_MS,
  LOSS_PER_RAID,
  NEIGHBOUR_ALLIES,
  NEIGHBOUR_HUNT,
  NEIGHBOUR_LEAST,
  NEIGHBOUR_LEVEL_FROM,
  NEIGHBOUR_NAMES,
  NEIGHBOUR_REACH,
  NEIGHBOUR_REGIONS,
  NEIGHBOUR_REST_MS,
  NEIGHBOUR_SIEGE_EVERY_MS,
  neighbourCount,
  neighbourFighters,
  neighbourLevel,
  neighbourLook,
  neighbourParty,
  NEIGHBOURS_EACH,
  neighbourTarget,
  NPC_RESPAWN_MS,
  planMarch,
  npcSpan,
  tilesApart,
  ZERO_TROOPS,
  type BaseState,
  type CompanionView,
  type MapPoint,
  type NeighboursView,
} from "@revolt/rules";
import type { MapSql } from "./map-sql.ts";

/** What the map lends its neighbours: ground to stand on, and the taking of a fortress. */
export interface NeighbourPorts {
  readonly sql: MapSql;
  readonly random: () => number;
  readonly newId: () => string;
  /** A free place for something `span` squares across (a camp without it), `least` to `reach` tiles from `at`, or anywhere without `at`; null when there is none. */
  readonly place: (at: MapPoint | null, least: number, reach: number, span?: number) => MapPoint | null;
  /** The fortress of `region` falls to the computer-run alliance `ally`. */
  readonly take: (region: number, npcId: string, ally: number, t: number) => Promise<void>;
}

/** What the neighbours changed on the map: targets gone and targets new (by id). `whole` when the whole map must be sent. */
export interface NeighbourChange {
  changed: boolean;
  whole: boolean;
  readonly gone: string[];
  readonly added: string[];
}

interface Camp extends MapPoint {
  readonly id: string;
  readonly name: number;
  readonly ally: number;
  readonly grown: number;
  readonly since: number;
  readonly next_at: number;
  readonly hurt_until: number;
}

interface Column {
  readonly id: string;
  readonly camp: string;
  readonly ally: number;
  readonly npc_id: string;
  readonly from_x: number;
  readonly from_y: number;
  readonly to_x: number;
  readonly to_y: number;
  readonly troops: number;
  readonly depart_at: number;
  readonly arrive_at: number;
  readonly return_at: number;
  readonly siege: number | null;
}

const SCHEMA = [
  `CREATE TABLE IF NOT EXISTS neighbours (id TEXT PRIMARY KEY, name INTEGER NOT NULL, ally INTEGER NOT NULL, x INTEGER NOT NULL, y INTEGER NOT NULL,
     grown REAL NOT NULL, since INTEGER NOT NULL, next_at INTEGER NOT NULL, hurt_until INTEGER NOT NULL)`,
  // `siege` is the region whose fortress the column goes for; `rally_id` the players' rally it joins; both null on an ordinary march.
  `CREATE TABLE IF NOT EXISTS neighbour_marches (id TEXT PRIMARY KEY, camp TEXT NOT NULL, ally INTEGER NOT NULL, npc_id TEXT NOT NULL,
     from_x INTEGER NOT NULL, from_y INTEGER NOT NULL, to_x INTEGER NOT NULL, to_y INTEGER NOT NULL, troops INTEGER NOT NULL,
     depart_at INTEGER NOT NULL, arrive_at INTEGER NOT NULL, return_at INTEGER NOT NULL, back INTEGER NOT NULL DEFAULT 0, siege INTEGER, rally_id TEXT)`,
  // When a player's neighbours may next call for help.
  "CREATE TABLE IF NOT EXISTS neighbour_calls (account_id TEXT PRIMARY KEY, next_at INTEGER NOT NULL)",
  "CREATE TABLE IF NOT EXISTS neighbour_sieges (ally INTEGER PRIMARY KEY, next_at INTEGER NOT NULL)",
];

/** Asleep longer than this, the camps wake one by one instead of all marching at once. */
const ASLEEP_MS = 10 * 60_000;
const WAKE_WITHIN_MS = 6 * 60_000;
/** The columns of a siege arrive together, no sooner than this. */
const SIEGE_LEAST_MS = 3 * 60_000;
const SIEGE_CAMPS = 4;

/**
 * The computer-run camps of one map (GDD §4.14). They live in the map's own store and only act while somebody is looking (`watchers`): an
 * empty map sleeps, and catches up on its growth when it is next seen. Every number is from `packages/rules`.
 */
export class Neighbours {
  /** The players' camps the neighbours were last settled round. */
  private settledFor = "";

  constructor(private readonly ports: NeighbourPorts) {
    for (const s of SCHEMA) ports.sql.exec(s);
  }

  places(): MapPoint[] {
    return this.rows<MapPoint>("SELECT x, y FROM neighbours");
  }

  /** What each player sees of them. */
  view(now: number): NeighboursView {
    return {
      camps: this.camps().map((c) => {
        const level = neighbourLevel(grownAt(c.grown, c.since, now));
        return { id: c.id, name: c.name, ally: c.ally, x: c.x, y: c.y, level, look: neighbourLook(level), fighters: neighbourFighters(level), ...(c.hurt_until > now ? { hurtUntil: c.hurt_until } : {}) };
      }),
      marches: this.rows<Column>("SELECT * FROM neighbour_marches ORDER BY depart_at, id").map((m) => ({
        id: m.id,
        ally: m.ally,
        from: { x: m.from_x, y: m.from_y },
        to: { x: m.to_x, y: m.to_y },
        troops: m.troops,
        departAt: m.depart_at,
        arriveAt: m.arrive_at,
        returnAt: m.return_at,
      })),
    };
  }

  /** Gives a new player company at once, rather than at the next settle. True when a camp came, moved or left. */
  gather(t: number): boolean {
    const out: NeighbourChange = { changed: false, whole: false, gone: [], added: [] };
    this.populate(t, out);
    return out.changed;
  }

  /** Everything due by `t`: columns that arrive or are home, raiders nobody drove off, and, while someone looks, new marches and calls. */
  async settle(t: number, watchers: readonly string[]): Promise<NeighbourChange> {
    const out: NeighbourChange = { changed: false, whole: false, gone: [], added: [] };
    this.populate(t, out);
    for (const m of this.rows<Column>("SELECT * FROM neighbour_marches WHERE back = 0 AND arrive_at <= ? ORDER BY arrive_at, id", t)) await this.arrive(m, t, out);
    if (this.rows("DELETE FROM neighbour_marches WHERE back = 1 AND return_at <= ? RETURNING id", t).length > 0) out.changed = true;
    this.raidersLeave(t, out);
    if (watchers.length === 0) return out;
    this.act(t, out);
    this.besiege(t, out);
    for (const id of watchers) this.call(id, t, out);
    return out;
  }

  /** When the next of those things is due, for a map `watchers` look at; null when nothing is. */
  nextDueAt(watchers: readonly string[]): number | null {
    const due = (query: string, ...b: (string | number)[]): number | null => this.rows<{ due: number | null }>(query, ...b)[0]?.due ?? null;
    const times = [
      due("SELECT MIN(arrive_at) AS due FROM neighbour_marches WHERE back = 0"),
      due("SELECT MIN(return_at) AS due FROM neighbour_marches WHERE back = 1"),
      due("SELECT MIN(until) AS due FROM npcs WHERE camp_id IS NOT NULL AND id NOT IN (SELECT npc_id FROM marches WHERE phase IN ('pending', 'outbound'))"),
      ...(watchers.length === 0 ? [] : [due("SELECT MIN(next_at) AS due FROM neighbours"), ...watchers.map((w) => due("SELECT next_at AS due FROM neighbour_calls WHERE account_id = ?", w))]),
    ].filter((x): x is number => x !== null);
    return times.length === 0 ? null : Math.min(...times);
  }

  /** The players drove the raiders `npcId` off: the camp lives, grows, and its neighbours rest a while. Who it was, or null. */
  rescued(npcId: string, t: number): { camp: number; ally: number } | null {
    const npc = this.rows<{ camp_id: string | null }>("SELECT camp_id FROM npcs WHERE id = ?", npcId)[0];
    if (npc === undefined || npc.camp_id === null) return null;
    this.ports.sql.exec("DELETE FROM npcs WHERE id = ?", npcId);
    const camp = this.camp(npc.camp_id);
    if (camp === undefined) return null;
    this.grow(camp, GROWTH_PER_RESCUE, t);
    for (const b of this.rows<MapPoint & { account_id: string }>("SELECT account_id, x, y FROM map_bases")) {
      if (tilesApart(b, camp) <= CALL_REACH) this.ports.sql.exec("UPDATE neighbour_calls SET next_at = MAX(next_at, ?) WHERE account_id = ?", t + CALL_EVERY_MS, b.account_id);
    }
    return { camp: camp.name, ally: camp.ally };
  }

  /** The camps that march along with a rally on `npc` called by a player of standing `state`, or whose alliance the `companions` keep company: they arrive with it. Returns their fighters. */
  join(rallyId: string, npc: MapPoint & { readonly id: string }, state: Pick<BaseState, "friends">, now: number, arriveAt: number, companions: readonly string[] = []): { id: string; infantry: number }[] {
    const busy = new Set(this.rows<{ camp: string }>("SELECT camp FROM neighbour_marches").map((m) => m.camp));
    return this.camps()
      .filter((c) => (companions.includes(c.id) || helpsGiven(state, c.ally) >= FRIEND_FROM) && !busy.has(c.id) && tilesApart(c, npc) <= FRIEND_REACH && c.hurt_until <= now)
      .sort((a, b) => tilesApart(a, npc) - tilesApart(b, npc) || (a.id < b.id ? -1 : 1))
      .slice(0, Math.max(FRIEND_CAMPS, companions.length))
      .map((c) => {
        const infantry = Math.ceil(neighbourFighters(neighbourLevel(grownAt(c.grown, c.since, now))) * FRIEND_SHARE);
        const leg = this.leg(c, npc, infantry);
        this.send(c, npc, infantry, Math.max(now, arriveAt - leg), arriveAt, arriveAt + leg, { rally: rallyId });
        return { id: `neighbour:${c.id}`, infantry };
      });
  }

  /** The `count` camps nearest to `at`. */
  nearest(at: MapPoint, count: number, now: number): (CompanionView & { readonly id: string })[] {
    return this.camps()
      .sort((a, b) => tilesApart(a, at) - tilesApart(b, at) || (a.id < b.id ? -1 : 1))
      .slice(0, count)
      .map((c) => ({ id: c.id, name: c.name, level: neighbourLevel(grownAt(c.grown, c.since, now)), x: c.x, y: c.y }));
  }

  /** A rally that never left takes its friends' columns with it. */
  leave(rallyId: string): void {
    this.ports.sql.exec("DELETE FROM neighbour_marches WHERE rally_id = ?", rallyId);
  }

  /** A new world: everybody starts again. */
  clear(): void {
    for (const table of ["neighbours", "neighbour_marches", "neighbour_calls", "neighbour_sieges"]) this.ports.sql.exec(`DELETE FROM ${table}`);
    this.settledFor = "";
  }

  // --- Living ------------------------------------------------------------------------------------------------------------

  /** As many camps as the map wants, and company for every player: called again whenever a player's camp comes, goes or moves. */
  private populate(t: number, out: NeighbourChange): void {
    const real = this.rows<MapPoint & { account_id: string }>("SELECT account_id, x, y FROM map_bases ORDER BY created_at, account_id");
    const key = real.map((b) => `${b.x},${b.y}`).join(" ");
    if (key === this.settledFor) return;
    this.settledFor = key;
    const want = neighbourCount(real.length);
    let camps = this.camps();
    const busy = new Set([...this.rows<{ camp: string }>("SELECT camp FROM neighbour_marches").map((m) => m.camp), ...this.rows<{ camp: string }>("SELECT camp_id AS camp FROM npcs WHERE camp_id IS NOT NULL").map((n) => n.camp)]);
    const lonely = (c: MapPoint): number => Math.min(Number.POSITIVE_INFINITY, ...real.map((b) => tilesApart(b, c)));
    const idle = camps.filter((c) => !busy.has(c.id)).sort((a, b) => lonely(b) - lonely(a));
    for (const c of idle.slice(0, Math.max(0, camps.length - want))) {
      this.ports.sql.exec("DELETE FROM neighbours WHERE id = ?", c.id);
      out.changed = true;
    }
    camps = this.camps();
    const near = (b: MapPoint): number => camps.filter((c) => tilesApart(b, c) <= NEIGHBOUR_REACH).length;
    const settle = (at: MapPoint | null): boolean => {
      const place = this.ports.place(at, NEIGHBOUR_LEAST, NEIGHBOUR_REACH);
      if (place === null) return false;
      const taken = new Set(camps.map((c) => c.name));
      const name = this.pick(Array.from({ length: NEIGHBOUR_NAMES }, (_, i) => i).filter((i) => !taken.has(i))) ?? camps.length;
      // The alliances take turns, so each has its share of the country.
      const ally = NEIGHBOUR_ALLIES.map((_, i) => ({ i, n: camps.filter((c) => c.ally === i).length })).sort((a, b) => a.n - b.n || a.i - b.i)[0]!.i;
      // Beside a player: young camps, that grow up with them. Elsewhere of any age.
      const top = at === null ? NEIGHBOUR_LEVEL_FROM[5]! : NEIGHBOUR_LEVEL_FROM[1]!;
      this.ports.sql.exec(
        "INSERT INTO neighbours (id, name, ally, x, y, grown, since, next_at, hurt_until) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0)",
        `n${name}`, name, ally, place.x, place.y, Math.floor(this.ports.random() * top), t, t + Math.floor(this.ports.random() * WAKE_WITHIN_MS),
      );
      camps = this.camps();
      out.changed = true;
      return true;
    };
    for (const b of real) {
      while (near(b) < NEIGHBOURS_EACH) {
        // A full map moves its loneliest camp here rather than growing.
        if (camps.length >= want) {
          const far = camps.filter((c) => !busy.has(c.id) && lonely(c) > NEIGHBOUR_REACH).sort((x, y) => lonely(y) - lonely(x))[0];
          if (far === undefined) break;
          this.ports.sql.exec("DELETE FROM neighbours WHERE id = ?", far.id);
          camps = this.camps();
        }
        if (!settle(b)) break;
      }
    }
    while (camps.length < want && settle(null));
  }

  private async arrive(m: Column, t: number, out: NeighbourChange): Promise<void> {
    out.changed = true;
    this.ports.sql.exec("UPDATE neighbour_marches SET back = 1 WHERE id = ?", m.id);
    const npc = this.rows<{ id: string }>("SELECT id FROM npcs WHERE id = ? AND respawn_at IS NULL", m.npc_id)[0];
    // A post a player is marching on is left to them.
    if (npc === undefined || this.wanted(m.npc_id)) return;
    if (m.siege !== null) {
      await this.ports.take(m.siege, npc.id, m.ally, t);
      out.whole = true;
    } else {
      if (this.rows("SELECT 1 FROM neighbour_marches WHERE id = ? AND rally_id IS NOT NULL", m.id).length > 0) return;
      this.ports.sql.exec("UPDATE npcs SET respawn_at = ? WHERE id = ?", m.arrive_at + NPC_RESPAWN_MS, npc.id);
      out.gone.push(npc.id);
    }
    const camp = this.camp(m.camp);
    if (camp !== undefined) this.grow(camp, GROWTH_PER_WIN, m.arrive_at);
  }

  /** Raiders whose time is up got what they came for: the camp loses, and smokes. Those a player is marching on still stand at the gate. */
  private raidersLeave(t: number, out: NeighbourChange): void {
    for (const r of this.rows<{ id: string; camp_id: string; until: number }>("SELECT id, camp_id, until FROM npcs WHERE camp_id IS NOT NULL AND until <= ?", t)) {
      if (this.wanted(r.id)) continue;
      this.ports.sql.exec("DELETE FROM npcs WHERE id = ?", r.id);
      out.gone.push(r.id);
      out.changed = true;
      const camp = this.camp(r.camp_id);
      if (camp === undefined) continue;
      this.grow(camp, -LOSS_PER_RAID, t);
      this.ports.sql.exec("UPDATE neighbours SET hurt_until = ? WHERE id = ?", r.until + HURT_MS, camp.id);
    }
  }

  /** The camps whose rest is over march on the best post they can take. */
  private act(t: number, out: NeighbourChange): void {
    const due = this.rows<Camp>("SELECT * FROM neighbours WHERE next_at <= ? ORDER BY next_at, id", t);
    if (due.length === 0) return;
    const busy = new Set(this.rows<{ camp: string }>("SELECT camp FROM neighbour_marches").map((m) => m.camp));
    const taken = new Set(this.rows<{ npc_id: string }>("SELECT npc_id FROM marches UNION SELECT npc_id FROM rallies UNION SELECT npc_id FROM neighbour_marches").map((m) => m.npc_id));
    // Only the strip of land a camp hunts in is read (index on x): this runs at every beat while somebody looks.
    const posts = (c: MapPoint): (MapPoint & { id: string; level: number })[] =>
      this.rows<MapPoint & { id: string; level: number }>(
        "SELECT id, level, x, y FROM npcs WHERE x BETWEEN ? AND ? AND y BETWEEN ? AND ? AND respawn_at IS NULL AND region_id IS NULL AND camp_id IS NULL",
        c.x - NEIGHBOUR_HUNT, c.x + NEIGHBOUR_HUNT, c.y - NEIGHBOUR_HUNT, c.y + NEIGHBOUR_HUNT,
      ).filter((p) => !taken.has(p.id));
    const aimed = new Set<string>();
    for (const c of due) {
      const [lo, hi] = NEIGHBOUR_REST_MS;
      const overslept = t - c.next_at > ASLEEP_MS;
      const rest = overslept ? this.ports.random() * WAKE_WITHIN_MS : lo + this.ports.random() * (hi - lo);
      this.ports.sql.exec("UPDATE neighbours SET next_at = ? WHERE id = ?", t + Math.ceil(rest), c.id);
      if (overslept || busy.has(c.id) || c.hurt_until > t) continue;
      const level = neighbourLevel(grownAt(c.grown, c.since, t));
      const best = neighbourTarget(level);
      const target = posts(c)
        .filter((p) => !aimed.has(p.id) && p.level <= best && tilesApart(p, c) <= NEIGHBOUR_HUNT)
        .sort((a, b) => b.level - a.level || tilesApart(a, c) - tilesApart(b, c) || (a.id < b.id ? -1 : 1))
        .slice(0, 4);
      const post = this.pick(target);
      if (post === null) continue;
      aimed.add(post.id);
      const infantry = neighbourParty(level, post.level).infantry;
      const leg = this.leg(c, post, infantry);
      this.send(c, post, infantry, t, t + leg, t + 2 * leg, {});
      out.changed = true;
    }
  }

  /** Now and then an alliance that holds nothing gathers its nearest camps before a fortress. */
  private besiege(t: number, out: NeighbourChange): void {
    const camps = this.camps();
    NEIGHBOUR_ALLIES.forEach((_, ally) => {
      const next = this.rows<{ next_at: number }>("SELECT next_at FROM neighbour_sieges WHERE ally = ?", ally)[0]?.next_at;
      const wait = (at: number): void => {
        this.ports.sql.exec("INSERT INTO neighbour_sieges (ally, next_at) VALUES (?, ?) ON CONFLICT (ally) DO UPDATE SET next_at = excluded.next_at", ally, at);
      };
      if (next === undefined) return wait(t + Math.floor((ally + this.ports.random()) * 15 * 60_000));
      if (next > t) return;
      wait(t + NEIGHBOUR_SIEGE_EVERY_MS);
      if ((this.rows<{ n: number }>("SELECT COUNT(*) AS n FROM liberations WHERE ally = ? AND until_at IS NULL", ally)[0]?.n ?? 0) >= NEIGHBOUR_REGIONS) return;
      const own = camps.filter((c) => c.ally === ally);
      const forts = this.rows<MapPoint & { id: string; region_id: number }>(
        "SELECT id, x, y, region_id FROM npcs WHERE region_id IS NOT NULL AND respawn_at IS NULL AND id NOT IN (SELECT npc_id FROM rallies WHERE status = 'open') ORDER BY region_id",
      );
      const reach = (f: MapPoint): number => own.map((c) => tilesApart(c, f)).sort((a, b) => a - b).slice(0, SIEGE_CAMPS).reduce((n, d) => n + d, 0);
      const fort = [...forts].sort((a, b) => reach(a) - reach(b) || a.region_id - b.region_id)[0];
      if (own.length === 0 || fort === undefined) return;
      const party = [...own].sort((a, b) => tilesApart(a, fort) - tilesApart(b, fort)).slice(0, SIEGE_CAMPS).map((c) => {
        const infantry = Math.ceil(neighbourFighters(neighbourLevel(grownAt(c.grown, c.since, t))) * 0.7);
        return { c, infantry, leg: this.leg(c, fort, infantry) };
      });
      const arriveAt = t + Math.max(SIEGE_LEAST_MS, ...party.map((p) => p.leg));
      for (const p of party) this.send(p.c, fort, p.infantry, arriveAt - p.leg, arriveAt, arriveAt + p.leg, { siege: fort.region_id });
      out.changed = true;
    });
  }

  /** A camp near the player calls for help: raiders of a strength that suits the player stand at its gate. */
  private call(accountId: string, t: number, out: NeighbourChange): void {
    const base = this.rows<MapPoint & { look: number | null }>("SELECT b.x, b.y, p.look FROM map_bases b LEFT JOIN map_players p ON p.account_id = b.account_id WHERE b.account_id = ?", accountId)[0];
    if (base === undefined) return;
    const wait = (at: number): void => {
      this.ports.sql.exec("INSERT INTO neighbour_calls (account_id, next_at) VALUES (?, ?) ON CONFLICT (account_id) DO UPDATE SET next_at = excluded.next_at", accountId, at);
    };
    const next = this.rows<{ next_at: number }>("SELECT next_at FROM neighbour_calls WHERE account_id = ?", accountId)[0]?.next_at;
    if (next === undefined) return wait(t + CALL_FIRST_MS);
    if (next > t) return;
    wait(t + CALL_WAITS_MS + Math.floor(this.ports.random() * CALL_EVERY_MS));
    // One call at a time in a neighbourhood: another player's will do.
    const calling = this.rows<{ camp_id: string }>("SELECT camp_id FROM npcs WHERE camp_id IS NOT NULL").map((r) => r.camp_id);
    const near = this.camps().filter((c) => tilesApart(c, base) <= CALL_REACH);
    if (near.some((c) => calling.includes(c.id))) return;
    const camp = this.pick(near.filter((c) => c.hurt_until <= t).sort((a, b) => tilesApart(a, base) - tilesApart(b, base)).slice(0, NEIGHBOURS_EACH));
    const level = callLevel(base.look ?? 1, this.ports.random());
    const at = camp === null ? null : this.ports.place(camp, 3, 5, npcSpan(level));
    if (camp === null || at === null) return;
    const id = this.ports.newId();
    this.ports.sql.exec("INSERT INTO npcs (id, level, x, y, respawn_at, region_id, camp_id, until) VALUES (?, ?, ?, ?, NULL, NULL, ?, ?)", id, level, at.x, at.y, camp.id, t + CALL_WAITS_MS);
    out.added.push(id);
    out.changed = true;
  }

  // --- Small things ------------------------------------------------------------------------------------------------------

  /** Whether a player's march or rally is on its way to `npcId`. */
  private wanted(npcId: string): boolean {
    return this.rows("SELECT 1 FROM marches WHERE npc_id = ? AND phase IN ('pending', 'outbound') LIMIT 1", npcId).length > 0;
  }

  private send(c: Camp, to: MapPoint & { readonly id: string }, infantry: number, departAt: number, arriveAt: number, returnAt: number, why: { siege?: number; rally?: string }): void {
    this.ports.sql.exec(
      `INSERT INTO neighbour_marches (id, camp, ally, npc_id, from_x, from_y, to_x, to_y, troops, depart_at, arrive_at, return_at, siege, rally_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      this.ports.newId(), c.id, c.ally, to.id, c.x, c.y, to.x, to.y, infantry, departAt, arriveAt, returnAt, why.siege ?? null, why.rally ?? null,
    );
  }

  private leg(from: MapPoint, to: MapPoint, infantry: number): number {
    return planMarch(from, to, { ...ZERO_TROOPS, infantry }, 0).arriveAt;
  }

  private grow(c: Camp, by: number, t: number): void {
    this.ports.sql.exec("UPDATE neighbours SET grown = ?, since = ? WHERE id = ?", Math.max(0, grownAt(c.grown, c.since, t) + by), Math.max(c.since, t), c.id);
  }

  private camps(): Camp[] {
    return this.rows<Camp>("SELECT * FROM neighbours ORDER BY name");
  }

  private camp(id: string): Camp | undefined {
    return this.rows<Camp>("SELECT * FROM neighbours WHERE id = ?", id)[0];
  }

  private pick<T>(list: readonly T[]): T | null {
    return list.length === 0 ? null : list[Math.floor(this.ports.random() * list.length)]!;
  }

  private rows<T>(query: string, ...bindings: (string | number | null)[]): T[] {
    return this.ports.sql.exec<T>(query, ...bindings);
  }
}

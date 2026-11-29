import { loadWorld } from "../db/liberations.ts";
import {
  activeEvents,
  advance,
  claimableWindows,
  isLeaderboardId,
  LEADERBOARD_PAGE,
  parseEventKey,
  eventsFor,
  type LeaderboardEntryView,
  type LeaderboardId,
  type LeaderboardResponse,
  type AllianceCardView,
  type PlayerCardView,
  type MapPoint,
  TERRITORY_PER_BUILDING,
  TERRITORY_PER_ZONE,
} from "@revolt/rules";
import { findMembership } from "../db/alliances.ts";
import { loadBase } from "../db/bases.ts";

import { allianceBoard, eventBoard, placeOnBoard, powerBoard, territoryBoard, topOfBoard, type BoardQuery, type BoardRow } from "../db/live.ts";
import { bestBadges } from "../db/hall.ts";
import type { Db } from "../db/db.ts";
import { HttpError, json } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";
import { hqsOfServer } from "./alliance-view.ts";
import { bestEffort } from "./viewer.ts";
import { backgroundOf, syncSnapshot } from "./live-support.ts";

/**
 * GET /v1/leaderboard?board=power|regions|alliance|territory|event[&event=<key>] — the top 50 of the viewer's own server and the
 * viewer's place. Players are named by handle, alliances by name; account ids never leave the server. The viewer's own
 * row is refreshed first; other players' rows are as of their last visit or save.
 */
export const getLeaderboard = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const url = new URL(ctx.req.url);
  const board = url.searchParams.get("board") ?? "power";
  if (!isLeaderboardId(board)) throw new HttpError("bad_request");
  const stored = await loadBase(ctx.env.DB, account.id);
  const world = await loadWorld(ctx.env.DB, account.server);
  if (stored !== null) await syncSnapshot(ctx, account, advance(stored.state, ctx.now, world));
  const bg = backgroundOf(account);
  let query: BoardQuery;
  let meId = account.id;
  let eventKey: string | null = null;
  switch (board satisfies LeaderboardId) {
    case "power":
      query = powerBoard(account.server, "power");
      break;
    case "regions":
      query = powerBoard(account.server, "regions");
      break;
    case "alliance":
    case "territory": {
      query = board === "alliance" ? allianceBoard(account.server) : territoryBoard(account.server);
      const m = await findMembership(ctx.env.DB, account.id);
      meId = m?.allianceId ?? "";
      break;
    }
    case "event": {
      const asked = url.searchParams.get("event");
      const parsed = asked === null ? null : parseEventKey(asked);
      if (asked !== null && (parsed === null || !eventsFor(bg).includes(parsed.id))) throw new HttpError("bad_request");
      const fallback = [...activeEvents(ctx.now, bg), ...claimableWindows(ctx.now, bg)][0];
      eventKey = asked ?? fallback?.key ?? null;
      query = eventBoard(account.server, eventKey ?? "none");
      break;
    }
  }
  const rows = await topOfBoard(ctx.env.DB, query, LEADERBOARD_PAGE);
  const entries = await withCards(ctx, account.server, board, rows, meId);
  const place = meId === "" ? null : await placeOnBoard(ctx.env.DB, query, meId);
  const body: LeaderboardResponse = { board, event: eventKey, entries, me: { rank: place?.rank ?? null, score: place?.row.score ?? 0 }, now: ctx.now };
  return json(body);
};


const marks = (ids: readonly string[]): string => ids.map(() => "?").join(", ");

/** What a player row's card shows: power, regions and alliance name. Absent players fall back to the row's own score. */
const playerCards = async (db: Db, ids: readonly string[]): Promise<Map<string, PlayerCardView>> => {
  if (ids.length === 0) return new Map();
  const r = await db
    .prepare(
      `SELECT s.account_id AS id, s.power, s.regions, COALESCE(al.name, '') AS alliance FROM score_snapshots s
       LEFT JOIN alliance_members m ON m.account_id = s.account_id LEFT JOIN alliances al ON al.id = m.alliance_id
       WHERE s.account_id IN (${marks(ids)})`,
    )
    .bind(...ids)
    .all<{ id: string; power: number; regions: number; alliance: string }>();
  return new Map(r.results.map((x) => [x.id, { kind: "player", power: x.power, regions: x.regions, alliance: x.alliance }]));
};

/** What an alliance row's card shows: members, power, zones, finished buildings, territory and (from the map) the HQ. */
const allianceCards = async (db: Db, ids: readonly string[], hqs: ReadonlyMap<string, MapPoint>): Promise<Map<string, AllianceCardView>> => {
  if (ids.length === 0) return new Map();
  const r = await db
    .prepare(
      `SELECT al.id AS id,
         (SELECT COUNT(*) FROM alliance_members m WHERE m.alliance_id = al.id) AS members,
         COALESCE((SELECT SUM(s.power) FROM alliance_members m JOIN score_snapshots s ON s.account_id = m.account_id WHERE m.alliance_id = al.id), 0) AS power,
         (SELECT COUNT(*) FROM alliance_zones z WHERE z.alliance_id = al.id) AS zones,
         (SELECT COUNT(*) FROM alliance_buildings b WHERE b.alliance_id = al.id AND b.status = 'done') AS buildings
       FROM alliances al WHERE al.id IN (${marks(ids)})`,
    )
    .bind(...ids)
    .all<{ id: string; members: number; power: number; zones: number; buildings: number }>();
  return new Map(
    r.results.map((x) => [
      x.id,
      { kind: "alliance", power: x.power, territory: x.zones * TERRITORY_PER_ZONE + x.buildings * TERRITORY_PER_BUILDING, zones: x.zones, buildings: x.buildings, members: x.members, hq: hqs.get(x.id) ?? null },
    ]),
  );
};

const withCards = async (ctx: Ctx, server: string, board: LeaderboardId, rows: readonly BoardRow[], meId: string): Promise<LeaderboardEntryView[]> => {
  const ids = rows.map((r) => r.id);
  const ofAlliances = board === "alliance" || board === "territory";
  let hqs = new Map<string, MapPoint>();
  if (ofAlliances) await bestEffort("hq lookup", async () => void (hqs = await hqsOfServer(ctx, server)));
  const cards = ofAlliances ? await allianceCards(ctx.env.DB, ids, hqs) : await playerCards(ctx.env.DB, ids);
  const badges = ofAlliances ? new Map<string, number>() : await bestBadges(ctx.env.DB, ids);
  return rows.map((r, i) => ({
    rank: i + 1,
    name: r.name,
    score: r.score,
    mine: r.id === meId,
    badge: badges.get(r.id) ?? 0,
    card: cards.get(r.id) ?? (ofAlliances ? { kind: "alliance", power: 0, territory: 0, zones: 0, buildings: 0, members: 0, hq: null } : { kind: "player", power: 0, regions: 0, alliance: "" }),
  }));
};

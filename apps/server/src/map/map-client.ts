import type { CompanionView, HeroLoadout, MapPoint, MapSnapshot, Tactic, Troops } from "@revolt/rules";
import type { Env } from "../env.ts";
import type { AllyBuilding, HqPlace, HqResult, MapViewer, MarchOrderAnswer, PlacedAt, SendMarchResult, TentsTrip } from "./map-service.ts";

export type { AllyBuilding, HqPlace, MapViewer, PlacedAt, TentsTrip } from "./map-service.ts";
export { buildingsKey } from "./map-service.ts";

/**
 * The RPC surface of the WorldMap Durable Object (src/map/world-map.ts), declared here so
 * code outside the DO needs no Workers runtime types (tests run in Node).
 */
export interface MapStub {
  view(map: string, viewer: MapViewer, now: number, withGeography?: boolean): Promise<MapSnapshot>;
  sendMarch(map: string, viewer: MapViewer, npcId: string, troops: Troops, heroes: HeroLoadout | null, now: number, tactic?: Tactic | null): Promise<SendMarchResult>;
  startRally(map: string, viewer: MapViewer, npcId: string, troops: Troops, gatherMs: number, now: number): Promise<SendMarchResult>;
  joinRally(map: string, viewer: MapViewer, rallyId: string, troops: Troops, now: number): Promise<SendMarchResult>;
  startHarvest(map: string, viewer: MapViewer, siteId: string, troops: Troops, now: number): Promise<SendMarchResult>;
  sendAid(map: string, viewer: MapViewer, villageId: string, troops: Troops, now: number): Promise<SendMarchResult>;
  hasten(map: string, viewer: MapViewer, marchId: string, now: number): Promise<MarchOrderAnswer>;
  turn(map: string, viewer: MapViewer, marchId: string, now: number): Promise<MarchOrderAnswer>;
  walkTents(map: string, accountId: string, trip: TentsTrip, now: number): Promise<void>;
  setBuildings(map: string, allianceId: string, list: readonly AllyBuilding[], now: number): Promise<void>;
  moveBase(map: string, viewer: MapViewer, now: number): Promise<PlacedAt>;
  setHq(map: string, viewer: MapViewer, x: number, y: number, now: number): Promise<HqResult>;
  hqOf(map: string, allianceId: string): Promise<HqPlace | null>;
  setHqLevel(map: string, allianceId: string, level: number, rallyPlaces: number, now: number): Promise<void>;
  companions(map: string, viewer: MapViewer, count: number, now: number): Promise<CompanionView[]>;
  peek(map: string, viewerId: string, allianceId: string | null, now: number): Promise<MapSnapshot>;
  settleAt(map: string, viewer: MapViewer, tiles: readonly MapPoint[], now: number): Promise<PlacedAt | null>;
  baseOf(map: string, accountId: string): Promise<MapPoint | null>;
  pitch(map: string, viewer: MapViewer, at: MapPoint, now: number): Promise<PlacedAt | null>;
  strike(map: string, accountId: string, now: number): Promise<boolean>;
  hqAllianceIds(map: string): Promise<string[]>;
  hqs(map: string): Promise<{ allianceId: string; x: number; y: number }[]>;
  setAlliance(map: string, viewer: MapViewer, now: number): Promise<void>;
  removeAlliance(map: string, allianceId: string, now: number): Promise<void>;
  releaseZones(map: string, allianceId: string, regions: readonly number[] | null, now: number): Promise<number>;
  removeAccounts(ids: string[], now: number): Promise<number>;
  fetch(req: Request): Promise<Response>;
}

/** The slice of `DurableObjectNamespace<WorldMap>` we use. */
export interface MapNamespace {
  idFromName(name: string): unknown;
  get(id: never): MapStub;
}

/** What the Worker asks of a server's map. */
export interface MapApi {
  view(viewer: MapViewer, now: number, withGeography?: boolean): Promise<MapSnapshot>;
  sendMarch(viewer: MapViewer, npcId: string, troops: Troops, heroes: HeroLoadout | null, now: number, tactic?: Tactic | null): Promise<SendMarchResult>;
  startRally(viewer: MapViewer, npcId: string, troops: Troops, gatherMs: number, now: number): Promise<SendMarchResult>;
  joinRally(viewer: MapViewer, rallyId: string, troops: Troops, now: number): Promise<SendMarchResult>;
  startHarvest(viewer: MapViewer, siteId: string, troops: Troops, now: number): Promise<SendMarchResult>;
  sendAid(viewer: MapViewer, villageId: string, troops: Troops, now: number): Promise<SendMarchResult>;
  /** Orders to a march already out: hurry, and come back. */
  hasten(viewer: MapViewer, marchId: string, now: number): Promise<MarchOrderAnswer>;
  turn(viewer: MapViewer, marchId: string, now: number): Promise<MarchOrderAnswer>;
  /** The expedition's fighters are on their way. */
  walkTents(accountId: string, trip: TentsTrip, now: number): Promise<void>;
  /** The alliance's buildings, for everyone to see and to keep clear of. */
  setBuildings(allianceId: string, list: readonly AllyBuilding[], now: number): Promise<void>;
  /** Carries the viewer's camp to a free place nearby. */
  moveBase(viewer: MapViewer, now: number): Promise<PlacedAt>;
  setHq(viewer: MapViewer, x: number, y: number, now: number): Promise<HqResult>;
  hqOf(allianceId: string): Promise<HqPlace | null>;
  /** Tells the map how far the alliance has come, so its headquarters is drawn so. */
  setHqLevel(allianceId: string, level: number, rallyPlaces: number, now: number): Promise<void>;
  /** The computer-run camps that keep the viewer's alliance company, `count` at most. */
  companions(viewer: MapViewer, count: number, now: number): Promise<CompanionView[]>;
  /** The map without a camp being placed for the viewer. With the landmarks. */
  peek(viewerId: string, allianceId: string | null, now: number): Promise<MapSnapshot>;
  /** Sets the camp down on the first free one of `tiles` (for a single one, else on the free ground nearest to it), or answers null when there is none. */
  settleAt(viewer: MapViewer, tiles: readonly MapPoint[], now: number): Promise<PlacedAt | null>;
  /** Where a player's camp stands, or null before it has one. */
  baseOf(accountId: string): Promise<MapPoint | null>;
  /** Pitches the tents of the viewer's expedition, and takes them down. */
  pitch(viewer: MapViewer, at: MapPoint, now: number): Promise<PlacedAt | null>;
  strike(accountId: string, now: number): Promise<boolean>;
  hqAllianceIds(): Promise<string[]>;
  /** Every alliance HQ on the map. */
  hqs(): Promise<{ allianceId: string; x: number; y: number }[]>;
  /** Tells the map a player's name or alliance changed, so everyone's snapshot shows it. */
  setAlliance(viewer: MapViewer, now: number): Promise<void>;
  removeAlliance(allianceId: string, now: number): Promise<void>;
  /** Zones go back to the Iron Crown (all of the alliance's, or the given regions). Returns how many. */
  releaseZones(allianceId: string, regions: readonly number[] | null, now: number): Promise<number>;
  removeAccounts(ids: string[], now: number): Promise<number>;
  /** Hands an authenticated WebSocket upgrade to the map. */
  connect(req: Request, viewer: MapViewer, now: number): Promise<Response>;
}

/** The map Durable Object for `server` (one per server map, by name). */
export const durableMap = (env: Env, server: string): MapApi => {
  const stub = env.WORLD_MAP.get(env.WORLD_MAP.idFromName(server) as never);
  return {
    view: (v, now, withGeography) => stub.view(server, v, now, withGeography),
    sendMarch: (v, npcId, troops, heroes, now, tactic) => stub.sendMarch(server, v, npcId, troops, heroes, now, tactic),
    moveBase: (v, now) => stub.moveBase(server, v, now),
    startRally: (v, npcId, troops, gatherMs, now) => stub.startRally(server, v, npcId, troops, gatherMs, now),
    joinRally: (v, rallyId, troops, now) => stub.joinRally(server, v, rallyId, troops, now),
    startHarvest: (v, siteId, troops, now) => stub.startHarvest(server, v, siteId, troops, now),
    sendAid: (v, villageId, troops, now) => stub.sendAid(server, v, villageId, troops, now),
    hasten: (v, marchId, now) => stub.hasten(server, v, marchId, now),
    turn: (v, marchId, now) => stub.turn(server, v, marchId, now),
    walkTents: (accountId, trip, now) => stub.walkTents(server, accountId, trip, now),
    setBuildings: (allianceId, list, now) => stub.setBuildings(server, allianceId, list, now),
    setHq: (v, x, y, now) => stub.setHq(server, v, x, y, now),
    hqOf: (allianceId) => stub.hqOf(server, allianceId),
    setHqLevel: (allianceId, level, rallyPlaces, now) => stub.setHqLevel(server, allianceId, level, rallyPlaces, now),
    companions: (v, count, now) => stub.companions(server, v, count, now),
    peek: (viewerId, allianceId, now) => stub.peek(server, viewerId, allianceId, now),
    settleAt: (viewer, tiles, now) => stub.settleAt(server, viewer, tiles, now),
    baseOf: (accountId) => stub.baseOf(server, accountId),
    pitch: (viewer, at, now) => stub.pitch(server, viewer, at, now),
    strike: (accountId, now) => stub.strike(server, accountId, now),
    hqAllianceIds: () => stub.hqAllianceIds(server),
    hqs: () => stub.hqs(server),
    setAlliance: (v, now) => stub.setAlliance(server, v, now),
    removeAlliance: (allianceId, now) => stub.removeAlliance(server, allianceId, now),
    releaseZones: (allianceId, regions, now) => stub.releaseZones(server, allianceId, regions, now),
    removeAccounts: (ids, now) => stub.removeAccounts(ids, now),
    connect: (req, v, now) => {
      const headers = new Headers(req.headers);
      headers.set("x-account-id", v.accountId);
      headers.set("x-handle", v.handle);
      headers.set("x-alliance-id", v.allianceId ?? "");
      headers.set("x-alliance-tag", v.allianceTag ?? "");
      headers.set("x-home", v.home ?? "");
      headers.set("x-map", server);
      headers.set("x-now", String(now));
      return stub.fetch(new Request(req.url, { headers }));
    },
  };
};

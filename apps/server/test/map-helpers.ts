import {
  baseSiteOk, buildingFootprint, campFootprint, footprintGap, groundOk, hqFootprint, npcFootprint, sightFootprint, siteFootprint, tentsFootprint, tileDistance, villageFootprint,
  type Footprint, type MapNpcView, type MapSnapshot,
} from "@revolt/rules";
import { body, developedGuest, newGuest, type Device, type Json, type Server } from "./harness.ts";

export const getMap = async (server: Server, token: string): Promise<MapSnapshot> => body(await server.request("GET", "/v1/map", { token }));

export const getState = async (server: Server, token: string): Promise<Json> => (await body(await server.request("GET", "/v1/state", { token }))).state;

export const intent = (server: Server, token: string, b: unknown): Promise<Response> => server.request("POST", "/v1/intent", { token, body: b });

export const march = async (server: Server, token: string, target: string, troops: unknown, heroes?: unknown): Promise<Json> =>
  body(await intent(server, token, { type: "march", target, troops, ...(heroes === undefined ? {} : { heroes }) }));

/** Rewrites an account's stored base directly (the way the server's own writes would), for arranging test states. */
export const editBase = async (server: Server, accountId: string, change: (s: Json) => void): Promise<void> => {
  const row = await server.env.DB.prepare("SELECT state FROM bases WHERE account_id = ?").bind(accountId).first<{ state: string }>();
  const state = JSON.parse(row?.state ?? "{}") as Json;
  change(state);
  await server.env.DB.prepare("UPDATE bases SET state = ?, version = version + 1 WHERE account_id = ?").bind(JSON.stringify(state), accountId).run();
};

export const heroIntent = async (server: Server, token: string, type: "recruit" | "hero_level", hero?: unknown, extra: object = {}): Promise<Json> =>
  body(await intent(server, token, hero === undefined ? { type, ...extra } : { type, hero, ...extra }));

/** The nearest live NPC of `level` to the player's base. */
export const nearestNpc = (snap: MapSnapshot, level = 1): MapNpcView => {
  const mine = snap.bases.find((b) => b.mine);
  if (mine === undefined) throw new Error("no base");
  const npcs = snap.npcs.filter((n) => n.level === level).sort((a, b) => tileDistance(mine, a) - tileDistance(mine, b));
  const npc = npcs[0];
  if (npc === undefined) throw new Error(`no level ${level} npc`);
  return npc;
};

/** A guest with a placed base and the nearest level-1 target. */
export const player = async (server: Server): Promise<Device & { res: Json; npc: MapNpcView; snap: MapSnapshot }> => {
  const d = await developedGuest(server);
  const snap = await getMap(server, d.token);
  return { ...d, snap, npc: nearestNpc(snap) };
};

/** Whether a headquarters fits on (x, y): every place of the map keeps its own squares and a free one round them. */
export const hqFits = (snap: MapSnapshot, x: number, y: number): boolean => {
  const ground = hqFootprint({ x, y });
  return baseSiteOk(snap.terrainSeed, x, y) && groundOk(snap.terrainSeed, ground) && groundOf(snap).every((f) => footprintGap(f, ground) >= 2);
};

/** The squares of everything in a snapshot. */
export const groundOf = (snap: MapSnapshot): Footprint[] => [
  ...[...snap.bases, ...(snap.neighbours?.camps ?? [])].map(campFootprint),
  ...(snap.outposts ?? []).map(tentsFootprint),
  ...snap.npcs.map(npcFootprint),
  ...(snap.sites ?? []).map(siteFootprint),
  ...(snap.villages ?? []).map(villageFootprint),
  ...(snap.geography?.sights ?? []).map(sightFootprint),
  ...snap.hqs.map(hqFootprint),
  ...(snap.allied ?? []).map((b) => buildingFootprint(b.building, b)),
];

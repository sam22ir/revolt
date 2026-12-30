import { BACKGROUND_IDS, backgroundOfServer, isPreviewServer, type BackgroundId } from "./background.ts";
import type { BaseState, MapPoint } from "./base-state.ts";
import { baseSiteOk } from "./base-site.ts";
import { MAP_SIZE } from "./data/map.ts";
import { ABROAD_HEAL, ABROAD_MARCH, ABROAD_PRODUCTION, LAND_MOVE_COST_PER_LEVEL, LAND_MOVE_REST_MS } from "./data/lands.ts";
import { canAfford, mapResources, type Resources } from "./resources.ts";

/**
 * The lands of one world are maps of their own, named `<land>-<world>`: the same number is the same world. Players of all its lands share
 * alliances and rankings; what stands on the ground belongs to one land.
 */
export const worldOf = (server: string): string => (isPreviewServer(server) ? server : server.slice(server.lastIndexOf("-") + 1));

/** The map of `land` in the world `server` belongs to. A preview server is a world of its own with one land. */
export const landServer = (server: string, land: BackgroundId): string => (isPreviewServer(server) ? server : `${land}-${worldOf(server)}`);

/** Every map of the world `server` belongs to. */
export const worldServers = (server: string): readonly string[] => (isPreviewServer(server) ? [server] : BACKGROUND_IDS.map((land) => landServer(server, land)));

export const sameWorld = (a: string, b: string): boolean => worldOf(a) === worldOf(b);

/** Whether a camp pays the price of living abroad: not in its own land, and its alliance's ground does not hold it (nor did a day ago). */
export const isAbroad = (p: { readonly home: BackgroundId; readonly server: string; readonly shelterUntil: number }, now: number): boolean => backgroundOfServer(p.server) !== p.home && now >= p.shelterUntil;

/** What being abroad takes from `stat`, as a share. */
export const abroadLoss = (state: Pick<BaseState, "abroad">, stat: string): number => {
  if (state.abroad !== true) return 0;
  return stat === "march_speed" ? ABROAD_MARCH : stat === "heal_time" ? ABROAD_HEAL : 0;
};

export const abroadProduction = (state: Pick<BaseState, "abroad">): number => (state.abroad === true ? 1 - ABROAD_PRODUCTION : 1);

export const landMoveCost = (hqLevel: number): Resources => mapResources((id) => (LAND_MOVE_COST_PER_LEVEL[id] ?? 0) * Math.max(1, Math.floor(hqLevel)));

export const LAND_BLOCK_REASONS = ["same_land", "land_closed", "marches_out", "moved_lately", "no_room", "no_ground", "name_there", "expedition_out"] as const;
export type LandBlockReason = (typeof LAND_BLOCK_REASONS)[number] | "insufficient";

/** Why the whole camp cannot leave now, or null. Everyone must be home, and it rests between two moves. */
export const checkLandMove = (state: BaseState, movedAt: number | null, now: number): LandBlockReason | null => {
  if (movedAt !== null && now < movedAt + LAND_MOVE_REST_MS) return "moved_lately";
  if (state.marches.length > 0) return "marches_out";
  if (state.expedition !== undefined) return "expedition_out";
  return canAfford(state.resources, landMoveCost(state.levels.hq)) ? null : "insufficient";
};

/** Where boats land: the free ground nearest to the middle of the coast (the top corner of the map, between its two shores). */
export const landingTile = (seed: number, size: number = MAP_SIZE): MapPoint => {
  for (let far = 6; far < size * 2; far++)
    for (let x = Math.max(0, far - size + 1); x <= Math.min(size - 1, far); x++) {
      const at = Math.floor(far / 2) + (x % 2 === 0 ? x / 2 : -(x + 1) / 2);
      if (at >= 0 && at < size && far - at >= 0 && far - at < size && baseSiteOk(seed, at, far - at)) return { x: at, y: far - at };
    }
  return { x: 0, y: 0 };
};

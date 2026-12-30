import { MAP_SIZE } from "./data/map.ts";

/** A round territory source: an HQ, a building, or a captured zone. Tiles are the discs of `radius` around (x, y). */
export interface TerritoryCentre {
  readonly x: number;
  readonly y: number;
  readonly radius: number;
}

/** A tile that is in one alliance's territory or claimed by another alliance, keyed `x,y`. */
export type TileKey = string;

export const tileKey = (x: number, y: number): TileKey => `${x},${y}`;

export const TERRITORY_BLOCK_REASONS = ["off_map", "tile_taken", "not_connected"] as const;
export type TerritoryBlockReason = (typeof TERRITORY_BLOCK_REASONS)[number];

export type TerritoryCheck = { readonly ok: true } | { readonly ok: false; readonly reason: TerritoryBlockReason };

const onMap = (x: number, y: number, size: number): boolean =>
  Number.isInteger(x) && Number.isInteger(y) && x >= 0 && y >= 0 && x < size && y < size;

/** The on-map tiles of a disc. Radius below 0 or not finite gives no tiles. */
export const discTiles = (c: TerritoryCentre, size: number = MAP_SIZE): TileKey[] => {
  const r = Math.floor(c.radius);
  if (!Number.isFinite(c.radius) || r < 0) return [];
  const out: TileKey[] = [];
  for (let dy = -r; dy <= r; dy++)
    for (let dx = -r; dx <= r; dx++) {
      if (dx * dx + dy * dy > r * r) continue;
      if (onMap(c.x + dx, c.y + dy, size)) out.push(tileKey(c.x + dx, c.y + dy));
    }
  return out;
};

/** A tile is inside the territory or touches it (any of the eight neighbours). */
const touches = (x: number, y: number, territory: ReadonlySet<TileKey>): boolean => {
  for (let dy = -1; dy <= 1; dy++)
    for (let dx = -1; dx <= 1; dx++) if (territory.has(tileKey(x + dx, y + dy))) return true;
  return false;
};

export interface TerritoryGrowth<T extends TerritoryCentre> {
  /** All tiles claimed by the source and the reached candidates, minus tiles held by others. */
  readonly tiles: ReadonlySet<TileKey>;
  /** Candidates whose centre is inside or touches the territory, in input order. */
  readonly reached: readonly T[];
  /** Candidates that are cut off (no connection, or centre blocked or off map). */
  readonly unreached: readonly T[];
}

/**
 * Grow territory from one source through candidates. A candidate joins when its centre is on the map, not held by another
 * alliance, and inside or touching the territory so far. Repeats until nothing more joins, so a chain of candidates connects
 * through each other. Tiles held by others (`blocked`) are never taken: first claim wins.
 */
export const growTerritory = <T extends TerritoryCentre>(
  source: TerritoryCentre,
  candidates: readonly T[],
  blocked: ReadonlySet<TileKey>,
  size: number = MAP_SIZE,
): TerritoryGrowth<T> => {
  const tiles = new Set<TileKey>(discTiles(source, size).filter((k) => !blocked.has(k)));
  const pending = [...candidates];
  const reached: T[] = [];
  let changed = true;
  while (changed) {
    changed = false;
    for (let i = 0; i < pending.length; i++) {
      const c = pending[i];
      if (c === undefined) continue;
      if (!onMap(c.x, c.y, size) || blocked.has(tileKey(c.x, c.y))) continue;
      if (!touches(c.x, c.y, tiles)) continue;
      for (const k of discTiles(c, size)) if (!blocked.has(k)) tiles.add(k);
      reached.push(c);
      pending.splice(i, 1);
      i--;
      changed = true;
    }
  }
  return { tiles, reached, unreached: pending };
};

export interface AllianceTerritory<T extends TerritoryCentre> {
  readonly tiles: ReadonlySet<TileKey>;
  /** Buildings still linked to the HQ. */
  readonly active: readonly T[];
  /** Buildings whose link to the HQ is cut. They are not destroyed and return when reconnected. */
  readonly inactive: readonly T[];
}

/** The alliance's territory: the HQ's disc plus every building linked to it, and which buildings are inactive. */
export const allianceTerritory = <T extends TerritoryCentre>(
  hq: TerritoryCentre,
  buildings: readonly T[],
  blocked: ReadonlySet<TileKey> = new Set(),
  size: number = MAP_SIZE,
): AllianceTerritory<T> => {
  const g = growTerritory(hq, buildings, blocked, size);
  return { tiles: g.tiles, active: g.reached, inactive: g.unreached };
};

/**
 * Can a building centre go at (x, y) on this territory? It must be on the map, not held by another alliance, and inside or
 * touching the alliance's own territory (one connected zone). No other rule: the HQ has no minimum distance.
 */
export const checkBuildingSpot = (
  x: number,
  y: number,
  territory: ReadonlySet<TileKey>,
  blocked: ReadonlySet<TileKey> = new Set(),
  size: number = MAP_SIZE,
): TerritoryCheck => {
  if (!onMap(x, y, size)) return { ok: false, reason: "off_map" };
  if (blocked.has(tileKey(x, y))) return { ok: false, reason: "tile_taken" };
  if (!touches(x, y, territory)) return { ok: false, reason: "not_connected" };
  return { ok: true };
};

/** Can an HQ go at (x, y)? On the map and not held by another alliance. There is no minimum distance between HQs. */
export const checkHqSpot = (
  x: number,
  y: number,
  blocked: ReadonlySet<TileKey> = new Set(),
  size: number = MAP_SIZE,
): TerritoryCheck => {
  if (!onMap(x, y, size)) return { ok: false, reason: "off_map" };
  if (blocked.has(tileKey(x, y))) return { ok: false, reason: "tile_taken" };
  return { ok: true };
};

export type HqMoveResult =
  | {
      readonly ok: true;
      readonly tiles: ReadonlySet<TileKey>;
      /** Every building is lost on an HQ move; the leader confirms first. Returned as given. */
      readonly buildingsLost: readonly string[];
      /** Captured zones still connected to the new territory. */
      readonly zonesKept: readonly number[];
      /** Captured zones cut off by the move. They return to the Iron Crown. */
      readonly zonesReturned: readonly number[];
    }
  | { readonly ok: false; readonly reason: TerritoryBlockReason };

/**
 * An HQ move. The buildings named are lost. Captured colonial zones are kept only if they still connect to the new HQ's
 * territory (directly, through other kept zones, or by `ground`: what the buildings that stay still hold together); the rest return. Zones are identified by `id`.
 */
export const moveHq = (
  hq: TerritoryCentre,
  buildingIds: readonly string[],
  zones: readonly (TerritoryCentre & { readonly id: number })[],
  blocked: ReadonlySet<TileKey> = new Set(),
  ground: ReadonlySet<TileKey> = new Set(),
  size: number = MAP_SIZE,
): HqMoveResult => {
  const spot = checkHqSpot(hq.x, hq.y, blocked, size);
  if (!spot.ok) return spot;
  const g = growTerritory(hq, zones, blocked, size);
  return {
    ok: true,
    tiles: g.tiles,
    buildingsLost: [...buildingIds],
    zonesKept: [...g.reached, ...g.unreached.filter((z) => ground.has(tileKey(z.x, z.y)))].map((z) => z.id),
    zonesReturned: g.unreached.filter((z) => !ground.has(tileKey(z.x, z.y))).map((z) => z.id),
  };
};

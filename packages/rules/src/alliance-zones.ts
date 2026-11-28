import { CAPTURED_ZONE_RADIUS } from "./data/alliance.ts";
import type { TerritoryCentre } from "./alliance-territory.ts";

/**
 * A colonial zone an alliance captured: a region whose stronghold it cleared by rally. The zone's territory is a disc around
 * the stronghold's tile. `id` is the region id, which is how the zone is named everywhere (map, D1, HQ move).
 */
export interface CapturedZone extends TerritoryCentre {
  readonly id: number;
}

/** The territory a zone claims once captured, around the stronghold tile `(x, y)` of `region`. */
export const capturedZoneOf = (region: number, x: number, y: number): CapturedZone => ({ id: region, x, y, radius: CAPTURED_ZONE_RADIUS });

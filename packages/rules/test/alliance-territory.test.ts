import { test } from "vitest";
import {
  allianceTerritory,
  checkBuildingSpot,
  checkHqSpot,
  discTiles,
  growTerritory,
  moveHq,
  tileKey,
  type TerritoryCentre,
  type TileKey,
} from "../src/index.ts";
import { ex } from "./helpers.ts";

const none = new Set<TileKey>();
const hq: TerritoryCentre = { x: 50, y: 50, radius: 5 };

test("discTiles: a round disc on the map, clipped at the edges, empty for bad radius", () => {
  {
    const e = ex("disc shape");
    e(discTiles({ x: 10, y: 10, radius: 0 })).toEqual([tileKey(10, 10)]);
    e(discTiles({ x: 10, y: 10, radius: 1 }).length, "r1 is a plus of five").toBe(5);
    e(discTiles({ x: 10, y: 10, radius: 1 }).includes(tileKey(11, 11)), "no corners at r1").toBe(false);
  }

  {
    const e = ex("clipped at the map edge, and bad radius gives nothing");
    e(discTiles({ x: 0, y: 0, radius: 1 }, 192).sort(), "corner").toEqual([tileKey(0, 0), tileKey(0, 1), tileKey(1, 0)].sort());
    e(discTiles({ x: 0, y: 0, radius: -1 }), "negative").toEqual([]);
    e(discTiles({ x: 5, y: 5, radius: Number.NaN }), "NaN").toEqual([]);
    e(discTiles({ x: 5, y: 5, radius: Number.POSITIVE_INFINITY }), "infinite").toEqual([]);
  }
});

test("growTerritory: connects candidates through each other, order does not matter, first claim wins", () => {
  {
    const e = ex("a chain joins even when listed out of order");
    const far = { x: 59, y: 50, radius: 1 };
    const near = { x: 56, y: 50, radius: 2 };
    const g = growTerritory(hq, [far, near], none);
    e(g.reached.map((c) => c.x), "both reached").toEqual([56, 59]);
    e(g.unreached.length, "none left").toBe(0);
  }

  {
    const e = ex("a candidate that touches nothing stays out");
    const g = growTerritory(hq, [{ x: 60, y: 50, radius: 1 }], none);
    e(g.reached.length, "reached").toBe(0);
    e(g.unreached.length, "unreached").toBe(1);
  }

  {
    const e = ex("tiles held by another alliance are never taken");
    const blocked = new Set([tileKey(55, 50), tileKey(54, 50)]);
    const g = growTerritory(hq, [], blocked);
    e(g.tiles.has(tileKey(55, 50)), "blocked tile not in territory").toBe(false);
    e(g.tiles.has(tileKey(50, 50)), "own centre kept").toBe(true);
  }

  {
    const e = ex("a candidate whose centre is blocked, or off the map, does not join");
    e(growTerritory(hq, [{ x: 56, y: 50, radius: 1 }], new Set([tileKey(56, 50)])).reached.length, "blocked centre").toBe(0);
    e(growTerritory({ x: 1, y: 1, radius: 1 }, [{ x: -1, y: 1, radius: 1 }], none).reached.length, "off map").toBe(0);
  }
});

test("allianceTerritory: a building cut off from the HQ is inactive, and returns when reconnected", () => {
  const hospital = { x: 56, y: 50, radius: 5 };
  const barracksAtEdge = { x: 61, y: 50, radius: 2 };

  {
    const e = ex("a building linked through another building is active");
    const t = allianceTerritory(hq, [hospital, barracksAtEdge]);
    e(t.active.length, "both active").toBe(2);
    e(t.inactive.length, "none inactive").toBe(0);
  }

  {
    const e = ex("losing the link makes the building inactive, not destroyed");
    const t = allianceTerritory(hq, [barracksAtEdge]);
    e(t.active.length, "none active").toBe(0);
    e(t.inactive, "inactive list").toEqual([barracksAtEdge]);
    e(t.tiles.has(tileKey(61, 50)), "inactive building adds no territory").toBe(false);
  }

  {
    const e = ex("reconnecting brings it back");
    const t = allianceTerritory(hq, [hospital, barracksAtEdge]);
    e(t.inactive.length, "back").toBe(0);
  }
});

test("checkBuildingSpot: map, other alliances' tiles, and connection to own territory", () => {
  const territory = allianceTerritory(hq, []).tiles;
  {
    const e = ex("a spot inside or touching own territory is fine");
    e(checkBuildingSpot(50, 50, territory), "inside").toEqual({ ok: true });
    e(checkBuildingSpot(56, 51, territory), "diagonal touch").toEqual({ ok: true });
  }
  {
    const e = ex("refusals name their reason");
    e(checkBuildingSpot(-1, 50, territory), "off map").toEqual({ ok: false, reason: "off_map" });
    e(checkBuildingSpot(192, 50, territory), "past edge").toEqual({ ok: false, reason: "off_map" });
    e(checkBuildingSpot(60.5, 50, territory), "not whole").toEqual({ ok: false, reason: "off_map" });
    e(checkBuildingSpot(58, 50, territory), "disconnected").toEqual({ ok: false, reason: "not_connected" });
    e(checkBuildingSpot(53, 50, territory, new Set([tileKey(53, 50)])), "blocked").toEqual({ ok: false, reason: "tile_taken" });
  }
});

test("checkHqSpot: no minimum distance, but not on another alliance's tiles", () => {
  {
    const e = ex("an HQ right next to another HQ is allowed");
    e(checkHqSpot(51, 50, new Set([tileKey(50, 50)])), "adjacent").toEqual({ ok: true });
  }
  {
    const e = ex("an HQ on another alliance's tile is refused");
    e(checkHqSpot(50, 50, new Set([tileKey(50, 50)])), "claimed").toEqual({ ok: false, reason: "tile_taken" });
    e(checkHqSpot(-3, 0), "off map").toEqual({ ok: false, reason: "off_map" });
  }
});

test("moveHq: all buildings lost; captured zones kept only if still connected", () => {
  const near = { id: 1, x: 56, y: 50, radius: 2 };
  const chained = { id: 2, x: 59, y: 50, radius: 1 };
  const far = { id: 3, x: 120, y: 120, radius: 3 };
  const r = moveHq({ x: 50, y: 50, radius: 5 }, ["field_hospital", "command_post"], [far, chained, near]);
  {
    const e = ex("the move loses every building");
    e(r.ok && r.buildingsLost, "lost").toEqual(["field_hospital", "command_post"]);
  }
  {
    const e = ex("zones connected to the new territory stay; the rest return");
    e(r.ok && r.zonesKept, "kept").toEqual([1, 2]);
    e(r.ok && r.zonesReturned, "returned").toEqual([3]);
  }
  {
    const e = ex("an HQ on a claimed tile is refused, and nothing changes");
    e(moveHq({ x: 50, y: 50, radius: 5 }, [], [], new Set([tileKey(50, 50)])), "claimed").toEqual({ ok: false, reason: "tile_taken" });
  }
});

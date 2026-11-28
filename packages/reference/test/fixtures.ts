import type { MapSnapshot } from "@revolt/rules";

/** A small map snapshot (the same as apps/client/test/fixtures.ts SNAPSHOT). */
export const SNAPSHOT: MapSnapshot = {
  map: "m",
  terrainSeed: 7,
  size: 64,
  bases: [
    { x: 10, y: 12, tag: "ABC", mine: true, alliance: null },
    { x: 30, y: 8, tag: "XYZ", mine: false, alliance: null },
  ],
  npcs: [
    { id: "npc-1", x: 14, y: 16, kind: "patrol", level: 1, region: null },
    { id: "npc-2", x: 40, y: 40, kind: "outpost", level: 3, region: null },
  ],
  marches: [],
  hqs: [],
  rallies: [],
  liberations: [],
  now: 1000,
};


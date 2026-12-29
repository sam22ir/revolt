/**
 * Golden data for the fields the Godot map's land is built from: float32 fertility, byte-quantised cluster masks, the landmarks with the
 * OASIS_FRONT bit, and the shaped road and river polylines of `shapeFeatures`. What stands on the land is Godot's own (LandPlan).
 * Written by `pnpm godot:export` (GODOT_EXPORT=1); otherwise the committed file is compared, so a stale file fails the tests.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { fertilityAt, GEO_OASIS_RING, geographyOf } from "@revolt/rules";
import { describe, expect, test } from "vitest";
import { compactJson } from "../../rules/src/export/compact-json.ts";
import { clusterMask } from "../src/decor-clusters.ts";
import { OASIS_FRONT } from "../src/terrain-props.ts";
import { shapeFeatures } from "../src/feature-shape.ts";

const SIZE = 64;
/** The last seed is the one the mock server hands out, so the map in screenshots is also a tested map. */
const SEEDS = [0, 12345, 4294967295, 2975369092] as const;
/** Shaped road and wadi polylines are ~640 points per path, so only these seeds carry them (the rest would triple the file). */
const SHAPED_SEEDS: readonly number[] = [12345, 2975369092];

const out = new URL("../../../apps/godot/data/ground-fixtures.json", import.meta.url);

const rows = (size: number, cell: (i: number) => string): string[] =>
  Array.from({ length: size }, (_, y) => Array.from({ length: size }, (_, x) => cell(y * size + x)).join(""));
const hex2 = (n: number): string => n.toString(16).padStart(2, "0");


const buildSeed = (seed: number): unknown => {
  const size = SIZE;
  const geo = geographyOf(seed, size);
  const flags = Uint8Array.from(geo.flags);
  for (const o of geo.oases)
    for (let dy = -2; dy <= 2; dy++)
      for (let dx = -2; dx <= 2; dx++) {
        const x = o.x + dx, y = o.y + dy;
        if (dx + dy < 1 || x < 0 || y < 0 || x >= size || y >= size) continue;
        const i = y * size + x;
        if ((flags[i]! & GEO_OASIS_RING) !== 0) flags[i]! |= OASIS_FRONT;
      }
  const fertility = new Float32Array(size * size);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) fertility[y * size + x] = fertilityAt(seed, x, y);
  const rocks = clusterMask(seed, size, "rocks");
  const grove = clusterMask(seed, size, "grove");
  const shaped = shapeFeatures(seed, size);
  return {
    seed,
    size,
    fertility: Array.from({ length: size }, (_, y) => Array.from(fertility.subarray(y * size, (y + 1) * size))),
    flags: rows(size, (i) => hex2(flags[i]!)),
    rocks: rows(size, (i) => hex2(rocks[i]!)),
    grove: rows(size, (i) => hex2(grove[i]!)),
    wadis: geo.wadis.map((w) => w.map((t) => [t.x, t.y])),
    roads: geo.roads.map((r) => r.map((t) => [t.x, t.y])),
    oases: geo.oases.map((t) => [t.x, t.y]),
    featureWadis: SHAPED_SEEDS.includes(seed) ? shaped.wadis.map((p) => p.pts.map((q) => [q.x, q.y, q.w])) : null,
    featureRoads: SHAPED_SEEDS.includes(seed) ? shaped.roads.map((p) => p.pts.map((q) => [q.x, q.y, q.w])) : null,
  };
};

const build = (): unknown => ({
  size: SIZE,
  oasisFront: OASIS_FRONT,
  seeds: SEEDS.map(buildSeed),
});

describe("Godot ground fixtures", () => {
  const writing = process.env["GODOT_EXPORT"] === "1";

  test(writing ? "writes ground-fixtures.json" : "ground-fixtures.json is up to date (run `pnpm godot:export`)", () => {
    const data = build();
    if (writing) {
      mkdirSync(dirname(out.pathname), { recursive: true });
      writeFileSync(out, `${compactJson(data)}\n`);
      return;
    }
    expect(JSON.parse(readFileSync(out, "utf8"))).toEqual(JSON.parse(JSON.stringify(data)));
  });

});

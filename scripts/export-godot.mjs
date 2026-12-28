// Writes the generated data the Godot client reads: balance tables, fixtures, .po locales,
// the base sprite anchors and the golden fixtures. Run: pnpm godot:export. A test in each package fails when the committed files
// are stale. Node strips the TypeScript types on import. The golden fixtures come from Vitest files in packages/reference
// (GODOT_EXPORT=1) because some of its modules import JSON files that plain node cannot load. The art itself (the WebP files
// and art/*manifest.json) is written into apps/godot by pnpm art:process and pnpm art:terrain.
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { compactJson } from "../packages/rules/src/export/compact-json.ts";
import { buildGodotBalance, buildGodotDisplayFixtures, buildGodotHealFixtures, buildGodotMapFixtures, buildGodotUpgradeFixtures } from "../packages/rules/src/export/godot-data.ts";
import { buildPo, PO_LANGUAGES } from "../packages/locales/src/export-po.ts";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const godot = join(root, "apps", "godot");

const write = (rel, text) => {
  const path = join(godot, rel);
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, text);
  console.log("wrote", rel);
};

const json = (value) => `${compactJson(value)}\n`;

write("data/balance.json", json(buildGodotBalance()));
write("data/display-fixtures.json", json(buildGodotDisplayFixtures()));
write("data/map-fixtures.json", json(buildGodotMapFixtures()));
write("data/upgrade-fixtures.json", json(buildGodotUpgradeFixtures()));
write("data/heal-fixtures.json", json(buildGodotHealFixtures()));
for (const lang of PO_LANGUAGES) write(`locale/${lang}.po`, buildPo(lang));

// Base screen art: the anchors of the six building sprites and the ground slab (the subset of art/manifest.json).
const artManifest = JSON.parse(readFileSync(join(godot, "art/manifest.json"), "utf8"));
const baseKeys = ["hq", "farm", "armory", "treasury", "barracks", "hero_hall", "ground_tile"].map((id) => `buildings/${id}`);
write("art/buildings-manifest.json", json(Object.fromEntries(baseKeys.map((k) => [k, artManifest[k]]))));

console.log("generating data/base-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-base.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/ground-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-ground.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/report-time-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-report-time.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/training-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-training.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/alliance-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-alliance.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/speedup-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-speedup.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/heroes-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-heroes.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/marches-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-marches.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/rallies-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-rallies.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/march-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-march.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/tactics-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-tactics.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/guide-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-guide.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

console.log("generating data/tile-fixtures.json (vitest)");
execFileSync("pnpm", ["--filter", "@revolt/reference", "exec", "vitest", "run", "test/godot-tile.test.ts"], {
  cwd: root,
  stdio: "inherit",
  env: { ...process.env, GODOT_EXPORT: "1" },
});

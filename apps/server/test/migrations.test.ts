import { readdirSync } from "node:fs";
import { describe, expect, it } from "vitest";

// D1 applies migrations in filename order, and wrangler records each one by its filename. Two files with one number,
// or a gap, make the order ambiguous or easy to break, so the numbering is checked here.
const MIGRATIONS_DIR = new URL("../migrations/", import.meta.url);
const NAME = /^(\d{4})_[a-z0-9_]+\.sql$/;

describe("migration files", () => {
  const files = readdirSync(MIGRATIONS_DIR).filter((f) => f.endsWith(".sql")).sort();

  it("every file is named NNNN_snake_case.sql", () => {
    for (const f of files) expect(f, f).toMatch(NAME);
  });

  it("no two files share a number", () => {
    const numbers = files.map((f) => Number(f.slice(0, 4)));
    expect(new Set(numbers).size, files.join(", ")).toBe(numbers.length);
  });

  it("numbers run 0001 to the last file with no gaps", () => {
    const numbers = files.map((f) => Number(f.slice(0, 4)));
    expect(numbers).toEqual(numbers.map((_, i) => i + 1));
  });
});

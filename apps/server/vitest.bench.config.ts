import { defineConfig } from "vitest/config";

/** The load measurements, which are slow and print numbers instead of passing or failing. Not part of `pnpm test`. */
export default defineConfig({ test: { include: ["bench/**/*.bench.ts"] } });

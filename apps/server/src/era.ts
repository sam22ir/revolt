import { eraTimeline, isPreviewServer, type EraTimeline } from "@revolt/rules";
import { serverOpenedAt } from "./db/servers.ts";
import type { Env } from "./env.ts";

/** What the era switch reads. */
export type EraEnv = Pick<Env, "MODERN_ERA">;

/**
 * Whether `server` may reach the modern era. It is hidden until the colonial era is finished (the user's call, 28 Dec 2026):
 * only the `MODERN_ERA` var opens it. The admin's private preview servers always have it, so it can still be worked on.
 */
export const modernEraOpen = (env: EraEnv, server: string): boolean => env.MODERN_ERA === "1" || isPreviewServer(server);

/**
 * The timeline of `server`, opened at `openedAt`. While the modern era is hidden this is the timeline of a server with no opening:
 * the first era, no dates, so no countdown, jump, final push or announcement. Handlers ask this, never `eraTimeline` itself.
 */
export const timelineOf = (env: EraEnv, server: string, openedAt: number | null, now: number): EraTimeline =>
  eraTimeline(modernEraOpen(env, server) ? openedAt : null, now);

/** `timelineOf` with the opening read from the database. */
export const serverTimeline = async (env: Pick<Env, "DB" | "MODERN_ERA">, server: string, now: number): Promise<EraTimeline> =>
  // A hidden era needs no opening date, so nothing is asked.
  timelineOf(env, server, modernEraOpen(env, server) ? await serverOpenedAt(env.DB, server) : null, now);

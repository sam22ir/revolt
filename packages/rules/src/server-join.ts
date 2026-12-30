import { FIRST_SERVER } from "./background.ts";
import { CATCH_UP_WINDOW_MS } from "./data/era-jump.ts";
import { ERA_TRANSITION_MS } from "./data/eras.ts";

/**
 * A new server of a background opens when its first new player arrives this long after the newest one opened. The era plan has a
 * new server every 14 days; new players stop joining a server CATCH_UP_WINDOW_MS (4 days) before it jumps to the modern era, so
 * nobody starts with a few days of the first era left. Every server gets its own liberation era and its own jump.
 */
export const NEW_SERVER_EVERY_MS = ERA_TRANSITION_MS - CATCH_UP_WINDOW_MS;

/** A server and when it opened. */
export interface ServerOpening {
  readonly id: string;
  readonly openedAt: number;
}

/** The `n` of `<background>-<n>`. */
export const serverNumber = (server: string): number => Number(server.slice(server.lastIndexOf("-") + 1));

/** A world's name: `algeria-<n>` (FIRST_SERVER). */
const WORLD = /^algeria-[1-9][0-9]*$/;

/**
 * The world a new account joins at `now`, whatever land its player chose: the newest one, or the next (which the caller records as opened at
 * `now`) once the newest is NEW_SERVER_EVERY_MS old. With `stayTogether` everyone joins the newest one whatever its age: while the modern era
 * is hidden no server jumps, so nobody needs a young one, and friends who come later land on the same map.
 * Other names (previews) are ignored. A clock that went backwards never opens a server.
 */
export const serverToJoin = (servers: readonly ServerOpening[], now: number, stayTogether = false): string => {
  let newest: ServerOpening | null = null;
  for (const s of servers) if (WORLD.test(s.id) && (newest === null || serverNumber(s.id) > serverNumber(newest.id))) newest = s;
  if (newest === null) return FIRST_SERVER;
  const next = !stayTogether && now - newest.openedAt >= NEW_SERVER_EVERY_MS;
  return next ? `algeria-${serverNumber(newest.id) + 1}` : newest.id;
};

import { isPreviewServer, backgroundOfServer, serverFor, type BackgroundId } from "./background.ts";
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

/**
 * The server a new account of `background` joins at `now`: the newest one of that background, or the next one
 * (`<background>-<n+1>`, which the caller records as opened at `now`) once the newest is NEW_SERVER_EVERY_MS old.
 * With `stayTogether` everyone joins the newest one whatever its age: while the modern era is hidden no server jumps, so nobody
 * needs a young one, and friends who come later land on the same map.
 * Servers of other backgrounds and names no background owns are ignored. A clock that went backwards never opens a server.
 */
export const serverToJoin = (background: BackgroundId, servers: readonly ServerOpening[], now: number, stayTogether = false): string => {
  let newest: ServerOpening | null = null;
  for (const s of servers) {
    if (isPreviewServer(s.id)) continue;
    let owner: BackgroundId;
    try {
      owner = backgroundOfServer(s.id);
    } catch {
      continue;
    }
    if (owner === background && (newest === null || serverNumber(s.id) > serverNumber(newest.id))) newest = s;
  }
  if (newest === null) return serverFor(background);
  if (!stayTogether && now - newest.openedAt >= NEW_SERVER_EVERY_MS) return `${background}-${serverNumber(newest.id) + 1}`;
  return newest.id;
};

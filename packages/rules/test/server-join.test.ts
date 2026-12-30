import { expect, test } from "vitest";
import { CATCH_UP_WINDOW_MS, ERA_TRANSITION_MS, NEW_SERVER_EVERY_MS, serverToJoin } from "../src/index.ts";

const T0 = 1_700_000_000_000;
const DAY = 86_400_000;

test("the first account of a background opens its first server", () => {
  expect(serverToJoin("algeria", [], T0)).toBe("algeria-1");
  expect(serverToJoin("vietnam", [{ id: "algeria-1", openedAt: T0 }], T0)).toBe("vietnam-1");
});

test("a new server opens 4 days before the newest jumps to the modern era", () => {
  expect(NEW_SERVER_EVERY_MS).toBe(ERA_TRANSITION_MS - CATCH_UP_WINDOW_MS);
  expect(serverToJoin("algeria", [{ id: "algeria-1", openedAt: T0 }], T0 + 9 * DAY)).toBe("algeria-1");
  expect(serverToJoin("algeria", [{ id: "algeria-1", openedAt: T0 }], T0 + NEW_SERVER_EVERY_MS - 1)).toBe("algeria-1");
  expect(serverToJoin("algeria", [{ id: "algeria-1", openedAt: T0 }], T0 + NEW_SERVER_EVERY_MS)).toBe("algeria-2");
});

test("the newest server counts, by number and not by order", () => {
  const servers = [
    { id: "algeria-10", openedAt: T0 + 100 * DAY },
    { id: "algeria-2", openedAt: T0 + 14 * DAY },
    { id: "algeria-1", openedAt: T0 },
  ];
  expect(serverToJoin("algeria", servers, T0 + 105 * DAY)).toBe("algeria-10");
  expect(serverToJoin("algeria", servers, T0 + 111 * DAY)).toBe("algeria-11");
});

test("another land's newer world counts, unknown names do not", () => {
  const servers = [
    { id: "vietnam-5", openedAt: T0 + 50 * DAY },
    { id: "mars-9", openedAt: T0 + 50 * DAY },
    { id: "algeria-1", openedAt: T0 },
  ];
  expect(serverToJoin("algeria", servers, T0 + 51 * DAY)).toBe("algeria-5");
});

test("a clock that went backwards joins the newest server", () => {
  expect(serverToJoin("algeria", [{ id: "algeria-1", openedAt: T0 }], T0 - 5 * DAY)).toBe("algeria-1");
});

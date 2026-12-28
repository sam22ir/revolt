import { dailyIdsFor, missionDay, ERA_FINAL_PUSH_MS, ERA_SHIELD_MS, ERA_TRANSITION_MS } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { sendEraPushes } from "../src/push/era-push.ts";
import type { PushMessage, PushSender } from "../src/push/sender.ts";
import { body, startServer, T0, type Server, developedGuest } from "./harness.ts";
import { get, post } from "./live-helpers.ts";

const ADMIN = "admin-token-0123456789";
let server: Server;
beforeEach(async () => {
  server = await startServer({ ADMIN_TOKEN: ADMIN, MODERN_ERA: "1" });
});
afterEach(() => server.dispose());

const era = async (token: string): Promise<Record<string, unknown>> => (await get(server, token, "/v1/state")).era as Record<string, unknown>;
const dailyIds = async (token: string): Promise<string[]> => ((await get(server, token, "/v1/missions")).daily as { id: string }[]).map((m) => m.id);

test("the state reports the final push and the post-jump shield", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  server.now = T0 + ERA_TRANSITION_MS - ERA_FINAL_PUSH_MS;
  expect(await era(g.token)).toMatchObject({ finalPushActive: true, shieldActive: false });
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await era(g.token)).toMatchObject({ finalPushActive: false, shieldActive: true, shieldUntil: T0 + ERA_TRANSITION_MS + ERA_SHIELD_MS });
  server.now = T0 + ERA_TRANSITION_MS + ERA_SHIELD_MS;
  expect(await era(g.token)).toMatchObject({ shieldActive: false });
});

test("the final-push missions appear only in the last day before the jump", async () => {
  server.now = T0;
  const g = await developedGuest(server);
  const ordinary = () => [...dailyIdsFor(missionDay(server.now, "algeria"))];
  expect(await dailyIds(g.token)).toEqual(ordinary());
  server.now = T0 + ERA_TRANSITION_MS - 3_600_000;
  expect(await dailyIds(g.token)).toEqual([...ordinary(), "push_build", "push_train", "push_fight"]);
  server.now = T0 + ERA_TRANSITION_MS;
  expect(await dailyIds(g.token)).toHaveLength(4);
});

const preview = (token: string | null, b: unknown = {}) => server.request("POST", "/v1/admin/era-preview", { headers: token === null ? {} : { authorization: `Bearer ${token}` }, body: b });

test("the era preview needs the admin token, and does not exist without one", async () => {
  expect((await preview(null)).status).toBe(401);
  expect((await preview("wrong-token-0123456789")).status).toBe(401);
  const bare = await startServer();
  expect((await bare.request("POST", "/v1/admin/era-preview", { headers: { authorization: `Bearer ${ADMIN}` }, body: {} })).status).toBe(404);
  await bare.dispose();
});

test("the era preview opens a private server that jumps soon, and never touches a real server or places players on it", async () => {
  server.now = T0;
  const real = await developedGuest(server);
  const res = await preview(ADMIN, { jumpInMs: 60_000 });
  expect(res.status).toBe(201);
  const made = await body(res);
  expect(made.server).toBe("preview-algeria-1");
  expect(made.transitionAt).toBe(T0 + 60_000);
  expect(await era(made.token as string)).toMatchObject({ era: "liberation", transitionAt: T0 + 60_000 });
  server.now = T0 + 61_000;
  expect(await era(made.token as string)).toMatchObject({ era: "modern", shieldActive: true });
  // The real server and the next ordinary guest are unaffected.
  expect(await era(real.token)).toMatchObject({ era: "liberation", openedAt: T0 });
  const next = await developedGuest(server);
  expect(await era(next.token)).toMatchObject({ openedAt: T0 });
  // Running it again moves the same server's date back and gives a fresh account.
  const again = await body(await preview(ADMIN, { jumpInMs: 5 * 60_000 }));
  expect(await era(again.token as string)).toMatchObject({ era: "liberation" });
});

test("bad preview requests are refused", async () => {
  expect((await preview(ADMIN, { background: "mars" })).status).toBe(400);
  expect((await preview(ADMIN, { slot: 0 })).status).toBe(400);
  expect((await preview(ADMIN, { jumpInMs: "soon" })).status).toBe(400);
});

class FakeSender implements PushSender {
  sent: { tokens: readonly string[]; message: PushMessage }[] = [];
  dead: string[] = [];
  send = async (tokens: readonly string[], message: PushMessage): Promise<string[]> => {
    if (tokens.length > 0) this.sent.push({ tokens, message });
    return this.dead.filter((d) => tokens.includes(d));
  };
}

test("each era announcement is pushed once, in each device's language, and dead tokens are dropped", async () => {
  server.now = T0;
  const a = await developedGuest(server);
  const b = await developedGuest(server);
  await post(server, a.token, "/v1/push/register", { token: "tok-en", locale: "en" });
  await post(server, b.token, "/v1/push/register", { token: "tok-ar", locale: "ar" });
  const sender = new FakeSender();
  const db = server.env.DB;
  expect(await sendEraPushes(server.env, T0 + 3 * 86_400_000, sender)).toBe(0);
  const finalAt = T0 + ERA_TRANSITION_MS - ERA_FINAL_PUSH_MS + 60_000;
  expect(await sendEraPushes(server.env, finalAt, sender)).toBe(2);
  expect(await sendEraPushes(server.env, finalAt + 300_000, sender)).toBe(0);
  expect(sender.sent.map((s) => s.tokens)).toEqual([["tok-en"], ["tok-ar"]]);
  expect(sender.sent[0]!.message.title).toBe("The final push begins");
  expect(sender.sent[1]!.message.title).not.toBe(sender.sent[0]!.message.title);
  sender.dead = ["tok-ar"];
  const jumpAt = T0 + ERA_TRANSITION_MS + 60_000;
  expect(await sendEraPushes(server.env, jumpAt, sender)).toBe(2);
  expect(sender.sent.map((s) => s.message.title)).toContain("A new era has begun");
  const left = await db.prepare("SELECT token FROM push_tokens").all<{ token: string }>();
  expect(left.results.map((r) => r.token)).toEqual(["tok-en"]);
});

test("a server found long after its jump gets no stale announcement, and no sender means no pushes", async () => {
  server.now = T0;
  const a = await developedGuest(server);
  await post(server, a.token, "/v1/push/register", { token: "tok", locale: "en" });
  const sender = new FakeSender();
  expect(await sendEraPushes(server.env, T0 + ERA_TRANSITION_MS + 2 * 86_400_000, sender)).toBe(0);
  expect(await sendEraPushes(server.env, T0 + ERA_TRANSITION_MS + 60_000, null)).toBe(0);
});

test("registering a push token needs a session and a token", async () => {
  expect((await server.request("POST", "/v1/push/register", { body: { token: "x" } })).status).toBe(401);
  const g = await developedGuest(server);
  expect((await server.request("POST", "/v1/push/register", { token: g.token, body: {} })).status).toBe(400);
});

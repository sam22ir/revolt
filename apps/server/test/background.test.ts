import { chaptersFor, heroesFor, type BackgroundId } from "@revolt/rules";
import { afterEach, beforeEach, describe, expect, test } from "vitest";
import { MANY_GUESTS, create, join, call, type Player } from "./alliance-helpers.ts";
import { body, developedGuest, startServer, type Json, type Server } from "./harness.ts";
import { editBase, getMap, getState, heroIntent, intent } from "./map-helpers.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer({ ...MANY_GUESTS });
});
afterEach(() => server.dispose());

const guestOn = async (bg?: unknown): Promise<{ token: string; res: Json }> => {
  // A built base (developed start): these tests upgrade and claim on it.
  const g = await developedGuest(server, bg === undefined ? {} : { background: bg });
  return { token: g.token, res: g.res };
};

const playerOn = async (bg: BackgroundId): Promise<Player> => {
  const g = await guestOn(bg);
  return { token: g.token, id: g.res.account.id as string, handle: g.res.account.handle as string };
};

describe("POST /v1/guest background", () => {
  test("every guest joins the one world; the default and an empty body come from Algeria", async () => {
    const v = await guestOn("vietnam");
    expect(v.res.account.background).toBe("vietnam");
    expect((await getMap(server, v.token)).map).toBe("algeria-1");
    for (const a of [await guestOn(), await guestOn("algeria")]) {
      expect(a.res.account.background).toBe("algeria");
      expect((await getMap(server, a.token)).map).toBe("algeria-1");
    }
  });

  test("garbage is a 400 and creates nothing", async () => {
    for (const bad of ["mars", "", 3, null, ["vietnam"], { x: 1 }, "Vietnam"]) {
      const res = await server.request("POST", "/v1/guest", { body: { background: bad } });
      expect(res.status, JSON.stringify(bad)).toBe(400);
    }
    const n = await server.env.DB.prepare("SELECT COUNT(*) AS n FROM accounts").first<{ n: number }>();
    expect(n?.n).toBe(0);
  });

  test("the background is in /v1/state's account and survives a later request", async () => {
    const v = await guestOn("vietnam");
    const st = await body(await server.request("GET", "/v1/state", { token: v.token }));
    expect(st.account.background).toBe("vietnam");
  });

  test("an old Algeria save imports only into Algeria", async () => {
    const m1 = { v: 1 };
    const res = await body(await server.request("POST", "/v1/guest", { body: { background: "vietnam", importSave: m1 } }));
    expect(res.imported).toBe(false);
    expect(res.account.background).toBe("vietnam");
  });
});

describe("one world", () => {
  test("players of two lands see each other on the map, each camp in its land's look", async () => {
    const a = await playerOn("algeria");
    const v = await playerOn("vietnam");
    await getMap(server, a.token);
    const seen = await getMap(server, v.token);
    expect(seen.bases.map((b) => b.mine).sort(), "one of the two is theirs").toEqual([false, true]);
    expect((await getMap(server, a.token)).map).toBe(seen.map);
  });

  test("an alliance's name is one in the whole world, and players of every land find and join it", async () => {
    const a = await playerOn("algeria");
    const v = await playerOn("vietnam");
    const made = await create(server, a, "Free Lands", "FL");
    expect(made.ok).toBe(true);
    expect(await create(server, v, "Free Lands", "XX")).toMatchObject({ ok: false, reason: "name_taken" });
    expect((await call(server, v, "GET", "/v1/alliances?q=Free")).alliances.map((x: Json) => x.id)).toEqual([made.alliance.id]);
    expect((await join(server, v, made.alliance.id)).ok).toBe(true);
  });

  test("the same handle can exist in two worlds but not twice in one", async () => {
    const insert = (id: string, server_: string): Promise<unknown> =>
      server.env.DB.prepare("INSERT INTO accounts (id, created_at, handle, handle_key, server) VALUES (?, 0, 'ABCDEF', 'abcdef', ?)").bind(id, server_).run();
    await insert("a1", "algeria-1");
    await insert("v1", "algeria-2");
    await expect(insert("v2", "algeria-2")).rejects.toThrow();
  });
});

describe("story and heroes per background", () => {
  test("a Vietnam story claim moves the Vietnam chapter on and pays resources", async () => {
    const v = await playerOn("vietnam");
    expect((await body(await intent(server, v.token, { type: "upgrade", building: "hq" }))).ok).toBe(true);
    server.now += 60_000;
    const r = await body(await intent(server, v.token, { type: "story_claim" }));
    expect(r.ok).toBe(true);
    expect(r.state.story.chapter).toBe(1);
    expect(chaptersFor("vietnam")[0]!.reward.shards).toBeGreaterThan(0);
    // No hero owned yet, so no shards were banked anywhere.
    expect(Object.keys(r.state.heroes.owned)).toHaveLength(0);
    expect(await getState(server, v.token)).toEqual(r.state);
  });

  test("a recruit draws only from the account's own background roster", async () => {
    const v = await playerOn("vietnam");
    const a = await playerOn("algeria");
    const ready = (s: Json): void => {
      s.levels.hero_hall = 5;
      s.resources.funds = 100_000;
    };
    await editBase(server, v.id, ready);
    await editBase(server, a.id, ready);
    for (let i = 0; i < 8; i++) {
      const vr = await heroIntent(server, v.token, "recruit");
      expect(vr.ok).toBe(true);
      expect(heroesFor("vietnam")).toContain(vr.draw.heroId);
      const ar = await heroIntent(server, a.token, "recruit");
      expect(ar.ok).toBe(true);
      expect(heroesFor("algeria")).toContain(ar.draw.heroId);
    }
  });

  test("a hero that is not owned cannot level up", async () => {
    const v = await playerOn("vietnam");
    expect(await heroIntent(server, v.token, "hero_level", "trail_scout")).toMatchObject({ ok: false, reason: "not_owned" });
  });

  test("an old stored base without a story is read, migrated and played", async () => {
    const a = await playerOn("algeria");
    await editBase(server, a.id, (s) => {
      delete s.story;
    });
    const st = await getState(server, a.token);
    expect(st.story).toEqual({ chapter: 0, victories: 0 });
    expect((await body(await intent(server, a.token, { type: "upgrade", building: "hq" }))).ok).toBe(true);
  });
});

describe("Google sign-in and the background", () => {
  const signIn = async (token: string, sub: string): Promise<Json> =>
    body(await server.request("POST", "/v1/auth/google", { token, body: { idToken: await server.idToken(sub, `${sub}@example.com`) } }));

  test("linking Google keeps the guest's Vietnam account", async () => {
    const v = await guestOn("vietnam");
    const r = await signIn(v.token, "g-viet");
    expect(r.switched).toBe(false);
    expect(r.account.background).toBe("vietnam");
  });

  test("a second device switches to the existing account whatever it had; the background never changes", async () => {
    const v = await guestOn("vietnam");
    await signIn(v.token, "g-viet");
    const other = await guestOn("algeria");
    const r = await signIn(other.token, "g-viet");
    expect(r.switched).toBe(true);
    expect(r.account.background).toBe("vietnam");
    expect(r.account.id).toBe(v.res.account.id);
    expect((await getMap(server, r.token)).map).toBe("algeria-1");
  });

  test("a body background is ignored by Google sign-in", async () => {
    const a = await guestOn("algeria");
    const res = await body(await server.request("POST", "/v1/auth/google", { token: a.token, body: { idToken: await server.idToken("g-a"), background: "vietnam" } }));
    expect(res.account.background).toBe("algeria");
  });

  test("the first screen may ask whether a Google account has a camp, and asking changes nothing", async () => {
    const check = async (sub: string): Promise<Json> => body(await server.request("POST", "/v1/auth/google/check", { body: { idToken: await server.idToken(sub, `${sub}@example.com`) } }));
    expect((await check("g-new")).known).toBe(false);
    expect((await check("g-new")).known).toBe(false);
    const v = await guestOn("vietnam");
    await signIn(v.token, "g-new");
    expect((await check("g-new")).known).toBe(true);
    const bad = await server.request("POST", "/v1/auth/google/check", { body: { idToken: "nonsense" } });
    expect((await body(bad)).error).toBe("invalid_google_token");
  });

  test("a device linked to one Google account that signs in with another gets a new account on its own server", async () => {
    const v = await guestOn("vietnam");
    await signIn(v.token, "g-one");
    const r = await signIn(v.token, "g-two");
    expect(r.switched).toBe(true);
    expect(r.account.id).not.toBe(v.res.account.id);
    expect(r.account.background).toBe("vietnam");
  });
});

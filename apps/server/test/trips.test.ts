import { baseSiteOk, type MapSnapshot } from "@revolt/rules";
import { expect, test } from "vitest";
import { buildNear, MANY_GUESTS, post, team } from "./alliance-helpers.ts";
import { startServer } from "./harness.ts";
import { editBase, getMap } from "./map-helpers.ts";
import { LONG } from "./rows.ts";
import { countTrips } from "./trips.ts";

test("every action answers after a few trips to the database", async () => {
  const s = await startServer(MANY_GUESTS);
  const t = await team(s, 2, "Quick One", "QK");
  const me = t.leader;
  for (const p of [me, ...t.members]) await editBase(s, p.id, (st) => {
    st.resources = { food: 9000, materiel: 9000, funds: 9000, support: 500, water: 0, fuel: 0 };
    st.troops.infantry = 500;
  });
  const snap: MapSnapshot = await getMap(s, me.token);
  let home = { x: 0, y: 0 };
  find: for (let y = 66; y < snap.size - 12; y += 3)
    for (let x = 12; x < snap.size - 12; x += 3) if (baseSiteOk(snap.terrainSeed, x, y) && (await post(s, me, "/v1/alliance/hq", { x, y })).ok === true) { home = { x, y }; break find; }
  const plain = s.env.DB;
  const trips = countTrips(plain);
  const seen: Record<string, number> = {};
  const measure = async (name: string, method: string, path: string, body?: unknown, ok: unknown = true): Promise<void> => {
    (s.env as { DB: unknown }).DB = trips.db;
    s.trip = trips.trip;
    trips.count = 0;
    trips.calls = 0;
    let waits = 0;
    s.answered = () => void (waits = trips.count);
    const r = await (await s.request(method, path, { token: me.token, body })).json() as { ok?: boolean; reason?: string };
    seen[name] = waits;
    (s.env as { DB: unknown }).DB = plain;
    s.trip = async () => undefined;
    if (method === "POST") expect.soft(r.ok, `${name}: ${r.reason}`).toBe(ok);
  };
  await measure("state", "GET", "/v1/state");
  await measure("alliance", "GET", "/v1/alliance");
  await measure("missions", "GET", "/v1/missions");
  await getMap(s, t.members[0]!.token);
  const { at } = await buildNear(s, me, "shared_store", home);
  await plain.prepare("DELETE FROM alliance_buildings").run();
  await measure("start", "POST", "/v1/alliance/building/start", { building: "field_hospital", ...at });
  await measure("donate", "POST", "/v1/alliance/building/donate", { building: "field_hospital", offer: { food: 9000, materiel: 9000, funds: 9000 } });
  await measure("workers", "POST", "/v1/alliance/building/workers", { building: "field_hospital", count: 40 });
  await measure("send", "POST", "/v1/alliance/send", { handle: t.members[0]!.handle, offer: { food: 10 } });
  await measure("guard", "POST", "/v1/alliance/guard", { handle: t.members[0]!.handle, troops: { infantry: 5 } });
  await measure("upgrade", "POST", "/v1/intent", { type: "upgrade", building: "hq" });
  await measure("train", "POST", "/v1/intent", { type: "train", troop: "infantry", count: 5 });
  await measure("help", "POST", "/v1/help/request", { kind: "upgrade" });
  await measure("gift", "POST", "/v1/intent", { type: "open_gift", gift: "daily" });
  await measure("harvest", "POST", "/v1/intent", { type: "harvest_start", site: snap.sites!.find((x) => !x.occupied)!.id, troops: { infantry: 5 } });
  // The player waits for every one of these, one after the other. Before they were counted, sending soldiers took 54, and reading the alliance 29.
  for (const [name, waits] of Object.entries(seen)) expect.soft(waits, `${name} waits ${waits} times`).toBeLessThanOrEqual(7);
  expect.soft(seen.state, "the camp").toBeLessThanOrEqual(2);
  expect.soft(seen.alliance, "the alliance").toBeLessThanOrEqual(3);
  await s.dispose();
}, LONG);

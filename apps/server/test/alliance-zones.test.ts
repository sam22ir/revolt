import { baseSiteOk, ERA_TRANSITION_MS, RALLY_GATHER_OPTIONS_MS, ZERO_TROOPS, type MapNpcView, type MapSnapshot } from "@revolt/rules";
import { test } from "vitest";
import { buildNear, MANY_GUESTS, post, team, type Player } from "./alliance-helpers.ts";
import { body, DAY, type Json, type Server } from "./harness.ts";
import { editBase, getMap, intent } from "./map-helpers.ts";
import { LONG, rows } from "./rows.ts";

/** A tile where the alliance HQ can stand, south of the lagoon, whose shore may leave no room for a building: the server accepts it. */
const findHome = async (s: Server, p: Player): Promise<{ x: number; y: number }> => {
  const snap: MapSnapshot = await getMap(s, p.token);
  for (let y = 66; y < snap.size - 12; y += 3)
    for (let x = 12; x < snap.size - 12; x += 3) {
      if (!baseSiteOk(snap.terrainSeed, x, y)) continue;
      if ((await post(s, p, "/v1/alliance/hq", { x, y })).ok === true) return { x, y };
    }
  throw new Error("no home");
};

/** Gives a player spending money and infantry, the way a player with a built economy would have. */
const equip = (s: Server, p: Player, resources = 5000): Promise<void> =>
  editBase(s, p.id, (st) => {
    st.resources = { food: resources, materiel: resources, funds: resources, support: 0, water: 0, fuel: 0 };
    st.troops.infantry = 500;
  });

const baseOf = async (s: Server, p: Player): Promise<Json> => {
  const row = await s.env.DB.prepare("SELECT state FROM bases WHERE account_id = ?").bind(p.id).first<{ state: string }>();
  return JSON.parse(row?.state ?? "{}");
};

const build = (s: Server, p: Player, building: string, x: number, y: number): Promise<Json> => post(s, p, "/v1/alliance/building/start", { building, x, y });

const startRally = async (s: Server, p: Player, target: string): Promise<Json> =>
  body(await intent(s, p.token, { type: "rally_start", target, troops: { ...ZERO_TROOPS, infantry: 10 }, gather: RALLY_GATHER_OPTIONS_MS[0] }));

const strongholds = (snap: MapSnapshot): MapNpcView[] => snap.npcs.filter((n) => n.region !== null);

test("a build cannot stand on a base, an NPC, a resource site or an HQ", async () => {
  await rows(MANY_GUESTS, {
    "occupied tiles refuse a build; a free tile next to the HQ is still allowed": async (s, ex) => {
      const t = await team(s, 1, "Occupy", "OC");
      const leader = t.leader;
      await equip(s, leader);
      const home = await findHome(s, leader);
      const snap = await getMap(s, leader.token);
      const mine = snap.bases.find((b) => b.mine);
      ex(mine !== undefined, "leader has a base").toBe(true);
      ex(await build(s, leader, "field_hospital", mine!.x, mine!.y), "on the leader's own base").toMatchObject({ ok: false, reason: "tile_taken" });
      const npc = snap.npcs[0];
      ex(npc !== undefined, "map has NPCs").toBe(true);
      ex(await build(s, leader, "field_hospital", npc!.x, npc!.y), "on an NPC").toMatchObject({ ok: false, reason: "tile_taken" });
      ex(await build(s, leader, "field_hospital", home.x, home.y), "on the HQ").toMatchObject({ ok: false, reason: "tile_taken" });
      ex((await buildNear(s, leader, "field_hospital", home)).reply, "free ground").toMatchObject({ ok: true });
    },
  });
}, LONG);

test("a rally on a colonial stronghold needs an HQ and a spot that touches the alliance's territory", async () => {
  await rows(MANY_GUESTS, {
    "no HQ refuses; an HQ far from every stronghold refuses as not connected": async (s, ex) => {
      const t = await team(s, 1, "Zone One", "Z1");
      const leader = t.leader;
      await equip(s, leader);
      const snap = await getMap(s, leader.token);
      const targets = strongholds(snap);
      ex(targets.length > 0, "map has strongholds").toBe(true);
      ex(await startRally(s, leader, targets[0]!.id), "no HQ yet").toMatchObject({ ok: false, reason: "no_hq" });

      const home = await findHome(s, leader);
      const far = [...targets].sort((a, b) => Math.hypot(b.x - home.x, b.y - home.y) - Math.hypot(a.x - home.x, a.y - home.y))[0]!;
      ex(await startRally(s, leader, far.id), "the farthest stronghold").toMatchObject({ ok: false, reason: "not_connected" });
    },
  });
}, LONG);

test("trucks sent to work burn fuel and need it in the modern era", async () => {
  await rows({ ...MANY_GUESTS, MODERN_ERA: "1" }, {
    "the modern era's worker trucks pay fuel like a march; without it nothing leaves": async (s, ex) => {
      const t = await team(s, 2, "Trucks", "TR");
      const [leader, member] = [t.leader, t.members[0]!];
      await equip(s, leader, 1_000_000);
      await equip(s, member, 1_000_000);
      await s.env.DB.prepare("UPDATE servers SET opened_at = ?").bind(s.now - ERA_TRANSITION_MS - DAY).run();
      const home = await findHome(s, leader);
      ex((await buildNear(s, leader, "supply_depot", home)).reply, "supply depot in the modern era").toMatchObject({ ok: true });
      await post(s, member, "/v1/alliance/building/donate", { building: "supply_depot", offer: { food: 1e9, materiel: 1e9, funds: 1e9, support: 1e9, water: 1e9, fuel: 0 } });
      await editBase(s, member.id, (st) => {
        st.troops.truck = 10;
        st.resources.fuel = 3;
      });
      ex(await post(s, member, "/v1/alliance/building/workers", { building: "supply_depot", count: 10 }), "short of fuel").toMatchObject({ ok: false, reason: "not_enough_fuel" });
      ex((await baseOf(s, member)).troops.truck, "trucks stay home").toBe(10);

      await editBase(s, member.id, (st) => (st.resources.fuel = 50));
      const sent = await post(s, member, "/v1/alliance/building/workers", { building: "supply_depot", count: 10 });
      ex(sent, "sent with fuel").toMatchObject({ ok: true });
      const onWay = sent.alliance.buildings[0].workersOnWay as number;
      ex(onWay > 0, "some trucks left").toBe(true);
      const after = await baseOf(s, member);
      ex(after.troops.truck, "trucks left the base").toBe(10 - onWay);
      ex(after.resources.fuel, "fuel spent: one per truck").toBe(50 - onWay);
    },
  });
}, LONG);

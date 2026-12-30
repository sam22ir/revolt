import { ZERO_TROOPS } from "@revolt/rules";
import { createBaseState } from "@revolt/rules";
import { afterEach, beforeEach, expect, test } from "vitest";
import { startServer, T0, type Server, developedGuest } from "./harness.ts";
import { getState } from "./map-helpers.ts";

let server: Server;
beforeEach(async () => {
  server = await startServer();
});
afterEach(() => server.dispose());

test("a base saved with legacy troop types loads with its units folded into infantry", async () => {
  const d = await developedGuest(server);
  const accountId = d.res.account.id as string;
  const legacy = { ...createBaseState(T0), troops: { infantry: 5, scouts: 3, heavy: 2, porters: 1 } };
  await server.env.DB.prepare("UPDATE bases SET state = ?, version = version + 1 WHERE account_id = ?")
    .bind(JSON.stringify(legacy), accountId)
    .run();
  const state = await getState(server, d.token);
  expect(state.troops).toEqual({ ...ZERO_TROOPS, infantry: 11 });
});

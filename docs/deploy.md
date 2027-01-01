# Deploying to Cloudflare (free tier)

Live URL: **https://revolt-server.nafaa-store.workers.dev** (one Worker serves the web build and the API/WebSockets, so there is no CORS).

## What exists (account samirsaadi610@gmail.com, all new, all `revolt-` prefixed)

- Worker `revolt-server` (`apps/server/src/index.ts`; never the e2e entry, so `/__test/*` returns 404).
- D1 database `revolt-db` (id in `apps/server/wrangler.jsonc`). Migrations `0001`–`0005` were applied remotely at the first deploy (2026-10-20). Checked on the live database on 29 Dec 2026: everything through `0015_era_push.sql` is applied (last deploy 29 Nov 2026); only `0016_guide.sql` is pending.
- Durable Objects `WorldMap` and `AllianceRoom`, SQLite-backed (migrations v1, v2), Free-plan compatible.
- Cron trigger `0 3 * * *` (daily cleanup). The free plan allows five for the whole account, so the era jump's `*/5 * * * *` stays out of `wrangler.jsonc` while the modern era is hidden.
- Static assets: `apps/godot/build/web-deploy`, uploaded with the Worker via `--assets`. (The version live today was deployed before this and still serves the old Phaser client.)

Google sign-in is off (`GOOGLE_CLIENT_IDS` empty, client built without `VITE_GOOGLE_CLIENT_ID`): the app is guest-only and shows no Google button. To enable it, follow `google-oauth-setup.md`, add the web client ID to `wrangler.jsonc` and build with `VITE_GOOGLE_CLIENT_ID`.

## Deploy the server (checklist)

Production has not been changed by the Godot work. Do these in order, and only with the user's approval (CLAUDE.md: never deploy without it).

1. **Check locally, nothing remote:** `pnpm --filter @revolt/server deploy:check` (a dry-run bundle of the Worker and the local migration list). Then `pnpm test` and `pnpm typecheck`.
2. **Read the pending list (read-only):** `cd apps/server && npx wrangler d1 migrations list DB --remote`.
3. **Apply migrations before the Worker.** `cd apps/server && npx wrangler d1 migrations apply DB --remote` applies, in filename order, `0006_live.sql` (events, passes, store, boards; tables only), `0007_missions.sql`, `0008_player_names.sql`, `0009_servers.sql` (records each existing server as opened now, so its 14-day era starts at this deploy) and `0010_liberations.sql`. None of them depends on another's data; `0009` only reads `accounts`. None drops game data (`0008` only swaps an index and fills `handle_key`), so the old Worker keeps working until step 5.
4. **Secrets and vars:**
   - `REVENUECAT_SECRET`: `cd apps/server && npx wrangler secret put REVENUECAT_SECRET` (RevenueCat secret API key). Unset means the store is browse-only and `POST /v1/store/redeem` answers 503 `billing_not_configured`. Never set `BILLING_ALLOW_SANDBOX` on production.
   - `GOOGLE_CLIENT_IDS`: a plain var in `apps/server/wrangler.jsonc`, not a secret (it is the public web client ID, read as `env.GOOGLE_CLIENT_IDS` in `src/handlers/google.ts`). Empty keeps Google sign-in off. Setting it with `wrangler secret put` would clash with the var of the same name, so put the ID in `wrangler.jsonc` (see `docs/google-oauth-setup.md`).
5. **Deploy the Worker:** `pnpm --filter @revolt/server deploy:prod`. It exports the Godot web build (`pnpm godot:web`), packs it for Cloudflare (`pnpm godot:web:pack`: a file there may be 25 MiB at most, so the engine and the game data are gzipped and cut into parts that the page joins), applies pending migrations again (a no-op after step 3), and uploads the Worker with `apps/godot/build/web-deploy` as static assets. The Android build is a separate APK. Needs Godot and its web export templates on this machine.
6. **Smoke test** the live URL in a browser (guest sign-in, base screen) and check `GET /v1/map` answers 200.

**Legacy client:** `pnpm --filter @revolt/server deploy:legacy` still ships the old Phaser client (`apps/client`), in case the Godot web build has to be taken back. Do not delete `apps/client` until the Godot build is accepted on a phone and the user says yes.

**Pending (1 Jan 2027):** `0023_builders.sql` adds two columns (`work_done`, `work_at`) to `alliance_buildings`. It must be applied before the new Worker. The app that is installed now keeps working with the new Worker;
the new app needs the new Worker (`open_gifts`, `march_hasten`, `march_recall`), so install it after the deploy.
The map sets itself right at its first start after the deploy (`UPKEEP` 3: real squares for everything): some targets move, and a few villages step aside. Nothing to run by hand.

**Migration numbering:** the files must be numbered `0001`–`0010` with no repeats or gaps. `apps/server/test/migrations.test.ts` checks this in `pnpm test`. `0006_live.sql` is the number that `docs/deploy.md` and `docs/godot-migration.md` refer to, so it keeps its name. `0006_liberations.sql` was renamed to `0010_liberations.sql` before any remote apply: wrangler records applied migrations by filename, and a file that was never applied remotely can be renamed safely. If `0006_liberations` was in fact applied remotely, the rename would make wrangler try to create `liberations` again and fail; check with step 2 first.

## Redeploy

```bash
pnpm --filter @revolt/server deploy:prod
```

It builds and packs the Godot web client, applies pending D1 migrations to the remote database and deploys. Needs `wrangler login` (OAuth) on this machine. The deployed config lives on branch `main`; `art-direction` does not have it until merged.

### From GitHub (no computer needed)

The workflow "Deploy to production" (`.github/workflows/deploy.yml`) runs the tests and the same command. It is started by hand and only from `main`. It needs the repository
secret `CLOUDFLARE_API_TOKEN`: a Cloudflare token from the template "Edit Cloudflare Workers", with "Account, D1, Edit" added, for this account only.

## Roll back

```bash
cd apps/server && npx wrangler rollback
```

Rolls the Worker (code and assets) to the previous version. D1 migrations are not rolled back: write a new migration instead.

## Delete everything

```bash
cd apps/server && npx wrangler delete revolt-server && npx wrangler d1 delete revolt-db
```

If `wrangler delete` refuses because of the Durable Objects (not verified), first deploy a migration `{ "tag": "v3", "deleted_classes": ["WorldMap", "AllianceRoom"] }` with the bindings removed; that permanently deletes the game data. After deleting `revolt-db`, local dev is unaffected; rerun `pnpm --filter @revolt/server db:migrate:local` if you recreate it.

## Open it on the phone

Open the live URL in Chrome on the Android phone. No USB or Wi-Fi setup is needed. The first visit creates a guest account (kept in this browser's `localStorage`; clearing site data loses it). Then run the checklist in `device-testing.md`.

## Notes

- Guest creation is limited to 30 per IP per hour (`GUEST_LIMIT_PER_HOUR`). Your phone and this machine may share a public IP; smoke tests use slots.
- A guest that is logged out or abandoned is deleted by the daily cleanup after 30 days; one that keeps a session is never deleted.
- Free-tier limits: 100,000 Worker requests/day, 100,000 Durable Object requests/day, 5 million D1 reads/day.
- `ALLOWED_ORIGINS` includes the workers.dev origin (needed for the WebSocket origin check). A custom domain must be added there.

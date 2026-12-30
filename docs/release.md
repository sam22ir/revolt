# Release checklist (M7): manual steps

M7 is code-complete but **not accepted**. The code for billing and crash reporting is in the repo; the steps below need accounts or devices that are not.

## Billing (Google Play Billing via RevenueCat)
Built: the Worker's verifier (`apps/server/src/billing/revenuecat-billing.ts`) posts the Play purchase token to RevenueCat's `POST /v1/receipts` and grants only when RevenueCat lists the sku from the Play store. The Godot client (`apps/godot/scripts/platform/billing.gd`, `purchase_flow.gd`) buys through the official Godot Play Billing plugin, sends `{sku, provider: "google", receipt: <purchase token>}` to `/v1/store/redeem`, and consumes the purchase only after the server granted it. Outages keep the purchase and retry at the next start-up; refusals are never consumed, so Google refunds them after three days. Still to do by hand:
1. Godot: Project > Install Android Build Template (the Android preset now uses a Gradle build, which both plugins need). The `apps/godot/android/` folder it creates stays out of git.
2. Install the Play Billing plugin from https://github.com/godot-sdk-integrations/godot-google-play-billing (release for Godot 4.2+) into `apps/godot/addons/GodotGooglePlayBilling/` and enable it under Project Settings > Plugins. Check that its client script is at `addons/GodotGooglePlayBilling/BillingClient.gd` (`Billing.PLUGIN_CLIENT`); fix the constant if the release names it differently.
3. Play Console: the app, an internal testing track, and one-time in-app products whose ids equal the `PRODUCT_SKUS` in `packages/rules/src/data/store.ts`. License testers.
4. RevenueCat (free tier): project, Play app, link the Play service account, the same product ids.
5. `wrangler secret put REVENUECAT_SECRET` (the RevenueCat **secret** API key). For the internal test track only, set the var `BILLING_ALLOW_SANDBOX=1` so license-tester purchases count; never on the production Worker.
6. Confirm the deployed Worker has no test verifier (`test/live-misc.test.ts` checks).
7. Declare: no paid-only heroes, no loot boxes (no draws exist yet; if added, publish odds and a pity counter per GDD §8).
8. The Godot store page (`scripts/store/`, the round button in the base's bottom corner) sells only when `Billing.available()` and the server says `canRedeem`; otherwise it shows the offers with Buy off and says why.

## Crash reporting (Sentry)
Built, both sides, one Sentry project (events tagged `service=client` or `service=server`). The DSN is a public client key, so it is committed: the Worker's `SENTRY_DSN` var (`apps/server/wrangler.jsonc`) and the Godot setting `revolt/crash/sentry_dsn` (`apps/godot/project.godot`).
- Client: `apps/godot/scripts/platform/sentry_reporter.gd` (autoload `SentryReporter`) posts script and engine errors to Sentry's envelope endpoint over HTTP, with no SDK. It is on only when the player turned crash reports on (Settings > About > Privacy; the switch explains what is sent first; off by default, saved in `user://settings.cfg`). It is off in headless runs and defers to the official SDK (`CrashReporting`, `addons/sentry/`) if that is ever installed, so nothing is sent twice. No user, account id, guest tag or typed text is attached.
- Server: `apps/server/src/worker-handler.ts` wraps the Worker with `@sentry/cloudflare` (`src/sentry.ts`). Errors the app catches and answers with a 500 are sent through `sentryCrashReporter`. Without a DSN the SDK sends nothing.

Still to do by hand:
1. Deploy the Worker (`docs/deploy.md`); the new `nodejs_compat` flag and the `SENTRY_DSN` var take effect with it.
2. On the phone: check that nothing is sent with the switch off, and that a test error arrives with it on (Sentry shows `service` and `platform` tags).
3. Have the consent text and privacy policy reviewed (ar, fr, en) before release.
4. Analytics events are not wired; the switch's text already covers "usage" so the same choice can gate them later.

## Play Console forms
- Data safety: guest account id, optional Google email, analytics and crash data (only if consented), purchase records.
- **Player safety (done):** a tap on a chat message reports it or hides its writer; three different reporters in a day silence a player for a day; Settings > Account deletes the account and
  everything with it. The store form also asks for a web address where deletion can be requested.
- Privacy policy URL; in-app link to it. Content rating questionnaire (war setting, no depiction of atrocities). Target audience: not for children.
- Historical content note: GDD §6; the historian review gate (`docs/story-review.md`, chapters and event text) must be passed first.
- Permissions list, target API level and 64-bit check, store listing text and screenshots in ar, fr, en (screenshots en and ar from CI `screens/`).

## Before submitting
- Apply D1 migration `0006` and deploy (`docs/deploy.md`).
- Design pass on placeholder numbers: event tiers, pass XP, speed-up cap, bundle sizes.
- Real-phone acceptance (M7 "done when"): events show and pay, boards rank, pass tiers claim, a test purchase completes with a license tester, crash reports arrive only with the switch on, RTL checked on every Live tab.

## Rollback
Server: redeploy the previous Worker version (migration 0006 only adds tables; old code ignores them). Client: halt the Play rollout and ship the previous build. Never re-use a store transaction id: redemption is idempotent per transaction.

## Numbers

`stats_days` (D1) holds counts for each day, written by the nightly cron from what is stored anyway (`src/db/stats.ts`): `new`, `active`, `back_1` of `from_1`, `back_7` of `from_7`, and
`guide_<stage>` for where the day's new players are in the opening. No account, name or device. Read them with
`SELECT day, name, n FROM stats_days ORDER BY day DESC, name`.

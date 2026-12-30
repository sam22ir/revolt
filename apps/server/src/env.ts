import type { JWTVerifyGetKey } from "jose";
import type { Db } from "./db/db.ts";
import type { RoomApi, RoomNamespace } from "./alliance/room-client.ts";
import type { MapApi, MapNamespace } from "./map/map-client.ts";
import type { BillingVerifier } from "./billing/billing.ts";
import type { Analytics, CrashReporter } from "./telemetry.ts";

/** Bindings and vars from wrangler config. */
export interface Env {
  readonly DB: Db;
  /** One WorldMap Durable Object per server map (GDD §5). */
  readonly WORLD_MAP: MapNamespace;
  /** One AllianceRoom Durable Object per alliance: its chat. */
  readonly ALLIANCE_ROOM: RoomNamespace;
  /** Comma-separated Google OAuth client IDs accepted as `aud` (the web client ID). Empty disables Google. */
  readonly GOOGLE_CLIENT_IDS: string;
  /** Comma-separated origins allowed by CORS. */
  readonly ALLOWED_ORIGINS: string;
  /** Guest accounts one client IP (IPv6: /64) may create per hour. Unset or invalid: `DEFAULT_GUEST_LIMIT_PER_HOUR`. */
  readonly GUEST_LIMIT_PER_HOUR?: string;
  /** Secret for receipt checking (RevenueCat). Set with `wrangler secret put`; never in the repo. Unset: the store is browse-only. */
  readonly REVENUECAT_SECRET?: string;
  /** "1" accepts Play sandbox (license tester) purchases. Only for the internal test track, never production. */
  readonly BILLING_ALLOW_SANDBOX?: string;
  /** Sentry DSN for server errors (src/sentry.ts). Unset: nothing is sent. Set as a [vars] entry in wrangler.jsonc: the DSN is public. */
  readonly SENTRY_DSN?: string;
  /** Service-account JSON key for Firebase Cloud Messaging (`wrangler secret put FCM_SERVICE_ACCOUNT`). Unset: no push notifications. */
  readonly FCM_SERVICE_ACCOUNT?: string;
  /** Bearer token for the era preview tool (`wrangler secret put ADMIN_TOKEN`). Unset: the admin routes answer 404. */
  readonly ADMIN_TOKEN?: string;
  /** "1" lets servers reach the modern era (src/era.ts). Anything else hides it: every server stays in the colonial era. */
  /** The lands that are open, by mechanical id with commas; all of them when it is not set. */
  readonly LANDS?: string;
  readonly MODERN_ERA?: string;
}

export const DEFAULT_GUEST_LIMIT_PER_HOUR = 30;

export const guestLimitPerHour = (env: Env): number => {
  const n = Number(env.GUEST_LIMIT_PER_HOUR);
  return Number.isInteger(n) && n > 0 ? n : DEFAULT_GUEST_LIMIT_PER_HOUR;
};

/** Things the entry module decides: the clock, where Google's signing keys come from, and how to reach a map. */
export interface Deps {
  readonly now: () => number;
  readonly googleKeys: JWTVerifyGetKey;
  readonly map: (env: Env, server: string) => MapApi;
  readonly room: (env: Env, allianceId: string) => RoomApi;
  /** How purchase receipts are checked. The deployed Worker never has the test verifier. */
  readonly billing: (env: Env) => BillingVerifier;
  readonly analytics: Analytics;
  readonly crash: CrashReporter;
}

export const csv = (v: string): string[] =>
  v
    .split(",")
    .map((s) => s.trim())
    .filter((s) => s.length > 0);

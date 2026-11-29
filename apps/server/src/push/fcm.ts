import { importPKCS8, SignJWT } from "jose";
import type { Env } from "../env.ts";
import type { PushMessage, PushSender } from "./sender.ts";

const SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const PARALLEL = 20;

interface ServiceAccount {
  readonly project_id: string;
  readonly client_email: string;
  readonly private_key: string;
}

const parseAccount = (raw: string): ServiceAccount | null => {
  try {
    const v: unknown = JSON.parse(raw);
    if (typeof v !== "object" || v === null) return null;
    const o = v as Record<string, unknown>;
    return typeof o.project_id === "string" && typeof o.client_email === "string" && typeof o.private_key === "string"
      ? { project_id: o.project_id, client_email: o.client_email, private_key: o.private_key }
      : null;
  } catch {
    return null;
  }
};

/** An OAuth access token for Firebase Cloud Messaging, from the service account's signed assertion. */
const accessToken = async (acc: ServiceAccount, now: number): Promise<string> => {
  const key = await importPKCS8(acc.private_key, "RS256");
  const t = Math.floor(now / 1000);
  const assertion = await new SignJWT({ scope: SCOPE }).setProtectedHeader({ alg: "RS256", typ: "JWT" }).setIssuer(acc.client_email).setSubject(acc.client_email).setAudience(TOKEN_URL).setIssuedAt(t).setExpirationTime(t + 3000).sign(key);
  const res = await fetch(TOKEN_URL, { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }) });
  if (!res.ok) throw new Error(`fcm token ${res.status}`);
  const body = (await res.json()) as { access_token?: unknown };
  if (typeof body.access_token !== "string") throw new Error("fcm token missing");
  return body.access_token;
};

/**
 * Firebase Cloud Messaging (HTTP v1), from the `FCM_SERVICE_ACCOUNT` secret (the service account's JSON key).
 * Null when the secret is unset or broken: the game then simply sends no notifications.
 */
export const fcmSender = (env: Env, now: () => number = Date.now): PushSender | null => {
  const acc = env.FCM_SERVICE_ACCOUNT === undefined ? null : parseAccount(env.FCM_SERVICE_ACCOUNT);
  if (acc === null) return null;
  return {
    send: async (tokens: readonly string[], message: PushMessage): Promise<string[]> => {
      if (tokens.length === 0) return [];
      const bearer = await accessToken(acc, now());
      const dead: string[] = [];
      const one = async (token: string): Promise<void> => {
        const res = await fetch(`https://fcm.googleapis.com/v1/projects/${acc.project_id}/messages:send`, {
          method: "POST",
          headers: { authorization: `Bearer ${bearer}`, "content-type": "application/json" },
          body: JSON.stringify({ message: { token, notification: { title: message.title, body: message.body }, data: message.data, android: { priority: "HIGH" } } }),
        });
        // 404 UNREGISTERED and 400 INVALID_ARGUMENT mean the token will never work again.
        if (res.status === 404 || res.status === 400) dead.push(token);
      };
      for (let i = 0; i < tokens.length; i += PARALLEL) await Promise.all(tokens.slice(i, i + PARALLEL).map(one));
      return dead;
    },
  };
};

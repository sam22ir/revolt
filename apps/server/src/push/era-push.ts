import { eraTimeline } from "@revolt/rules";
import { ar, en, fr, flattenLocale } from "@revolt/locales";
import { claimAnnouncement, dropTokens, tokensOfServer } from "../db/push.ts";
import type { Env } from "../env.ts";
import { modernEraOpen } from "../era.ts";
import type { PushSender } from "./sender.ts";

/** An announcement older than this when the cron first sees it is not sent: a server found already modern is not news. */
export const ANNOUNCE_WINDOW_MS = 6 * 3_600_000;

const TEXT: Readonly<Record<string, ReadonlyMap<string, string>>> = {
  en: new Map(flattenLocale(en)),
  fr: new Map(flattenLocale(fr)),
  ar: new Map(flattenLocale(ar)),
};

const text = (locale: string, key: string): string => (TEXT[locale] ?? TEXT.en!).get(key) ?? TEXT.en!.get(key) ?? key;

/** The announcement a server is due for at `now`, or null: "final" from 24 h before the jump, "jump" from the jump on. */
export const dueAnnouncement = (openedAt: number | null, now: number): "final" | "jump" | null => {
  const t = eraTimeline(openedAt, now);
  if (t.transitionAt === null) return null;
  if (t.finalPushActive) return "final";
  if (t.era === "modern" && now < t.transitionAt + ANNOUNCE_WINDOW_MS) return "jump";
  return null;
};

/**
 * Cron body (every few minutes): sends each server's era announcement once, to every registered device in its own language.
 * `claimAnnouncement` makes the send once-only even if two crons overlap. Does nothing without a sender,
 * and skips servers whose modern era is hidden (`modernEraOpen`).
 */
export const sendEraPushes = async (env: Pick<Env, "DB" | "MODERN_ERA">, now: number, sender: PushSender | null): Promise<number> => {
  const db = env.DB;
  if (sender === null) return 0;
  const servers = await db.prepare("SELECT id, opened_at FROM servers").all<{ id: string; opened_at: number }>();
  let sent = 0;
  for (const s of servers.results) {
    if (!modernEraOpen(env, s.id)) continue;
    const kind = dueAnnouncement(s.opened_at, now);
    if (kind === null || !(await claimAnnouncement(db, s.id, kind, now))) continue;
    const tokens = await tokensOfServer(db, s.id);
    const dead: string[] = [];
    for (const locale of ["en", "fr", "ar"]) {
      const group = tokens.filter((t) => (t.locale in TEXT ? t.locale : "en") === locale).map((t) => t.token);
      const prefix = kind === "final" ? "era.push.final" : "era.push.jump";
      const message = { title: text(locale, `${prefix}Title`), body: text(locale, `${prefix}Body`), data: { type: "era", kind } };
      dead.push(...(await sender.send(group, message)));
      sent += group.length;
    }
    await dropTokens(db, dead);
  }
  return sent;
};

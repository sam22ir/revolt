import { DEFAULT_BACKGROUND, TROOP_IDS, type BackgroundId, type Troops } from "@revolt/rules";
import { numberLocale, type Language } from "@revolt/locales";
import { translate } from "./text.ts";

export const formatAmount = (lang: Language, value: number): string =>
  new Intl.NumberFormat(numberLocale(lang), { maximumFractionDigits: 0 }).format(Math.floor(value));

/** A battle report's time: the short date and time (`dateStyle` and `timeStyle` short), in the device's time zone unless `timeZone` says otherwise. */
export const formatReportTime = (lang: Language, at: number, timeZone?: string): string =>
  new Intl.DateTimeFormat(numberLocale(lang), { dateStyle: "short", timeStyle: "short", timeZone }).format(new Date(at));

/** "14:05", in the device's time zone and the language's digits. */
export const clockTime = (at: number, lang: Language): string =>
  new Intl.DateTimeFormat(numberLocale(lang), { hour: "2-digit", minute: "2-digit" }).format(new Date(at));

/** Countdown text such as "1 h 5 min" or "42 s". Rounds up so it never shows 0 early. */
export const formatDuration = (lang: Language, ms: number): string => {
  const total = Math.ceil(Math.max(0, ms) / 1000);
  if (total === 0) return translate(lang, "time.done");
  // From two days on, days say more than a hundred hours.
  if (total >= 48 * 3600) {
    const rest = Math.floor((total % 86400) / 3600);
    // Arabic has its own word for two days, and for three to ten.
    const count = Math.floor(total / 86400);
    const days = translate(lang, count === 2 ? "time.dTwo" : count <= 10 ? "time.dFew" : "time.d", { count: formatAmount(lang, count) });
    return rest > 0 ? `${days} ${translate(lang, "time.h", { count: rest })}` : days;
  }
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = total % 60;
  const parts: string[] = [];
  if (h > 0) parts.push(translate(lang, "time.h", { count: h }));
  if (m > 0) parts.push(translate(lang, "time.m", { count: m }));
  if (s > 0 && h === 0) parts.push(translate(lang, "time.s", { count: s }));
  return parts.join(" ");
};

/** "4 Infantry, 3 Scouts", in `lang`; the "none" label when there are no troops. */
export const troopList = (lang: Language, troops: Troops, background: BackgroundId = DEFAULT_BACKGROUND): string => {
  const parts = TROOP_IDS.filter((id) => troops[id] > 0).map((id) => `${formatAmount(lang, troops[id])} ${translate(lang, `troop.${id}.name`, {}, background)}`);
  if (parts.length === 0) return translate(lang, "train.none", {}, background);
  // Plain commas: "unit" lists run the items together in some locales.
  return parts.join(lang === "ar" ? "، " : ", ");
};

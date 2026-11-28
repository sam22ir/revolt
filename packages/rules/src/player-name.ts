import { BLOCKED_NAME_PARTS, BLOCKED_NAME_WORDS, NAME_CHANGE_COOLDOWN_MS, PLAYER_NAME_MAX, PLAYER_NAME_MIN } from "./data/player-name.ts";

/** Why a name was refused. Shown to the player as `playerName.error.<code>`. */
export const PLAYER_NAME_REASONS = ["bad_name", "name_blocked", "name_taken", "too_soon"] as const;
export type PlayerNameReason = (typeof PLAYER_NAME_REASONS)[number];

export type PlayerNameCheck = { readonly ok: true; readonly name: string } | { readonly ok: false; readonly reason: "bad_name" | "name_blocked" };

const PUNCT = /[ _.\-]/u;
/** Letters of the Latin and Arabic scripts, their digits, and a few joiners. Everything else (marks, emoji, symbols) is refused. */
const SCRIPT = /^[\p{sc=Latin}\p{sc=Arabic}]$/u;
const LETTER_OR_DIGIT = /^[\p{L}\p{Nd}]$/u;
const allowedChar = (c: string): boolean => /^[0-9 _.\-]$/u.test(c) || (SCRIPT.test(c) && LETTER_OR_DIGIT.test(c));
const LETTER = /\p{L}/u;

const codePoints = (s: string): string[] => [...s];

/**
 * A name as the uniqueness and word checks see it: accents and Arabic vowel marks dropped, lower-cased, and the
 * Arabic letters that are often written interchangeably made one (أ إ آ → ا, ى → ي, ة → ه). So "José" and "jose",
 * or "أمين" and "امين", are the same name.
 */
export const playerNameKey = (name: string): string =>
  name
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .replace(/[أإآ]/gu, "ا")
    .replace(/ى/gu, "ي")
    .replace(/ة/gu, "ه")
    .normalize("NFC");

const LEET: Readonly<Record<string, string>> = { "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t" };
const unleet = (s: string): string => s.replace(/[013457]/g, (d) => LEET[d] ?? d);

/** True if the name holds a blocked word (see data/player-name.ts). */
export const isBlockedName = (name: string): boolean => {
  const key = playerNameKey(name);
  const words = key.split(/[ _.\-]+/u).filter((w) => w.length > 0);
  const joined = words.join("");
  const variants = [joined, unleet(joined)];
  if (BLOCKED_NAME_PARTS.some((part) => variants.some((v) => v.includes(part)))) return true;
  return words.some((w) => BLOCKED_NAME_WORDS.includes(w) || BLOCKED_NAME_WORDS.includes(unleet(w)));
};

/**
 * A player's chosen name: NFC, trimmed, single spaces inside, 3–12 characters of the Latin or Arabic script
 * (letters and digits) with spaces, `_`, `-` and `.` between them, and at least one letter. Presentation forms and
 * other compatibility characters are refused (NFKC must not change the name), which keeps look-alikes out.
 */
export const validatePlayerName = (v: unknown): PlayerNameCheck => {
  if (typeof v !== "string" || v.length > PLAYER_NAME_MAX * 8) return { ok: false, reason: "bad_name" };
  const s = v.normalize("NFC").trim().replace(/ +/gu, " ");
  const chars = codePoints(s);
  if (chars.length < PLAYER_NAME_MIN || chars.length > PLAYER_NAME_MAX) return { ok: false, reason: "bad_name" };
  if (s !== s.normalize("NFKC")) return { ok: false, reason: "bad_name" };
  if (!chars.every(allowedChar) || !LETTER.test(s)) return { ok: false, reason: "bad_name" };
  // Joiners only between letters or digits: not first, not last, never two in a row.
  if (PUNCT.test(chars[0] ?? "") || PUNCT.test(chars[chars.length - 1] ?? "")) return { ok: false, reason: "bad_name" };
  if (chars.some((c, i) => i > 0 && PUNCT.test(c) && PUNCT.test(chars[i - 1] ?? ""))) return { ok: false, reason: "bad_name" };
  if (isBlockedName(s)) return { ok: false, reason: "name_blocked" };
  return { ok: true, name: s };
};

/**
 * When the player may next change their name: now if they never chose one (`changedAt` null), else a week after
 * the last change. A clock that went backwards (`now` before `changedAt`) waits a week from `changedAt` as well.
 */
export const nextNameChangeAt = (changedAt: number | null): number => (changedAt === null ? 0 : changedAt + NAME_CHANGE_COOLDOWN_MS);

export const canChangeName = (changedAt: number | null, now: number): boolean => now >= nextNameChangeAt(changedAt);

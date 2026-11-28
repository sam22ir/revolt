import { expect, test } from "vitest";
import {
  canChangeName,
  isBlockedName,
  NAME_CHANGE_COOLDOWN_MS,
  nextNameChangeAt,
  PLAYER_NAME_MAX,
  playerNameKey,
  validatePlayerName,
} from "../src/index.ts";

const name = (v: unknown): string | null => {
  const r = validatePlayerName(v);
  return r.ok ? r.name : null;
};
const reason = (v: unknown): string | null => {
  const r = validatePlayerName(v);
  return r.ok ? null : r.reason;
};

test("player names: Latin and Arabic letters, digits and joiners, trimmed and with single spaces", () => {
  expect(name("Amine")).toBe("Amine");
  expect(name("  Ali   La Pointe ")).toBe(null); // 13 characters once trimmed
  expect(name("  Ali  Pointe ")).toBe("Ali Pointe");
  expect(name("جميلة")).toBe("جميلة");
  expect(name("محمد_54")).toBe("محمد_54");
  expect(name("Zoé.B-2")).toBe("Zoé.B-2");
  expect(name("١٩٥٤ثورة")).toBe("١٩٥٤ثورة");
  // NFC: a decomposed é becomes one character.
  expect(name("José")).toBe("José");
});

test("player names: length is counted in characters, 3 to 12", () => {
  expect(reason("Al")).toBe("bad_name");
  expect(name("Ali")).toBe("Ali");
  expect(name("a".repeat(PLAYER_NAME_MAX))).toBe("a".repeat(PLAYER_NAME_MAX));
  expect(reason("a".repeat(PLAYER_NAME_MAX + 1))).toBe("bad_name");
  expect(name("ابراهيمابراه")).toBe("ابراهيمابراه");
  expect(reason("   ")).toBe("bad_name");
  expect(reason("")).toBe("bad_name");
  expect(reason("x".repeat(10_000))).toBe("bad_name");
});

test("player names: anything else is refused", () => {
  for (const bad of [
    null,
    42,
    { name: "Ali" },
    "Ali😀",
    "Ali!",
    "<b>Ali</b>",
    "Али", // Cyrillic
    "Ali‮RTL", // bidi override
    "Ali​B", // zero-width space
    "عـــلي", // tatweel
    "عَلِي", // vowel marks
    "ﻋﻠﻲ", // presentation forms
    "Ａｌｉ", // full-width
    "1954", // no letter
    "_Ali",
    "Ali-",
    "Al__i",
    "A. .B",
    "Ali\nB",
  ]) {
    expect(reason(bad), JSON.stringify(bad)).toBe("bad_name");
  }
});

test("player names: blocked words, also with digit swaps, separators and Arabic letter variants", () => {
  expect(reason("fuckyou")).toBe("name_blocked");
  expect(reason("FuCk_you")).toBe("name_blocked");
  expect(reason("f.u.c.k")).toBe("name_blocked");
  expect(reason("ph0rn")).toBe(null);
  expect(reason("sh1t")).toBe("name_blocked");
  expect(reason("Admin2")).toBe("name_blocked");
  expect(reason("The Admin")).toBe("name_blocked");
  expect(reason("GM")).toBe("bad_name"); // too short anyway
  expect(reason("GM Ali")).toBe("name_blocked");
  expect(reason("Putain")).toBe("name_blocked");
  expect(reason("Enculé")).toBe("name_blocked");
  expect(reason("قحبة")).toBe("name_blocked");
  expect(reason("كس ام")).toBe("name_blocked");
  // Short words are matched as whole words only, so ordinary names that contain them pass.
  expect(name("Consuela")).toBe("Consuela");
  expect(name("Dickens")).toBe("Dickens");
  expect(name("مكسيك")).toBe("مكسيك");
  expect(name("زبيدة")).toBe("زبيدة");
  expect(name("Moderna")).toBe("Moderna");
  expect(isBlockedName("Sex Pistol")).toBe(true);
  expect(isBlockedName("Sussex")).toBe(false);
});

test("player name keys fold case, accents and interchangeable Arabic letters", () => {
  expect(playerNameKey("José")).toBe(playerNameKey("jose"));
  expect(playerNameKey("AMINE")).toBe("amine");
  expect(playerNameKey("أمين")).toBe(playerNameKey("امين"));
  expect(playerNameKey("إيمان")).toBe(playerNameKey("ايمان"));
  expect(playerNameKey("مصطفى")).toBe(playerNameKey("مصطفي"));
  expect(playerNameKey("فاطمة")).toBe(playerNameKey("فاطمه"));
  // The random handles' keys are their lower case (what migration 0008 stores for existing accounts).
  expect(playerNameKey("BAF466")).toBe("baf466");
});

test("name changes: the first is free, then one a week, measured from the last change", () => {
  const t = 1_800_000_000_000;
  expect(canChangeName(null, 0)).toBe(true);
  expect(nextNameChangeAt(null)).toBe(0);
  expect(canChangeName(t, t)).toBe(false);
  expect(canChangeName(t, t + NAME_CHANGE_COOLDOWN_MS - 1)).toBe(false);
  expect(canChangeName(t, t + NAME_CHANGE_COOLDOWN_MS)).toBe(true);
  // A very long gap, and a clock that went backwards.
  expect(canChangeName(t, t + 400 * NAME_CHANGE_COOLDOWN_MS)).toBe(true);
  expect(canChangeName(t, t - 1000)).toBe(false);
  expect(nextNameChangeAt(t)).toBe(t + NAME_CHANGE_COOLDOWN_MS);
});

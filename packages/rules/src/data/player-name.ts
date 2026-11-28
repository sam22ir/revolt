/** Limits on the public name a player picks (it replaces the random handle). Placeholder numbers. */

/** Name length in code points. 12 fits the badge over a camp on the world map. */
export const PLAYER_NAME_MIN = 3;
export const PLAYER_NAME_MAX = 12;

/** After a name is chosen, the next change waits this long (the first choice is free at any time). */
export const NAME_CHANGE_COOLDOWN_MS = 7 * 24 * 3600 * 1000;

/**
 * Words a name may not contain anywhere, matched on the folded key (see `playerNameKey`) with spaces and
 * punctuation removed and common digit swaps undone (0→o, 1→i, 3→e, 4→a, 5→s, 7→t). Only words long enough
 * not to sit inside ordinary names belong here; shorter ones go in BLOCKED_NAME_WORDS.
 * A starting list, to grow from player reports.
 */
export const BLOCKED_NAME_PARTS: readonly string[] = [
  // en
  "fuck", "nigger", "nigga", "faggot", "pussy", "whore", "hitler",
  // fr
  "salope", "encule", "putain", "connard", "pedale",
  // ar (folded: ة→ه, أ/إ/آ→ا, ى→ي)
  "شرموط", "منيوك", "قحبه", "متناك",
  // pretending to speak for the game
  "admin", "moderator", "moderateur", "official", "officiel", "مشرف",
];

/** Words a name may not have as one of its words (split on spaces and punctuation), after the same folding. */
export const BLOCKED_NAME_WORDS: readonly string[] = [
  "shit", "cunt", "bitch", "dick", "cock", "rape", "nazi", "porn", "sex",
  "merde", "pute", "bite", "con",
  "كس", "زب", "نيك", "طيز", "عرص",
  "mod", "gm", "staff", "support", "system", "dev", "الدعم", "اداره",
];

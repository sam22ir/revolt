import type { Resources } from "../resources.ts";

/**
 * Camp stories: once a day one of the five who live in the camp comes with a small problem, and the player decides. Every choice shows
 * its price; what comes of it does not. Names and text are i18n keys `tale.<id>.*`. Invented everyday scenes, no real events (GDD §6).
 * Nothing here is ever only bad: the worst a choice brings is its price.
 */
export const TALE_IDS = [
  "last_flour",
  "lost_mule",
  "two_brothers",
  "school_wall",
  "spring_dry",
  "old_rifle",
  "wedding",
  "deserter",
  "letter_home",
  "night_singer",
  "snow_road",
  "stolen_sheep",
] as const;
export type TaleId = (typeof TALE_IDS)[number];

export const isTaleId = (v: unknown): v is TaleId => TALE_IDS.some((id) => id === v);

export interface TaleOutcome {
  readonly id: string;
  /** Relative chance among the option's outcomes. */
  readonly weight: number;
  readonly gain?: Partial<Resources>;
  /** Infantry who join. */
  readonly fighters?: number;
  readonly shards?: number;
}

export interface TaleOption {
  readonly id: string;
  readonly cost?: Partial<Resources>;
  readonly outcomes: readonly TaleOutcome[];
}

export interface TaleDef {
  /** Who tells it (the camp's people). */
  readonly who: "yamina" | "kaddour" | "zohra" | "rabah" | "salah";
  readonly options: readonly [TaleOption, TaleOption];
}

export const TALES: Readonly<Record<TaleId, TaleDef>> = {
  last_flour: {
    who: "yamina",
    options: [
      { id: "share", cost: { food: 150 }, outcomes: [{ id: "thanks", weight: 60, gain: { support: 40 } }, { id: "join", weight: 40, gain: { support: 25 }, fighters: 6 }] },
      { id: "keep", outcomes: [{ id: "quiet", weight: 100, gain: { food: 60 } }] },
    ],
  },
  lost_mule: {
    who: "rabah",
    options: [
      { id: "search", cost: { food: 60 }, outcomes: [{ id: "found", weight: 65, gain: { materiel: 260 } }, { id: "cave", weight: 35, gain: { materiel: 150, funds: 250 } }] },
      { id: "leave", outcomes: [{ id: "back", weight: 40, gain: { materiel: 80 } }, { id: "gone", weight: 60 }] },
    ],
  },
  two_brothers: {
    who: "kaddour",
    options: [
      { id: "both", cost: { food: 120 }, outcomes: [{ id: "brave", weight: 100, fighters: 10 }] },
      { id: "one", outcomes: [{ id: "mother", weight: 100, fighters: 4, gain: { support: 30 } }] },
    ],
  },
  school_wall: {
    who: "salah",
    options: [
      { id: "build", cost: { materiel: 180 }, outcomes: [{ id: "lesson", weight: 70, gain: { support: 60 } }, { id: "teacher", weight: 30, gain: { support: 45, funds: 180 } }] },
      { id: "later", outcomes: [{ id: "shade", weight: 100, gain: { support: 10 } }] },
    ],
  },
  spring_dry: {
    who: "yamina",
    options: [
      { id: "dig", cost: { materiel: 120, food: 60 }, outcomes: [{ id: "water", weight: 75, gain: { food: 380 } }, { id: "stone", weight: 25, gain: { support: 25 } }] },
      { id: "carry", outcomes: [{ id: "tired", weight: 100, gain: { food: 70 } }] },
    ],
  },
  old_rifle: {
    who: "kaddour",
    options: [
      { id: "accept", outcomes: [{ id: "works", weight: 50, gain: { materiel: 200 } }, { id: "rust", weight: 50, gain: { support: 20 } }] },
      { id: "honour", cost: { food: 50 }, outcomes: [{ id: "tells", weight: 100, gain: { support: 45 }, shards: 1 }] },
    ],
  },
  wedding: {
    who: "zohra",
    options: [
      { id: "feast", cost: { food: 200, funds: 80 }, outcomes: [{ id: "dance", weight: 70, gain: { support: 80 } }, { id: "guests", weight: 30, gain: { support: 60 }, fighters: 8 }] },
      { id: "small", outcomes: [{ id: "tea", weight: 100, gain: { support: 20 } }] },
    ],
  },
  deserter: {
    who: "zohra",
    options: [
      { id: "listen", cost: { food: 40 }, outcomes: [{ id: "map", weight: 60, gain: { materiel: 180, funds: 180 } }, { id: "letter", weight: 40, gain: { support: 35 } }] },
      { id: "send", outcomes: [{ id: "dawn", weight: 100, gain: { support: 10 } }] },
    ],
  },
  letter_home: {
    who: "rabah",
    options: [
      { id: "carry", cost: { funds: 60 }, outcomes: [{ id: "answer", weight: 60, gain: { support: 35 }, shards: 1 }, { id: "parcel", weight: 40, gain: { food: 260, support: 15 } }] },
      { id: "wait", outcomes: [{ id: "sigh", weight: 100, gain: { funds: 30 } }] },
    ],
  },
  night_singer: {
    who: "yamina",
    options: [
      { id: "sing", outcomes: [{ id: "warm", weight: 60, gain: { support: 35 } }, { id: "heard", weight: 40, gain: { support: 15 }, fighters: 5 }] },
      { id: "hush", outcomes: [{ id: "safe", weight: 100, gain: { food: 50, support: 10 } }] },
    ],
  },
  snow_road: {
    who: "salah",
    options: [
      { id: "clear", cost: { food: 100 }, outcomes: [{ id: "traders", weight: 65, gain: { funds: 320 } }, { id: "doctor", weight: 35, gain: { support: 40, funds: 100 } }] },
      { id: "wait", outcomes: [{ id: "melt", weight: 100, gain: { materiel: 50 } }] },
    ],
  },
  stolen_sheep: {
    who: "kaddour",
    options: [
      { id: "judge", outcomes: [{ id: "fair", weight: 60, gain: { support: 40 } }, { id: "grumble", weight: 40, gain: { support: 15 } }] },
      { id: "replace", cost: { funds: 120 }, outcomes: [{ id: "both_glad", weight: 100, gain: { support: 55, food: 60 } }] },
    ],
  },
};

/** Camps below this command post level have no stories yet: the opening tells its own. */
export const TALE_MIN_HQ = 2;

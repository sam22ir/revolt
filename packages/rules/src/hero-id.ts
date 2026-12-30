import { DEFAULT_BACKGROUND, type BackgroundId } from "./background.ts";
import type { CombatTroopId } from "./troop-id.ts";

/** Hero rarities, lowest first. The draw odds and the pity guarantee are in `data/hero-draw.ts`. */
export const HERO_RARITIES = ["common", "rare", "legendary"] as const;
export type HeroRarity = (typeof HERO_RARITIES)[number];

/** Invented placeholder heroes, "inspired by" roles (GDD §4.4, §6). Display names are i18n keys. */
export const HERO_IDS = [
  "mountain_guide",
  "dock_foreman",
  "iron_quartermaster",
  "hill_commander",
  "mountain_nurse",
  "city_messenger",
  "shepherd_lookout",
  "border_smuggler",
  "radio_operator",
  "line_breaker",
  "trail_scout",
  "field_medic",
  "porter_chief",
  "column_commander",
  "ferry_woman",
  "trap_weaver",
  "tunnel_digger",
  "rice_keeper",
  "night_drummer",
  "gun_hauler",
  "cane_cutter",
  "boat_pilot",
  "herb_healer",
  "drum_maker",
  "night_teacher",
  "mill_mechanic",
  "reef_smuggler",
  "rooftop_printer",
  "ridge_captain",
  "first_ashore",
] as const;
export type HeroId = (typeof HERO_IDS)[number];

/** Command skills and passives. Each id is a mechanical key; its name and text come from i18n. */
export const SKILL_IDS = [
  "ridge_signal",
  "night_march",
  "local_knowledge",
  "crowd_rush",
  "union_discipline",
  "steady_hands",
  "breach_charge",
  "shield_wall",
  "heavy_stock",
  "last_stand",
  "iron_line",
  "veteran_drill",
  "jungle_signal",
  "paddy_cover",
  "tunnel_sense",
  "stretcher_run",
  "field_dressing",
  "calm_under_fire",
  "bearer_march",
  "load_sharing",
  "river_crossing",
  "forward_command",
  "dug_in",
  "campaign_drill",
  "steady_care",
  "clean_bandages",
  "kind_word",
  "swift_steps",
  "hidden_letter",
  "city_eyes",
  "high_watch",
  "whistle_code",
  "goat_paths",
  "loaded_mules",
  "secret_trails",
  "good_price",
  "listening_post",
  "false_orders",
  "quiet_signal",
  "cut_the_wire",
  "steel_nerves",
  "open_the_way",
  // The far lands' command skills; their passives are shared with the others'.
  "still_water",
  "split_bamboo",
  "house_below",
  "full_baskets",
  "drum_code",
  "rope_and_wheel",
  "cane_row",
  "open_sea",
  "healing_leaves",
  "hill_drums",
  "lamp_and_chalk",
  "iron_teeth",
  "reef_run",
  "midnight_press",
  "above_the_clouds",
  "through_the_surf",
] as const;
export type SkillId = (typeof SKILL_IDS)[number];

/** A hero's troop-type specialty: a combat type. Infantry for every hero while infantry is the only type. */
export type HeroSpecialty = CombatTroopId;

export const isHeroId = (v: unknown): v is HeroId => HERO_IDS.some((id) => id === v);

/** The heroes a player of each background can recruit. The two rosters never overlap; the draw pools by background. */
export const HEROES_BY_BACKGROUND: Readonly<Record<BackgroundId, readonly HeroId[]>> = {
  algeria: [
    "mountain_guide",
    "dock_foreman",
    "mountain_nurse",
    "city_messenger",
    "shepherd_lookout",
    "iron_quartermaster",
    "border_smuggler",
    "radio_operator",
    "hill_commander",
    "line_breaker",
  ],
  vietnam: ["trail_scout", "field_medic", "ferry_woman", "trap_weaver", "tunnel_digger", "porter_chief", "rice_keeper", "night_drummer", "column_commander", "gun_hauler"],
  island: ["cane_cutter", "boat_pilot", "herb_healer", "drum_maker", "night_teacher", "mill_mechanic", "reef_smuggler", "rooftop_printer", "ridge_captain", "first_ashore"],
};

export const heroesFor = (background: BackgroundId = DEFAULT_BACKGROUND): readonly HeroId[] => HEROES_BY_BACKGROUND[background];

export const isHeroOf = (background: BackgroundId, id: HeroId): boolean => HEROES_BY_BACKGROUND[background].includes(id);

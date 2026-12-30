import type { HeroId, HeroRarity, HeroSpecialty, SkillId } from "../hero-id.ts";

/**
 * What a skill does. `attack` raises damage of the hero's specialty troops; `defense` cuts damage taken by the whole force;
 * `speed` shortens the way there and back; `carry` brings more home; `care` turns a share of the lost into wounded; the
 * three tactics (`assault`, `ambush`, `night`) raise damage only when the march fights that way (data/tactics.ts).
 */
export const HERO_STATS = ["attack", "defense", "speed", "carry", "care", "assault", "ambush", "night"] as const;
export type HeroStat = (typeof HERO_STATS)[number];

export interface SkillDef {
  readonly id: SkillId;
  readonly stat: HeroStat;
  /** Fraction at level 1, e.g. 0.15 is +15% attack or 15% less damage taken. */
  readonly value: number;
}

export interface HeroDef {
  readonly rarity: HeroRarity;
  readonly specialty: HeroSpecialty;
  /** Used only while the hero leads a march. */
  readonly command: SkillDef;
  /** Used by the lead and by deputies. */
  readonly passives: readonly [SkillDef, SkillDef];
}

// The first country's ten (GDD §4.4), each with a job of their own: five common, three rare, two legendary. Invented roles, no real people.
export const HEROES: Readonly<Record<HeroId, HeroDef>> = {
  mountain_guide: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "ridge_signal", stat: "attack", value: 0.15 },
    passives: [
      { id: "night_march", stat: "defense", value: 0.05 },
      { id: "local_knowledge", stat: "attack", value: 0.05 },
    ],
  },
  dock_foreman: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "crowd_rush", stat: "attack", value: 0.15 },
    passives: [
      { id: "union_discipline", stat: "defense", value: 0.05 },
      { id: "steady_hands", stat: "attack", value: 0.05 },
    ],
  },
  iron_quartermaster: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "breach_charge", stat: "attack", value: 0.25 },
    passives: [
      { id: "shield_wall", stat: "defense", value: 0.08 },
      { id: "heavy_stock", stat: "attack", value: 0.05 },
    ],
  },
  hill_commander: {
    rarity: "legendary",
    specialty: "infantry",
    command: { id: "last_stand", stat: "attack", value: 0.35 },
    passives: [
      { id: "iron_line", stat: "defense", value: 0.1 },
      { id: "veteran_drill", stat: "attack", value: 0.1 },
    ],
  },
  mountain_nurse: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "steady_care", stat: "care", value: 0.4 },
    passives: [
      { id: "clean_bandages", stat: "care", value: 0.15 },
      { id: "kind_word", stat: "defense", value: 0.04 },
    ],
  },
  city_messenger: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "swift_steps", stat: "speed", value: 0.3 },
    passives: [
      { id: "hidden_letter", stat: "night", value: 0.08 },
      { id: "city_eyes", stat: "speed", value: 0.1 },
    ],
  },
  shepherd_lookout: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "high_watch", stat: "ambush", value: 0.25 },
    passives: [
      { id: "whistle_code", stat: "ambush", value: 0.08 },
      { id: "goat_paths", stat: "speed", value: 0.06 },
    ],
  },
  border_smuggler: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "loaded_mules", stat: "carry", value: 0.5 },
    passives: [
      { id: "secret_trails", stat: "speed", value: 0.12 },
      { id: "good_price", stat: "carry", value: 0.15 },
    ],
  },
  radio_operator: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "listening_post", stat: "night", value: 0.35 },
    passives: [
      { id: "false_orders", stat: "defense", value: 0.06 },
      { id: "quiet_signal", stat: "night", value: 0.1 },
    ],
  },
  line_breaker: {
    rarity: "legendary",
    specialty: "infantry",
    command: { id: "cut_the_wire", stat: "assault", value: 0.5 },
    passives: [
      { id: "steel_nerves", stat: "defense", value: 0.08 },
      { id: "open_the_way", stat: "assault", value: 0.15 },
    ],
  },
  // The second country's roster (M6): the same shape and balance as the first one's, role for role. Roles only, no real people.
  trail_scout: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "jungle_signal", stat: "attack", value: 0.15 },
    passives: [
      { id: "paddy_cover", stat: "defense", value: 0.05 },
      { id: "tunnel_sense", stat: "attack", value: 0.05 },
    ],
  },
  field_medic: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "stretcher_run", stat: "defense", value: 0.1 },
    passives: [
      { id: "field_dressing", stat: "defense", value: 0.05 },
      { id: "calm_under_fire", stat: "attack", value: 0.05 },
    ],
  },
  porter_chief: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "bearer_march", stat: "attack", value: 0.25 },
    passives: [
      { id: "load_sharing", stat: "defense", value: 0.08 },
      { id: "river_crossing", stat: "attack", value: 0.05 },
    ],
  },
  column_commander: {
    rarity: "legendary",
    specialty: "infantry",
    command: { id: "forward_command", stat: "attack", value: 0.35 },
    passives: [
      { id: "dug_in", stat: "defense", value: 0.1 },
      { id: "campaign_drill", stat: "attack", value: 0.1 },
    ],
  },
  ferry_woman: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "still_water", stat: "speed", value: 0.3 },
    passives: [
      { id: "river_crossing", stat: "attack", value: 0.05 },
      { id: "goat_paths", stat: "speed", value: 0.06 },
    ],
  },
  trap_weaver: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "split_bamboo", stat: "ambush", value: 0.25 },
    passives: [
      { id: "whistle_code", stat: "ambush", value: 0.08 },
      { id: "paddy_cover", stat: "defense", value: 0.05 },
    ],
  },
  tunnel_digger: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "house_below", stat: "defense", value: 0.12 },
    passives: [
      { id: "tunnel_sense", stat: "attack", value: 0.05 },
      { id: "clean_bandages", stat: "care", value: 0.15 },
    ],
  },
  rice_keeper: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "full_baskets", stat: "carry", value: 0.5 },
    passives: [
      { id: "good_price", stat: "carry", value: 0.15 },
      { id: "load_sharing", stat: "defense", value: 0.08 },
    ],
  },
  night_drummer: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "drum_code", stat: "night", value: 0.35 },
    passives: [
      { id: "quiet_signal", stat: "night", value: 0.1 },
      { id: "false_orders", stat: "defense", value: 0.06 },
    ],
  },
  gun_hauler: {
    rarity: "legendary",
    specialty: "infantry",
    command: { id: "rope_and_wheel", stat: "assault", value: 0.5 },
    passives: [
      { id: "open_the_way", stat: "assault", value: 0.15 },
      { id: "steel_nerves", stat: "defense", value: 0.08 },
    ],
  },
  // The island's roster: the same shape and balance again.
  cane_cutter: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "cane_row", stat: "attack", value: 0.15 },
    passives: [
      { id: "steady_hands", stat: "attack", value: 0.05 },
      { id: "union_discipline", stat: "defense", value: 0.05 },
    ],
  },
  boat_pilot: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "open_sea", stat: "speed", value: 0.3 },
    passives: [
      { id: "hidden_letter", stat: "night", value: 0.08 },
      { id: "city_eyes", stat: "speed", value: 0.1 },
    ],
  },
  herb_healer: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "healing_leaves", stat: "care", value: 0.4 },
    passives: [
      { id: "clean_bandages", stat: "care", value: 0.15 },
      { id: "kind_word", stat: "defense", value: 0.04 },
    ],
  },
  drum_maker: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "hill_drums", stat: "ambush", value: 0.25 },
    passives: [
      { id: "whistle_code", stat: "ambush", value: 0.08 },
      { id: "goat_paths", stat: "speed", value: 0.06 },
    ],
  },
  night_teacher: {
    rarity: "common",
    specialty: "infantry",
    command: { id: "lamp_and_chalk", stat: "defense", value: 0.12 },
    passives: [
      { id: "local_knowledge", stat: "attack", value: 0.05 },
      { id: "kind_word", stat: "defense", value: 0.04 },
    ],
  },
  mill_mechanic: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "iron_teeth", stat: "assault", value: 0.35 },
    passives: [
      { id: "shield_wall", stat: "defense", value: 0.08 },
      { id: "open_the_way", stat: "assault", value: 0.1 },
    ],
  },
  reef_smuggler: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "reef_run", stat: "carry", value: 0.5 },
    passives: [
      { id: "secret_trails", stat: "speed", value: 0.12 },
      { id: "good_price", stat: "carry", value: 0.15 },
    ],
  },
  rooftop_printer: {
    rarity: "rare",
    specialty: "infantry",
    command: { id: "midnight_press", stat: "night", value: 0.35 },
    passives: [
      { id: "quiet_signal", stat: "night", value: 0.1 },
      { id: "false_orders", stat: "defense", value: 0.06 },
    ],
  },
  ridge_captain: {
    rarity: "legendary",
    specialty: "infantry",
    command: { id: "above_the_clouds", stat: "attack", value: 0.35 },
    passives: [
      { id: "iron_line", stat: "defense", value: 0.1 },
      { id: "veteran_drill", stat: "attack", value: 0.1 },
    ],
  },
  first_ashore: {
    rarity: "legendary",
    specialty: "infantry",
    command: { id: "through_the_surf", stat: "assault", value: 0.5 },
    passives: [
      { id: "steel_nerves", stat: "defense", value: 0.08 },
      { id: "open_the_way", stat: "assault", value: 0.15 },
    ],
  },
};

import type { BuildingId } from "../building-id.ts";
import type { ResourceId } from "../resource-id.ts";
import type { Resources } from "../resources.ts";

/** One row per level. Row `i` describes level `i + 1`; level 0 (not built) has no row of its own. */
export interface BuildingLevel {
  /** Cost to upgrade *to* this level. Row 0 is the first build (level 0 to 1): a little, and seconds. */
  readonly cost: Resources;
  /** Upgrade time to reach this level, in seconds. */
  readonly durationSec: number;
  /** Production at this level, per hour. */
  readonly ratePerHour: number;
}

export interface BuildingDef {
  /** The resource this building produces, or null (e.g. the barracks trains troops instead). */
  readonly produces: ResourceId | null;
  readonly levels: readonly BuildingLevel[];
}

export const MAX_BUILDING_LEVEL = 10;

const c = (food: number, materiel: number, funds: number, support = 0): Resources => ({
  food,
  materiel,
  funds,
  support,
  water: 0,
  fuel: 0,
});

// Tuned with tools/progress-sim.ts for two teams of builders (src/builders.ts): the first five levels go by in the first two days, the last
// five are a month's work. The HQ's `support` rate is what the camp earns by itself; missions, villages and first victories add to it.
export const BUILDINGS: Readonly<Record<BuildingId, BuildingDef>> = {
  hq: {
    produces: "support",
    levels: [
      { cost: c(0, 50, 50), durationSec: 5, ratePerHour: 20 },
      { cost: c(200, 200, 300), durationSec: 60, ratePerHour: 30 },
      { cost: c(500, 500, 700, 50), durationSec: 600, ratePerHour: 40 },
      { cost: c(1000, 1000, 1500, 100), durationSec: 1800, ratePerHour: 55 },
      { cost: c(2000, 2000, 3000, 200), durationSec: 3600, ratePerHour: 70 },
      { cost: c(3500, 3500, 5000, 300), durationSec: 14400, ratePerHour: 90 },
      { cost: c(6000, 6000, 8500, 450), durationSec: 36000, ratePerHour: 110 },
      { cost: c(9500, 9500, 13000, 650), durationSec: 79200, ratePerHour: 135 },
      { cost: c(14000, 14000, 19000, 900), durationSec: 144000, ratePerHour: 160 },
      { cost: c(20000, 20000, 26000, 1200), durationSec: 259200, ratePerHour: 190 },
    ],
  },
  farm: {
    produces: "food",
    levels: [
      { cost: c(0, 40, 30), durationSec: 10, ratePerHour: 120 },
      { cost: c(60, 40, 80), durationSec: 30, ratePerHour: 180 },
      { cost: c(120, 90, 160), durationSec: 120, ratePerHour: 260 },
      { cost: c(240, 180, 320), durationSec: 600, ratePerHour: 360 },
      { cost: c(480, 360, 640), durationSec: 1800, ratePerHour: 480 },
      { cost: c(900, 700, 1200), durationSec: 7200, ratePerHour: 640 },
      { cost: c(1600, 1250, 2200), durationSec: 21600, ratePerHour: 840 },
      { cost: c(2800, 2200, 3800), durationSec: 50400, ratePerHour: 1080 },
      { cost: c(4800, 3800, 6500), durationSec: 120600, ratePerHour: 1380 },
      { cost: c(8000, 6400, 11000), durationSec: 241200, ratePerHour: 1740 },
    ],
  },
  armory: {
    produces: "materiel",
    levels: [
      { cost: c(30, 0, 40), durationSec: 10, ratePerHour: 100 },
      { cost: c(70, 30, 90), durationSec: 30, ratePerHour: 150 },
      { cost: c(150, 70, 180), durationSec: 120, ratePerHour: 220 },
      { cost: c(300, 140, 360), durationSec: 600, ratePerHour: 300 },
      { cost: c(600, 280, 720), durationSec: 1800, ratePerHour: 400 },
      { cost: c(1100, 550, 1350), durationSec: 7200, ratePerHour: 530 },
      { cost: c(1950, 1000, 2400), durationSec: 21600, ratePerHour: 700 },
      { cost: c(3400, 1750, 4200), durationSec: 50400, ratePerHour: 900 },
      { cost: c(5800, 3000, 7100), durationSec: 120600, ratePerHour: 1150 },
      { cost: c(9600, 5000, 12000), durationSec: 241200, ratePerHour: 1450 },
    ],
  },
  treasury: {
    produces: "funds",
    levels: [
      { cost: c(40, 40, 0), durationSec: 15, ratePerHour: 110 },
      { cost: c(70, 60, 40), durationSec: 30, ratePerHour: 165 },
      { cost: c(150, 130, 90), durationSec: 120, ratePerHour: 240 },
      { cost: c(300, 260, 180), durationSec: 600, ratePerHour: 330 },
      { cost: c(600, 520, 360), durationSec: 1800, ratePerHour: 440 },
      { cost: c(1150, 1000, 700), durationSec: 7200, ratePerHour: 580 },
      { cost: c(2000, 1750, 1250), durationSec: 21600, ratePerHour: 760 },
      { cost: c(3500, 3050, 2200), durationSec: 50400, ratePerHour: 980 },
      { cost: c(6000, 5200, 3800), durationSec: 120600, ratePerHour: 1250 },
      { cost: c(10000, 8700, 6400), durationSec: 241200, ratePerHour: 1580 },
    ],
  },
  barracks: {
    produces: null,
    levels: [
      { cost: c(60, 60, 40), durationSec: 15, ratePerHour: 0 },
      { cost: c(80, 80, 60), durationSec: 60, ratePerHour: 0 },
      { cost: c(160, 160, 120), durationSec: 300, ratePerHour: 0 },
      { cost: c(320, 320, 240), durationSec: 900, ratePerHour: 0 },
      { cost: c(640, 640, 480), durationSec: 1800, ratePerHour: 0 },
      { cost: c(1200, 1200, 900), durationSec: 7200, ratePerHour: 0 },
      { cost: c(2100, 2100, 1600), durationSec: 21600, ratePerHour: 0 },
      { cost: c(3600, 3600, 2700), durationSec: 50400, ratePerHour: 0 },
      { cost: c(6000, 6000, 4500), durationSec: 120600, ratePerHour: 0 },
      { cost: c(10000, 10000, 7500), durationSec: 241200, ratePerHour: 0 },
    ],
  },
  // Placeholder balance. The hall gates hero recruitment and caps hero levels (data/hero-progression.ts).
  hero_hall: {
    produces: null,
    levels: [
      { cost: c(60, 40, 60), durationSec: 20, ratePerHour: 0 },
      { cost: c(100, 60, 150), durationSec: 90, ratePerHour: 0 },
      { cost: c(240, 150, 340), durationSec: 420, ratePerHour: 0 },
      { cost: c(480, 300, 680), durationSec: 1200, ratePerHour: 0 },
      { cost: c(900, 580, 1280), durationSec: 2400, ratePerHour: 0 },
      { cost: c(1600, 1050, 2300), durationSec: 9000, ratePerHour: 0 },
      { cost: c(2700, 1800, 3900), durationSec: 27000, ratePerHour: 0 },
      { cost: c(4400, 2950, 6300), durationSec: 57600, ratePerHour: 0 },
      { cost: c(6900, 4650, 9800), durationSec: 120600, ratePerHour: 0 },
      { cost: c(10500, 7100, 15000), durationSec: 241200, ratePerHour: 0 },
    ],
  },
  // Placeholder balance. The watchtower's level sets how much a battle forecast shows (data/watchtower.ts).
  watchtower: {
    produces: null,
    levels: [
      { cost: c(40, 80, 40), durationSec: 15, ratePerHour: 0 },
      { cost: c(60, 120, 80), durationSec: 90, ratePerHour: 0 },
      { cost: c(140, 260, 180), durationSec: 360, ratePerHour: 0 },
      { cost: c(280, 520, 360), durationSec: 1200, ratePerHour: 0 },
      { cost: c(560, 1040, 720), durationSec: 2400, ratePerHour: 0 },
      { cost: c(1050, 1950, 1350), durationSec: 9000, ratePerHour: 0 },
      { cost: c(1850, 3400, 2350), durationSec: 27000, ratePerHour: 0 },
      { cost: c(3150, 5800, 4000), durationSec: 57600, ratePerHour: 0 },
      { cost: c(5300, 9700, 6700), durationSec: 120600, ratePerHour: 0 },
      { cost: c(8800, 16000, 11000), durationSec: 241200, ratePerHour: 0 },
    ],
  },
  // Placeholder balance. The infirmary heals wounded troops; its level sets the batch (data/troops.ts).
  infirmary: {
    produces: null,
    levels: [
      { cost: c(60, 30, 50), durationSec: 20, ratePerHour: 0 },
      { cost: c(120, 50, 100), durationSec: 90, ratePerHour: 0 },
      { cost: c(260, 110, 220), durationSec: 360, ratePerHour: 0 },
      { cost: c(520, 220, 440), durationSec: 1200, ratePerHour: 0 },
      { cost: c(1040, 440, 880), durationSec: 2400, ratePerHour: 0 },
      { cost: c(1950, 820, 1650), durationSec: 9000, ratePerHour: 0 },
      { cost: c(3400, 1450, 2900), durationSec: 27000, ratePerHour: 0 },
      { cost: c(5800, 2450, 4950), durationSec: 57600, ratePerHour: 0 },
      { cost: c(9700, 4100, 8300), durationSec: 120600, ratePerHour: 0 },
      { cost: c(16000, 6800, 13700), durationSec: 241200, ratePerHour: 0 },
    ],
  },
  // Placeholder balance. The academy studies the lessons villages teach; its level gates the deeper ones (data/academy.ts).
  academy: {
    produces: null,
    levels: [
      { cost: c(60, 60, 80), durationSec: 30, ratePerHour: 0 },
      { cost: c(100, 100, 160), durationSec: 120, ratePerHour: 0 },
      { cost: c(230, 230, 360), durationSec: 480, ratePerHour: 0 },
      { cost: c(460, 460, 720), durationSec: 1500, ratePerHour: 0 },
      { cost: c(920, 920, 1440), durationSec: 3000, ratePerHour: 0 },
      { cost: c(1700, 1700, 2700), durationSec: 12600, ratePerHour: 0 },
      { cost: c(3000, 3000, 4700), durationSec: 32400, ratePerHour: 0 },
      { cost: c(5100, 5100, 8000), durationSec: 68400, ratePerHour: 0 },
      { cost: c(8500, 8500, 13300), durationSec: 144000, ratePerHour: 0 },
      { cost: c(14000, 14000, 22000), durationSec: 271800, ratePerHour: 0 },
    ],
  },
  // The modern era's two producers (water and fuel). Level 1 is free; both exist from the start but only the modern era builds on them.
  well: {
    produces: "water",
    levels: [
      { cost: c(0, 30, 40), durationSec: 10, ratePerHour: 80 },
      { cost: c(80, 60, 100), durationSec: 30, ratePerHour: 120 },
      { cost: c(170, 130, 210), durationSec: 120, ratePerHour: 175 },
      { cost: c(340, 260, 420), durationSec: 600, ratePerHour: 245 },
      { cost: c(680, 520, 840), durationSec: 1800, ratePerHour: 330 },
      { cost: c(1250, 1000, 1500), durationSec: 7200, ratePerHour: 440 },
      { cost: c(2200, 1750, 2600), durationSec: 21600, ratePerHour: 580 },
      { cost: c(3800, 3050, 4500), durationSec: 50400, ratePerHour: 750 },
      { cost: c(6500, 5200, 7600), durationSec: 120600, ratePerHour: 960 },
      { cost: c(10800, 8700, 12600), durationSec: 241200, ratePerHour: 1200 },
    ],
  },
  oil_depot: {
    produces: "fuel",
    levels: [
      { cost: c(50, 50, 50), durationSec: 20, ratePerHour: 60 },
      { cost: c(90, 80, 110), durationSec: 30, ratePerHour: 90 },
      { cost: c(190, 170, 230), durationSec: 120, ratePerHour: 130 },
      { cost: c(380, 340, 460), durationSec: 600, ratePerHour: 185 },
      { cost: c(760, 680, 920), durationSec: 1800, ratePerHour: 250 },
      { cost: c(1400, 1250, 1700), durationSec: 7200, ratePerHour: 330 },
      { cost: c(2450, 2200, 3000), durationSec: 21600, ratePerHour: 440 },
      { cost: c(4250, 3800, 5200), durationSec: 50400, ratePerHour: 570 },
      { cost: c(7300, 6500, 8800), durationSec: 120600, ratePerHour: 730 },
      { cost: c(12000, 10800, 14500), durationSec: 241200, ratePerHour: 920 },
    ],
  },
};

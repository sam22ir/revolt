import { describe, expect, test } from "vitest";
import { ERA_BUILDINGS, ERA_FINAL_PUSH_MS, ERA_SHIELD_MS, ERA_NOTICE_MS, ERA_TRANSITION_MS, ERA_TROOPS } from "../src/data/eras.ts";
import { ERA_IDS, isEraId } from "../src/era-id.ts";
import { eraTimeline } from "../src/era.ts";

const OPEN = Date.UTC(2026, 11, 1);
const DAY = 86_400_000;

describe("eraTimeline", () => {
  test("the jump is on day 14 and the notice on day 11", () => {
    expect(ERA_TRANSITION_MS).toBe(14 * DAY);
    expect(ERA_NOTICE_MS).toBe(3 * DAY);
    const t = eraTimeline(OPEN, OPEN);
    expect(t).toEqual({
      era: "liberation",
      openedAt: OPEN,
      noticeAt: OPEN + 11 * DAY,
      transitionAt: OPEN + 14 * DAY,
      noticeActive: false,
      finalPushActive: false,
      shieldUntil: OPEN + 14 * DAY + ERA_SHIELD_MS,
      shieldActive: false,
    });
  });

  test("the notice runs from day 11 up to, not including, the jump", () => {
    expect(eraTimeline(OPEN, OPEN + 11 * DAY - 1).noticeActive).toBe(false);
    expect(eraTimeline(OPEN, OPEN + 11 * DAY).noticeActive).toBe(true);
    expect(eraTimeline(OPEN, OPEN + 14 * DAY - 1)).toMatchObject({ era: "liberation", noticeActive: true });
    expect(eraTimeline(OPEN, OPEN + 14 * DAY)).toMatchObject({ era: "modern", noticeActive: false });
  });

  test("the final push is the last 24 hours before the jump", () => {
    const at = OPEN + 14 * DAY;
    expect(ERA_FINAL_PUSH_MS).toBe(DAY);
    expect(eraTimeline(OPEN, at - DAY - 1).finalPushActive).toBe(false);
    expect(eraTimeline(OPEN, at - DAY).finalPushActive).toBe(true);
    expect(eraTimeline(OPEN, at - 1).finalPushActive).toBe(true);
    expect(eraTimeline(OPEN, at).finalPushActive).toBe(false);
  });

  test("everyone is shielded for 2 hours after the jump, and not before or after", () => {
    const at = OPEN + 14 * DAY;
    expect(ERA_SHIELD_MS).toBe(2 * 3_600_000);
    expect(eraTimeline(OPEN, at - 1).shieldActive).toBe(false);
    expect(eraTimeline(OPEN, at).shieldActive).toBe(true);
    expect(eraTimeline(OPEN, at + ERA_SHIELD_MS - 1).shieldActive).toBe(true);
    expect(eraTimeline(OPEN, at + ERA_SHIELD_MS).shieldActive).toBe(false);
    expect(eraTimeline(OPEN, OPEN - DAY).shieldActive).toBe(false);
  });

  test("a very long gap stays modern; a clock gone back before the opening is the first era", () => {
    expect(eraTimeline(OPEN, OPEN + 1000 * DAY).era).toBe("modern");
    expect(eraTimeline(OPEN, OPEN - DAY)).toMatchObject({ era: "liberation", noticeActive: false });
  });

  test("no recorded opening (or a broken one) stays in the first era with no dates", () => {
    const none = { era: "liberation", openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false, finalPushActive: false, shieldUntil: null, shieldActive: false };
    expect(eraTimeline(null, OPEN)).toEqual(none);
    expect(eraTimeline(Number.NaN, OPEN)).toEqual(none);
  });
});

test("every era lists its troops and buildings; ids are recognised", () => {
  for (const era of ERA_IDS) {
    expect(isEraId(era)).toBe(true);
    expect(ERA_TROOPS[era]).toContain("infantry");
    expect(ERA_BUILDINGS[era]).toContain("hq");
  }
  expect(isEraId("bronze")).toBe(false);
});

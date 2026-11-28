import { describe, expect, test } from "vitest";
import { ERA_BUILDINGS, ERA_NOTICE_MS, ERA_TRANSITION_MS, ERA_TROOPS } from "../src/data/eras.ts";
import { ERA_IDS, isEraId } from "../src/era-id.ts";
import { eraTimeline } from "../src/era.ts";

const OPEN = Date.UTC(2026, 11, 1);
const DAY = 86_400_000;

describe("eraTimeline", () => {
  test("the jump is on day 14 and the notice on day 11", () => {
    expect(ERA_TRANSITION_MS).toBe(14 * DAY);
    expect(ERA_NOTICE_MS).toBe(3 * DAY);
    const t = eraTimeline(OPEN, OPEN);
    expect(t).toEqual({ era: "liberation", openedAt: OPEN, noticeAt: OPEN + 11 * DAY, transitionAt: OPEN + 14 * DAY, noticeActive: false });
  });

  test("the notice runs from day 11 up to, not including, the jump", () => {
    expect(eraTimeline(OPEN, OPEN + 11 * DAY - 1).noticeActive).toBe(false);
    expect(eraTimeline(OPEN, OPEN + 11 * DAY).noticeActive).toBe(true);
    expect(eraTimeline(OPEN, OPEN + 14 * DAY - 1)).toMatchObject({ era: "liberation", noticeActive: true });
    expect(eraTimeline(OPEN, OPEN + 14 * DAY)).toMatchObject({ era: "modern", noticeActive: false });
  });

  test("a very long gap stays modern; a clock gone back before the opening is the first era", () => {
    expect(eraTimeline(OPEN, OPEN + 1000 * DAY).era).toBe("modern");
    expect(eraTimeline(OPEN, OPEN - DAY)).toMatchObject({ era: "liberation", noticeActive: false });
  });

  test("no recorded opening (or a broken one) stays in the first era with no dates", () => {
    const none = { era: "liberation", openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false };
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

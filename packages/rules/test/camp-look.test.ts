import { expect, test } from "vitest";
import { campLook } from "../src/index.ts";

test("a camp takes its next look at command post levels 4, 7 and 10", () => {
  expect([0, 1, 3, 4, 6, 7, 9, 10, 25].map(campLook)).toEqual([1, 1, 1, 2, 2, 3, 3, 4, 4]);
});

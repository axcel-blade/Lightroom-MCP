import { describe, expect, it } from "vitest";
import { toSearchDesc } from "../../src/schemas/search.js";

describe("toSearchDesc", () => {
  it("maps filters to Lightroom criteria", () => {
    expect(toSearchDesc({})).toBeUndefined();
    expect(toSearchDesc({ label: "green", flag: "rejected", capturedFrom: "2026-01-01", edited: false })?.list).toEqual([
      { criteria: "pick", operation: "==", value: -1 },
      { criteria: "labelColor", operation: "==", value: 3 },
      { criteria: "captureTime", operation: "in", value: "2026-01-01", value2: "2200-01-01" },
      { criteria: "hasAdjustments", operation: "isFalse" },
    ]);
  });
});

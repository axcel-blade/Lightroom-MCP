import { join, parse, resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { loadConfig } from "../../src/config/index.js";
import { checkPath } from "../../src/utils/paths.js";

const root = resolve("photos");
const config = loadConfig({ LIGHTROOM_MCP_ALLOWED_PATHS: root });

describe("LIGHTROOM_MCP_ALLOWED_PATHS", () => {
  it("allows the folder and what is inside it", () => {
    for (const path of [root, join(root, "a.jpg"), join(root, "..2026", "a.jpg")]) expect(checkPath(path, config)).toBe(path);
  });

  it.each([
    ["a parent folder", resolve(root, "..")],
    ["a path that climbs out", `${root}/../secret.jpg`],
    ["a folder that shares the name's start", `${root}-private/a.jpg`],
    ["the drive root", parse(root).root],
  ])("rejects %s", (_, path) => {
    expect(() => checkPath(path, config)).toThrow("ALLOWED_PATHS");
  });

  it("rejects relative paths even without an allow-list", () => {
    expect(() => checkPath("a.jpg", loadConfig({}))).toThrow("absolute");
  });
});

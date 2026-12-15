import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
// @ts-expect-error luaparse has no types
import luaparse from "luaparse";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { installPlugin } from "../../src/lightroom/install.js";
import { PLUGIN } from "../helpers/lightroom.js";

let dir: string;
beforeEach(() => {
  dir = mkdtempSync(join(tmpdir(), "lrmcp-"));
});
afterEach(() => rmSync(dir, { recursive: true, force: true }));

describe("plugin source", () => {
  // Lightroom runs Lua 5.1; the integration tests run on 5.3, which accepts more.
  it.each(readdirSync(PLUGIN))("%s parses as Lua 5.1", (file) => {
    luaparse.parse(readFileSync(join(PLUGIN, file), "utf8"), { luaVersion: "5.1" });
  });

  it("has the same version as the package", () => {
    const { version } = JSON.parse(readFileSync("package.json", "utf8"));
    const info = readFileSync(join(PLUGIN, "Info.lua"), "utf8");
    const [, major, minor, revision] = /major = (\d+), minor = (\d+), revision = (\d+)/.exec(info)!;
    expect(`${major}.${minor}.${revision}`).toBe(version.replace(/-.*/, ""));
  });

  it("installs over an older copy", async () => {
    const target = join(dir, "LightroomMCP.lrplugin");
    mkdirSync(target);
    writeFileSync(join(target, "Old.lua"), "");
    expect(await installPlugin(dir)).toBe(target);
    expect(existsSync(join(target, "Info.lua"))).toBe(true);
    expect(existsSync(join(target, "Old.lua"))).toBe(false);
  });
});

import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
// @ts-expect-error fengari has no types
import fengari from "fengari";

const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;
const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
export const PLUGIN = join(root, "lightroom-scripts", "LightroomMCP.lrplugin").replaceAll("\\", "/");

type Result = Uint8Array | string | boolean | null;

/** Runs the real plugin source on a fake Lightroom. */
export class FakeLightroom {
  private readonly L = lauxlib.luaL_newstate();
  private timer?: NodeJS.Timeout;

  constructor(home: string) {
    lualib.luaL_openlibs(this.L);
    this.define("js_read", (path) => (existsSync(path) ? readFileSync(path) : null));
    this.define("js_write", (path, data) => (writeFileSync(path, data!), true));
    this.define("js_delete", (path) => (rmSync(path, { force: true }), true));
    this.define("js_exists", (path) => (existsSync(path) ? (statSync(path).isDirectory() ? "directory" : "file") : false));
    this.define("js_move", (from, to) => (renameSync(from, to_jsstring(to)), true));
    this.define("js_mkdir", (path) => (mkdirSync(path, { recursive: true }), true));
    this.define("js_list", (path) =>
      readdirSync(path)
        .map((f) => `${path}/${f}`)
        .join("\n"),
    );
    this.run(`HOME = ${JSON.stringify(home.replaceAll("\\", "/"))}; PLUGIN = ${JSON.stringify(PLUGIN)}`);
    this.run(readFileSync(join(root, "tests", "helpers", "fake-sdk.lua"), "utf8"));
  }

  start(): void {
    this.run("require 'Init'");
    this.timer = setInterval(() => this.run("tick()"), 2);
  }

  stop(): void {
    clearInterval(this.timer);
  }

  run(code: string): void {
    const source = to_luastring(code);
    if (lauxlib.luaL_loadbuffer(this.L, source, source.length, to_luastring("=test")) || lua.lua_pcall(this.L, 0, 0, 0)) {
      const message = to_jsstring(lua.lua_tostring(this.L, -1));
      this.stop();
      throw new Error(message);
    }
  }

  private define(name: string, fn: (path: string, second?: Uint8Array) => Result): void {
    lua.lua_pushcfunction(this.L, (L: unknown) => {
      const second = lua.lua_gettop(L) >= 2 ? (lua.lua_tostring(L, 2) as Uint8Array) : undefined;
      const result = fn(to_jsstring(lua.lua_tostring(L, 1)), second);
      if (result === null) lua.lua_pushnil(L);
      else if (typeof result === "boolean") lua.lua_pushboolean(L, result);
      else lua.lua_pushstring(L, typeof result === "string" ? to_luastring(result) : Uint8Array.from(result));
      return 1;
    });
    lua.lua_setglobal(this.L, to_luastring(name));
  }
}

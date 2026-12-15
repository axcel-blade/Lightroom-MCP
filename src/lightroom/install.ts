import { cp, rm } from "node:fs/promises";
import { homedir } from "node:os";
import { join } from "node:path";
import { PROJECT_ROOT } from "../config/index.js";

const NAME = "LightroomMCP.lrplugin";

/** Lightroom loads every plugin in this folder when it starts. */
function modulesDir(): string {
  if (process.platform === "win32") {
    return join(process.env.APPDATA ?? join(homedir(), "AppData", "Roaming"), "Adobe", "Lightroom", "Modules");
  }
  if (process.platform === "darwin") {
    return join(homedir(), "Library", "Application Support", "Adobe", "Lightroom", "Modules");
  }
  throw new Error("Lightroom Classic runs on Windows and macOS only");
}

export async function installPlugin(dir = modulesDir()): Promise<string> {
  const target = join(dir, NAME);
  await rm(target, { recursive: true, force: true });
  await cp(join(PROJECT_ROOT, "lightroom-scripts", NAME), target, { recursive: true });
  return target;
}

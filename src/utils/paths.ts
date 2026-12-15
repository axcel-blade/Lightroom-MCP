import { isAbsolute, relative, resolve } from "node:path";
import type { Config } from "../config/index.js";

/** Normalizes a path from the client and checks it against the allow-list. */
export function checkPath(path: string, config: Config): string {
  if (!isAbsolute(path)) throw new Error(`Path must be absolute: ${path}`);
  const full = resolve(path);
  const inside = (root: string) => {
    const rel = relative(root, full);
    return rel === "" || (rel.split(/[\\/]/)[0] !== ".." && !isAbsolute(rel));
  };
  if (config.allowedPaths.length > 0 && !config.allowedPaths.some(inside)) {
    throw new Error(`Path is outside LIGHTROOM_MCP_ALLOWED_PATHS: ${full}`);
  }
  return full;
}

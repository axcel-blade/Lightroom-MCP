#!/usr/bin/env node
/**
 * Checks the built server against the running Lightroom Classic. It only reads, so it is safe on a real catalog.
 *   pnpm build && pnpm test:e2e
 */
import { resolve } from "node:path";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

const ROOT = resolve(import.meta.dirname, "../..");
const client = new Client({ name: "live", version: "1" });
await client.connect(new StdioClientTransport({ command: process.execPath, args: [resolve(ROOT, "dist/index.js")], cwd: ROOT }));

let failed = 0;
async function check(name, args = {}) {
  const started = Date.now();
  const result = await client.callTool({ name, arguments: args });
  const text = result.content[0]?.text ?? "";
  if (result.isError) failed++;
  console.log(`${result.isError ? "FAIL" : "ok  "} ${name} (${Date.now() - started} ms)${result.isError ? `: ${text}` : ""}`);
  return result.isError ? undefined : JSON.parse(text);
}

const status = await check("lightroom_status");
if (status) {
  console.log(`     Lightroom Classic ${status.lightroom}`);
  await check("get_selection");
  for (const name of ["list_folders", "list_collections", "list_keywords", "list_presets"]) await check(name);
  const photo = (await check("search_photos", { limit: 1 }))?.photos[0]?.id;
  if (photo) {
    await check("get_photo", { photo });
    await check("get_develop_settings", { photo });
    await check("snapshot", { photo, action: "list" });
    await check("get_preview", { photos: [photo], size: 256 });
  } else {
    console.log("     The catalog has no photos, so the photo checks were skipped.");
  }
}
await client.close();
process.exitCode = failed ? 1 : 0;

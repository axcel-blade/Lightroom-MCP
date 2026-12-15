import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { InMemoryTransport } from "@modelcontextprotocol/sdk/inMemory.js";
import type { CallToolResult } from "@modelcontextprotocol/sdk/types.js";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { createServer } from "../../src/server.js";
import { FakeLightroom } from "../helpers/lightroom.js";

let home: string;
let bridgeDir: string;
let lightroom: FakeLightroom;
let client: Client;

beforeEach(async () => {
  home = mkdtempSync(join(tmpdir(), "lrmcp-"));
  bridgeDir = join(home, ".lightroom-mcp", "bridge");
  lightroom = new FakeLightroom(home);
  lightroom.start();
  await new Promise((r) => setTimeout(r, 20));
  const server = createServer({ bridgeDir, timeoutMs: 5000, allowedPaths: [home] });
  client = new Client({ name: "test", version: "0" });
  const [a, b] = InMemoryTransport.createLinkedPair();
  await Promise.all([server.connect(a), client.connect(b)]);
});

afterEach(async () => {
  await client.close();
  lightroom.stop();
  rmSync(home, { recursive: true, force: true });
});

const raw = async (name: string, args: object = {}) =>
  (await client.callTool({ name, arguments: args as Record<string, unknown> })) as CallToolResult;
const text = (r: CallToolResult) => (r.content[0] as { text: string }).text;
async function call(name: string, args: object = {}) {
  const result = await raw(name, args);
  if (result.isError) throw new Error(text(result));
  return JSON.parse(text(result));
}

describe("library", () => {
  it("reports status", async () => {
    expect(await call("lightroom_status")).toMatchObject({ lightroom: "Fake 1.0", module: "library", selected: 1 });
  });

  it("searches, sorts and pages", async () => {
    const all = await call("search_photos", { limit: 2 });
    expect(all.total).toBe(3);
    expect(all.photos.map((p: { id: string }) => p.id)).toEqual(["b", "c"]);
    expect((await call("search_photos", { limit: 2, offset: 2 })).photos).toHaveLength(1);
    expect(all.photos[0]).toMatchObject({ captured: "2026-05-03T10:00:00" });
    expect(all.photos[0].label).toBeUndefined();
    const rated = await call("search_photos", { minRating: 4 });
    expect(rated.photos).toMatchObject([{ id: "a", rating: 5 }]);
  });

  it("keeps non-ASCII text intact both ways", async () => {
    const title = 'Zoë 😀 "q"\n';
    await call("set_metadata", { photos: ["c"], title });
    expect(await call("get_photo", { photo: "c" })).toMatchObject({ file: "café.nef", title });
  });

  it("sets and clears metadata", async () => {
    await call("set_metadata", { photos: ["a"], rating: 0, flag: "rejected", label: "red" });
    const photo = await call("get_photo", { photo: "a" });
    expect(photo).toMatchObject({ flag: "rejected", label: "red" });
    expect(photo.rating).toBeUndefined();
  });

  it("edits nested keywords", async () => {
    await call("edit_keywords", { photos: ["a", "b"], add: ["Animals > Birds"] });
    expect((await call("list_keywords")).keywords).toEqual(["Animals", "Animals > Birds"]);
    expect(await call("edit_keywords", { photos: ["a"], remove: ["animals>birds"] })).toMatchObject({ assignmentsRemoved: 1 });
  });

  it("manages collections", async () => {
    const set = await call("create_collection", { name: "Trips", type: "set" });
    const made = await call("create_collection", { name: "Best", parentSetId: set.id, photos: ["a"] });
    await call("create_collection", { name: "Smart", type: "smart", filters: { minRating: 3 } });
    expect((await call("list_collections")).collections).toMatchObject([
      { name: "Trips", type: "set", children: [{ name: "Best" }] },
      { name: "Smart", type: "smart" },
    ]);
    await call("update_collection", { collectionId: made.id, action: "add", photos: ["b"] });
    expect((await call("search_photos", { collectionId: made.id })).total).toBe(2);
    expect((await call("search_photos", { collectionId: made.id, minRating: 4 })).total).toBe(1);
    await expect(call("create_collection", { name: "Smart" })).rejects.toThrow("ALREADY_EXISTS");
    await expect(call("delete_collection", { collectionId: made.id })).rejects.toThrow("confirm");
    expect(await call("delete_collection", { collectionId: made.id, confirm: true })).toEqual({ deleted: "Best" });
  });

  it("imports files", async () => {
    const path = join(home, "new.jpg");
    writeFileSync(path, "x");
    const result = await call("import_photos", { paths: [path, join(home, "missing.jpg")] });
    expect(result).toMatchObject({ state: "done", total: 1, imported: [{ path }] });
    expect(result.failed).toHaveLength(1);
    await expect(call("import_photos", { paths: [join(home, "..", "x.jpg")] })).rejects.toThrow("ALLOWED_PATHS");
  });

  it("imports large batches in chunks", async () => {
    const paths = Array.from({ length: 12 }, (_, i) => join(home, `batch-${i}.jpg`));
    for (const path of paths) writeFileSync(path, "x");
    const result = await call("import_photos", { paths });
    expect(result.imported.map((p: { path: string }) => p.path)).toEqual(paths);
    expect(await call("job_status", { jobId: result.jobId })).toMatchObject({ state: "done", total: 12 });
  });
});

describe("develop", () => {
  it("applies, clamps and adds settings", async () => {
    const first = await call("set_develop_settings", { photos: ["a"], sliders: { exposure: 9, temperature: 6000 } });
    expect(first.applied).toEqual({ Exposure2012: 5, Temperature: 6000, WhiteBalance: "Custom" });
    await call("set_develop_settings", { photos: ["a"], sliders: { contrast: 15 }, relative: true });
    const { settings } = await call("get_develop_settings", { photo: "a" });
    expect(settings).toMatchObject({ Contrast2012: 25, Exposure2012: 5 });
  });

  it("routes white balance by file type", async () => {
    const result = await call("set_develop_settings", { photos: ["b"], sliders: { temperature: 6000, tint: 120 } });
    expect(result.applied).toEqual({ IncrementalTint: 100, WhiteBalance: "Custom" });
    expect(result.warnings[0]).toContain("temperatureShift");
  });

  it("sets curve, crop and switches", async () => {
    const { applied } = await call("set_develop_settings", {
      photos: ["a"],
      curve: [
        [0, 10],
        [255, 245],
      ],
      blackAndWhite: true,
      crop: { left: 0.1, top: 0, right: 0.9, bottom: 1 },
    });
    expect(applied).toMatchObject({ ToneCurvePV2012: [0, 10, 255, 245], ConvertToGrayscale: true, CropLeft: 0.1, HasCrop: true });
  });

  it("copies settings, but not white balance across file types", async () => {
    await call("set_develop_settings", { photos: ["a"], sliders: { exposure: 1, temperature: 7000 } });
    const result = await call("copy_develop_settings", { source: "a", photos: ["b", "c"] });
    expect(result.warnings).toHaveLength(1);
    const b = await call("get_develop_settings", { photo: "b" });
    expect(b.settings.Exposure2012).toBe(1);
    expect(b.settings.Temperature).toBeUndefined();
    expect((await call("get_develop_settings", { photo: "c" })).settings.Temperature).toBe(7000);
  });

  it("runs Develop module actions and restores the selection", async () => {
    const result = await call("develop_action", { action: "auto_tone", photos: ["b", "c"] });
    expect(result.photos).toMatchObject([
      { id: "b", settings: { Exposure2012: 0.7 } },
      { id: "c", settings: { Exposure2012: 0.7 } },
    ]);
    expect((await call("get_selection")).photos).toMatchObject([{ id: "a" }]);
  });

  it("adds an AI mask", async () => {
    await call("add_ai_mask", { photo: "a", mask: "sky", adjustments: { exposure: -1 } });
    await call("add_ai_mask", { photo: "a", mask: "background", adjustments: { exposure: 2 } });
    const { settings } = await call("get_develop_settings", { photo: "a", all: true });
    expect(settings.masks).toMatchObject([
      { name: "aiSelection:sky", local_Exposure: -1 },
      { name: "aiSelection:background", local_Exposure: 2 },
    ]);
    const missing = call("add_ai_mask", { photo: "a", mask: "subject", adjustments: { exposure: 1 }, waitSeconds: 1 });
    await expect(missing).rejects.toThrow("MASK_NOT_READY");
  });

  it("uses presets and snapshots", async () => {
    const { presets } = await call("list_presets", { query: "warm" });
    await call("apply_preset", { presetId: presets[0].id, photos: ["a"] });
    expect((await call("get_develop_settings", { photo: "a" })).settings.Exposure2012).toBe(1.5);
    expect((await call("snapshot", { photo: "a", action: "create", name: "v1" })).snapshots).toMatchObject([{ name: "v1" }]);
    await call("snapshot", { photo: "a", action: "apply", name: "v1" });
    await expect(call("snapshot", { photo: "a", action: "apply", name: "nope" })).rejects.toThrow("NOT_FOUND");
  });

  it("rejects bad input", async () => {
    await expect(call("set_develop_settings", { photos: ["a"], sliders: { exposre: 1 } })).rejects.toThrow("Unknown slider");
    await expect(call("set_develop_settings", { photos: ["a"] })).rejects.toThrow("at least one");
    await expect(call("set_develop_settings", { photos: ["zzz"], sliders: { exposure: 1 } })).rejects.toThrow("NOT_FOUND");
  });
});

describe("output", () => {
  it.each(["render", "thumbnail"])("returns %s previews as images and cleans up", async (mode) => {
    const result = await raw("get_preview", { photos: ["a", "b"], mode });
    const images = result.content.filter((c) => c.type === "image") as { data: string }[];
    expect(images).toHaveLength(2);
    expect([...Buffer.from(images[0]!.data, "base64")].slice(0, 2)).toEqual([0xff, 0xd8]);
    const previews = join(bridgeDir, "previews");
    expect(existsSync(previews) ? readdirSync(previews) : []).toEqual([]);
  });

  it("exports", async () => {
    const folder = join(home, "out");
    const job = await call("export_photos", { photos: ["a", "b"], folder });
    expect(job).toMatchObject({ state: "done", exported: 2 });
    expect(readdirSync(folder)).toHaveLength(2);
    expect(await call("job_status", { jobId: job.jobId })).toMatchObject({ state: "done" });
    await expect(call("export_photos", { photos: ["a"], folder: "relative" })).rejects.toThrow("absolute");
    await expect(call("export_photos", { photos: ["a"], folder: join(home, "..") })).rejects.toThrow("ALLOWED_PATHS");
  });
});

describe("safety", () => {
  it("never falls back to every photo when nothing is selected", async () => {
    lightroom.run("deselect()");
    await expect(call("set_metadata", { rating: 1 })).rejects.toThrow("NO_PHOTOS");
    expect(await call("get_selection")).toEqual({ total: 0, photos: [] });
  });

  it("reports a busy catalog", async () => {
    lightroom.run("BUSY = true");
    await expect(call("set_metadata", { rating: 1 })).rejects.toThrow("CATALOG_BUSY");
  });

  it("keeps one loop after a restart, and says when it is stopped", async () => {
    lightroom.run("require('Bridge').start()");
    await call("edit_keywords", { photos: ["a"], add: ["once"] });
    expect(await call("edit_keywords", { photos: ["a"], remove: ["once"] })).toMatchObject({ assignmentsRemoved: 1 });
    lightroom.run("require('Bridge').stop()");
    await new Promise((r) => setTimeout(r, 30));
    await expect(call("lightroom_status")).rejects.toThrow("NOT_CONNECTED");
  });

  it("leaves no request or response files behind", async () => {
    await Promise.all([call("get_selection"), call("list_collections"), call("list_presets")]);
    for (const dir of ["requests", "responses"]) expect(readdirSync(join(bridgeDir, dir))).toEqual([]);
    expect(JSON.parse(readFileSync(join(bridgeDir, "status.json"), "utf8"))).toMatchObject({ protocol: 1 });
  });
});

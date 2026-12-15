import { readFile, rm } from "node:fs/promises";
import type { CallToolResult } from "@modelcontextprotocol/sdk/types.js";
import { z } from "zod";
import { collectionId, photo, photoId, photos } from "../../schemas/common.js";
import { filterShape, toSearchDesc } from "../../schemas/search.js";
import { json, READ, WRITE, type ToolContext } from "./registry.js";

const MAX_PREVIEWS = 6;

interface PreviewResult {
  previews: { id: string; file: string; path?: string; error?: string }[];
}

export function findTools({ tool, bridge }: ToolContext): void {
  tool("lightroom_status", "Check the connection. Returns the Lightroom version, open catalog, current module and number of selected photos.", READ, {}, async () =>
    json(await bridge.call("status", {}, 10_000)),
  );

  tool("get_selection", "List the photos selected in Lightroom.", READ, { limit: z.number().int().min(1).max(200).default(50) }, async (input) =>
    json(await bridge.call("get_selection", input)),
  );

  tool(
    "search_photos",
    "Search the catalog. Filters combine with AND; with none, lists everything by capture time. Returns the total and one page of photos. Unrated, unflagged and unlabeled values are omitted.",
    READ,
    {
      ...filterShape,
      collectionId: collectionId.optional().describe("Only this collection"),
      folder: z.string().optional().describe("Only this folder and its subfolders: a full path from list_folders"),
      ascending: z.boolean().default(false).describe("Oldest first"),
      limit: z.number().int().min(1).max(200).default(50),
      offset: z.number().int().min(0).default(0),
    },
    async (input) => {
      if (input.collectionId !== undefined && input.folder) throw new Error("Use collectionId or folder, not both");
      const { collectionId, folder, ascending, limit, offset } = input;
      return json(await bridge.call("search_photos", { searchDesc: toSearchDesc(input), collectionId, folder, ascending, limit, offset }));
    },
  );

  tool("get_photo", "Get one photo's full metadata: path, title, caption, keywords, location, exposure and collections.", READ, { photo }, async (input) =>
    json(await bridge.call("get_photo", input)),
  );

  tool(
    "get_preview",
    `See photos as images (up to ${MAX_PREVIEWS}). Use mode "render" to judge an edit: it is exact but takes a few seconds per photo. Use "thumbnail" to browse: it is fast but may show the photo before recent edits.`,
    READ,
    {
      photos,
      mode: z.enum(["render", "thumbnail"]).default("render"),
      size: z.number().int().min(256).max(2048).default(1024).describe("Long edge in pixels"),
    },
    async (input) => {
      const folder = bridge.previewDir();
      try {
        const { previews } = await bridge.call<PreviewResult>("get_preview", { ...input, folder, max: MAX_PREVIEWS });
        const content: CallToolResult["content"] = [];
        for (const preview of previews) {
          content.push({ type: "text", text: JSON.stringify({ id: preview.id, file: preview.file, error: preview.error }) });
          if (preview.path) {
            content.push({ type: "image", data: (await readFile(preview.path)).toString("base64"), mimeType: "image/jpeg" });
          }
        }
        return { content, isError: previews.every((p) => !p.path) };
      } finally {
        await rm(folder, { recursive: true, force: true }).catch(() => {});
      }
    },
  );

  tool(
    "select_photos",
    "Select photos in Lightroom, optionally opening a module. Switches to All Photographs if they are not in the current view.",
    WRITE,
    { photos: z.array(photoId).min(1).max(500), module: z.enum(["library", "develop"]).optional() },
    async (input) => json(await bridge.call("select_photos", input)),
  );
}

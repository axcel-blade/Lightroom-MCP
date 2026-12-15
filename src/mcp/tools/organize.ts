import { z } from "zod";
import { collectionId, photoId, photos } from "../../schemas/common.js";
import { filterShape, toSearchDesc } from "../../schemas/search.js";
import { checkPath } from "../../utils/paths.js";
import { DESTRUCTIVE, JOB_WAIT_S, json, READ, WRITE, type ToolContext } from "./registry.js";

export function organizeTools({ tool, bridge, config }: ToolContext): void {
  tool(
    "set_metadata",
    "Set rating, flag, color label or text metadata on photos. Only the given fields change.",
    WRITE,
    {
      photos,
      rating: z.number().int().min(0).max(5).optional().describe("0 clears the rating"),
      flag: z.enum(["picked", "unflagged", "rejected"]).optional(),
      label: z.enum(["red", "yellow", "green", "blue", "purple", "none"]).optional(),
      title: z.string().optional(),
      caption: z.string().optional(),
      headline: z.string().optional(),
      creator: z.string().optional(),
      copyright: z.string().optional(),
      location: z.string().optional().describe("Sublocation"),
      city: z.string().optional(),
      stateProvince: z.string().optional(),
      country: z.string().optional(),
      gps: z.object({ latitude: z.number().min(-90).max(90), longitude: z.number().min(-180).max(180) }).optional(),
    },
    async ({ photos, flag, label, ...rest }) => {
      const values = {
        ...rest,
        pickStatus: flag && { picked: 1, unflagged: 0, rejected: -1 }[flag],
        colorNameForLabel: label,
      };
      if (Object.values(values).every((v) => v === undefined)) throw new Error("Give at least one field to set");
      return json(await bridge.call("set_metadata", { photos, values }));
    },
  );

  tool(
    "edit_keywords",
    'Add or remove keywords on photos. Write nested keywords as "Animals > Birds"; missing ones are created.',
    WRITE,
    { photos, add: z.array(z.string().regex(/[^\s>]/)).default([]), remove: z.array(z.string().regex(/[^\s>]/)).default([]) },
    async (input) => {
      if (!input.add.length && !input.remove.length) throw new Error("Give keywords to add or remove");
      return json(await bridge.call("edit_keywords", input));
    },
  );

  tool(
    "list_keywords",
    "List the catalog's keywords with their parents.",
    READ,
    { query: z.string().optional(), limit: z.number().int().min(1).max(1000).default(200) },
    async (input) => json(await bridge.call("list_keywords", input)),
  );

  tool("list_collections", "List collections, smart collections and collection sets, with ids.", READ, {}, async () =>
    json(await bridge.call("list_collections")),
  );

  tool("list_folders", "List the catalog's folders.", READ, { depth: z.number().int().min(1).max(10).default(3) }, async (input) =>
    json(await bridge.call("list_folders", input)),
  );

  tool(
    "create_collection",
    "Create a collection, a smart collection (needs filters) or a collection set.",
    WRITE,
    {
      name: z.string().min(1),
      type: z.enum(["collection", "smart", "set"]).default("collection"),
      parentSetId: collectionId.optional(),
      photos: z.array(photoId).min(1).max(500).optional().describe("Photos to add (type collection only)"),
      filters: z.object(filterShape).strict().optional().describe("Rules for a smart collection; same fields as search_photos"),
    },
    async ({ filters, ...input }) => {
      const desc = filters && toSearchDesc(filters);
      if (input.type === "smart" && !desc) throw new Error("A smart collection needs at least one filter");
      if (input.type !== "smart" && filters) throw new Error("filters apply only to smart collections");
      if (input.type !== "collection" && input.photos) throw new Error("photos apply only to type collection");
      return json(await bridge.call("create_collection", { ...input, searchDesc: desc }));
    },
  );

  tool(
    "update_collection",
    "Add photos to a collection or remove them from it. Removing does not delete the photos.",
    WRITE,
    { collectionId, action: z.enum(["add", "remove"]), photos },
    async (input) => json(await bridge.call("update_collection", input)),
  );

  tool(
    "delete_collection",
    "Delete a collection, or a set with everything in it. The photos stay in the catalog. Ask the user first, then pass confirm: true.",
    DESTRUCTIVE,
    { collectionId, confirm: z.literal(true) },
    async ({ collectionId }) => json(await bridge.call("delete_collection", { collectionId })),
  );

  tool(
    "create_virtual_copies",
    "Make virtual copies of photos, so a different edit can be tried without touching the original's edit.",
    WRITE,
    { photos, name: z.string().optional().describe("Copy name") },
    async (input) => json(await bridge.call("create_virtual_copies", input)),
  );

  tool(
    "import_photos",
    `Add image files to the catalog where they are on disk, without copying or moving them. Takes about a second per photo; after ${JOB_WAIT_S} seconds it continues in the background and returns a jobId for job_status.`,
    WRITE,
    { paths: z.array(z.string()).min(1).max(200).describe("Absolute file paths"), collectionId: collectionId.optional() },
    async (input) => json(await bridge.call("import_photos", { ...input, paths: input.paths.map((p) => checkPath(p, config)), waitSeconds: JOB_WAIT_S })),
  );
}

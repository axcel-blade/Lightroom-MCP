import { z } from "zod";
import { photo, photoId, photos } from "../../schemas/common.js";
import { developShape, GROUPS, keysFor, SUMMARY_KEYS, toChanges } from "../../schemas/develop.js";
import { DESTRUCTIVE, json, READ, WRITE, type ToolContext } from "./registry.js";

const MAX_DEVELOP_ACTIONS = 10;

export function developTools({ tool, bridge }: ToolContext): void {
  tool(
    "get_develop_settings",
    "Get a photo's develop settings, under Lightroom's own key names (Exposure2012 is exposure). Returns the main settings unless all is true.",
    READ,
    { photo, all: z.boolean().default(false) },
    async (input) => json(await bridge.call("get_develop_settings", { ...input, keys: SUMMARY_KEYS })),
  );

  tool(
    "set_develop_settings",
    "Edit photos non-destructively. Only the given settings change, and values are clamped to the slider range. Set relative: true to add to each photo's current slider values. Check the result with get_preview.",
    WRITE,
    {
      photos,
      ...developShape,
      relative: z.boolean().default(false),
      historyName: z.string().max(80).optional().describe("Name for the History panel"),
    },
    async ({ photos, relative, historyName, ...edit }) => {
      const changes = toChanges(edit);
      if (!changes.length) throw new Error("Give at least one setting to change");
      if (relative && changes.some((c) => c.min === undefined)) throw new Error("relative works with sliders only");
      return json(await bridge.call("set_develop_settings", { photos, changes, relative, historyName }));
    },
  );

  tool(
    "copy_develop_settings",
    "Copy develop settings from one photo to others. Crop and transform are left out unless listed in groups. Masks and healing are never copied.",
    WRITE,
    {
      source: photoId,
      photos,
      groups: z.array(z.enum(GROUPS)).min(1).optional(),
    },
    async ({ source, photos, groups }) =>
      json(await bridge.call("copy_develop_settings", { source, photos, keys: keysFor(groups ?? GROUPS.filter((g) => g !== "crop" && g !== "transform")) })),
  );

  tool(
    "develop_action",
    `Run Auto Tone, Auto White Balance or Reset on up to ${MAX_DEVELOP_ACTIONS} photos. Opens each one in the Develop module. Reset removes all edits (undo or History brings them back).`,
    DESTRUCTIVE,
    { action: z.enum(["auto_tone", "auto_white_balance", "reset"]), photos },
    async (input) => json(await bridge.call("develop_action", { ...input, keys: SUMMARY_KEYS, max: MAX_DEVELOP_ACTIONS })),
  );

  const local = (limit: number) => z.number().min(-limit).max(limit).optional();
  tool(
    "add_ai_mask",
    "Add a subject, sky or background mask to one photo and adjust only that area. Opens the Develop module. Look at the photo first: if it has no clear subject or sky, Lightroom opens a warning that blocks every tool until the user clicks OK. Check the area it picked with get_preview.",
    WRITE,
    {
      photo,
      mask: z.enum(["subject", "sky", "background"]),
      adjustments: z
        .object({
          exposure: local(4),
          contrast: local(100),
          highlights: local(100),
          shadows: local(100),
          whites: local(100),
          blacks: local(100),
          temperature: local(100),
          tint: local(100),
          texture: local(100),
          clarity: local(100),
          dehaze: local(100),
          saturation: local(100),
          sharpness: local(100),
        })
        .strict()
        .refine((a) => Object.keys(a).length > 0, "Give at least one adjustment"),
      waitSeconds: z.number().min(1).max(50).default(30).describe("Longest time to wait for detection"),
    },
    async ({ adjustments, ...input }) => {
      const locals = Object.fromEntries(Object.entries(adjustments).map(([k, v]) => [`local_${k[0]!.toUpperCase()}${k.slice(1)}`, v]));
      return json(await bridge.call("add_ai_mask", { ...input, adjustments: locals }));
    },
  );

  tool(
    "list_presets",
    "List develop presets as \"Folder / Preset\", with ids.",
    READ,
    { query: z.string().optional(), limit: z.number().int().min(1).max(500).default(100) },
    async (input) => json(await bridge.call("list_presets", input)),
  );

  tool("apply_preset", "Apply a develop preset to photos.", WRITE, { presetId: z.string().min(1), photos }, async (input) =>
    json(await bridge.call("apply_preset", input)),
  );

  tool(
    "snapshot",
    "List, create or apply a photo's develop snapshots. Create one before a big edit to make it easy to go back.",
    WRITE,
    { photo, action: z.enum(["list", "create", "apply"]), name: z.string().min(1).optional().describe("Needed for create and apply; apply also takes an id") },
    async (input) => {
      if (input.action !== "list" && !input.name) throw new Error(`name is required to ${input.action} a snapshot`);
      return json(await bridge.call("snapshot", input));
    },
  );
}

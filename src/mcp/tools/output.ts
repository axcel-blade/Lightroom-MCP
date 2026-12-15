import { z } from "zod";
import { photos } from "../../schemas/common.js";
import { checkPath } from "../../utils/paths.js";
import { DESTRUCTIVE, JOB_WAIT_S, json, READ, WRITE, type ToolContext } from "./registry.js";

export function outputTools({ tool, bridge, config }: ToolContext): void {
  tool(
    "export_photos",
    `Export photos to a folder. If it takes over ${JOB_WAIT_S} seconds, it continues in the background and returns a jobId for job_status.`,
    WRITE,
    {
      photos,
      folder: z.string().describe("Absolute path; created if missing"),
      format: z.enum(["JPEG", "TIFF", "PSD", "PNG", "DNG", "ORIGINAL"]).default("JPEG"),
      quality: z.number().int().min(1).max(100).default(85).describe("JPEG only"),
      bitDepth: z.union([z.literal(8), z.literal(16)]).default(16).describe("TIFF, PSD and PNG only"),
      colorSpace: z.enum(["sRGB", "AdobeRGB", "ProPhotoRGB", "DisplayP3"]).default("sRGB"),
      longEdge: z.number().int().min(16).max(65000).optional().describe("Fit within this many pixels; never enlarges. Omit for full size."),
      sharpenFor: z.enum(["screen", "matte", "glossy"]).optional(),
      metadata: z.enum(["all", "allExceptCameraInfo", "copyrightOnly"]).default("all"),
      removeLocation: z.boolean().default(false),
      collision: z.enum(["rename", "skip", "overwrite"]).default("rename").describe("When a file exists. Use overwrite only if the user asked for it."),
    },
    async (input) => json(await bridge.call("export_photos", { ...input, folder: checkPath(input.folder, config), waitSeconds: JOB_WAIT_S })),
  );

  tool("job_status", "Check a background import or export.", READ, { jobId: z.string() }, async (input) => json(await bridge.call("job_status", input)));

  tool(
    "undo",
    "Undo Lightroom's last step, or redo it. This may be something the user did, so use it only right after your own change.",
    DESTRUCTIVE,
    { redo: z.boolean().default(false) },
    async (input) => json(await bridge.call("undo", input)),
  );
}

import { z } from "zod";

const LABELS = { red: 1, yellow: 2, green: 3, blue: 4, purple: 5, none: "none" } as const;
const FLAGS = { picked: 1, unflagged: 0, rejected: -1 } as const;
const date = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Use YYYY-MM-DD");

export const filterShape = {
  text: z.string().min(1).optional().describe("Words to find in any searchable metadata, including file name and keywords"),
  filename: z.string().min(1).optional().describe("Part of the file name"),
  keyword: z.string().min(1).optional(),
  minRating: z.number().int().min(1).max(5).optional(),
  maxRating: z.number().int().min(0).max(5).optional(),
  flag: z.enum(["picked", "unflagged", "rejected"]).optional(),
  label: z.enum(["red", "yellow", "green", "blue", "purple", "none"]).optional(),
  capturedFrom: date.optional(),
  capturedTo: date.optional().describe("Inclusive"),
  camera: z.string().min(1).optional().describe("Exact camera model, as search results show it"),
  lens: z.string().min(1).optional().describe("Exact lens name, as search results show it"),
  minIso: z.number().int().positive().optional(),
  maxIso: z.number().int().positive().optional(),
  format: z.enum(["RAW", "DNG", "JPG", "TIFF", "PNG", "PSD", "VIDEO"]).optional(),
  edited: z.boolean().optional().describe("Has develop adjustments"),
};

export type Filters = z.infer<z.ZodObject<typeof filterShape>>;

interface Criterion {
  criteria: string;
  operation: string;
  value?: string | number | boolean;
  value2?: string;
}

/** Builds a Lightroom searchDesc, or undefined when there is nothing to filter on. */
export function toSearchDesc(f: Filters): { list: Criterion[]; combine: "intersect" } | undefined {
  const list: Criterion[] = [];
  const add = (criteria: string, operation: string, value?: string | number | boolean, value2?: string) =>
    list.push({ criteria, operation, value, value2 });

  if (f.text) add("all", "all", f.text);
  if (f.filename) add("filename", "all", f.filename);
  if (f.keyword) add("keywords", "words", f.keyword);
  if (f.minRating !== undefined) add("rating", ">=", f.minRating);
  if (f.maxRating !== undefined) add("rating", "<=", f.maxRating);
  if (f.flag) add("pick", "==", FLAGS[f.flag]);
  if (f.label) add("labelColor", "==", LABELS[f.label]);
  if (f.capturedFrom || f.capturedTo) {
    // Lightroom has no >= for dates, so an open end becomes a far-away date.
    add("captureTime", "in", f.capturedFrom ?? "1800-01-01", f.capturedTo ?? "2200-01-01");
  }
  if (f.camera) add("camera", "==", f.camera);
  if (f.lens) add("lens", "==", f.lens);
  if (f.minIso) add("isoSpeedRating", ">=", f.minIso);
  if (f.maxIso) add("isoSpeedRating", "<=", f.maxIso);
  if (f.format) add("fileFormat", "==", f.format);
  if (f.edited !== undefined) add("hasAdjustments", f.edited ? "isTrue" : "isFalse");

  return list.length ? { list, combine: "intersect" } : undefined;
}

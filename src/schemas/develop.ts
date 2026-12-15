import { z } from "zod";

interface Setting {
  key: string;
  min: number;
  max: number;
  group: Group;
}

export const GROUPS = ["whiteBalance", "tone", "presence", "toneCurve", "color", "colorGrading", "detail", "effects", "lens", "transform", "crop"] as const;
type Group = (typeof GROUPS)[number];

/** Friendly name -> Lightroom develop key, with the slider's range. */
export const SETTINGS: Record<string, Setting> = {};

function add(group: Group, entries: Record<string, [key: string, min: number, max: number]>): void {
  for (const [name, [key, min, max]] of Object.entries(entries)) SETTINGS[name] = { key, min, max, group };
}

add("whiteBalance", {
  temperature: ["Temperature", 2000, 50000],
  temperatureShift: ["IncrementalTemperature", -100, 100],
  tint: ["Tint", -150, 150],
});
add("tone", {
  exposure: ["Exposure2012", -5, 5],
  contrast: ["Contrast2012", -100, 100],
  highlights: ["Highlights2012", -100, 100],
  shadows: ["Shadows2012", -100, 100],
  whites: ["Whites2012", -100, 100],
  blacks: ["Blacks2012", -100, 100],
});
add("presence", {
  texture: ["Texture", -100, 100],
  clarity: ["Clarity2012", -100, 100],
  dehaze: ["Dehaze", -100, 100],
  vibrance: ["Vibrance", -100, 100],
  saturation: ["Saturation", -100, 100],
});
add("toneCurve", {
  curveHighlights: ["ParametricHighlights", -100, 100],
  curveLights: ["ParametricLights", -100, 100],
  curveDarks: ["ParametricDarks", -100, 100],
  curveShadows: ["ParametricShadows", -100, 100],
});
for (const color of ["Red", "Orange", "Yellow", "Green", "Aqua", "Blue", "Purple", "Magenta"]) {
  add("color", {
    [`hue${color}`]: [`HueAdjustment${color}`, -100, 100],
    [`saturation${color}`]: [`SaturationAdjustment${color}`, -100, 100],
    [`luminance${color}`]: [`LuminanceAdjustment${color}`, -100, 100],
    [`bwMix${color}`]: [`GrayMixer${color}`, -100, 100],
  });
}
// Lightroom keeps the original split toning keys for shadow and highlight color.
add("colorGrading", {
  gradeShadowHue: ["SplitToningShadowHue", 0, 360],
  gradeShadowSaturation: ["SplitToningShadowSaturation", 0, 100],
  gradeShadowLuminance: ["ColorGradeShadowLum", -100, 100],
  gradeMidtoneHue: ["ColorGradeMidtoneHue", 0, 360],
  gradeMidtoneSaturation: ["ColorGradeMidtoneSat", 0, 100],
  gradeMidtoneLuminance: ["ColorGradeMidtoneLum", -100, 100],
  gradeHighlightHue: ["SplitToningHighlightHue", 0, 360],
  gradeHighlightSaturation: ["SplitToningHighlightSaturation", 0, 100],
  gradeHighlightLuminance: ["ColorGradeHighlightLum", -100, 100],
  gradeGlobalHue: ["ColorGradeGlobalHue", 0, 360],
  gradeGlobalSaturation: ["ColorGradeGlobalSat", 0, 100],
  gradeGlobalLuminance: ["ColorGradeGlobalLum", -100, 100],
  gradeBlending: ["ColorGradeBlending", 0, 100],
  gradeBalance: ["SplitToningBalance", -100, 100],
});
add("detail", {
  sharpening: ["Sharpness", 0, 150],
  sharpenRadius: ["SharpenRadius", 0.5, 3],
  sharpenDetail: ["SharpenDetail", 0, 100],
  sharpenMasking: ["SharpenEdgeMasking", 0, 100],
  noiseReduction: ["LuminanceSmoothing", 0, 100],
  colorNoiseReduction: ["ColorNoiseReduction", 0, 100],
});
add("effects", {
  vignette: ["PostCropVignetteAmount", -100, 100],
  vignetteMidpoint: ["PostCropVignetteMidpoint", 0, 100],
  vignetteFeather: ["PostCropVignetteFeather", 0, 100],
  vignetteRoundness: ["PostCropVignetteRoundness", -100, 100],
  grain: ["GrainAmount", 0, 100],
  grainSize: ["GrainSize", 0, 100],
  grainRoughness: ["GrainFrequency", 0, 100],
});
add("transform", {
  perspectiveVertical: ["PerspectiveVertical", -100, 100],
  perspectiveHorizontal: ["PerspectiveHorizontal", -100, 100],
  perspectiveRotate: ["PerspectiveRotate", -10, 10],
  perspectiveScale: ["PerspectiveScale", 50, 150],
});

const CROP_KEYS = ["CropLeft", "CropTop", "CropRight", "CropBottom", "CropAngle", "HasCrop"];
const EXTRA_KEYS: Partial<Record<Group, string[]>> = {
  whiteBalance: ["WhiteBalance", "IncrementalTint"],
  tone: ["ProcessVersion"],
  toneCurve: ["ToneCurvePV2012", "ToneCurvePV2012Red", "ToneCurvePV2012Green", "ToneCurvePV2012Blue", "ToneCurveName2012"],
  color: ["ConvertToGrayscale"],
  lens: ["LensProfileEnable", "AutoLateralCA"],
  crop: CROP_KEYS,
};

export function keysFor(groups: readonly Group[]): string[] {
  return [
    ...Object.values(SETTINGS).filter((s) => groups.includes(s.group)).map((s) => s.key),
    ...groups.flatMap((g) => EXTRA_KEYS[g] ?? []),
  ];
}

/** What get_develop_settings returns by default. */
export const SUMMARY_KEYS = keysFor(["whiteBalance", "tone", "presence", "effects", "crop"]);

const names = Object.keys(SETTINGS);
const rangeText = GROUPS.map((group) => {
  const list = names.filter((n) => SETTINGS[n]!.group === group);
  return list.length ? `${group}: ${describe(list)}` : "";
})
  .filter(Boolean)
  .join(". ");

function describe(list: string[]): string {
  const byRange = new Map<string, string[]>();
  for (const name of list) {
    const { min, max } = SETTINGS[name]!;
    const range = `${min}..${max}`;
    // hueRed, hueOrange, ... -> hue{Color}
    const short = name.replace(/^(hue|saturation|luminance|bwMix)(Red|Orange|Yellow|Green|Aqua|Blue|Purple|Magenta)$/, "$1{Color}");
    const entry = byRange.get(range) ?? [];
    if (!entry.includes(short)) entry.push(short);
    byRange.set(range, entry);
  }
  return [...byRange].map(([range, entry]) => `${entry.join(", ")} (${range})`).join("; ");
}

/** One record instead of ~90 properties keeps the tool list short for the model. */
export const slidersSchema = z
  .record(z.string(), z.number().finite())
  .superRefine((value, ctx) => {
    for (const name of Object.keys(value)) {
      if (!Object.hasOwn(SETTINGS, name)) ctx.addIssue({ code: z.ZodIssueCode.custom, message: `Unknown slider "${name}"` });
    }
  })
  .describe(
    `Slider name to value. ${rangeText}. {Color} is Red, Orange, Yellow, Green, Aqua, Blue, Purple or Magenta. ` +
      "temperature is Kelvin and for raw files only; temperatureShift is for JPEG/TIFF/PSD. bwMix needs blackAndWhite.",
  );

const point = z.tuple([z.number().int().min(0).max(255), z.number().int().min(0).max(255)]);

export const cropSchema = z
  .object({
    left: z.number().min(0).max(1),
    top: z.number().min(0).max(1),
    right: z.number().min(0).max(1),
    bottom: z.number().min(0).max(1),
    angle: z.number().min(-45).max(45).default(0),
  })
  .refine((c) => c.right > c.left && c.bottom > c.top, "right must exceed left, and bottom must exceed top");

export const developShape = {
  sliders: slidersSchema.optional(),
  curve: z.array(point).min(2).max(16).optional().describe("RGB point curve: [input, output] pairs, 0-255, ascending input"),
  blackAndWhite: z.boolean().optional(),
  lensProfile: z.boolean().optional().describe("Enable lens profile corrections"),
  removeChromaticAberration: z.boolean().optional(),
  crop: cropSchema.optional().describe("Fractions of the uncropped image, before rotation; angle in degrees"),
};

export interface Change {
  key: string;
  value: unknown;
  min?: number;
  max?: number;
}

export function toChanges(input: z.infer<z.ZodObject<typeof developShape>>): Change[] {
  const changes: Change[] = Object.entries(input.sliders ?? {}).map(([name, value]) => {
    const { key, min, max } = SETTINGS[name]!;
    return { key, value, min, max };
  });
  if (input.curve) {
    if (input.curve.some((p, i) => i > 0 && p[0] <= input.curve![i - 1]![0])) {
      throw new Error("curve inputs must be in ascending order");
    }
    changes.push({ key: "ToneCurvePV2012", value: input.curve.flat() }, { key: "ToneCurveName2012", value: "Custom" });
  }
  if (input.blackAndWhite !== undefined) changes.push({ key: "ConvertToGrayscale", value: input.blackAndWhite });
  if (input.lensProfile !== undefined) changes.push({ key: "LensProfileEnable", value: input.lensProfile ? 1 : 0 });
  if (input.removeChromaticAberration !== undefined) {
    changes.push({ key: "AutoLateralCA", value: input.removeChromaticAberration ? 1 : 0 });
  }
  if (input.crop) {
    const { left, top, right, bottom, angle } = input.crop;
    const values = [left, top, right, bottom, angle, true];
    changes.push(...CROP_KEYS.map((key, i) => ({ key, value: values[i] })));
  }
  return changes;
}

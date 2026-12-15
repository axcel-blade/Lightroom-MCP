import { z } from "zod";

export const photoId = z.string().min(1);
export const photos = z.array(photoId).min(1).max(500).optional().describe("Photo ids. Omit to use the photos selected in Lightroom.");
export const photo = photoId.optional().describe("Photo id. Omit to use the active photo in Lightroom.");
export const collectionId = z.number().int();

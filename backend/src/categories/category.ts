import { z } from 'zod';
import type { Category } from '../generated/prisma/client';
import { syncFields } from '../sync/record';

export const categorySchema = z.object({
  name: z
    .string()
    .trim()
    .min(1)
    .max(50)
    .regex(/^\P{Cc}*$/u),
  type: z.enum(['income', 'expense']),
  icon: z.string().regex(/^[a-z0-9_]{1,50}$/),
  color: z.string().regex(/^#[0-9A-Fa-f]{6}$/),
});
export type CategoryInput = z.infer<typeof categorySchema>;

export const toCategoryRecord = (row: Category) => ({
  ...syncFields(row),
  name: row.name,
  type: row.type,
  icon: row.icon,
  color: row.color,
});
export type CategoryRecord = ReturnType<typeof toCategoryRecord>;

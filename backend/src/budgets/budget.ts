import { z } from 'zod';
import type { Budget } from '../generated/prisma/client';
import { amountSchema, idSchema, syncFields } from '../sync/record';

export const budgetSchema = z.object({
  categoryId: idSchema,
  month: z.string().regex(/^(20\d\d|2100)-(0[1-9]|1[0-2])$/),
  limitAmount: amountSchema,
  /** `true` khi người dùng bấm tạo mới: được dựng lại ngân sách đã xóa. */
  create: z.boolean().default(false),
});
export type BudgetInput = z.infer<typeof budgetSchema>;

export const toBudgetRecord = (row: Budget) => ({
  ...syncFields(row),
  categoryId: row.categoryId,
  month: row.month,
  limitAmount: Number(row.limitAmount),
});
export type BudgetRecord = ReturnType<typeof toBudgetRecord>;

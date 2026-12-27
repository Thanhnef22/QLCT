import { z } from 'zod';
import type { Transaction } from '../generated/prisma/client';
import { amountSchema, idSchema, syncFields } from '../sync/record';

export const transactionSchema = z.object({
  categoryId: idSchema,
  amount: amountSchema,
  /** Ngày trên lịch, không kèm giờ. Khoảng năm giống ô chọn ngày của app. */
  occurredOn: z.iso
    .date()
    .refine((day) => day >= '2000-01-01' && day <= '2100-12-31'),
  // PostgreSQL không lưu được ký tự NUL.
  note: z
    .string()
    .trim()
    .max(500)
    .refine((note) => !note.includes('\0')),
});
export type TransactionInput = z.infer<typeof transactionSchema>;

export const toTransactionRecord = (row: Transaction) => ({
  ...syncFields(row),
  categoryId: row.categoryId,
  amount: Number(row.amount),
  occurredOn: row.occurredOn.toISOString().slice(0, 10),
  note: row.note,
});
export type TransactionRecord = ReturnType<typeof toTransactionRecord>;

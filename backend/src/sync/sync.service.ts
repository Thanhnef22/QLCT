import { Injectable } from '@nestjs/common';
import { z } from 'zod';
import { type BudgetRecord, toBudgetRecord } from '../budgets/budget';
import { type CategoryRecord, toCategoryRecord } from '../categories/category';
import { PrismaService } from '../database/prisma.service';
import {
  toTransactionRecord,
  type TransactionRecord,
} from '../transactions/transaction';

const MAX_PAGE = 500;

export const syncQuerySchema = z.object({
  since: z.coerce.number().int().min(0).default(0),
  limit: z.coerce.number().int().min(1).max(MAX_PAGE).default(MAX_PAGE),
});
export type SyncQuery = z.infer<typeof syncQuerySchema>;

export interface SyncPage {
  categories: CategoryRecord[];
  transactions: TransactionRecord[];
  budgets: BudgetRecord[];
  /** Mốc gửi lên ở lần hỏi sau. */
  revision: number;
  hasMore: boolean;
}

@Injectable()
export class SyncService {
  constructor(private readonly prisma: PrismaService) {}

  async read(userId: string, { since, limit }: SyncQuery): Promise<SyncPage> {
    // Lấy dư một bản ghi để biết còn trang sau hay không.
    const page = {
      where: { userId, revision: { gt: since } },
      orderBy: { revision: 'asc' },
      take: limit + 1,
    } as const;
    // Ba bảng phải đọc trên cùng một ảnh chụp: nếu có thay đổi xen giữa, mốc mới
    // có thể vượt qua một bản ghi chưa được gửi.
    const rows = await this.prisma.$transaction(
      [
        this.prisma.category.findMany(page),
        this.prisma.transaction.findMany(page),
        this.prisma.budget.findMany(page),
      ],
      { isolationLevel: 'RepeatableRead' },
    );
    const categories = rows[0].map(toCategoryRecord);
    const transactions = rows[1].map(toTransactionRecord);
    const budgets = rows[2].map(toBudgetRecord);

    const revisions = [...categories, ...transactions, ...budgets]
      .map((record) => record.revision)
      .sort((a, b) => a - b);
    const revision = revisions.slice(0, limit).at(-1) ?? since;
    const inPage = (record: { revision: number }) =>
      record.revision <= revision;
    return {
      categories: categories.filter(inPage),
      transactions: transactions.filter(inPage),
      budgets: budgets.filter(inPage),
      revision,
      hasMore: revisions.length > limit,
    };
  }
}

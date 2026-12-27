import { HttpStatus, Injectable } from '@nestjs/common';
import { ApiError } from '../common/api-error';
import { ChangesService } from '../sync/changes.service';
import {
  categoryNotExpense,
  categoryNotFound,
  notFound,
  recordDeleted,
} from '../sync/record';
import { type BudgetInput, type BudgetRecord, toBudgetRecord } from './budget';
import { budgetId } from './budget-id';

@Injectable()
export class BudgetsService {
  constructor(private readonly changes: ChangesService) {}

  async save(
    userId: string,
    id: string,
    { categoryId, month, limitAmount, create }: BudgetInput,
  ): Promise<BudgetRecord> {
    if (id !== budgetId(categoryId, month)) {
      throw new ApiError(HttpStatus.BAD_REQUEST, {
        code: 'validation_failed',
        message: 'Budget id does not match its category and month',
        fields: { id: 'invalid_value' },
      });
    }
    return this.changes.run(userId, async (tx, revision) => {
      const current = await tx.budget.findUnique({ where: { id } });
      if (current && current.userId !== userId) throw notFound();
      const record = current && toBudgetRecord(current);
      if (record?.deletedAt && !create) throw recordDeleted(record);
      const category = await tx.category.findFirst({
        where: { id: categoryId, userId, deletedAt: null },
      });
      if (!category) throw categoryNotFound(record);
      if (category.type !== 'expense') throw categoryNotExpense(record);
      const data = {
        limitAmount: BigInt(limitAmount),
        deletedAt: null,
        revision,
      };
      return toBudgetRecord(
        current
          ? await tx.budget.update({ where: { id }, data })
          : await tx.budget.create({
              data: { ...data, id, userId, categoryId, month },
            }),
      );
    });
  }

  remove(userId: string, id: string): Promise<void> {
    return this.changes.run(userId, async (tx, revision) => {
      const current = await tx.budget.findUnique({ where: { id } });
      if (current?.userId !== userId) throw notFound();
      if (current.deletedAt) return;
      await tx.budget.update({
        where: { id },
        data: { deletedAt: new Date(), limitAmount: 0n, revision },
      });
    });
  }
}

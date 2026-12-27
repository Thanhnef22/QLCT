import { Injectable } from '@nestjs/common';
import { ChangesService } from '../sync/changes.service';
import { categoryNotFound, notFound, recordDeleted } from '../sync/record';
import {
  toTransactionRecord,
  type TransactionInput,
  type TransactionRecord,
} from './transaction';

@Injectable()
export class TransactionsService {
  constructor(private readonly changes: ChangesService) {}

  save(
    userId: string,
    id: string,
    { categoryId, amount, occurredOn, note }: TransactionInput,
  ): Promise<TransactionRecord> {
    return this.changes.run(userId, async (tx, revision) => {
      const current = await tx.transaction.findUnique({ where: { id } });
      if (current && current.userId !== userId) throw notFound();
      if (current?.deletedAt) throw recordDeleted(toTransactionRecord(current));
      const category = await tx.category.findFirst({
        where: { id: categoryId, userId, deletedAt: null },
      });
      if (!category) {
        throw categoryNotFound(current && toTransactionRecord(current));
      }
      const data = {
        categoryId,
        amount: BigInt(amount),
        occurredOn: new Date(occurredOn),
        note,
        revision,
      };
      return toTransactionRecord(
        current
          ? await tx.transaction.update({ where: { id }, data })
          : await tx.transaction.create({ data: { ...data, id, userId } }),
      );
    });
  }

  remove(userId: string, id: string): Promise<void> {
    return this.changes.run(userId, async (tx, revision) => {
      const current = await tx.transaction.findUnique({ where: { id } });
      if (current?.userId !== userId) throw notFound();
      if (current.deletedAt) return;
      await tx.transaction.update({
        where: { id },
        data: { deletedAt: new Date(), amount: 0n, note: '', revision },
      });
    });
  }
}

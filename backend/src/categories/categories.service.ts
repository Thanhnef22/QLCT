import { Injectable } from '@nestjs/common';
import type { Category, Prisma } from '../generated/prisma/client';
import { ChangesService } from '../sync/changes.service';
import { categoryInUse, notFound, recordDeleted } from '../sync/record';
import {
  type CategoryInput,
  type CategoryRecord,
  toCategoryRecord,
} from './category';

@Injectable()
export class CategoriesService {
  constructor(private readonly changes: ChangesService) {}

  save(
    userId: string,
    id: string,
    input: CategoryInput,
  ): Promise<CategoryRecord> {
    return this.changes.run(userId, async (tx, revision) => {
      const current = await tx.category.findUnique({ where: { id } });
      if (current && current.userId !== userId) throw notFound();
      if (current?.deletedAt) throw recordDeleted(toCategoryRecord(current));
      if (current && current.type !== input.type) {
        await ensureUnused(tx, current);
      }
      const data = { ...input, revision };
      return toCategoryRecord(
        current
          ? await tx.category.update({ where: { id }, data })
          : await tx.category.create({ data: { ...data, id, userId } }),
      );
    });
  }

  remove(userId: string, id: string): Promise<void> {
    return this.changes.run(userId, async (tx, revision) => {
      const current = await tx.category.findUnique({ where: { id } });
      if (current?.userId !== userId) throw notFound();
      if (current.deletedAt) return;
      await ensureUnused(tx, current);
      await tx.category.update({
        where: { id },
        data: { deletedAt: new Date(), revision },
      });
    });
  }
}

async function ensureUnused(
  tx: Prisma.TransactionClient,
  category: Category,
): Promise<void> {
  const where = {
    userId: category.userId,
    categoryId: category.id,
    deletedAt: null,
  };
  if (
    (await tx.transaction.findFirst({ where })) ||
    (await tx.budget.findFirst({ where }))
  ) {
    throw categoryInUse(toCategoryRecord(category));
  }
}

import { randomUUID } from 'node:crypto';
import { budgetId } from '../src/budgets/budget-id';
import { ChangesService } from '../src/sync/changes.service';
import { budget, category, transaction } from './finance-data';
import { TestApp } from './test-app';

const MAX_AMOUNT = 999_999_999_999;

describe('finance data', () => {
  let api: TestApp;
  let token: string;

  const put = (path: string, body: object) =>
    api.call('put', path, token, body);
  const remove = (path: string) => api.call('delete', path, token);

  const addCategory = async (change: object = {}) => {
    const id = randomUUID();
    await put(`/categories/${id}`, category(change)).expect(200);
    return id;
  };
  const addTransaction = async (categoryId: string, change: object = {}) => {
    const id = randomUUID();
    await put(`/transactions/${id}`, transaction(categoryId, change)).expect(
      200,
    );
    return id;
  };
  const addBudget = async (categoryId: string) => {
    const id = budgetId(categoryId, '2026-12');
    await put(`/budgets/${id}`, budget(categoryId)).expect(200);
    return id;
  };

  beforeEach(async () => {
    api = await TestApp.start();
    token = (await api.signUp()).accessToken;
  });
  afterEach(() => api.stop());

  describe('categories', () => {
    it('creates, then replaces the same record', async () => {
      const id = randomUUID();
      const created = await put(`/categories/${id}`, category());
      expect(created.status).toBe(200);
      expect(created.body).toEqual({
        ...category(),
        id,
        revision: 14,
        createdAt: expect.any(String),
        updatedAt: expect.any(String),
        deletedAt: null,
      });
      const renamed = await put(
        `/categories/${id}`,
        category({ name: ' Trà sữa ' }),
      );
      expect(renamed.body).toEqual({
        ...created.body,
        name: 'Trà sữa',
        revision: 15,
        updatedAt: expect.any(String),
      });
      expect(await api.prisma.category.count()).toBe(14);
    });

    it('keeps the type while a transaction or budget uses it', async () => {
      const inTransaction = await addCategory();
      await addTransaction(inTransaction);
      const inBudget = await addCategory();
      await addBudget(inBudget);
      for (const id of [inTransaction, inBudget]) {
        const changed = await put(
          `/categories/${id}`,
          category({ type: 'income' }),
        );
        expect(changed.status).toBe(409);
        expect(changed.body).toMatchObject({
          code: 'category_in_use',
          current: { id, type: 'expense' },
        });
        await put(`/categories/${id}`, category({ name: 'Mới' })).expect(200);
      }
      const unused = await addCategory();
      await put(`/categories/${unused}`, category({ type: 'income' })).expect(
        200,
      );
    });

    it('is deleted only when nothing uses it any more', async () => {
      const id = await addCategory();
      const transactionId = await addTransaction(id);
      const budgetId = await addBudget(id);
      const refused = await remove(`/categories/${id}`);
      expect(refused.status).toBe(409);
      expect(refused.body).toMatchObject({
        code: 'category_in_use',
        current: { id, deletedAt: null },
      });
      await remove(`/transactions/${transactionId}`).expect(204);
      expect((await remove(`/categories/${id}`)).status).toBe(409);
      await remove(`/budgets/${budgetId}`).expect(204);
      await remove(`/categories/${id}`).expect(204);
    });

    it('never ends up deleted while a new transaction uses it', async () => {
      for (let round = 0; round < 10; round++) {
        const id = await addCategory();
        await Promise.all([
          remove(`/categories/${id}`),
          put(`/transactions/${randomUUID()}`, transaction(id)),
        ]);
      }
      const orphans = await api.prisma.transaction.count({
        where: { deletedAt: null, category: { deletedAt: { not: null } } },
      });
      expect(orphans).toBe(0);
    });

    it.each([
      ['name', { name: '  ' }],
      ['name', { name: 'x'.repeat(51) }],
      ['name', { name: 'a\u0000b' }],
      ['type', { type: 'transfer' }],
      ['icon', { icon: '<script>' }],
      ['color', { color: 'red' }],
    ])('refuses an invalid %s', async (field, change) => {
      const response = await put(
        `/categories/${randomUUID()}`,
        category(change),
      );
      expect(response.status).toBe(400);
      expect(response.body).toMatchObject({ code: 'validation_failed' });
      expect(Object.keys(response.body.fields)).toEqual([field]);
    });
  });

  describe('transactions', () => {
    let categoryId: string;
    beforeEach(async () => {
      categoryId = await addCategory();
    });

    it('creates, then replaces the same record', async () => {
      const id = randomUUID();
      const created = await put(`/transactions/${id}`, transaction(categoryId));
      expect(created.status).toBe(200);
      expect(created.body).toEqual({
        ...transaction(categoryId),
        id,
        revision: 15,
        createdAt: expect.any(String),
        updatedAt: expect.any(String),
        deletedAt: null,
      });
      const other = await addCategory({ type: 'income' });
      const change = transaction(other, {
        amount: MAX_AMOUNT,
        occurredOn: '2024-02-29',
        note: '',
      });
      const edited = await put(`/transactions/${id}`, change);
      expect(edited.body).toEqual({
        ...created.body,
        ...change,
        revision: 17,
        updatedAt: expect.any(String),
      });
      expect(await api.prisma.transaction.count()).toBe(1);
    });

    it('drops the amount and note once deleted', async () => {
      const id = await addTransaction(categoryId);
      await remove(`/transactions/${id}`).expect(204);
      const row = await api.prisma.transaction.findUniqueOrThrow({
        where: { id },
      });
      expect(row).toMatchObject({
        amount: 0n,
        note: '',
        deletedAt: expect.any(Date),
      });
    });

    it('refuses a category that is missing or deleted', async () => {
      const id = await addTransaction(categoryId);
      const deleted = await addCategory();
      await remove(`/categories/${deleted}`).expect(204);
      for (const target of [randomUUID(), deleted]) {
        const edit = await put(`/transactions/${id}`, transaction(target));
        expect(edit.status).toBe(409);
        expect(edit.body).toMatchObject({
          code: 'category_not_found',
          current: { id, categoryId },
        });
        const create = await put(
          `/transactions/${randomUUID()}`,
          transaction(target),
        );
        expect(create.body).toMatchObject({
          code: 'category_not_found',
          current: null,
        });
      }
      expect(await api.prisma.transaction.count()).toBe(1);
    });

    it.each([
      ['amount', { amount: 0 }],
      ['amount', { amount: 1.5 }],
      ['amount', { amount: '85000' }],
      ['amount', { amount: MAX_AMOUNT + 1 }],
      ['occurredOn', { occurredOn: '2026-02-30' }],
      ['occurredOn', { occurredOn: '1999-12-31' }],
      ['occurredOn', { occurredOn: '2026-12-27T00:00:00Z' }],
      ['note', { note: 'x'.repeat(501) }],
      ['note', { note: 'a\u0000b' }],
      ['categoryId', { categoryId: 'an-uong' }],
    ])('refuses an invalid %s', async (field, change) => {
      const response = await put(
        `/transactions/${randomUUID()}`,
        transaction(categoryId, change),
      );
      expect(response.status).toBe(400);
      expect(Object.keys(response.body.fields)).toEqual([field]);
    });

    it('refuses an id that is not a UUID', async () => {
      for (const response of [
        await put('/transactions/1', transaction(categoryId)),
        await remove('/transactions/1'),
      ]) {
        expect(response.status).toBe(400);
        expect(response.body).toMatchObject({ code: 'validation_failed' });
      }
    });
  });

  describe('budgets', () => {
    let categoryId: string;
    let id: string;
    beforeEach(async () => {
      categoryId = await addCategory();
      id = budgetId(categoryId, '2026-12');
    });

    it('merges the same budget made on two devices', async () => {
      const first = await put(
        `/budgets/${id}`,
        budget(categoryId, { create: true }),
      );
      expect(first.status).toBe(200);
      expect(first.body).toEqual({
        ...budget(categoryId),
        id,
        revision: 15,
        createdAt: expect.any(String),
        updatedAt: expect.any(String),
        deletedAt: null,
      });
      const second = await put(
        `/budgets/${id}`,
        budget(categoryId, { limitAmount: 2_000_000, create: true }),
      );
      expect(second.body).toMatchObject({ id, limitAmount: 2_000_000 });
      expect(await api.prisma.budget.count()).toBe(1);
    });

    it('refuses an id that does not match the category and month', async () => {
      for (const [path, body] of [
        [randomUUID(), budget(categoryId)],
        [id, budget(categoryId, { month: '2027-01' })],
      ] as const) {
        const response = await put(`/budgets/${path}`, body);
        expect(response.status).toBe(400);
        expect(response.body).toMatchObject({
          code: 'validation_failed',
          fields: { id: expect.any(String) },
        });
      }
    });

    it('refuses a category that is missing or deleted', async () => {
      const deleted = await addCategory();
      await remove(`/categories/${deleted}`).expect(204);
      for (const target of [randomUUID(), deleted]) {
        const response = await put(
          `/budgets/${budgetId(target, '2026-12')}`,
          budget(target, { create: true }),
        );
        expect(response.status).toBe(409);
        expect(response.body).toMatchObject({
          code: 'category_not_found',
          current: null,
        });
      }
    });

    it('is only for expense categories', async () => {
      const income = await addCategory({ type: 'income' });
      const response = await put(
        `/budgets/${budgetId(income, '2026-12')}`,
        budget(income),
      );
      expect(response.status).toBe(409);
      expect(response.body).toMatchObject({
        code: 'category_not_expense',
        current: null,
      });
    });

    it('comes back only when the user creates it again', async () => {
      await addBudget(categoryId);
      await remove(`/budgets/${id}`).expect(204);
      const row = await api.prisma.budget.findUniqueOrThrow({ where: { id } });
      expect(row.limitAmount).toBe(0n);

      const edit = await put(`/budgets/${id}`, budget(categoryId));
      expect(edit.status).toBe(409);
      expect(edit.body).toMatchObject({
        code: 'record_deleted',
        current: { id, deletedAt: expect.any(String) },
      });
      const again = await put(
        `/budgets/${id}`,
        budget(categoryId, { create: true }),
      );
      expect(again.status).toBe(200);
      expect(again.body).toMatchObject({
        limitAmount: 1_000_000,
        deletedAt: null,
      });
    });

    it.each([
      ['month', { month: '2026-13' }],
      ['limitAmount', { limitAmount: 0 }],
      ['limitAmount', { limitAmount: MAX_AMOUNT + 1 }],
    ])('refuses an invalid %s', async (field, change) => {
      const response = await put(`/budgets/${id}`, budget(categoryId, change));
      expect(response.status).toBe(400);
      expect(Object.keys(response.body.fields)).toEqual([field]);
    });
  });

  describe('every record', () => {
    /** Mỗi loại một bản ghi, kèm nội dung hợp lệ để sửa nó. */
    const addOneOfEach = async () => {
      const categoryId = await addCategory();
      const transactionId = await addTransaction(categoryId);
      const id = await addBudget(categoryId);
      return [
        [`/transactions/${transactionId}`, transaction(categoryId)],
        [`/budgets/${id}`, budget(categoryId)],
        [`/categories/${categoryId}`, category()],
      ] as const;
    };
    const everything = () =>
      Promise.all([
        api.prisma.category.findMany({ orderBy: { id: 'asc' } }),
        api.prisma.transaction.findMany(),
        api.prisma.budget.findMany(),
      ]);

    it('needs a signed-in user', async () => {
      for (const [path, body] of await addOneOfEach()) {
        for (const method of ['put', 'delete'] as const) {
          const response = await api.call(method, path, 'token-gia', body);
          expect(response.status).toBe(401);
          expect(response.body).toMatchObject({ code: 'unauthorized' });
        }
      }
    });

    it("cannot be changed, deleted or used by another user, and doesn't show", async () => {
      const records = await addOneOfEach();
      const stranger = (await api.signUp('binh@example.com')).accessToken;
      const before = await everything();
      for (const [path, body] of records) {
        for (const response of [
          await api.call('put', path, stranger, { ...body, create: true }),
          await api.call('delete', path, stranger),
        ]) {
          expect(response.status).toBe(404);
          expect(response.body).toEqual({
            code: 'not_found',
            message: expect.any(String),
            current: null,
          });
        }
      }
      const foreign = records[2][0].split('/')[2];
      for (const [path, body] of [
        [`/transactions/${randomUUID()}`, transaction(foreign)],
        [
          `/budgets/${budgetId(foreign, '2027-01')}`,
          budget(foreign, { month: '2027-01' }),
        ],
      ] as const) {
        const response = await api.call('put', path, stranger, body);
        expect(response.status).toBe(409);
        expect(response.body).toMatchObject({ code: 'category_not_found' });
      }
      expect(await everything()).toEqual(before);
    });

    it('can be deleted twice but never edited back to life', async () => {
      for (const [path, body] of await addOneOfEach()) {
        await remove(path).expect(204);
        await remove(path).expect(204);
        const edit = await put(path, body);
        expect(edit.status).toBe(409);
        expect(edit.body).toMatchObject({
          code: 'record_deleted',
          current: { deletedAt: expect.any(String) },
        });
      }
    });

    it('answers 404 when deleting something that never existed', async () => {
      for (const kind of ['categories', 'transactions', 'budgets']) {
        const response = await remove(`/${kind}/${randomUUID()}`);
        expect(response.status).toBe(404);
      }
    });

    it('is refused when the account was deleted a moment ago', async () => {
      const write = api.app
        .get(ChangesService)
        .run(randomUUID(), () => Promise.resolve());
      await expect(write).rejects.toMatchObject({
        body: { code: 'unauthorized' },
      });
    });

    it('takes its owner from the token, not from the request', async () => {
      const other = await api.signUp('binh@example.com');
      const id = randomUUID();
      const response = await put(
        `/categories/${id}`,
        category({ userId: other.user.id, revision: 999, deletedAt: 'x' }),
      );
      expect(response.body).toMatchObject({ revision: 14, deletedAt: null });
      expect(response.body).not.toHaveProperty('userId');
      const row = await api.prisma.category.findUniqueOrThrow({
        where: { id },
      });
      expect(row.userId).not.toBe(other.user.id);
    });
  });
});

import { randomUUID } from 'node:crypto';
import { loadEnv } from '../src/config/env';
import { PrismaService } from '../src/database/prisma.service';

const MAX_AMOUNT = 999_999_999_999n;

describe('database rules', () => {
  const prisma = new PrismaService(loadEnv());
  let userId: string;
  let categoryId: string;

  const createUser = async (email = `${randomUUID()}@example.com`) =>
    (
      await prisma.user.create({
        data: { email, passwordHash: 'hash', fullName: 'An' },
      })
    ).id;

  const createCategory = async (owner: string) =>
    (
      await prisma.category.create({
        data: {
          id: randomUUID(),
          userId: owner,
          name: 'Ăn uống',
          type: 'expense',
          icon: 'restaurant',
          color: '#FF796B',
          revision: 1n,
        },
      })
    ).id;

  const transaction = (data: object = {}) =>
    prisma.transaction.create({
      data: {
        id: randomUUID(),
        userId,
        categoryId,
        amount: 85_000n,
        occurredOn: new Date('2026-12-27'),
        revision: 2n,
        ...data,
      },
    });

  const budget = (data: object = {}) =>
    prisma.budget.create({
      data: {
        id: randomUUID(),
        userId,
        categoryId,
        month: '2026-12',
        limitAmount: 1_000_000n,
        revision: 2n,
        ...data,
      },
    });

  beforeEach(async () => {
    await prisma.user.deleteMany();
    userId = await createUser();
    categoryId = await createCategory(userId);
  });
  afterAll(async () => {
    await prisma.user.deleteMany();
    await prisma.$disconnect();
  });

  it("refuses to point at another user's category", async () => {
    const stranger = await createCategory(await createUser());
    await expect(transaction({ categoryId: stranger })).rejects.toThrow();
    await expect(budget({ categoryId: stranger })).rejects.toThrow();
  });

  it('keeps amounts within 1 and 999.999.999.999', async () => {
    await expect(transaction({ amount: 0n })).rejects.toThrow();
    await expect(transaction({ amount: MAX_AMOUNT + 1n })).rejects.toThrow();
    await expect(budget({ limitAmount: 0n })).rejects.toThrow();
    const saved = await transaction({ amount: MAX_AMOUNT });
    expect(saved.amount).toBe(MAX_AMOUNT);
  });

  it('lets a deleted record drop its amount and note', async () => {
    const { id } = await transaction({ note: 'Bữa trưa' });
    const deleted = await prisma.transaction.update({
      where: { id },
      data: { deletedAt: new Date(), amount: 0n, note: '' },
    });
    expect(deleted.amount).toBe(0n);
  });

  it('stores the calendar day without a time zone shift', async () => {
    const { id } = await transaction();
    const [row] = await prisma.$queryRaw<{ day: string }[]>`
      SELECT occurred_on::text AS day FROM transactions WHERE id = ${id}::uuid`;
    expect(row.day).toBe('2026-12-27');
  });

  it('limits text and month format', async () => {
    await expect(transaction({ note: 'x'.repeat(501) })).rejects.toThrow();
    await expect(budget({ month: '2026-13' })).rejects.toThrow();
    await expect(
      prisma.category.update({
        where: { id: categoryId },
        data: { name: ' ' },
      }),
    ).rejects.toThrow();
    await expect(
      prisma.category.update({
        where: { id: categoryId },
        data: { color: 'red' },
      }),
    ).rejects.toThrow();
  });

  it('allows one budget per category and month', async () => {
    await budget();
    await expect(budget()).rejects.toThrow();
    await expect(budget({ month: '2027-01' })).resolves.toBeDefined();
  });

  it('stores emails in lower case only, once each', async () => {
    await expect(createUser('An@Example.com')).rejects.toThrow();
    await createUser('an@example.com');
    await expect(createUser('an@example.com')).rejects.toThrow();
  });

  it('removes everything a user owns when the user is deleted', async () => {
    await transaction();
    await budget();
    await prisma.session.create({
      data: { userId, tokenHash: 'token', expiresAt: new Date() },
    });
    await prisma.emailCode.create({
      data: {
        userId,
        purpose: 'verify',
        codeHash: 'code',
        expiresAt: new Date(),
      },
    });
    await prisma.user.delete({ where: { id: userId } });
    expect(
      await Promise.all([
        prisma.category.count(),
        prisma.transaction.count(),
        prisma.budget.count(),
        prisma.session.count(),
        prisma.emailCode.count(),
      ]),
    ).toEqual([0, 0, 0, 0, 0]);
  });
});

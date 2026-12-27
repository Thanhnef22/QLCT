import { randomUUID } from 'node:crypto';
import { budgetId } from '../src/budgets/budget-id';
import { budget, category, transaction } from './finance-data';
import { TestApp } from './test-app';

interface SyncRecord {
  id: string;
  revision: number;
  deletedAt: string | null;
}
interface SyncPage {
  categories: SyncRecord[];
  transactions: SyncRecord[];
  budgets: SyncRecord[];
  revision: number;
  hasMore: boolean;
}

describe('sync', () => {
  let api: TestApp;
  let token: string;
  let userId: string;

  const put = (path: string, body: object) =>
    api.call('put', path, token, body).expect(200);
  const sync = async (since: number, limit = 500, as = token) => {
    const path = `/sync?since=${since}&limit=${limit}`;
    const response = await api.call('get', path, as).expect(200);
    return response.body as SyncPage;
  };
  const records = (page: SyncPage) => [
    ...page.categories,
    ...page.transactions,
    ...page.budgets,
  ];

  beforeEach(async () => {
    api = await TestApp.start();
    const session = await api.signUp();
    token = session.accessToken;
    userId = session.user.id;
  });
  afterEach(() => api.stop());

  it('gives a new device the default categories, then nothing', async () => {
    const response = await api.call('get', '/sync', token).expect(200);
    const page = response.body as SyncPage;
    expect(page.categories).toHaveLength(13);
    expect(page).toMatchObject({
      transactions: [],
      budgets: [],
      revision: 13,
      hasMore: false,
    });
    expect(await sync(13)).toEqual({
      categories: [],
      transactions: [],
      budgets: [],
      revision: 13,
      hasMore: false,
    });
  });

  it('sends the same record that the write returned', async () => {
    const categoryId = randomUUID();
    const id = randomUUID();
    const monthly = budgetId(categoryId, '2026-12');
    const saved = [
      await put(`/categories/${categoryId}`, category()),
      await put(`/transactions/${id}`, transaction(categoryId)),
      await put(`/budgets/${monthly}`, budget(categoryId)),
    ].map((response) => response.body as SyncRecord);
    const page = await sync(13);
    expect(records(page)).toEqual(saved);
    expect(page.revision).toBe(16);
  });

  it('sends only what changed, including deletions', async () => {
    const [kept, gone] = [randomUUID(), randomUUID()];
    await put(`/categories/${kept}`, category());
    await put(`/categories/${gone}`, category());
    const { revision } = await sync(0);
    await api.call('delete', `/categories/${gone}`, token).expect(204);
    const page = await sync(revision);
    expect(records(page)).toEqual([
      expect.objectContaining({ id: gone, deletedAt: expect.any(String) }),
    ]);
    expect(page.revision).toBeGreaterThan(revision);
  });

  it('pages through every kind of record in order, once each', async () => {
    for (let index = 0; index < 4; index++) {
      const categoryId = randomUUID();
      await put(`/categories/${categoryId}`, category());
      await put(`/transactions/${randomUUID()}`, transaction(categoryId));
      await put(
        `/budgets/${budgetId(categoryId, '2026-12')}`,
        budget(categoryId),
      );
    }
    const revisions: number[] = [];
    let page: SyncPage = await sync(0, 4);
    for (;;) {
      const found = records(page).map((record) => record.revision);
      expect(found.length).toBeLessThanOrEqual(4);
      expect(page.revision).toBe(Math.max(...found));
      revisions.push(...found.sort((a, b) => a - b));
      if (!page.hasMore) break;
      page = await sync(page.revision, 4);
    }
    expect(revisions).toEqual(Array.from({ length: 25 }, (_, i) => i + 1));
  });

  it('says there is more when a single kind fills the page', async () => {
    expect(await sync(0, 12)).toMatchObject({ revision: 12, hasMore: true });
    expect(await sync(0, 13)).toMatchObject({ revision: 13, hasMore: false });
  });

  it('reads every table as of one moment', async () => {
    const categoryId = randomUUID();
    const id = randomUUID();
    let reading: Promise<SyncPage> | undefined;
    await api.prisma.$transaction(async (tx) => {
      // Giữ /sync dừng lại sau khi đã đọc danh mục, rồi mới ghi thay đổi.
      await tx.$executeRaw`LOCK TABLE transactions IN ACCESS EXCLUSIVE MODE`;
      reading = sync(13);
      await vi.waitFor(async () => {
        const waiting = await tx.$queryRaw<unknown[]>`
          SELECT 1 FROM pg_locks
          WHERE relation = 'transactions'::regclass AND NOT granted`;
        expect(waiting).toHaveLength(1);
      });
      await tx.category.create({
        data: { ...category(), id: categoryId, userId, revision: 14n },
      });
      await tx.transaction.create({
        data: {
          id,
          userId,
          categoryId,
          amount: 1n,
          occurredOn: new Date('2026-12-27'),
          revision: 15n,
        },
      });
    });
    const page = await reading!;
    const received = [...records(page), ...records(await sync(page.revision))];
    expect(received.map((record) => record.id)).toEqual([categoryId, id]);
  });

  it('never skips a change made while another device is reading', async () => {
    const seen = new Set<string>();
    const written: string[] = [];
    let cursor = 0;
    let writing = true;
    const read = async () => {
      const page = await sync(cursor);
      for (const { id } of records(page)) seen.add(id);
      cursor = page.revision;
    };
    const reader = async () => {
      while (writing) await read();
    };
    const writer = async () => {
      for (let index = 0; index < 40; index++) {
        const categoryId = randomUUID();
        const id = randomUUID();
        await put(`/categories/${categoryId}`, category());
        await put(`/transactions/${id}`, transaction(categoryId));
        written.push(categoryId, id);
      }
    };
    await Promise.all([
      Promise.all([writer(), writer(), writer()]).finally(() => {
        writing = false;
      }),
      reader(),
    ]);
    await read();
    expect(written.filter((id) => !seen.has(id))).toEqual([]);
  });

  it("never sends another user's records", async () => {
    const stranger = await api.signUp('binh@example.com');
    const id = randomUUID();
    await put(`/categories/${id}`, category());
    const page = await sync(0, 500, stranger.accessToken);
    expect(page.categories).toHaveLength(13);
    expect(page.revision).toBe(13);
    expect(records(page).map((record) => record.id)).not.toContain(id);
    expect((await api.call('get', '/sync', 'token-gia')).status).toBe(401);
  });

  it.each(['since=-1', 'since=abc', 'limit=0', 'limit=501'])(
    'refuses %s',
    async (query) => {
      const response = await api.call('get', `/sync?${query}`, token);
      expect(response.status).toBe(400);
      expect(response.body).toMatchObject({ code: 'validation_failed' });
    },
  );
});

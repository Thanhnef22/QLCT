import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { Client } from 'pg';
import type { SessionTokens } from '../src/auth/session.service';
import { TestApp } from './test-app';

describe('after restoring a backup', () => {
  let api: TestApp;
  let tokens: SessionTokens;

  beforeEach(async () => {
    api = await TestApp.start();
    tokens = await api.signUp();
  });
  afterEach(() => api.stop());

  const sync = async (since: number) =>
    (await api.call('get', `/sync?since=${since}`, tokens.accessToken)).body;

  it('makes a phone that is ahead of the database download it all', async () => {
    const before = await sync(0);
    const ahead = before.revision + 50;
    // Không làm gì thì máy này bỏ sót mọi thứ cho tới khi mốc đuổi kịp.
    expect((await sync(ahead)).categories).toHaveLength(0);

    const client = new Client({ connectionString: process.env.DATABASE_URL });
    await client.connect();
    await client.query(readFileSync('scripts/after-restore.sql', 'utf8'));
    await client.end();

    const page = await sync(ahead);
    expect(page.categories.map((item: { id: string }) => item.id)).toEqual(
      before.categories.map((item: { id: string }) => item.id),
    );
    expect(page.revision).toBeGreaterThan(ahead);

    const id = randomUUID();
    await api
      .call('put', `/transactions/${id}`, tokens.accessToken, {
        categoryId: page.categories[0].id,
        amount: 1000,
        occurredOn: '2026-12-27',
        note: '',
      })
      .expect(200);
    const next = await sync(page.revision);
    expect(next.transactions).toHaveLength(1);
    expect(next.categories).toHaveLength(0);
  });
});

import { CleanupService } from '../src/maintenance/cleanup.service';
import { EMAIL, TestApp } from './test-app';

describe('limits and cleanup', () => {
  let api: TestApp;

  beforeEach(async () => {
    api = await TestApp.start();
  });
  afterEach(() => api.stop());

  it('slows down guessing against one email, not the others', async () => {
    await api.signUp();
    for (let attempt = 0; attempt < 10; attempt++) {
      expect((await api.login(EMAIL, 'sai-mat-khau')).status).toBe(401);
    }
    const blocked = await api.login(' AN@example.com ');
    expect(blocked.status).toBe(429);
    expect(blocked.body).toMatchObject({ code: 'too_many_requests' });
    expect((await api.login('x@example.com')).status).toBe(401);
  });

  it('limits password guesses with a stolen access token', async () => {
    const { accessToken } = await api.signUp();
    const statuses: number[] = [];
    for (let attempt = 0; attempt < 11; attempt++) {
      const response = await api.me('delete', accessToken, {
        password: 'sai-mat-khau',
      });
      statuses.push(response.status);
    }
    expect(statuses).toEqual([...Array(10).fill(403), 429]);
  });

  it('sends at most ten codes a day for one purpose', async () => {
    await api.register();
    const user = await api.prisma.user.findFirstOrThrow();
    await api.prisma.emailCode.createMany({
      data: Array.from({ length: 9 }, () => ({
        userId: user.id,
        purpose: 'verify' as const,
        codeHash: 'used',
        expiresAt: new Date(),
        usedAt: new Date(),
      })),
    });
    await api.skipCooldown();
    await api.post('/auth/resend-code', { email: EMAIL }).expect(204);
    expect(await api.mails()).toHaveLength(1);
    await api.post('/auth/forgot-password', { email: EMAIL }).expect(204);
    expect(await api.mails()).toHaveLength(2);
  });

  it('removes only what has expired', async () => {
    const { user, accessToken } = await api.signUp();
    const old = new Date(Date.now() - 2 * 86_400_000);
    const future = new Date(Date.now() + 86_400_000);
    await api.prisma.session.createMany({
      data: [
        { userId: user.id, tokenHash: 'expired', expiresAt: old },
        {
          userId: user.id,
          tokenHash: 'revoked',
          expiresAt: future,
          revokedAt: old,
        },
      ],
    });
    await api.prisma.emailCode.create({
      data: {
        userId: user.id,
        purpose: 'reset',
        codeHash: 'old',
        expiresAt: old,
        createdAt: old,
      },
    });
    await api.app.get(CleanupService).run();
    expect(await api.prisma.session.count()).toBe(1);
    expect(await api.prisma.emailCode.count()).toBe(1);
    expect((await api.me('get', accessToken)).status).toBe(200);
  });
});

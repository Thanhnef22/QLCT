import { randomUUID } from 'node:crypto';
import type { SessionTokens } from '../src/auth/session.service';
import { EMAIL, PASSWORD, TestApp, wrongCode } from './test-app';

const NEW_PASSWORD = 'mat-khau-moi-cua-an';

describe('account', () => {
  let api: TestApp;
  let tokens: SessionTokens;

  beforeEach(async () => {
    api = await TestApp.start();
    tokens = await api.signUp();
  });
  afterEach(() => api.stop());

  describe('forgotten password', () => {
    const reset = (code: string, password = NEW_PASSWORD) =>
      api.post('/auth/reset-password', { email: EMAIL, code, password });

    it('replaces the password and signs out every device', async () => {
      const other = (await api.login()).body as SessionTokens;
      await api.post('/auth/forgot-password', { email: EMAIL }).expect(204);
      const code = await api.lastCode('reset');
      await reset(code).expect(204);

      expect((await api.login()).status).toBe(401);
      expect((await api.login(EMAIL, NEW_PASSWORD)).status).toBe(200);
      for (const { accessToken, refreshToken } of [tokens, other]) {
        expect((await api.me('get', accessToken)).status).toBe(401);
        const refreshed = await api.post('/auth/refresh', { refreshToken });
        expect(refreshed.status).toBe(401);
      }
      expect((await reset(code)).status).toBe(400);
    });

    it('leaves no old-password session behind when both race', async () => {
      await api.post('/auth/forgot-password', { email: EMAIL });
      const code = await api.lastCode('reset');
      const logins = Array.from({ length: 6 }, () => api.login());
      await Promise.all([...logins, reset(code).expect(204)]);
      expect(
        await api.prisma.session.count({ where: { revokedAt: null } }),
      ).toBe(0);
    });

    it('does not reveal whether the email exists', async () => {
      const before = (await api.mails()).length;
      const unknown = { email: 'x@example.com' };
      await api.post('/auth/forgot-password', unknown).expect(204);
      expect(await api.mails()).toHaveLength(before);
      const response = await api.post('/auth/reset-password', {
        ...unknown,
        code: '123456',
        password: NEW_PASSWORD,
      });
      expect(response.status).toBe(400);
      expect(response.body).toMatchObject({ code: 'invalid_code' });
    });

    it('does not accept a code meant for something else', async () => {
      await api.post('/account-deletion/request', { email: EMAIL });
      expect((await reset(await api.lastCode('delete'))).status).toBe(400);
    });

    it('counts as verification for an account not yet verified', async () => {
      await api.register('binh@example.com');
      await api.post('/auth/forgot-password', { email: 'binh@example.com' });
      await api
        .post('/auth/reset-password', {
          email: 'binh@example.com',
          code: await api.lastCode('reset', 'binh@example.com'),
          password: NEW_PASSWORD,
        })
        .expect(204);
      const login = await api.login('binh@example.com', NEW_PASSWORD);
      expect(login.status).toBe(200);
    });
  });

  describe('profile', () => {
    it('reads and renames only the signed-in user', async () => {
      const other = await api.signUp('binh@example.com');
      const renamed = await api
        .me('patch', tokens.accessToken, {
          fullName: ' Trần An ',
          id: other.user.id,
          email: 'moi@example.com',
        })
        .expect(200);
      const expected = { ...tokens.user, fullName: 'Trần An' };
      expect(renamed.body).toEqual(expected);
      const mine = await api.me('get', tokens.accessToken);
      expect(mine.body).toEqual(expected);
      const theirs = await api.me('get', other.accessToken);
      expect(theirs.body).toEqual(other.user);
    });
  });

  describe('deletion', () => {
    const addTransaction = async (userId: string) => {
      const category = await api.prisma.category.findFirstOrThrow({
        where: { userId },
      });
      await api.prisma.transaction.create({
        data: {
          id: randomUUID(),
          userId,
          categoryId: category.id,
          amount: 85_000n,
          occurredOn: new Date('2026-12-27'),
          revision: 14n,
        },
      });
    };

    it('needs the password again, then removes only that user', async () => {
      const other = await api.signUp('binh@example.com');
      await addTransaction(tokens.user.id);
      await addTransaction(other.user.id);

      const wrong = await api.me('delete', tokens.accessToken, {
        password: 'sai-mat-khau',
      });
      expect(wrong.status).toBe(403);
      expect(wrong.body).toMatchObject({ code: 'wrong_password' });

      await api
        .me('delete', tokens.accessToken, { password: PASSWORD })
        .expect(204);
      expect((await api.me('get', tokens.accessToken)).status).toBe(401);
      expect((await api.login()).status).toBe(401);
      const left = await Promise.all([
        api.prisma.user.findMany({ select: { id: true } }),
        api.prisma.transaction.findMany({ select: { userId: true } }),
        api.prisma.category.count(),
      ]);
      expect(left).toEqual([
        [{ id: other.user.id }],
        [{ userId: other.user.id }],
        13,
      ]);
      await api.register();
    });

    it('works from the web with a code sent by email', async () => {
      await api.post('/account-deletion/request', { email: EMAIL }).expect(204);
      const code = await api.lastCode('delete');
      const confirm = (value: string) =>
        api.post('/account-deletion/confirm', { email: EMAIL, code: value });
      expect((await confirm(wrongCode(code))).status).toBe(400);
      expect(await api.prisma.user.count()).toBe(1);
      await confirm(code).expect(204);
      expect(await api.prisma.user.count()).toBe(0);
      expect((await confirm(code)).body).toMatchObject({
        code: 'invalid_code',
      });
    });

    it('stays silent for an email without an account', async () => {
      const before = (await api.mails()).length;
      await api
        .post('/account-deletion/request', { email: 'x@example.com' })
        .expect(204);
      expect(await api.mails()).toHaveLength(before);
    });
  });
});

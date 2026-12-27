import { JwtService } from '@nestjs/jwt';
import type { SessionTokens } from '../src/auth/session.service';
import { EMAIL, PASSWORD, TestApp } from './test-app';

describe('sessions', () => {
  let api: TestApp;
  let tokens: SessionTokens;

  beforeEach(async () => {
    api = await TestApp.start();
    tokens = await api.signUp();
  });
  afterEach(() => api.stop());

  const refresh = (refreshToken: string) =>
    api.post('/auth/refresh', { refreshToken });

  /** Giả như lần đổi token gần nhất đã xảy ra từ trước. */
  const ageRotation = (seconds: number) =>
    api.prisma.session.updateMany({
      data: { rotatedAt: new Date(Date.now() - seconds * 1000) },
    });

  it('answers the same for a wrong password and an unknown email', async () => {
    const wrong = await api.login(EMAIL, 'sai-mat-khau');
    const unknown = await api.login('x@example.com');
    expect(wrong.status).toBe(401);
    expect(wrong.body).toMatchObject({ code: 'invalid_credentials' });
    expect([unknown.status, unknown.body]).toEqual([wrong.status, wrong.body]);
  });

  it('treats the same accented password as equal on every device', async () => {
    const email = 'binh@example.com';
    await api.signUp(email, 'Mật khẩu của tôi'.normalize('NFC'));
    const login = await api.login(email, 'Mật khẩu của tôi'.normalize('NFD'));
    expect(login.status).toBe(200);
  });

  it('refuses missing, foreign and expired access tokens', async () => {
    const jwt = new JwtService();
    const [, payload] = tokens.accessToken.split('.');
    const { sub, sid } = JSON.parse(
      Buffer.from(payload, 'base64url').toString(),
    ) as { sub: string; sid: string };
    const none = `${Buffer.from('{"alg":"none","typ":"JWT"}').toString('base64url')}.${payload}.`;
    const foreign = jwt.sign({ sub, sid }, { secret: 'x'.repeat(32) });
    const expired = api.app
      .get(JwtService)
      .sign({ sub, sid }, { expiresIn: -1 });
    for (const token of ['', 'abc', none, foreign, expired]) {
      const response = await api.me('get', token);
      expect(response.status).toBe(401);
      expect(response.body).toMatchObject({ code: 'unauthorized' });
    }
    expect((await api.me('get', tokens.accessToken)).status).toBe(200);
  });

  it('rotates the refresh token on every use', async () => {
    const response = await refresh(tokens.refreshToken);
    expect(response.status).toBe(200);
    const next = response.body as SessionTokens;
    expect(next.refreshToken).not.toBe(tokens.refreshToken);
    expect(next.user.email).toBe(EMAIL);
    expect((await api.me('get', next.accessToken)).status).toBe(200);
    expect((await refresh(next.refreshToken)).status).toBe(200);
  });

  it('repeats the same answer when the reply was lost or raced', async () => {
    const replies = await Promise.all(
      Array.from({ length: 5 }, () => refresh(tokens.refreshToken)),
    );
    expect(replies.map((reply) => reply.status)).toEqual(Array(5).fill(200));
    const issued = new Set(replies.map((reply) => reply.body.refreshToken));
    expect(issued.size).toBe(1);

    await ageRotation(29);
    const late = await refresh(tokens.refreshToken);
    expect(late.body.refreshToken).toBe([...issued][0]);
    expect((await refresh(late.body.refreshToken)).status).toBe(200);
  });

  it('ends the session when an old token comes back later', async () => {
    const next = (await refresh(tokens.refreshToken)).body as SessionTokens;
    await ageRotation(31);
    const reused = await refresh(tokens.refreshToken);
    expect(reused.status).toBe(401);
    expect(reused.body).toMatchObject({ code: 'session_expired' });
    expect((await refresh(next.refreshToken)).status).toBe(401);
    expect((await api.me('get', next.accessToken)).status).toBe(401);
  });

  it('keeps other devices signed in when one session ends', async () => {
    const other = (await api.login()).body as SessionTokens;
    await api
      .post('/auth/logout', { refreshToken: tokens.refreshToken })
      .expect(204);
    expect((await refresh(tokens.refreshToken)).status).toBe(401);
    expect((await api.me('get', tokens.accessToken)).status).toBe(401);
    expect((await api.me('get', other.accessToken)).status).toBe(200);
  });

  it('lets logout repeat and ignore unknown tokens', async () => {
    for (const refreshToken of [
      tokens.refreshToken,
      tokens.refreshToken,
      'khong-ton-tai',
    ]) {
      await api.post('/auth/logout', { refreshToken }).expect(204);
    }
  });

  it('expires a session that was not used for 60 days', async () => {
    const [session] = await api.prisma.session.findMany();
    const days = (session.expiresAt.getTime() - Date.now()) / 86_400_000;
    expect(days).toBeCloseTo(60, 1);
    await api.prisma.session.updateMany({
      data: { expiresAt: new Date(Date.now() - 1) },
    });
    expect((await refresh(tokens.refreshToken)).status).toBe(401);
    expect((await api.me('get', tokens.accessToken)).status).toBe(401);
  });

  it('stores no usable token', async () => {
    const [session] = await api.prisma.session.findMany();
    expect(JSON.stringify(session)).not.toContain(tokens.refreshToken);
    expect(PASSWORD).not.toBe(session.tokenHash);
  });
});

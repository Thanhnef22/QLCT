import { EmailCodeService } from '../src/auth/email-code.service';
import { EMAIL, PASSWORD, TestApp, wrongCode } from './test-app';

describe('register and verify email', () => {
  let api: TestApp;

  beforeEach(async () => {
    api = await TestApp.start();
  });
  afterEach(() => api.stop());

  const verify = (code: string, password = PASSWORD) =>
    api.post('/auth/verify-email', { email: EMAIL, password, code });

  it('creates an account that works once the email is verified', async () => {
    await api.post('/auth/register', {
      email: '  An@Example.com ',
      password: PASSWORD,
      fullName: '  Nguyễn An ',
    });
    const before = await api.login();
    expect(before.status).toBe(403);
    expect(before.body).toMatchObject({ code: 'email_not_verified' });

    const response = await verify(await api.lastCode('verify'));
    expect(response.status).toBe(200);
    expect(response.headers['cache-control']).toBe('no-store');
    expect(response.body).toEqual({
      accessToken: expect.any(String),
      expiresIn: 900,
      refreshToken: expect.any(String),
      user: {
        id: expect.any(String),
        email: EMAIL,
        fullName: 'Nguyễn An',
      },
    });
    expect((await api.login()).status).toBe(200);
  });

  it('gives a new account the 13 default categories, ready to sync', async () => {
    await api.register();
    const user = await api.prisma.user.findUniqueOrThrow({
      where: { email: EMAIL },
      include: { categories: { orderBy: { revision: 'asc' } } },
    });
    expect(user.categories).toHaveLength(13);
    expect(user.categories.filter((c) => c.type === 'income')).toHaveLength(5);
    expect(user.categories.map((c) => c.revision)).toEqual(
      Array.from({ length: 13 }, (_, index) => BigInt(index + 1)),
    );
    expect(user.lastRevision).toBe(13n);
  });

  it('keeps neither the password nor the code readable', async () => {
    await api.register();
    const code = await api.lastCode('verify');
    const user = await api.prisma.user.findFirstOrThrow({
      include: { emailCodes: true },
    });
    expect(user.passwordHash).toMatch(/^\$argon2id\$/);
    expect(user.emailCodes[0].codeHash).not.toContain(code);
  });

  it('answers the same for an email that already has an account', async () => {
    await api.signUp();
    await api.register(EMAIL, 'mat-khau-ke-khac');
    expect((await api.mails()).at(-1)).toEqual({
      to: EMAIL,
      kind: 'already-registered',
    });
    expect((await api.login()).status).toBe(200);
    expect((await api.login(EMAIL, 'mat-khau-ke-khac')).status).toBe(401);
  });

  it('survives two registrations at the same moment', async () => {
    await Promise.all([api.register(), api.register(), api.register()]);
    expect(await api.prisma.user.count()).toBe(1);
    expect(await api.prisma.category.count()).toBe(13);
  });

  it("never activates a password set by someone else on the owner's code", async () => {
    await api.register();
    const ownerCode = await api.lastCode('verify');
    await api.register(EMAIL, 'mat-khau-ke-khac');

    const response = await verify(ownerCode);
    expect(response.status).toBe(401);
    expect(response.body).toMatchObject({ code: 'invalid_credentials' });
    const user = await api.prisma.user.findFirstOrThrow();
    expect(user.emailVerifiedAt).toBeNull();
  });

  it('rejects wrong, expired and reused codes alike', async () => {
    await api.register();
    const code = await api.lastCode('verify');
    expect((await verify(wrongCode(code))).body).toMatchObject({
      code: 'invalid_code',
    });

    await api.prisma.emailCode.updateMany({
      data: { expiresAt: new Date(Date.now() - 1) },
    });
    expect((await verify(code)).body).toMatchObject({ code: 'invalid_code' });

    await api.prisma.emailCode.updateMany({
      data: { expiresAt: new Date(Date.now() + 60_000) },
    });
    expect((await verify(code)).status).toBe(200);
    expect((await verify(code)).body).toMatchObject({ code: 'invalid_code' });
  });

  it('allows five guesses in total, even when sent in parallel', async () => {
    await api.register();
    const code = await api.lastCode('verify');
    await Promise.all(Array.from({ length: 8 }, () => verify(wrongCode(code))));
    const stored = await api.prisma.emailCode.findFirstOrThrow();
    expect(stored.attempts).toBe(5);
    expect((await verify(code)).body).toMatchObject({ code: 'invalid_code' });
  });

  it('accepts a code once when it is sent several times in parallel', async () => {
    await api.register();
    const code = await api.lastCode('verify');
    const { id } = await api.prisma.user.findFirstOrThrow();
    const codes = api.app.get(EmailCodeService);
    const results = await Promise.all(
      Array.from({ length: 5 }, () => codes.consume(id, 'verify', code)),
    );
    expect(results.filter(Boolean)).toHaveLength(1);
  });

  it('resends a code that replaces the old one', async () => {
    await api.register();
    const first = await api.lastCode('verify');
    await api.post('/auth/resend-code', { email: EMAIL }).expect(204);
    expect(await api.mails()).toHaveLength(1);

    await api.skipCooldown();
    await api.post('/auth/resend-code', { email: EMAIL }).expect(204);
    expect(await api.mails()).toHaveLength(2);
    const second = await api.lastCode('verify');
    if (first !== second) expect((await verify(first)).status).toBe(400);
    expect((await verify(second)).status).toBe(200);
  });

  it('stays silent for unknown and already verified emails', async () => {
    await api.post('/auth/resend-code', { email: 'x@example.com' }).expect(204);
    await api.signUp();
    await api.skipCooldown();
    await api.post('/auth/resend-code', { email: EMAIL }).expect(204);
    expect(await api.mails()).toHaveLength(1);
  });

  it('names each invalid field without echoing its value', async () => {
    const response = await api.post('/auth/register', {
      email: 'khong-phai-email',
      password: 'ngan',
      fullName: ' ',
    });
    expect(response.status).toBe(400);
    expect(response.body).toEqual({
      code: 'validation_failed',
      message: 'Invalid request',
      fields: {
        email: 'invalid_format',
        password: 'too_small',
        fullName: 'too_small',
      },
    });
    const missing = await api.post('/auth/register');
    expect(missing.body.fields).toEqual({
      email: 'invalid_type',
      password: 'invalid_type',
      fullName: 'invalid_type',
    });
    const hidden = await api.post('/auth/register', {
      email: EMAIL,
      password: PASSWORD,
      fullName: 'An\u0000',
    });
    expect(hidden.status).toBe(400);
  });
});

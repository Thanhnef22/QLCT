import request from 'supertest';
import { EMAIL, TestApp } from './test-app';

describe('web pages', () => {
  let api: TestApp;

  beforeAll(async () => {
    api = await TestApp.start();
  });
  afterAll(() => api.stop());

  const get = (path: string) => request(api.app.getHttpServer()).get(path);

  it.each(['/privacy', '/delete-account'])(
    'serves %s with the real contact address',
    async (path) => {
      const response = await get(path).expect(200);
      expect(response.headers['content-type']).toMatch(/^text\/html/);
      expect(response.text).toContain('lien-he@example.com');
      expect(response.text).not.toContain('{{');
      // CSP chặn script viết thẳng trong trang.
      expect(response.text).not.toMatch(/<script(?![^>]*\bsrc=)/);
      expect(response.text).not.toMatch(/\son\w+=/);
    },
  );

  it('serves every file the pages use', async () => {
    const { text } = await get('/delete-account');
    const files = [...text.matchAll(/(?:src|href)="(\/[^"]+)"/g)];
    expect(files.length).toBeGreaterThan(2);
    for (const [, file] of files) await get(file).expect(200);
  });

  it('keeps the API under /v1 only', async () => {
    await get('/health').expect(404);
    await get('/v1/privacy').expect(404);
  });

  it('tells a caller which address rate limits will use', async () => {
    const response = await get('/v1/health/ip')
      .set('x-forwarded-for', '1.2.3.4')
      .expect(200);
    expect(response.body.ip).toMatch(/127\.0\.0\.1$/);
  });

  it('deletes an account through the calls the page makes', async () => {
    await api.signUp();
    await api.post('/account-deletion/request', { email: EMAIL }).expect(204);
    const code = await api.lastCode('delete');
    const { text } = await get('/delete-account.js').expect(200);
    expect(text).toContain('/v1/account-deletion/');
    await api
      .post('/account-deletion/confirm', { email: EMAIL, code })
      .expect(204);
    expect(await api.prisma.user.count()).toBe(0);
  });
});

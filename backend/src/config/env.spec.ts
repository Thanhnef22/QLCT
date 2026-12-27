import { loadEnv } from './env';

const required = {
  DATABASE_URL: 'postgresql://user:s3cret@localhost:5432/qlct',
  AUTH_SECRET: 'x'.repeat(32),
  SMTP_URL: 'smtp://localhost:1025',
  MAIL_FROM: 'QLCT <no-reply@example.com>',
  CONTACT_EMAIL: 'lien-he@example.com',
};

describe('loadEnv', () => {
  it('fills in defaults', () => {
    expect(loadEnv(required)).toEqual({
      ...required,
      NODE_ENV: 'development',
      PORT: 3000,
      TRUST_PROXY_HOPS: 0,
    });
  });

  it('names every bad variable without printing its value', () => {
    const load = () =>
      loadEnv({
        ...required,
        DATABASE_URL: 'mysql://user:s3cret@host/db',
        PORT: 'abc',
        AUTH_SECRET: 's3cret',
      });
    expect(load).toThrow(/PORT/);
    expect(load).toThrow(/DATABASE_URL/);
    expect(load).toThrow(/AUTH_SECRET/);
    expect(load).not.toThrow(/s3cret/);
  });

  it.each(Object.keys(required))('refuses to start without %s', (name) => {
    expect(() => loadEnv({ ...required, [name]: undefined })).toThrow(name);
  });

  it('refuses the sample secret once deployed', () => {
    const sample = {
      ...required,
      AUTH_SECRET: `development-only-${'x'.repeat(32)}`,
    };
    expect(() => loadEnv(sample)).not.toThrow();
    for (const NODE_ENV of ['staging', 'production']) {
      expect(() => loadEnv({ ...sample, NODE_ENV })).toThrow(/AUTH_SECRET/);
    }
  });
});

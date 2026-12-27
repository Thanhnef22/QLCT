import { Controller, Get, HttpStatus, Post } from '@nestjs/common';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { setupApp } from '../src/app.setup';
import { ApiError } from '../src/common/api-error';
import { ENV } from '../src/config/config.module';
import { loadEnv, type Env } from '../src/config/env';

@Controller('probe')
class ProbeController {
  @Get('crash')
  crash(): never {
    throw new Error('duplicate key: an@example.com');
  }

  @Get('conflict')
  conflict(): never {
    throw new ApiError(HttpStatus.CONFLICT, {
      code: 'category_in_use',
      message: 'Category is in use',
      current: { id: 'c1' },
    });
  }

  @Post('echo')
  echo(): { ok: true } {
    return { ok: true };
  }
}

async function createApp(
  override: Partial<Env> = {},
): Promise<NestExpressApplication> {
  const module = await Test.createTestingModule({
    imports: [AppModule],
    controllers: [ProbeController],
  })
    .overrideProvider(ENV)
    .useValue({ ...loadEnv(), ...override })
    .compile();
  const app = module.createNestApplication<NestExpressApplication>({
    logger: false,
  });
  setupApp(app);
  await app.init();
  return app;
}

describe('API', () => {
  let app: NestExpressApplication;

  beforeAll(async () => {
    app = await createApp();
  });
  afterAll(async () => {
    await app.close();
  });

  it('reports healthy when the database answers', async () => {
    const response = await request(app.getHttpServer()).get('/v1/health');
    expect(response.status).toBe(200);
    expect(response.body).toEqual({ status: 'ok' });
    expect(response.headers['x-powered-by']).toBeUndefined();
  });

  it('uses the shared error format for unknown paths', async () => {
    const response = await request(app.getHttpServer()).get('/v1/missing');
    expect(response.status).toBe(404);
    expect(response.body).toMatchObject({ code: 'not_found' });
  });

  it('never leaks the detail of an unexpected error', async () => {
    const response = await request(app.getHttpServer()).get('/v1/probe/crash');
    expect(response.status).toBe(500);
    expect(response.body).toEqual({
      code: 'internal_error',
      message: 'Internal server error',
    });
  });

  it('passes the current record through on a conflict', async () => {
    const response = await request(app.getHttpServer()).get(
      '/v1/probe/conflict',
    );
    expect(response.status).toBe(409);
    expect(response.body).toEqual({
      code: 'category_in_use',
      message: 'Category is in use',
      current: { id: 'c1' },
    });
  });

  it('rejects malformed and oversized JSON as client errors', async () => {
    const server = app.getHttpServer();
    const malformed = await request(server)
      .post('/v1/probe/echo')
      .set('content-type', 'application/json')
      .send('{"a":');
    expect(malformed.status).toBe(400);
    expect(malformed.body).toMatchObject({ code: 'bad_request' });

    const oversized = await request(server)
      .post('/v1/probe/echo')
      .send({ note: 'x'.repeat(200_000) });
    expect(oversized.status).toBe(413);
    expect(oversized.body).toMatchObject({ code: 'payload_too_large' });
  });

  it('serves API docs outside production only', async () => {
    expect((await request(app.getHttpServer()).get('/docs')).status).toBe(200);
    const production = await createApp({ NODE_ENV: 'production' });
    try {
      const response = await request(production.getHttpServer()).get('/docs');
      expect(response.status).toBe(404);
    } finally {
      await production.close();
    }
  });

  it('reports unavailable when the database is down', async () => {
    const offline = await createApp({
      DATABASE_URL: 'postgresql://qlct:qlct@127.0.0.1:1/qlct_test',
    });
    try {
      const response = await request(offline.getHttpServer()).get('/v1/health');
      expect(response.status).toBe(503);
      expect(response.body).toMatchObject({ code: 'database_unavailable' });
    } finally {
      await offline.close();
    }
  });
});

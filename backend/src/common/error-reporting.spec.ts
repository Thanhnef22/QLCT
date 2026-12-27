import { once } from 'node:events';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import * as Sentry from '@sentry/node';
import { gunzipSync } from 'node:zlib';
import { reportError, startErrorReporting } from './error-reporting';

describe('error reporting', () => {
  let server: Server;
  const received: string[] = [];

  beforeAll(async () => {
    server = createServer((request, response) => {
      const chunks: Buffer[] = [];
      request.on('data', (chunk: Buffer) => chunks.push(chunk));
      request.on('end', () => {
        const body = Buffer.concat(chunks);
        const zipped = request.headers['content-encoding'] === 'gzip';
        received.push((zipped ? gunzipSync(body) : body).toString());
        response.end('{}');
      });
    }).listen(0, '127.0.0.1');
    await once(server, 'listening');
  });
  afterAll(async () => {
    await Sentry.close();
    server.close();
  });

  it('sends where it broke, never what the user typed', async () => {
    const { port } = server.address() as AddressInfo;
    startErrorReporting({
      SENTRY_DSN: `http://key@127.0.0.1:${port}/1`,
      NODE_ENV: 'staging',
    });
    Sentry.addBreadcrumb({ message: 'bi-mat-1' });
    Sentry.setUser({ email: 'bi-mat-2@example.com' });
    const error = Object.assign(new TypeError('bi-mat-3'), {
      code: 'P2002',
      meta: { note: 'bi-mat-4' },
      cause: new Error('bi-mat-5'),
    });
    reportError(error, 'PUT /v1/transactions');
    await Sentry.flush(5000);

    const sent = received.join('\n');
    expect(sent).toContain('TypeError');
    expect(sent).toContain('P2002');
    expect(sent).toContain('PUT /v1/transactions');
    expect(sent).toContain('error-reporting.spec');
    expect(sent).toContain('staging');
    expect(sent).not.toContain('bi-mat');
  });
});

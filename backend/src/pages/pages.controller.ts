import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Controller, Get, Header, Inject } from '@nestjs/common';
import { ApiExcludeController } from '@nestjs/swagger';
import { ENV } from '../config/config.module';
import type { Env } from '../config/env';

/** Trang web mà Google Play và App Store yêu cầu. */
@ApiExcludeController()
@Controller()
export class PagesController {
  constructor(@Inject(ENV) private readonly env: Env) {}

  @Get('privacy')
  @Header('content-type', 'text/html; charset=utf-8')
  privacy(): string {
    return this.page('privacy.html');
  }

  @Get('delete-account')
  @Header('content-type', 'text/html; charset=utf-8')
  deleteAccount(): string {
    return this.page('delete-account.html');
  }

  private page(name: string): string {
    return readFileSync(join(process.cwd(), 'pages', name), 'utf8').replaceAll(
      '{{CONTACT_EMAIL}}',
      this.env.CONTACT_EMAIL,
    );
  }
}

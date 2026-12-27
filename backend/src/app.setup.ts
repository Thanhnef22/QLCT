import { join } from 'node:path';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import helmet from 'helmet';
import type { NextFunction, Request, Response } from 'express';
import { ApiErrorFilter } from './common/api-error.filter';
import { validationPipe } from './common/validation.pipe';
import { ENV } from './config/config.module';
import type { Env } from './config/env';

/** Cấu hình dùng chung cho máy chủ thật và bài kiểm thử. */
export function setupApp(app: NestExpressApplication): void {
  const env = app.get<Env>(ENV);
  app.setGlobalPrefix('v1', { exclude: ['privacy', 'delete-account'] });
  app.set('trust proxy', env.TRUST_PROXY_HOPS);
  app.use(helmet());
  // Phản hồi chứa token hoặc dữ liệu cá nhân: không nơi nào được lưu lại.
  app.use((_: Request, response: Response, next: NextFunction) => {
    response.setHeader('cache-control', 'no-store');
    next();
  });
  app.useStaticAssets(join(process.cwd(), 'public'));
  app.useBodyParser('json', { limit: '100kb' });
  app.useGlobalPipes(validationPipe);
  app.useGlobalFilters(new ApiErrorFilter());
  app.enableShutdownHooks();

  if (env.NODE_ENV !== 'production') {
    const options = new DocumentBuilder()
      .setTitle('QLCT API')
      .setVersion('1')
      .addBearerAuth()
      .build();
    SwaggerModule.setup('docs', app, () =>
      SwaggerModule.createDocument(app, options),
    );
  }
}

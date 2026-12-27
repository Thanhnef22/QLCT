import { Module } from '@nestjs/common';
import { createTransport } from 'nodemailer';
import { ENV } from '../config/config.module';
import { type Env, isDeployed } from '../config/env';
import { MailService } from './mail.service';

@Module({
  providers: [
    {
      provide: MailService,
      inject: [ENV],
      useFactory: (env: Env) =>
        new MailService(
          createTransport({
            url: env.SMTP_URL,
            // Khi triển khai, không gửi mã qua kết nối chưa mã hóa.
            requireTLS: isDeployed(env),
            connectionTimeout: 10_000,
            greetingTimeout: 10_000,
            socketTimeout: 20_000,
          }),
          env.MAIL_FROM,
        ),
    },
  ],
  exports: [MailService],
})
export class MailModule {}

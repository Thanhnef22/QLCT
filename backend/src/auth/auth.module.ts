import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { ENV } from '../config/config.module';
import type { Env } from '../config/env';
import { MailModule } from '../mail/mail.module';
import { AccessGuard } from './access.guard';
import { AuthController } from './auth.controller';
import { deriveKey } from './auth.keys';
import { AuthService } from './auth.service';
import { EmailCodeService } from './email-code.service';
import { RateLimitModule } from './rate-limit';
import { ACCESS_TOKEN_SECONDS, SessionService } from './session.service';

@Module({
  imports: [
    MailModule,
    RateLimitModule,
    JwtModule.registerAsync({
      inject: [ENV],
      useFactory: (env: Env) => ({
        secret: deriveKey(env.AUTH_SECRET, 'access-token'),
        signOptions: { algorithm: 'HS256', expiresIn: ACCESS_TOKEN_SECONDS },
        verifyOptions: { algorithms: ['HS256'] },
      }),
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, EmailCodeService, SessionService, AccessGuard],
  exports: [AuthService, SessionService, AccessGuard, RateLimitModule],
})
export class AuthModule {}

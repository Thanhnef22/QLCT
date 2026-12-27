import { Body, Controller, HttpCode, Post, UseGuards } from '@nestjs/common';
import { ApiTags } from '@nestjs/swagger';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import {
  type EmailInput,
  emailSchema,
  type LoginInput,
  loginSchema,
  type RefreshInput,
  refreshSchema,
  type RegisterInput,
  registerSchema,
  type ResetPasswordInput,
  resetPasswordSchema,
  type VerifyEmailInput,
  verifyEmailSchema,
} from './auth.schemas';
import { AuthService } from './auth.service';
import { REFRESH_LIMIT } from './rate-limit';
import { SessionService, type SessionTokens } from './session.service';

@ApiTags('auth')
@Controller('auth')
@UseGuards(ThrottlerGuard)
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly sessions: SessionService,
  ) {}

  @Post('register')
  @HttpCode(204)
  register(
    @Body({ schema: registerSchema }) input: RegisterInput,
  ): Promise<void> {
    return this.auth.register(input);
  }

  @Post('resend-code')
  @HttpCode(204)
  resendCode(@Body({ schema: emailSchema }) { email }: EmailInput): void {
    this.auth.resendVerification(email);
  }

  @Post('verify-email')
  @HttpCode(200)
  verifyEmail(
    @Body({ schema: verifyEmailSchema }) input: VerifyEmailInput,
  ): Promise<SessionTokens> {
    return this.auth.verifyEmail(input);
  }

  @Post('login')
  @HttpCode(200)
  login(
    @Body({ schema: loginSchema }) input: LoginInput,
  ): Promise<SessionTokens> {
    return this.auth.login(input);
  }

  @Post('refresh')
  @HttpCode(200)
  @Throttle(REFRESH_LIMIT)
  refresh(
    @Body({ schema: refreshSchema }) { refreshToken }: RefreshInput,
  ): Promise<SessionTokens> {
    return this.sessions.refresh(refreshToken);
  }

  @Post('logout')
  @HttpCode(204)
  @Throttle(REFRESH_LIMIT)
  logout(
    @Body({ schema: refreshSchema }) { refreshToken }: RefreshInput,
  ): Promise<void> {
    return this.sessions.close(refreshToken);
  }

  @Post('forgot-password')
  @HttpCode(204)
  forgotPassword(@Body({ schema: emailSchema }) { email }: EmailInput): void {
    this.auth.requestCode(email, 'reset');
  }

  @Post('reset-password')
  @HttpCode(204)
  resetPassword(
    @Body({ schema: resetPasswordSchema }) input: ResetPasswordInput,
  ): Promise<void> {
    return this.auth.resetPassword(input);
  }
}

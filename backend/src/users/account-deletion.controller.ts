import { Body, Controller, HttpCode, Post, UseGuards } from '@nestjs/common';
import { ApiTags } from '@nestjs/swagger';
import { ThrottlerGuard } from '@nestjs/throttler';
import {
  type ConfirmDeletionInput,
  confirmDeletionSchema,
  type EmailInput,
  emailSchema,
} from '../auth/auth.schemas';
import { AuthService } from '../auth/auth.service';
import { UsersService } from './users.service';

/** Xóa tài khoản từ trang web, không cần cài app (yêu cầu của Google Play). */
@ApiTags('account-deletion')
@Controller('account-deletion')
@UseGuards(ThrottlerGuard)
export class AccountDeletionController {
  constructor(
    private readonly auth: AuthService,
    private readonly users: UsersService,
  ) {}

  @Post('request')
  @HttpCode(204)
  request(@Body({ schema: emailSchema }) { email }: EmailInput): void {
    this.auth.requestCode(email, 'delete');
  }

  @Post('confirm')
  @HttpCode(204)
  async confirm(
    @Body({ schema: confirmDeletionSchema })
    { email, code }: ConfirmDeletionInput,
  ): Promise<void> {
    const user = await this.auth.redeemCode(email, 'delete', code);
    await this.users.remove(user.id);
  }
}

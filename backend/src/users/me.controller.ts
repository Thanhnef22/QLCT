import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Patch,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { ThrottlerGuard } from '@nestjs/throttler';
import { AccessGuard, CurrentUser } from '../auth/access.guard';
import { wrongPassword } from '../auth/auth.errors';
import {
  type DeleteAccountInput,
  deleteAccountSchema,
  type RenameInput,
  renameSchema,
} from '../auth/auth.schemas';
import { verifyPassword } from '../auth/password';
import type { User } from '../generated/prisma/client';
import { type Profile, toProfile } from './profile';
import { UsersService } from './users.service';

@ApiTags('me')
@ApiBearerAuth()
@Controller('me')
@UseGuards(AccessGuard)
export class MeController {
  constructor(private readonly users: UsersService) {}

  @Get()
  read(@CurrentUser() user: User): Profile {
    return toProfile(user);
  }

  @Patch()
  async rename(
    @CurrentUser() user: User,
    @Body({ schema: renameSchema }) { fullName }: RenameInput,
  ): Promise<Profile> {
    return toProfile(await this.users.rename(user.id, fullName));
  }

  @Delete()
  @HttpCode(204)
  @UseGuards(ThrottlerGuard)
  async remove(
    @CurrentUser() user: User,
    @Body({ schema: deleteAccountSchema }) { password }: DeleteAccountInput,
  ): Promise<void> {
    if (!(await verifyPassword(user.passwordHash, password))) {
      throw wrongPassword();
    }
    await this.users.remove(user.id);
  }
}

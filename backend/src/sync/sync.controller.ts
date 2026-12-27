import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AccessGuard, CurrentUser } from '../auth/access.guard';
import type { User } from '../generated/prisma/client';
import {
  type SyncPage,
  type SyncQuery,
  syncQuerySchema,
  SyncService,
} from './sync.service';

@ApiTags('sync')
@ApiBearerAuth()
@Controller('sync')
@UseGuards(AccessGuard)
export class SyncController {
  constructor(private readonly sync: SyncService) {}

  @Get()
  read(
    @CurrentUser() user: User,
    @Query({ schema: syncQuerySchema }) query: SyncQuery,
  ): Promise<SyncPage> {
    return this.sync.read(user.id, query);
  }
}

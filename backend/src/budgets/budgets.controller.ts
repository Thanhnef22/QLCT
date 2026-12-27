import {
  Body,
  Controller,
  Delete,
  HttpCode,
  Param,
  Put,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AccessGuard, CurrentUser } from '../auth/access.guard';
import type { User } from '../generated/prisma/client';
import { idSchema } from '../sync/record';
import { BudgetsService } from './budgets.service';
import { type BudgetInput, type BudgetRecord, budgetSchema } from './budget';

@ApiTags('budgets')
@ApiBearerAuth()
@Controller('budgets')
@UseGuards(AccessGuard)
export class BudgetsController {
  constructor(private readonly budgets: BudgetsService) {}

  @Put(':id')
  save(
    @CurrentUser() user: User,
    @Param('id', { schema: idSchema }) id: string,
    @Body({ schema: budgetSchema }) input: BudgetInput,
  ): Promise<BudgetRecord> {
    return this.budgets.save(user.id, id, input);
  }

  @Delete(':id')
  @HttpCode(204)
  remove(
    @CurrentUser() user: User,
    @Param('id', { schema: idSchema }) id: string,
  ): Promise<void> {
    return this.budgets.remove(user.id, id);
  }
}

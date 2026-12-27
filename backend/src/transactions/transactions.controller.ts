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
import { TransactionsService } from './transactions.service';
import {
  type TransactionInput,
  type TransactionRecord,
  transactionSchema,
} from './transaction';

@ApiTags('transactions')
@ApiBearerAuth()
@Controller('transactions')
@UseGuards(AccessGuard)
export class TransactionsController {
  constructor(private readonly transactions: TransactionsService) {}

  @Put(':id')
  save(
    @CurrentUser() user: User,
    @Param('id', { schema: idSchema }) id: string,
    @Body({ schema: transactionSchema }) input: TransactionInput,
  ): Promise<TransactionRecord> {
    return this.transactions.save(user.id, id, input);
  }

  @Delete(':id')
  @HttpCode(204)
  remove(
    @CurrentUser() user: User,
    @Param('id', { schema: idSchema }) id: string,
  ): Promise<void> {
    return this.transactions.remove(user.id, id);
  }
}

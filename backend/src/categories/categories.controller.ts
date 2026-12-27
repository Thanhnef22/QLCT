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
import { CategoriesService } from './categories.service';
import {
  type CategoryInput,
  type CategoryRecord,
  categorySchema,
} from './category';

@ApiTags('categories')
@ApiBearerAuth()
@Controller('categories')
@UseGuards(AccessGuard)
export class CategoriesController {
  constructor(private readonly categories: CategoriesService) {}

  @Put(':id')
  save(
    @CurrentUser() user: User,
    @Param('id', { schema: idSchema }) id: string,
    @Body({ schema: categorySchema }) input: CategoryInput,
  ): Promise<CategoryRecord> {
    return this.categories.save(user.id, id, input);
  }

  @Delete(':id')
  @HttpCode(204)
  remove(
    @CurrentUser() user: User,
    @Param('id', { schema: idSchema }) id: string,
  ): Promise<void> {
    return this.categories.remove(user.id, id);
  }
}

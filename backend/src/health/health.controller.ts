import { Controller, Get, HttpStatus, Ip } from '@nestjs/common';
import { ApiError } from '../common/api-error';
import { PrismaService } from '../database/prisma.service';

@Controller('health')
export class HealthController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async check(): Promise<{ status: 'ok' }> {
    try {
      await this.prisma.$queryRaw`SELECT 1`;
    } catch {
      throw new ApiError(HttpStatus.SERVICE_UNAVAILABLE, {
        code: 'database_unavailable',
        message: 'Database is unavailable',
      });
    }
    return { status: 'ok' };
  }

  /** Địa chỉ dùng để giới hạn tần suất; `scripts/check-deploy.mjs` đối chiếu. */
  @Get('ip')
  ip(@Ip() ip: string): { ip: string } {
    return { ip };
  }
}

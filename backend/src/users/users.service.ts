import { Injectable } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service';
import type { User } from '../generated/prisma/client';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  rename(id: string, fullName: string): Promise<User> {
    return this.prisma.user.update({ where: { id }, data: { fullName } });
  }

  /** Xóa thật. Database tự xóa theo phiên, mã và mọi dữ liệu tài chính. */
  async remove(id: string): Promise<void> {
    await this.prisma.user.deleteMany({ where: { id } });
  }
}

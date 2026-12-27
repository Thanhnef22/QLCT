import { Injectable } from '@nestjs/common';
import { unauthorized } from '../auth/auth.errors';
import { PrismaService } from '../database/prisma.service';
import type { Prisma } from '../generated/prisma/client';

@Injectable()
export class ChangesService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Nơi duy nhất ghi dữ liệu tài chính. Tăng số thứ tự cũng là khóa dòng người
   * dùng: thay đổi của một người xếp hàng, nên điều kiện vừa kiểm tra còn đúng
   * khi ghi, và số lớn hơn không bao giờ hiện ra trước số nhỏ hơn.
   */
  run<T>(
    userId: string,
    change: (tx: Prisma.TransactionClient, revision: bigint) => Promise<T>,
  ): Promise<T> {
    return this.prisma.$transaction(async (tx) => {
      const [user] = await tx.user.updateManyAndReturn({
        where: { id: userId },
        data: { lastRevision: { increment: 1 } },
        select: { lastRevision: true },
      });
      // Tài khoản vừa bị xóa từ máy khác.
      if (!user) throw unauthorized();
      return change(tx, user.lastRevision);
    });
  }
}

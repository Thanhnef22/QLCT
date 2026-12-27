import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';
import { Inject, Injectable } from '@nestjs/common';
import { ENV } from '../config/config.module';
import type { Env } from '../config/env';
import { PrismaService } from '../database/prisma.service';
import type { EmailCodePurpose } from '../generated/prisma/client';
import { deriveKey } from './auth.keys';

const LIFETIME = 10 * 60_000;
const COOLDOWN = 60_000;
const DAY = 24 * 60 * 60_000;
const MAX_PER_DAY = 10;
const MAX_ATTEMPTS = 5;

/** Mã 6 số gửi qua email. Mỗi lúc chỉ một mã còn hiệu lực cho mỗi mục đích. */
@Injectable()
export class EmailCodeService {
  private readonly key: Buffer;

  constructor(
    @Inject(ENV) env: Env,
    private readonly prisma: PrismaService,
  ) {
    this.key = deriveKey(env.AUTH_SECRET, 'email-code');
  }

  /** Tạo mã mới và hủy mã cũ. Trả `null` khi vừa gửi hoặc đã gửi quá nhiều. */
  issue(userId: string, purpose: EmailCodePurpose): Promise<string | null> {
    return this.prisma.$transaction(async (tx) => {
      // Khóa dòng người dùng để các yêu cầu cùng lúc xếp hàng.
      await tx.$queryRaw`SELECT 1 FROM users WHERE id = ${userId}::uuid FOR UPDATE`;
      const now = Date.now();
      const recent = await tx.emailCode.findMany({
        where: { userId, purpose, createdAt: { gt: new Date(now - DAY) } },
        orderBy: { createdAt: 'desc' },
        select: { createdAt: true },
      });
      if (recent.length >= MAX_PER_DAY) return null;
      if (recent[0]?.createdAt.getTime() > now - COOLDOWN) return null;

      const code = randomInt(1_000_000).toString().padStart(6, '0');
      await tx.emailCode.updateMany({
        where: { userId, purpose, usedAt: null },
        data: { usedAt: new Date(now) },
      });
      await tx.emailCode.create({
        data: {
          userId,
          purpose,
          codeHash: this.hash(userId, purpose, code),
          expiresAt: new Date(now + LIFETIME),
        },
      });
      return code;
    });
  }

  /** Dùng mã: `true` đúng một lần. Lượt thử được trừ trước khi so sánh. */
  async consume(
    userId: string,
    purpose: EmailCodePurpose,
    code: string,
  ): Promise<boolean> {
    const [stored] = await this.prisma.emailCode.updateManyAndReturn({
      where: {
        userId,
        purpose,
        usedAt: null,
        expiresAt: { gt: new Date() },
        attempts: { lt: MAX_ATTEMPTS },
      },
      data: { attempts: { increment: 1 } },
      select: { id: true, codeHash: true },
    });
    if (!stored) return false;
    const expected = Buffer.from(stored.codeHash);
    const actual = Buffer.from(this.hash(userId, purpose, code));
    if (
      expected.length !== actual.length ||
      !timingSafeEqual(expected, actual)
    ) {
      return false;
    }
    const { count } = await this.prisma.emailCode.updateMany({
      where: { id: stored.id, usedAt: null },
      data: { usedAt: new Date() },
    });
    return count === 1;
  }

  /** Băm kèm khóa bí mật: mã 6 số dò được ngay nếu chỉ băm thường. */
  private hash(userId: string, purpose: string, code: string): string {
    return createHmac('sha256', this.key)
      .update(`${userId}:${purpose}:${code}`)
      .digest('base64url');
  }
}

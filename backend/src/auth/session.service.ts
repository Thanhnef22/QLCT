import { createHash, createHmac, randomBytes } from 'node:crypto';
import { Inject, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { ENV } from '../config/config.module';
import type { Env } from '../config/env';
import { PrismaService } from '../database/prisma.service';
import type { Prisma, User } from '../generated/prisma/client';
import { type Profile, toProfile } from '../users/profile';
import { sessionExpired } from './auth.errors';
import { deriveKey } from './auth.keys';

export const ACCESS_TOKEN_SECONDS = 15 * 60;
const REFRESH_LIFETIME = 60 * 24 * 60 * 60_000;
/** Token vừa đổi vẫn được nhận trong khoảng này, phòng khi mất phản hồi. */
const REUSE_GRACE = 30_000;

export interface SessionTokens {
  accessToken: string;
  /** Số giây trước khi token truy cập hết hạn. */
  expiresIn: number;
  refreshToken: string;
  user: Profile;
}

export interface AccessClaims {
  sub: string;
  sid: string;
}

@Injectable()
export class SessionService {
  private readonly key: Buffer;

  constructor(
    @Inject(ENV) env: Env,
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
  ) {
    this.key = deriveKey(env.AUTH_SECRET, 'refresh-token');
  }

  async open(user: User, tx: Prisma.TransactionClient): Promise<SessionTokens> {
    const refreshToken = randomBytes(32).toString('base64url');
    const session = await tx.session.create({
      data: {
        userId: user.id,
        tokenHash: hashToken(refreshToken),
        expiresAt: expiry(),
      },
    });
    return this.tokens(user, session.id, refreshToken);
  }

  /**
   * Token kế tiếp được tính từ token hiện tại, nên gửi lại cùng một yêu cầu
   * luôn nhận cùng một token dù server chỉ lưu bản băm.
   */
  async refresh(refreshToken: string): Promise<SessionTokens> {
    const tokenHash = hashToken(refreshToken);
    const next = this.successor(refreshToken);
    const nextHash = hashToken(next);

    const now = new Date();
    await this.prisma.session.updateMany({
      where: { tokenHash, revokedAt: null, expiresAt: { gt: now } },
      data: {
        tokenHash: nextHash,
        previousTokenHash: tokenHash,
        rotatedAt: now,
        expiresAt: expiry(),
      },
    });

    // Vừa đổi xong, hoặc một yêu cầu giống hệt đã đổi trước đó.
    const session = await this.prisma.session.findUnique({
      where: { previousTokenHash: tokenHash },
      include: { user: true },
    });
    if (!session || session.revokedAt || session.expiresAt <= now) {
      throw sessionExpired();
    }
    const rotatedAt = session.rotatedAt?.getTime() ?? 0;
    if (
      session.tokenHash !== nextHash ||
      rotatedAt < now.getTime() - REUSE_GRACE
    ) {
      // Token cũ xuất hiện trở lại: có thể đã bị lộ.
      await this.prisma.session.updateMany({
        where: { id: session.id, revokedAt: null },
        data: { revokedAt: now },
      });
      throw sessionExpired();
    }
    return this.tokens(session.user, session.id, next);
  }

  async close(refreshToken: string): Promise<void> {
    const hash = hashToken(refreshToken);
    await this.prisma.session.updateMany({
      where: {
        revokedAt: null,
        OR: [{ tokenHash: hash }, { previousTokenHash: hash }],
      },
      data: { revokedAt: new Date() },
    });
  }

  async closeAll(userId: string, tx: Prisma.TransactionClient): Promise<void> {
    await tx.session.updateMany({
      where: { userId, revokedAt: null },
      data: { revokedAt: new Date() },
    });
  }

  /** Người dùng của một token truy cập, hoặc `null` nếu token hay phiên hết hiệu lực. */
  async authenticate(accessToken: string): Promise<User | null> {
    const claims = await this.jwt
      .verifyAsync<AccessClaims>(accessToken)
      .catch(() => null);
    if (!claims) return null;
    const session = await this.prisma.session.findFirst({
      where: {
        id: claims.sid,
        userId: claims.sub,
        revokedAt: null,
        expiresAt: { gt: new Date() },
      },
      include: { user: true },
    });
    return session?.user ?? null;
  }

  private async tokens(
    user: User,
    sessionId: string,
    refreshToken: string,
  ): Promise<SessionTokens> {
    const claims: AccessClaims = { sub: user.id, sid: sessionId };
    return {
      accessToken: await this.jwt.signAsync(claims),
      expiresIn: ACCESS_TOKEN_SECONDS,
      refreshToken,
      user: toProfile(user),
    };
  }

  private successor(refreshToken: string): string {
    return createHmac('sha256', this.key)
      .update(refreshToken)
      .digest('base64url');
  }
}

/** Token ngẫu nhiên 256 bit nên băm nhanh là đủ. */
function hashToken(token: string): string {
  return createHash('sha256').update(token).digest('base64url');
}

function expiry(): Date {
  return new Date(Date.now() + REFRESH_LIFETIME);
}

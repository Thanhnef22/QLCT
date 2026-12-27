import { randomUUID } from 'node:crypto';
import { Injectable } from '@nestjs/common';
import { BackgroundTasks } from '../common/background-tasks';
import { PrismaService } from '../database/prisma.service';
import {
  type EmailCodePurpose,
  Prisma,
  type User,
} from '../generated/prisma/client';
import { MailService } from '../mail/mail.service';
import { DEFAULT_CATEGORIES } from '../users/default-categories';
import {
  emailNotVerified,
  invalidCode,
  invalidCredentials,
} from './auth.errors';
import type {
  LoginInput,
  RegisterInput,
  ResetPasswordInput,
  VerifyEmailInput,
} from './auth.schemas';
import { EmailCodeService } from './email-code.service';
import { hashPassword, verifyPassword } from './password';
import { SessionService, type SessionTokens } from './session.service';

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly codes: EmailCodeService,
    private readonly sessions: SessionService,
    private readonly mail: MailService,
    private readonly background: BackgroundTasks,
  ) {}

  async register({ email, password, fullName }: RegisterInput): Promise<void> {
    const passwordHash = await hashPassword(password);
    // Chưa xác minh thì chưa thuộc về ai: lần đăng ký sau thay lần trước.
    const replaced = await this.prisma.user.updateMany({
      where: { email, emailVerifiedAt: null },
      data: { passwordHash, fullName },
    });
    if (replaced.count === 0) {
      await this.createUser({ email, passwordHash, fullName });
    }
    this.background.run('register', async () => {
      const user = await this.prisma.user.findUnique({ where: { email } });
      if (!user) return;
      if (user.emailVerifiedAt) await this.mail.sendAlreadyRegistered(email);
      else await this.sendCode(user, 'verify');
    });
  }

  /**
   * Cần cả mã lẫn mật khẩu: mã chứng minh chủ email, mật khẩu chứng minh chính
   * người đó đã đăng ký, không phải kẻ khác đăng ký hộ rồi chờ nhập mã.
   */
  async verifyEmail(input: VerifyEmailInput): Promise<SessionTokens> {
    const user = await this.checkPassword(input);
    if (!(await this.codes.consume(user.id, 'verify', input.code))) {
      throw invalidCode();
    }
    return this.openSession(user, { emailVerifiedAt: new Date() });
  }

  async login(input: LoginInput): Promise<SessionTokens> {
    const user = await this.checkPassword(input);
    if (!user.emailVerifiedAt) throw emailNotVerified();
    return this.openSession(user);
  }

  resendVerification(email: string): void {
    this.requestCode(email, 'verify', (user) => !user.emailVerifiedAt);
  }

  /** Trả lời ngay, gửi mã ở nền và không báo email có tồn tại hay không. */
  requestCode(
    email: string,
    purpose: EmailCodePurpose,
    accept: (user: User) => boolean = () => true,
  ): void {
    this.background.run(`send ${purpose} code`, async () => {
      const user = await this.prisma.user.findUnique({ where: { email } });
      if (user && accept(user)) await this.sendCode(user, purpose);
    });
  }

  async resetPassword(input: ResetPasswordInput): Promise<void> {
    const user = await this.redeemCode(input.email, 'reset', input.code);
    const passwordHash = await hashPassword(input.password);
    await this.prisma.$transaction(async (tx) => {
      // Sửa người dùng trước để khóa dòng: đăng nhập cùng lúc phải chờ.
      await tx.user.update({
        where: { id: user.id },
        data: {
          passwordHash,
          emailVerifiedAt: user.emailVerifiedAt ?? new Date(),
        },
      });
      await this.sessions.closeAll(user.id, tx);
    });
  }

  async redeemCode(
    email: string,
    purpose: EmailCodePurpose,
    code: string,
  ): Promise<User> {
    const user = await this.prisma.user.findUnique({ where: { email } });
    if (!user || !(await this.codes.consume(user.id, purpose, code))) {
      throw invalidCode();
    }
    return user;
  }

  private async checkPassword({ email, password }: LoginInput): Promise<User> {
    const user = await this.prisma.user.findUnique({ where: { email } });
    const matches = await verifyPassword(user?.passwordHash, password);
    if (!user || !matches) throw invalidCredentials();
    return user;
  }

  /** Mở phiên chỉ khi mật khẩu vừa kiểm tra vẫn là mật khẩu hiện tại. */
  private openSession(
    user: User,
    changes: Prisma.UserUpdateManyMutationInput = {},
  ): Promise<SessionTokens> {
    return this.prisma.$transaction(async (tx) => {
      const { count } = await tx.user.updateMany({
        where: { id: user.id, passwordHash: user.passwordHash },
        data: { ...changes, updatedAt: new Date() },
      });
      if (count === 0) throw invalidCredentials();
      return this.sessions.open(user, tx);
    });
  }

  private async sendCode(user: User, purpose: EmailCodePurpose): Promise<void> {
    const code = await this.codes.issue(user.id, purpose);
    if (code) await this.mail.sendCode(user.email, purpose, code);
  }

  /** Không làm gì nếu email đã có tài khoản. */
  private async createUser(
    data: Pick<User, 'email' | 'passwordHash' | 'fullName'>,
  ): Promise<void> {
    const categories = DEFAULT_CATEGORIES.map((category, index) => ({
      ...category,
      id: randomUUID(),
      revision: BigInt(index + 1),
    }));
    try {
      await this.prisma.user.create({
        data: {
          ...data,
          lastRevision: BigInt(categories.length),
          categories: { createMany: { data: categories } },
        },
      });
    } catch (error) {
      if (!isDuplicate(error)) throw error;
    }
  }
}

function isDuplicate(error: unknown): boolean {
  return (
    error instanceof Prisma.PrismaClientKnownRequestError &&
    error.code === 'P2002'
  );
}

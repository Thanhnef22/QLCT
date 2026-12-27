import {
  Injectable,
  OnApplicationBootstrap,
  OnModuleDestroy,
} from '@nestjs/common';
import { BackgroundTasks } from '../common/background-tasks';
import { PrismaService } from '../database/prisma.service';

const DAY = 24 * 60 * 60_000;

/** Dọn phiên và mã hết hạn khi khởi động, rồi mỗi ngày một lần. */
@Injectable()
export class CleanupService implements OnApplicationBootstrap, OnModuleDestroy {
  private timer?: NodeJS.Timeout;

  constructor(
    private readonly prisma: PrismaService,
    private readonly background: BackgroundTasks,
  ) {}

  onApplicationBootstrap(): void {
    const clean = () => this.background.run('cleanup', () => this.run());
    clean();
    this.timer = setInterval(clean, DAY);
  }

  onModuleDestroy(): void {
    clearInterval(this.timer);
  }

  async run(): Promise<void> {
    const now = new Date();
    const yesterday = new Date(now.getTime() - DAY);
    await this.prisma.session.deleteMany({
      where: {
        OR: [{ expiresAt: { lt: now } }, { revokedAt: { lt: yesterday } }],
      },
    });
    // Mã được giữ một ngày để đếm số lần gửi trong ngày.
    await this.prisma.emailCode.deleteMany({
      where: { createdAt: { lt: yesterday } },
    });
  }
}

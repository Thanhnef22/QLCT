import {
  BeforeApplicationShutdown,
  Global,
  Injectable,
  Logger,
  Module,
} from '@nestjs/common';

/**
 * Việc chạy sau khi đã trả lời, như gửi thư. Nhờ vậy thời gian phản hồi không
 * cho biết một email có tài khoản hay không.
 */
@Injectable()
export class BackgroundTasks implements BeforeApplicationShutdown {
  private readonly logger = new Logger(BackgroundTasks.name);
  private readonly running = new Set<Promise<void>>();

  run(name: string, task: () => Promise<unknown>): void {
    const promise: Promise<void> = task()
      .then(
        () => undefined,
        // Thông điệp lỗi có thể chứa địa chỉ email, nên chỉ ghi loại lỗi.
        (error: unknown) =>
          this.logger.error(
            `${name}: ${error instanceof Error ? error.name : 'UnknownError'} ${codeOf(error)}`,
          ),
      )
      .finally(() => this.running.delete(promise));
    this.running.add(promise);
  }

  async drain(): Promise<void> {
    while (this.running.size > 0) await Promise.all(this.running);
  }

  beforeApplicationShutdown(): Promise<void> {
    return this.drain();
  }
}

/** Mã lỗi hệ thống như ECONNREFUSED, EAUTH; không chứa dữ liệu người dùng. */
function codeOf(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' ? code : '';
}

@Global()
@Module({ providers: [BackgroundTasks], exports: [BackgroundTasks] })
export class BackgroundTasksModule {}

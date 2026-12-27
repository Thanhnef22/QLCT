import { HttpStatus, StandardSchemaValidationPipe } from '@nestjs/common';
import { ApiError } from './api-error';

/** Kiểm tra dữ liệu theo zod schema khai báo ở `@Body({ schema })`. */
export const validationPipe = new StandardSchemaValidationPipe({
  exceptionFactory: (issues) => {
    const fields: Record<string, string> = {};
    for (const issue of issues) {
      const name = (issue.path ?? [])
        .map((part) => String(typeof part === 'object' ? part.key : part))
        .join('.');
      // Trả mã lỗi của zod (vd. `too_small`) để app tự dịch; giữ lỗi đầu tiên của mỗi ô.
      const { code } = issue as { code?: string };
      if (name) fields[name] ??= code ?? 'invalid';
    }
    return new ApiError(HttpStatus.BAD_REQUEST, {
      code: 'validation_failed',
      message: 'Invalid request',
      fields,
    });
  },
});

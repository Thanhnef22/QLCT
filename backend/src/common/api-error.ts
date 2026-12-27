import { HttpException, HttpStatus } from '@nestjs/common';

/** Dạng lỗi duy nhất mà API trả về. App dịch `code`, không dịch `message`. */
export interface ApiErrorBody {
  code: string;
  message: string;
  fields?: Record<string, string>;
  /** Bản hiện tại trên server khi thay đổi bị từ chối, để app khôi phục. */
  current?: unknown;
}

export class ApiError extends HttpException {
  constructor(
    status: HttpStatus,
    readonly body: ApiErrorBody,
  ) {
    super(body, status);
  }
}

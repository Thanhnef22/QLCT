import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import type { Request, Response } from 'express';
import { ApiError, ApiErrorBody } from './api-error';
import { reportError } from './error-reporting';

const CODES: Record<number, string> = {
  400: 'bad_request',
  401: 'unauthorized',
  403: 'forbidden',
  404: 'not_found',
  409: 'conflict',
  413: 'payload_too_large',
  429: 'too_many_requests',
  503: 'service_unavailable',
};

@Catch()
export class ApiErrorFilter implements ExceptionFilter {
  private readonly logger = new Logger(ApiErrorFilter.name);

  catch(exception: unknown, host: ArgumentsHost): void {
    const http = host.switchToHttp();
    const { status, body } = this.describe(exception);
    if (status >= 500 && !(exception instanceof ApiError)) {
      const request = http.getRequest<Request>();
      const { method, path } = request;
      // Chỉ ghi loại lỗi và vị trí: thông điệp lỗi database có thể chứa dữ liệu người dùng.
      const name = exception instanceof Error ? exception.name : 'UnknownError';
      const stack = exception instanceof Error ? exception.stack : undefined;
      this.logger.error(`${name} ${method} ${path}`, frames(stack));
      const route = (request.route as { path?: string } | undefined)?.path;
      reportError(exception, `${method} ${route ?? ''}`);
    }
    http.getResponse<Response>().status(status).json(body);
  }

  private describe(exception: unknown): { status: number; body: ApiErrorBody } {
    if (exception instanceof ApiError) {
      return { status: exception.getStatus(), body: exception.body };
    }
    const status = statusOf(exception);
    if (status >= 500) {
      return {
        status,
        body: {
          code: CODES[status] ?? 'internal_error',
          message: 'Internal server error',
        },
      };
    }
    return {
      status,
      body: {
        code: CODES[status] ?? 'request_failed',
        message:
          exception instanceof Error ? exception.message : 'Request failed',
      },
    };
  }
}

/** Nhận cả lỗi của Nest lẫn lỗi của bộ đọc JSON (có thuộc tính `status`). */
function statusOf(exception: unknown): number {
  if (exception instanceof HttpException) return exception.getStatus();
  const status = (exception as { status?: unknown } | null)?.status;
  return typeof status === 'number' && status >= 400 && status < 500
    ? status
    : HttpStatus.INTERNAL_SERVER_ERROR;
}

function frames(stack?: string): string | undefined {
  return stack
    ?.split('\n')
    .filter((line) => line.trimStart().startsWith('at '))
    .join('\n');
}

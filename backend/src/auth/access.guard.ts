import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  Injectable,
} from '@nestjs/common';
import type { Request } from 'express';
import type { User } from '../generated/prisma/client';
import { unauthorized } from './auth.errors';
import { SessionService } from './session.service';

export type AuthenticatedRequest = Request & { user: User };

@Injectable()
export class AccessGuard implements CanActivate {
  constructor(private readonly sessions: SessionService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const token = /^Bearer (\S+)$/i.exec(
      request.headers.authorization ?? '',
    )?.[1];
    const user = token ? await this.sessions.authenticate(token) : null;
    if (!user) throw unauthorized();
    request.user = user;
    return true;
  }
}

/** Người đang đăng nhập. Danh tính luôn lấy từ token, không nhận từ app. */
export const CurrentUser = createParamDecorator(
  (_: unknown, context: ExecutionContext): User =>
    context.switchToHttp().getRequest<AuthenticatedRequest>().user,
);

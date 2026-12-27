import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { ChangesService } from './changes.service';
import { SyncController } from './sync.controller';
import { SyncService } from './sync.service';

@Module({
  imports: [AuthModule],
  controllers: [SyncController],
  providers: [ChangesService, SyncService],
  exports: [ChangesService],
})
export class SyncModule {}

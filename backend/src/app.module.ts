import { Module } from '@nestjs/common';
import { AuthModule } from './auth/auth.module';
import { BackgroundTasksModule } from './common/background-tasks';
import { ConfigModule } from './config/config.module';
import { DatabaseModule } from './database/database.module';
import { HealthModule } from './health/health.module';
import { MaintenanceModule } from './maintenance/maintenance.module';
import { UsersModule } from './users/users.module';

@Module({
  imports: [
    ConfigModule,
    DatabaseModule,
    BackgroundTasksModule,
    HealthModule,
    AuthModule,
    UsersModule,
    MaintenanceModule,
  ],
})
export class AppModule {}

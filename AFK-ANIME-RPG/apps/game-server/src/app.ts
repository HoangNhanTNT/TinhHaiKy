import 'reflect-metadata'
import {
  Injectable,
  Logger,
  Module,
  VersioningType,
  type ExecutionContext,
  type INestApplication,
} from '@nestjs/common'
import { APP_GUARD } from '@nestjs/core'
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler'
import { json, type Request, type Response, type NextFunction } from 'express'
import helmet from 'helmet'
import { AfkModule } from './afk'
import { BayModule } from './bay'
import { NativeGuildModule } from './native-guild'
import { OnlineModule } from './online'
import { ActivitiesModule } from './activities'
import { AuthModule } from './auth'
import { ConfigModule, SETTINGS, type Settings } from './config'
import { DatabaseModule } from './database'
import {
  AdminModule,
  GameConfigModule,
  HealthModule,
  PlayersModule,
  UsersModule,
} from './features'
import { HttpErrors } from './http'
import { RedisModule } from './redis'
import { OriginAdapter, WebSocketModule } from './realtime'

@Injectable()
class HttpThrottle extends ThrottlerGuard {
  override canActivate(context: ExecutionContext): Promise<boolean> {
    return context.getType() === 'http'
      ? super.canActivate(context)
      : Promise.resolve(true)
  }
}

@Module({
  imports: [
    ConfigModule,
    DatabaseModule,
    RedisModule,
    AuthModule,
    UsersModule,
    PlayersModule,
    BayModule,
    ActivitiesModule,
    NativeGuildModule,
    OnlineModule,
    AfkModule,
    HealthModule,
    WebSocketModule,
    AdminModule,
    GameConfigModule,
    ThrottlerModule.forRoot([{ ttl: 60000, limit: 120 }]),
  ],
  providers: [{ provide: APP_GUARD, useClass: HttpThrottle }],
})
export class AppModule {}

export function configure(app: INestApplication) {
  const settings = app.get<Settings>(SETTINGS)
  app.setGlobalPrefix('api')
  app.enableVersioning({ type: VersioningType.URI, defaultVersion: '1' })
  app.use(helmet())
  app.enableCors({
    origin: settings.originList,
    credentials: true,
    methods: ['GET', 'POST', 'OPTIONS'],
    allowedHeaders: ['Authorization', 'Content-Type'],
  })
  app.use((req: Request, res: Response, next: NextFunction) => {
    const start = Date.now()
    res.on('finish', () =>
      Logger.log(
        [
          req.method,
          req.route?.path ?? '-',
          res.statusCode,
          Date.now() - start + 'ms',
        ].join(' '),
        'HTTP',
      ),
    )
    next()
  })
  app.use(json({ limit: '16kb' }))
  app.useGlobalFilters(new HttpErrors())
  app.useWebSocketAdapter(new OriginAdapter(app, settings))
  return settings
}

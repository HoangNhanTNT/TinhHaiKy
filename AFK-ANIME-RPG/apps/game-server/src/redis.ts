import {
  Global,
  Inject,
  Injectable,
  Logger,
  Module,
  type OnModuleDestroy,
} from '@nestjs/common'
import Redis from 'ioredis'
import { REDIS_NAMESPACES } from '@afk/game-constants'
import { SETTINGS, type Settings } from './config'

@Injectable()
export class RedisService implements OnModuleDestroy {
  private readonly client: Redis
  constructor(@Inject(SETTINGS) settings: Settings) {
    this.client = new Redis(settings.redisUrl, {
      lazyConnect: true,
      connectTimeout: 1800,
      commandTimeout: 1800,
      enableOfflineQueue: true,
      maxRetriesPerRequest: 1,
      retryStrategy: (count) => Math.min(count * 200, 2000),
    })
    this.client.on('error', () =>
      Logger.warn('Redis connection unavailable', RedisService.name),
    )
  }
  async ping() {
    return (await this.client.ping()) === 'PONG'
  }
  key(namespace: (typeof REDIS_NAMESPACES)[number], id: string) {
    return namespace + ':' + id
  }
  get(key: string) {
    return this.client.get(key)
  }
  set(key: string, value: string, ttl: number) {
    return this.client.set(key, value, 'EX', ttl)
  }
  onModuleDestroy() {
    this.client.disconnect()
  }
}
@Global()
@Module({ providers: [RedisService], exports: [RedisService] })
export class RedisModule {}

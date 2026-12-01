import { Global, Module } from '@nestjs/common'

export const SETTINGS = Symbol('SETTINGS')
export interface Settings {
  host: string
  port: number
  production: boolean
  originList: string[]
  jwtSecret: string
  redisUrl: string
}
export function readSettings(env = process.env): Settings {
  const redis = new URL(env.REDIS_URL ?? '')
  const postgres = new URL(env.DATABASE_URL ?? '')
  if (!['redis:', 'rediss:'].includes(redis.protocol))
    throw new Error('REDIS_URL must use redis or rediss')
  if (!['postgres:', 'postgresql:'].includes(postgres.protocol))
    throw new Error('DATABASE_URL must use postgresql')
  const jwtSecret = env.JWT_SECRET ?? ''
  if (Buffer.byteLength(jwtSecret) < 32)
    throw new Error('JWT_SECRET needs at least 32 bytes')
  const port = Number(env.PORT ?? 3000)
  if (!Number.isInteger(port) || port < 1 || port > 65535)
    throw new Error('Invalid PORT')
  const originList = (env.GAME_ORIGINS ?? '')
    .split(',')
    .map((value) => value.trim())
    .filter(Boolean)
  if (
    !originList.length ||
    originList.some((value) => {
      const url = new URL(value)
      return !['http:', 'https:'].includes(url.protocol) || url.origin !== value
    })
  )
    throw new Error('GAME_ORIGINS must list explicit HTTP origins')
  return {
    host: env.HOST ?? '127.0.0.1',
    port,
    production: env.NODE_ENV === 'production',
    originList,
    jwtSecret,
    redisUrl: redis.href,
  }
}
@Global()
@Module({
  providers: [{ provide: SETTINGS, useFactory: () => readSettings() }],
  exports: [SETTINGS],
})
export class ConfigModule {}

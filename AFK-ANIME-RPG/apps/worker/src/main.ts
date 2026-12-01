import Redis from 'ioredis'
const url = process.env.REDIS_URL
if (!url || !['redis:', 'rediss:'].includes(new URL(url).protocol))
  throw new Error('Set REDIS_URL to start the worker')
const redis = new Redis(url, {
  connectTimeout: 1800,
  commandTimeout: 1800,
  maxRetriesPerRequest: 1,
})
let state: string | undefined
function status(next: string) {
  if (next !== state) console.log('Worker Redis connection: ' + next)
  state = next
}
redis.on('ready', () => status('ready'))
redis.on('error', () => status('unavailable'))
const shutdown = () => redis.disconnect()
process.once('SIGINT', shutdown)
process.once('SIGTERM', shutdown)

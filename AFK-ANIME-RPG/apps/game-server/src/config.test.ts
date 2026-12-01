import { readSettings } from './config'
import { parse } from './auth'
import { registration } from '@afk/shared-validation'

const env = {
  DATABASE_URL: 'postgresql://127.0.0.1/test',
  REDIS_URL: 'redis://127.0.0.1',
  JWT_SECRET: 'x'.repeat(32),
  GAME_ORIGINS: 'http://127.0.0.1:5173',
}
test('configuration rejects missing secrets and unspecified origins', () => {
  expect(readSettings(env).port).toBe(3000)
  expect(() => readSettings({ ...env, JWT_SECRET: '' })).toThrow('JWT_SECRET')
  expect(() => readSettings({ ...env, GAME_ORIGINS: '' })).toThrow(
    'GAME_ORIGINS',
  )
})
test('form validation normalizes email and rejects additional fields', () => {
  const details = { email: 'DEV@example.test', password: 'x'.repeat(20) }
  expect(parse(registration, details).email).toBe('dev@example.test')
  expect(() => parse(registration, { ...details, role: 'admin' })).toThrow(
    'Invalid request fields',
  )
})

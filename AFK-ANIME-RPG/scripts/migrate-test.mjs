import { spawnSync } from 'node:child_process'
const testUrl = process.env.TEST_DATABASE_URL
if (!testUrl || !new URL(testUrl).searchParams.get('schema')?.endsWith('_test'))
  throw new Error(
    'TEST_DATABASE_URL must use a migrated test schema ending in _test',
  )
const result = spawnSync(
  process.execPath,
  [
    'node_modules/prisma/build/index.js',
    'migrate',
    'deploy',
    '--schema',
    'database/schema.prisma',
  ],
  {
    env: { ...process.env, DATABASE_URL: testUrl },
    stdio: 'inherit',
  },
)
if (result.error) throw result.error
process.exitCode = result.status ?? 1

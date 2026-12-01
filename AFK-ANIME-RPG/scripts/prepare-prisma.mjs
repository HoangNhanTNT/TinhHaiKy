import { spawnSync } from 'node:child_process'
import { readdirSync, readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const require = createRequire(import.meta.url)
const schema = 'database/schema.prisma'

function generationIsCurrent() {
  try {
    const fromClient = createRequire(
      require.resolve('@prisma/client/package.json'),
    )
    const installedSchema = fromClient.resolve('.prisma/client/schema.prisma')
    const hasEngine = readdirSync(dirname(installedSchema)).some((name) =>
      /^(?:lib)?query_engine.+\.node$/.test(name),
    )
    return (
      hasEngine && readFileSync(installedSchema).equals(readFileSync(schema))
    )
  } catch (error) {
    if (error.code !== 'MODULE_NOT_FOUND' && error.code !== 'ENOENT')
      throw error
    return false
  }
}

if (generationIsCurrent()) {
  console.log('Prisma client already matches the workspace schema')
} else {
  const cli = fileURLToPath(new URL('../node_modules/prisma/build/index.js', import.meta.url))
  const args = [cli, 'generate', '--schema', schema]
  const result = spawnSync(process.execPath, args, { stdio: 'inherit' })
  if (result.error) throw result.error
  process.exitCode = result.status ?? 1
}

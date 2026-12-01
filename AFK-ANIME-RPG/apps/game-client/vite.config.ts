import { defineConfig, loadEnv } from 'vite'
import { resolve } from 'node:path'

export default defineConfig(({ mode }) => {
  const envDir = resolve(import.meta.dirname, '../..')
  const env = loadEnv(mode, envDir, ['VITE_', 'PORT'])
  const target =
    env.VITE_PROXY_TARGET || 'http://127.0.0.1:' + (env.PORT || '3000')
  return {
    envDir,
    resolve: {
      alias: {
        '@afk/shared-utils': resolve(
          envDir,
          'packages/shared-utils/src/index.ts',
        ),
      },
    },
    build: { commonjsOptions: { include: [/node_modules/, /packages/] } },
    server: {
      watch: {
        awaitWriteFinish: { stabilityThreshold: 120, pollInterval: 30 },
      },
      proxy: { '/api': target, '/socket.io': { target, ws: true } },
    },
    preview: { proxy: { '/api': target, '/socket.io': { target, ws: true } } },
  }
})

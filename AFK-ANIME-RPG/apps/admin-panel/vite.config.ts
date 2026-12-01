import { defineConfig, loadEnv } from 'vite'
import { resolve } from 'node:path'

export default defineConfig(({ mode }) => {
  const envDir = resolve(import.meta.dirname, '../..')
  const env = loadEnv(mode, envDir, ['VITE_', 'PORT'])
  const target =
    env.VITE_PROXY_TARGET || 'http://127.0.0.1:' + (env.PORT || '3000')
  return {
    envDir,
    optimizeDeps: { include: ['@afk/shared-utils'] },
    build: { commonjsOptions: { include: [/node_modules/, /packages/] } },
    server: { proxy: { '/api': target, '/socket.io': { target, ws: true } } },
    preview: { proxy: { '/api': target, '/socket.io': { target, ws: true } } },
  }
})

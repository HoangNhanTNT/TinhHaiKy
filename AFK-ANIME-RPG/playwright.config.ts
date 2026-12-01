import { defineConfig } from '@playwright/test'
import { existsSync } from 'node:fs'

const edge = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
const chrome = 'C:/Program Files/Google/Chrome/Application/chrome.exe'
export default defineConfig({
  testDir: './tests/browser',
  use: {
    baseURL: 'http://127.0.0.1:5173',
    channel:
      process.env.BROWSER_CHANNEL ??
      (existsSync(edge) ? 'msedge' : existsSync(chrome) ? 'chrome' : undefined),
  },
  workers: 1,
  reporter: 'list',
})

export const API_PREFIX = 'api/v1'
export const VERSION = '0.1.0'
export const FORMATION_SIZE = 6
export const ACCESS_TTL_SECONDS = 15 * 60
export const REFRESH_TTL_SECONDS = 7 * 24 * 60 * 60
export const REDIS_NAMESPACES = [
  'auth',
  'player',
  'battle',
  'afk',
  'campaign',
  'leaderboard',
  'config',
] as const
export const ADMIN_PERMISSIONS = { dashboard: 'dashboard:read' } as const

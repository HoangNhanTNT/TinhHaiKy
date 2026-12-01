import type { HeroRank, JobTier, OnlineQuestStatus } from '@afk/shared-types'
import { randomInt } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

export const STAMINA_LIMIT = 120
export const STAMINA_REGEN_MS = 180_000
export const TICKET_GOLD_PRICE = 90
export const TICKET_DIAMOND_PRICE = 120
export const BOSS_ATTACK_STAMINA = 10
export const BOSS_BASE_HP = 500_000

export const RANK_ORDER: readonly HeroRank[] = [
  'F',
  'E',
  'D',
  'C',
  'B',
  'A',
  'S',
  'SS',
  'SSS',
]

export const RANK_INITIAL_EVOLUTION: Record<HeroRank, number> = {
  F: 1,
  E: 1,
  D: 1,
  C: 1,
  B: 3,
  A: 3,
  S: 4,
  SS: 4,
  SSS: 4,
}

export const EVOLUTION_COSTS = [
  20, 40, 60, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80,
]

export interface CatalogHero {
  id: string
  name: string
  job: string
  rank: HeroRank
}

let cachedCatalog: CatalogHero[] | undefined
export function getHeroCatalog(): CatalogHero[] {
  if (!cachedCatalog) {
    const file =
      process.env.NATIVE_GUILD_CATALOG ||
      resolve(__dirname, '../../../../data/guild/companions.json')
    cachedCatalog = (
      JSON.parse(readFileSync(file, 'utf8')) as { heroes: CatalogHero[] }
    ).heroes
  }
  return cachedCatalog
}

export function defaultDisplayName(email?: string | null, accountId?: string) {
  const prefix = email?.split('@')[0]?.trim()
  if (prefix) return prefix.slice(0, 20)
  return 'Thuyền trưởng ' + (accountId?.slice(0, 4).toUpperCase() ?? '001')
}

export function computeLevel(experience: number) {
  let exp = Math.max(0, Math.floor(experience))
  let level = 1
  let need = 100
  while (exp >= need && level < 200) {
    exp -= need
    level += 1
    need = 100 + (level - 1) * 80
  }
  return { level, levelExp: exp, levelNext: need }
}

export function computeStamina(
  stamina: number,
  staminaUpdatedAt: Date,
  now = new Date(),
) {
  const clamped = Math.max(0, Math.min(STAMINA_LIMIT, Math.floor(stamina)))
  if (clamped >= STAMINA_LIMIT) {
    return { stamina: STAMINA_LIMIT, staminaUpdatedAt: now, changed: false }
  }
  const elapsed = Math.max(0, now.getTime() - staminaUpdatedAt.getTime())
  const gained = Math.floor(elapsed / STAMINA_REGEN_MS)
  if (gained <= 0) {
    return { stamina: clamped, staminaUpdatedAt, changed: false }
  }
  const next = Math.min(STAMINA_LIMIT, clamped + gained)
  const remainderMs = elapsed % STAMINA_REGEN_MS
  const nextUpdated =
    next >= STAMINA_LIMIT ? now : new Date(now.getTime() - remainderMs)
  return { stamina: next, staminaUpdatedAt: nextUpdated, changed: true }
}

export function computePower(
  account: {
    experience: number
    jobTier: number
    heroRank: string
    bayClears: number
    towerCleared: number
  },
  heroes: ReadonlyArray<{ heroId: string; evolution: number }>,
) {
  const { level } = computeLevel(account.experience)
  const rankIndex = Math.max(0, RANK_ORDER.indexOf(account.heroRank as HeroRank))
  const catalog = new Map(getHeroCatalog().map((h) => [h.id, h]))
  let heroPower = 0
  for (const h of heroes) {
    const def = catalog.get(h.heroId)
    const rIdx = def ? Math.max(0, RANK_ORDER.indexOf(def.rank)) : 0
    heroPower += (rIdx + 1) * 650 + Math.max(0, h.evolution - 1) * 320
  }
  return (
    2400 +
    (level - 1) * 380 +
    Math.max(0, account.jobTier - 1) * 2600 +
    rankIndex * 1400 +
    account.bayClears * 450 +
    account.towerCleared * 90 +
    heroPower
  )
}

export function validRank(value: string): HeroRank {
  return RANK_ORDER.includes(value as HeroRank) ? (value as HeroRank) : 'F'
}

export function validJobTier(value: number): JobTier {
  return value === 2 || value === 3 || value === 4 ? value : 1
}

export function todayDayKey(now = new Date()) {
  return now.toISOString().slice(0, 10)
}

export const QUEST_DEFS: ReadonlyArray<{
  key: OnlineQuestStatus['key']
  target: number
  rewardDiamonds: number
  rewardGold: number
  rewardTickets: number
}> = [
  { key: 'bay-5', target: 5, rewardDiamonds: 50, rewardGold: 1500, rewardTickets: 1 },
  { key: 'tower-1', target: 1, rewardDiamonds: 40, rewardGold: 1200, rewardTickets: 1 },
  { key: 'recruit-1', target: 1, rewardDiamonds: 45, rewardGold: 1000, rewardTickets: 2 },
  { key: 'arena-1', target: 1, rewardDiamonds: 60, rewardGold: 2000, rewardTickets: 1 },
  { key: 'boss-1', target: 1, rewardDiamonds: 55, rewardGold: 1800, rewardTickets: 1 },
]

export function simulatePvp(challengerPower: number, defenderPower: number) {
  const cVariance = 92 + randomInt(17)
  const dVariance = 92 + randomInt(17)
  const cScore = challengerPower * cVariance
  const dScore = defenderPower * dVariance
  return cScore >= dScore
}

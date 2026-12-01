import type { ApiResponse, HeroRank, JobTier, Locale } from '@afk/shared-types'
import { apiUrl } from '@afk/shared-utils'

export interface GuildHeroDef {
  id: string
  name: string
  job: string
  jobVi: string
  gender: 'Nam' | 'Nữ'
  rank: HeroRank
  art: string
  spriteSheet?: boolean
}

export interface GuildRollItem {
  id: string
  rank: HeroRank
  level: number
  isNew: boolean
  fragments: number
}

export interface GuildHistoryEntry {
  id: string
  time: number
  banner: 'standard' | 'event'
  job: JobTier
  pityAfter: number
  results: GuildRollItem[]
}

export interface GuildOwnedHero {
  evolution: number
  pulls: number
}

export interface GuildState {
  profileId: string
  tickets: number
  pity: number
  jobTier: JobTier
  owned: Record<string, GuildOwnedHero>
  fragments: Record<string, number>
  history: GuildHistoryEntry[]
}

export const STARTING_TICKETS = 10
export const DEFAULT_GUARANTEE = 30

const RANK_INITIAL_EVOLUTION: Record<HeroRank, number> = {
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

const EVOLUTION_COSTS = [20, 40, 60, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80]

export const GUILD_CATALOG: readonly GuildHeroDef[] = [
  {
    id: 'torren',
    name: 'Torren',
    job: 'Swordsman',
    jobVi: 'Kiếm sĩ',
    gender: 'Nam',
    rank: 'F',
    art: 'characters/swordsman-male.png',
  },
  {
    id: 'nera',
    name: 'Nera',
    job: 'Archer',
    jobVi: 'Cung thủ',
    gender: 'Nữ',
    rank: 'E',
    art: 'characters/nera.webp',
  },
  {
    id: 'kael',
    name: 'Kael',
    job: 'Fighter',
    jobVi: 'Đấu sĩ',
    gender: 'Nam',
    rank: 'D',
    art: 'characters/kael.webp',
  },
  {
    id: 'sable',
    name: 'Sable',
    job: 'Rogue',
    jobVi: 'Thích khách',
    gender: 'Nữ',
    rank: 'C',
    art: 'characters/sable.webp',
  },
  {
    id: 'orin',
    name: 'Orin',
    job: 'Mage',
    jobVi: 'Pháp sư',
    gender: 'Nam',
    rank: 'B',
    art: 'characters/orin.webp',
  },
  {
    id: 'lyra',
    name: 'Lyra',
    job: 'Priest',
    jobVi: 'Tu sĩ',
    gender: 'Nữ',
    rank: 'A',
    art: 'characters/lyra.webp',
  },
  {
    id: 'lam-vu',
    name: 'Lam Vũ',
    job: 'Rogue',
    jobVi: 'Thích khách',
    gender: 'Nam',
    rank: 'S',
    art: 'characters/diver-sheet.webp',
    spriteSheet: true,
  },
  {
    id: 'ha-san',
    name: 'Hạ San',
    job: 'Archer',
    jobVi: 'Cung thủ',
    gender: 'Nữ',
    rank: 'SS',
    art: 'characters/gunner-sheet.webp',
    spriteSheet: true,
  },
  {
    id: 'hai-tran',
    name: 'Hải Trấn',
    job: 'Fighter',
    jobVi: 'Đấu sĩ',
    gender: 'Nam',
    rank: 'SSS',
    art: 'characters/warden.webp',
  },
] as const

const CATALOG_MAP = new Map(GUILD_CATALOG.map((hero) => [hero.id, hero]))

export function guildHero(id: string): GuildHeroDef | undefined {
  return CATALOG_MAP.get(id)
}

export function evolutionLabel(level: number, locale: Locale): string {
  const clamped = Math.max(1, Math.min(15, level)) - 1
  const tier = Math.floor(clamped / 5)
  const stars = (clamped % 5) + 1
  const names =
    locale === 'vi'
      ? ['Sao', 'Trăng', 'Mặt Trời']
      : ['Star', 'Moon', 'Sun']
  const mark = tier === 0 ? '★' : tier === 1 ? '☾' : '☀'
  return `${stars} ${names[tier]} ${mark}`
}

export function evolutionCost(level: number): number {
  return level >= 1 && level <= EVOLUTION_COSTS.length
    ? EVOLUTION_COSTS[level - 1]
    : 0
}

export function rankWeight(rank: HeroRank): number {
  return ['F', 'E', 'D', 'C', 'B', 'A', 'S', 'SS', 'SSS'].indexOf(rank)
}

export function rankTierClass(rank: HeroRank): string {
  if (rank === 'S' || rank === 'SS' || rank === 'SSS') return 'tier-legend'
  if (rank === 'A' || rank === 'B') return 'tier-epic'
  if (rank === 'C' || rank === 'D') return 'tier-rare'
  return 'tier-common'
}

function randomHex32(): string {
  const bytes = new Uint8Array(16)
  crypto.getRandomValues(bytes)
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('')
}

function defaultState(): GuildState {
  return {
    profileId: randomHex32(),
    tickets: STARTING_TICKETS,
    pity: 0,
    jobTier: 4,
    owned: {},
    fragments: {},
    history: [],
  }
}

export class GuildStore {
  state: GuildState
  private readonly storageKey: string

  constructor(ownerKey = 'guest') {
    this.storageKey = `thk.guild.v1.${ownerKey}`
    this.state = this.load()
  }

  private load(): GuildState {
    try {
      const raw = localStorage.getItem(this.storageKey)
      if (!raw) {
        const fresh = defaultState()
        this.persist(fresh)
        return fresh
      }
      const parsed = JSON.parse(raw) as Partial<GuildState>
      const validProfile =
        typeof parsed.profileId === 'string' &&
        /^[a-f0-9]{32}$/.test(parsed.profileId)
          ? parsed.profileId
          : randomHex32()
      const jobTier: JobTier =
        parsed.jobTier === 1 ||
        parsed.jobTier === 2 ||
        parsed.jobTier === 3 ||
        parsed.jobTier === 4
          ? parsed.jobTier
          : 4
      return {
        profileId: validProfile,
        tickets:
          typeof parsed.tickets === 'number' && parsed.tickets >= 0
            ? Math.floor(parsed.tickets)
            : STARTING_TICKETS,
        pity:
          typeof parsed.pity === 'number' && parsed.pity >= 0
            ? Math.floor(parsed.pity)
            : 0,
        jobTier,
        owned:
          parsed.owned && typeof parsed.owned === 'object' ? parsed.owned : {},
        fragments:
          parsed.fragments && typeof parsed.fragments === 'object'
            ? parsed.fragments
            : {},
        history: Array.isArray(parsed.history) ? parsed.history.slice(0, 50) : [],
      }
    } catch {
      const fresh = defaultState()
      this.persist(fresh)
      return fresh
    }
  }

  private persist(next = this.state) {
    try {
      localStorage.setItem(this.storageKey, JSON.stringify(next))
    } catch {
      // Ignore storage quota errors in restricted browsers
    }
  }

  setJobTier(tier: JobTier) {
    this.state.jobTier = tier
    this.persist()
  }

  grantSupply(amount = 10) {
    this.state.tickets += amount
    this.persist()
  }

  evolveHero(id: string): boolean {
    const hero = this.state.owned[id]
    if (!hero) return false
    const cost = evolutionCost(hero.evolution)
    if (cost <= 0) return false
    const available = this.state.fragments[id] ?? 0
    if (available < cost) return false
    this.state.fragments[id] = available - cost
    hero.evolution += 1
    this.persist()
    return true
  }

  async draw(
    count: 1 | 10,
    banner: 'standard' | 'event',
  ): Promise<GuildHistoryEntry> {
    if (this.state.tickets < count) {
      throw new Error('NOT_ENOUGH_TICKETS')
    }
    const orderId = randomHex32()
    const response = await fetch(
      apiUrl(import.meta.env.VITE_API_ORIGIN ?? '', 'native-guild/draw'),
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          id: orderId,
          profileId: this.state.profileId,
          job: this.state.jobTier,
          count,
        }),
      },
    )
    if (!response.ok) {
      throw new Error('DRAW_FAILED')
    }
    const payload = (await response.json()) as ApiResponse<{
      id: string
      heroes: string[]
      pity: number
    }>
    if (!('data' in payload) || !Array.isArray(payload.data.heroes)) {
      throw new Error('INVALID_DRAW_RESPONSE')
    }

    const results: GuildRollItem[] = []
    for (const heroId of payload.data.heroes) {
      const def = guildHero(heroId)
      if (!def) continue
      const level = RANK_INITIAL_EVOLUTION[def.rank]
      const existing = this.state.owned[heroId]
      if (!existing) {
        this.state.owned[heroId] = { evolution: level, pulls: 1 }
        results.push({
          id: heroId,
          rank: def.rank,
          level,
          isNew: true,
          fragments: 0,
        })
      } else {
        existing.pulls += 1
        const fragments = Math.min(level * 20, 80)
        this.state.fragments[heroId] =
          (this.state.fragments[heroId] ?? 0) + fragments
        results.push({
          id: heroId,
          rank: def.rank,
          level: existing.evolution,
          isNew: false,
          fragments,
        })
      }
    }

    this.state.tickets = Math.max(0, this.state.tickets - count)
    this.state.pity = payload.data.pity
    const entry: GuildHistoryEntry = {
      id: orderId,
      time: Date.now(),
      banner,
      job: this.state.jobTier,
      pityAfter: payload.data.pity,
      results,
    }
    this.state.history = [entry, ...this.state.history].slice(0, 50)
    this.persist()
    return entry
  }
}

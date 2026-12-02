import { recruitment } from '@afk/game-config'
import { JOB_TREE, rankRequiredJobTier } from '@afk/shared-utils'
import type { JobTier } from '@afk/shared-types'
import { randomInt } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'

export type Counters = Record<string, number>
export interface Hero {
  id: string
  name: string
  rank: string
  job_id: string
  class_id: string
  skills: string[]
  job_tier: number
  recruitment_weight?: number
  recruitment_enabled: boolean
  available_banners: string[]
  is_limited: boolean
}
interface Banner {
  name: string
  item: string
  group: string
  enabled: boolean
  select_job?: boolean
  weights?: number[]
  starts_at?: string
  ends_at?: string
  featured_jobs?: string[]
  featured_characters?: string[]
  limited_characters?: string[]
  rate_up?: number
}
export interface Book {
  heroes: Hero[]
  ranks: Record<string, [number, string]>
  recruitment: {
    history_limit: number
    jobs: Record<
      string,
      { name: string; weight: number; class_id: string; tier: number }
    >
    class_weights: Record<string, number>
    legacy_jobs?: Record<string, unknown>
    items: Record<string, { name: string; gold: number }>
    banners: Record<string, Banner>
    pity: { rank: string; draws: number; max_job_tier?: JobTier }[]
  }
}
export const ranks: string[] = recruitment.ranks
const legacyGroups: Record<string, string[]> = {
  guardian: ['torren', 'hai-tran'],
  warrior: ['kael'],
  ranger: ['nera', 'ha-san'],
  mage: ['orin'],
  assassin: ['sable', 'lam-vu'],
  healer: ['lyra'],
}
export const caps = recruitment.jobCaps
export const base = recruitment.banners.find(
  (b) => b.id === 'standard',
)!.weights
const catalogPath =
  process.env.NATIVE_GUILD_CATALOG ||
  resolve(__dirname, '../../../../data/guild/companions.json')
export const book: Book = JSON.parse(readFileSync(catalogPath, 'utf8'))
export const rules = book.recruitment
export const secureRandom = () => randomInt(0x100000000) / 0x100000000
type Weighted<T> = { value: T; weight: number }
function sum<T>(rows: Weighted<T>[]) {
  return rows.reduce((a, r) => a + r.weight, 0)
}
function pick<T>(rows: Weighted<T>[], total: number, rng: () => number) {
  let value = rng() * total
  for (const row of rows) {
    value -= row.weight
    if (value < 0) return row.value
  }
  return rows[rows.length - 1].value
}
export function validate(b: Book) {
  const r = b.recruitment
  if (
    Object.values(r.jobs).some(
      (j) => !Number.isFinite(j.weight) || j.weight <= 0,
    ) ||
    !Object.keys(r.jobs).length
  )
    throw Error('Job weights must be finite and positive')
  if (!Number.isInteger(r.history_limit) || r.history_limit < 1)
    throw Error('Invalid history limit')
  for (const banner of Object.values(r.banners)) {
    const weights = banner.weights ?? base
    if (
      weights.length !== ranks.length ||
      weights.some((w) => !Number.isInteger(w) || w < 0) ||
      weights.reduce((a, x) => a + x, 0) !== 10000
    )
      throw Error('Rank basis points must sum to 10000')
    if (
      !r.items[banner.item] ||
      !banner.group ||
      !Number.isFinite(banner.rate_up ?? 1) ||
      (banner.rate_up ?? 1) <= 0
    )
      throw Error('Banner rules incomplete')
  }
  const ids = new Set<string>()
  for (const h of b.heroes) {
    if (
      ids.has(h.id) ||
      !ranks.includes(h.rank) ||
      !r.jobs[h.job_id] ||
      h.job_tier !==
        rankRequiredJobTier(
          h.rank as Parameters<typeof rankRequiredJobTier>[0],
        ) ||
      r.jobs[h.job_id].tier !== h.job_tier ||
      r.jobs[h.job_id].class_id !== h.class_id ||
      !(
        r.class_weights[h.class_id] > 0 &&
        Number.isFinite(r.class_weights[h.class_id])
      ) ||
      !Number.isFinite(h.recruitment_weight ?? 100) ||
      (h.recruitment_weight ?? 100) <= 0
    )
      throw Error('Invalid hero ' + h.id)
    ids.add(h.id)
  }
  for (const p of r.pity)
    if (
      !ranks.includes(p.rank) ||
      !Number.isInteger(p.draws) ||
      p.draws <= 0 ||
      (p.max_job_tier !== undefined && ![1, 2, 3, 4].includes(p.max_job_tier))
    )
      throw Error('Invalid pity threshold')
}
validate(book)
// Reject incomplete content before exposing odds or allowing a draw.
type NativeSkill = {
  skill_slot: number
  is_enabled: boolean
  allowed_job_ids: string[]
  effects: { module: string }[]
}
const skillBook: Record<string, NativeSkill> = JSON.parse(
  readFileSync(
    process.env.NATIVE_GUILD_SKILLS ||
      resolve(dirname(catalogPath), '../skills/expedition.json'),
    'utf8',
  ),
)
const implemented = new Set(
  'strike heal ward charge drain mark spend burn bleed poison slow expose weaken haste cleanse purge siphon stun'.split(
    ' ',
  ),
)
for (const hero of book.heroes.filter((h) => h.recruitment_enabled)) {
  if (
    hero.skills.length !== 4 ||
    !hero.skills.every((id, i) => {
      const skill = skillBook[id]
      return (
        skill?.is_enabled &&
        skill.skill_slot === i + 1 &&
        skill.allowed_job_ids.includes(hero.job_id) &&
        skill.effects.length > 0 &&
        skill.effects.every((e) => implemented.has(e.module))
      )
    })
  )
    throw Error('Unplayable recruit ' + hero.id)
}
for (const c of JOB_TREE) {
  const professions = [
    { id: c.id, tier: 1, rankBand: c.rankBand },
    ...c.branches.flatMap((b) => b.steps),
  ]
  for (const job of professions) {
    const candidates = book.heroes.filter(
      (h) =>
        h.recruitment_enabled &&
        h.available_banners.includes('standard') &&
        h.job_id === job.id &&
        h.class_id === c.id &&
        h.job_tier === job.tier,
    )
    if (
      candidates.length < 3 ||
      job.rankBand.some(
        (r, i) =>
          candidates.filter((h) => h.rank === r).length <
          (job.tier > 1 && i === 0 ? 2 : 1),
      )
    )
      throw Error('Incomplete profession ' + job.id)
  }
}

export function available(b: Banner, now: number) {
  if (!b.enabled) return false
  if (b.starts_at || b.ends_at || b.limited_characters) {
    const start = Date.parse(b.starts_at ?? ''),
      end = Date.parse(b.ends_at ?? '')
    if (!(start <= now && now < end)) return false
  }
  return true
}
interface JobBucket {
  id: string
  heroes: Weighted<Hero>[]
  total: number
}
interface RankBucket {
  id: string
  index: number
  jobs: Weighted<JobBucket>[]
  total: number
}
export function pool(
  tier: JobTier,
  bannerId: string,
  jobId = '',
  now = Date.now(),
  b = book,
) {
  const r = b.recruitment
  const banner = r.banners[bannerId]
  if (!banner || !available(banner, now) || !r.items[banner.item]) return null
  const legacy = !r.jobs[jobId] ? legacyGroups[jobId] : undefined
  if (banner.select_job ? !r.jobs[jobId] && !legacy : !!jobId) return null
  const rankRows: Weighted<RankBucket>[] = []
  const weights = banner.weights ?? base
  for (let i = 0; i <= ranks.indexOf(caps[tier]); i++) {
    if (!weights[i]) continue
    const jobs: Weighted<JobBucket>[] = []
    for (const [id, job] of Object.entries(r.jobs)) {
      if (jobId && !legacy && jobId !== id) continue
      const heroes = b.heroes
        .filter(
          (h) =>
            h.recruitment_enabled &&
            (!legacy || legacy.includes(h.id)) &&
            h.rank === ranks[i] &&
            h.job_id === id &&
            h.available_banners.includes(bannerId) &&
            (!h.is_limited || banner.limited_characters?.includes(h.id)),
        )
        .map((h) => ({
          value: h,
          weight:
            (h.recruitment_weight ?? 100) *
            (banner.featured_characters?.includes(h.id)
              ? (banner.rate_up ?? 1)
              : 1),
        }))
      if (heroes.length)
        jobs.push({
          value: { id, heroes, total: sum(heroes) },
          weight:
            job.weight *
            (banner.featured_jobs?.includes(id) ? (banner.rate_up ?? 1) : 1),
        })
    }
    // Normalize the jobs within each eligible class before weighting classes.
    const classTotals: Counters = {}
    for (const row of jobs) {
      const c = r.jobs[row.value.id].class_id
      classTotals[c] = (classTotals[c] ?? 0) + r.jobs[row.value.id].weight
    }
    for (const row of jobs) {
      const c = r.jobs[row.value.id].class_id
      row.weight = (row.weight / classTotals[c]) * r.class_weights[c]
    }
    if (jobs.length)
      rankRows.push({
        value: { id: ranks[i], index: i, jobs, total: sum(jobs) },
        weight: weights[i],
      })
    else if (!banner.select_job && !banner.limited_characters) return null
  }
  if (!rankRows.length) return null
  const highest = rankRows[rankRows.length - 1].value.index
  const floors = r.pity
    .filter((p) => ranks.indexOf(p.rank) <= highest && tier <= (p.max_job_tier ?? 4))
    .map((p) => {
      const index = ranks.indexOf(p.rank)
      const rows = rankRows.filter((row) => row.value.index >= index)
      return { ...p, index, rows, total: sum(rows) }
    })
    .sort((a, b) => b.index - a.index)
  return {
    bannerId,
    jobId,
    group: banner.group,
    item: banner.item,
    rankRows,
    total: sum(rankRows),
    floors,
  }
}
export type Pool = NonNullable<ReturnType<typeof pool>>
export function draw(
  p: Pool,
  counters: Counters,
  rng = secureRandom,
  pity = true,
) {
  let rank = pick(p.rankRows, p.total, rng)
  const due = pity
    ? p.floors.find((f) => (counters[f.rank] ?? 0) + 1 >= f.draws)
    : undefined
  if (due && rank.index < due.index) rank = pick(due.rows, due.total, rng)
  const job = pick(rank.jobs, rank.total, rng)
  const hero = pick(job.heroes, job.total, rng)
  if (pity) advance(p, counters, rank.index)
  return { hero, pity_triggered: due?.rank ?? '' }
}
export function advance(p: Pool, counters: Counters, index: number) {
  for (const f of p.floors)
    counters[f.rank] = index >= f.index ? 0 : (counters[f.rank] ?? 0) + 1
}
export function odds(p: Pool) {
  const rankRates: Counters = {},
    jobs: Counters = {},
    heroes: Counters = {}
  const byRank: Record<string, Counters> = {}
  for (const r of p.rankRows) {
    const rank = r.value
    const rp = r.weight / p.total
    rankRates[rank.id] = rp
    byRank[rank.id] = {}
    for (const row of rank.jobs) {
      const j = row.value,
        jp = row.weight / rank.total
      byRank[rank.id][j.id] = jp
      jobs[j.id] = (jobs[j.id] ?? 0) + rp * jp
      for (const h of j.heroes)
        heroes[h.value.id] = (rp * jp * h.weight) / j.total
    }
  }
  return {
    rankRates,
    jobs,
    heroes,
    byRank,
    floors: p.floors.map(({ rank, draws, rows, total }) => ({
      rank,
      draws,
      rankRates: Object.fromEntries(rows.map((row) => [row.value.id, row.weight / total])),
    })),
    group: p.group,
  }
}
export function previews(tier: JobTier, now = Date.now()) {
  const banners: Record<
    string,
    {
      name: string
      item: string
      group: string
      select_job: boolean
      options: Record<string, ReturnType<typeof odds>>
    }
  > = {}
  for (const [id, b] of Object.entries(rules.banners)) {
    if (!available(b, now)) continue
    const options: Record<string, ReturnType<typeof odds>> = {}
    for (const j of b.select_job ? Object.keys(rules.jobs) : ['']) {
      const p = pool(tier, id, j, now)
      if (p) options[j || 'all'] = odds(p)
    }
    banners[id] = {
      name: b.name,
      item: b.item,
      group: b.group,
      select_job: !!b.select_job,
      options,
    }
  }
  return banners
}

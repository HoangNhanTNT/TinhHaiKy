import { createRequire } from 'node:module'
import { parseArgs } from 'node:util'
const require = createRequire(import.meta.url)
const {
  pool,
  odds,
  book,
  draw,
} = require('../apps/game-server/dist/guild-pool.js')
const { values: v } = parseArgs({
  options: {
    runs: { type: 'string', default: '1000,10000,100000,1000000' },
    tier: { type: 'string', default: '4' },
    banner: { type: 'string', default: 'standard' },
    job: { type: 'string', default: '' },
    seed: { type: 'string', default: '20261201' },
  },
})
const counts = v.runs.split(',').map(Number)
if (counts.some((n) => ![1000, 10000, 100000, 1000000].includes(n)))
  throw Error('Supported sizes: 1000, 10000, 100000, 1000000')
const p = pool(Number(v.tier), v.banner, v.job)
if (!p) throw Error('No eligible pool')
const expected = odds(p)
const expectedClasses = {},
  expectedTiers = {}
for (const [id, chance] of Object.entries(expected.jobs)) {
  const job = book.recruitment.jobs[id]
  expectedClasses[job.class_id] = (expectedClasses[job.class_id] ?? 0) + chance
  expectedTiers[job.tier] = (expectedTiers[job.tier] ?? 0) + chance
}
function simulation(n, pity) {
  let state = Number(v.seed) >>> 0
  const rng = () =>
    (state = (Math.imul(1664525, state) + 1013904223) >>> 0) / 4294967296
  const counters = {},
    ranks = {},
    jobs = {},
    heroes = {},
    classes = {},
    tiers = {},
    triggers = {},
    seen = new Set()
  let shards = 0,
    invalid = 0,
    failed = 0
  const known = new Set(book.heroes.map((h) => h.id))
  function count(map, k) {
    map[k] = (map[k] ?? 0) + 1
  }
  for (let i = 0; i < n; i++) {
    const { hero, pity_triggered } = draw(p, counters, rng, pity)
    if (!known.has(hero.id)) failed++
    if (
      book.recruitment.jobs[hero.job_id].tier !== hero.job_tier ||
      ![[], ['F', 'E', 'D'], ['C', 'B'], ['A', 'S'], ['SS', 'SSS']][
        hero.job_tier
      ].includes(hero.rank)
    )
      invalid++
    count(classes, hero.class_id)
    count(tiers, hero.job_tier)
    count(ranks, hero.rank)
    count(jobs, hero.job_id)
    count(heroes, hero.id)
    if (pity_triggered) count(triggers, pity_triggered)
    if (seen.has(hero.id)) shards += Math.min(book.ranks[hero.rank][0] * 20, 80)
    seen.add(hero.id)
  }
  function rates(actual, config) {
    return Object.fromEntries(
      Object.entries(config).map(([id, prob]) => {
        const hits = actual[id] ?? 0
        return [
          id,
          {
            hits,
            percent: (100 * hits) / n,
            base_percent: 100 * prob,
            delta_pp: 100 * (hits / n - prob),
            draws_per_hit: hits ? n / hits : null,
          },
        ]
      }),
    )
  }
  return {
    n,
    pity,
    ranks: rates(ranks, expected.rankRates),
    jobs: rates(jobs, expected.jobs),
    heroes: rates(heroes, expected.heroes),
    classes: rates(classes, expectedClasses),
    tiers: rates(tiers, expectedTiers),
    new_characters: seen.size,
    duplicates: n - seen.size,
    invalid_rank_job: invalid,
    failed_rolls: failed,
    triggers,
    shards_per_draw: shards / n,
  }
}
console.log(
  JSON.stringify(
    {
      banner: v.banner,
      job: v.job,
      tier: Number(v.tier),
      seed: Number(v.seed),
      reports: counts.flatMap((n) =>
        [false, true].map((pity) => simulation(n, pity)),
      ),
    },
    null,
    2,
  ),
)

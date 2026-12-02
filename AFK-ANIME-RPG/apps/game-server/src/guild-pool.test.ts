import { book, draw, odds, pool, validate } from './guild-pool'

test('base and premium distributions match design; tier and job filters renormalize before charging', () => {
  const standard = odds(pool(4, 'standard')!)
  expect(Object.values(standard.rankRates)).toEqual([
    0.2, 0.2, 0.2, 0.15, 0.12, 0.08, 0.035, 0.012, 0.003,
  ])
  expect(Object.values(odds(pool(4, 'premium')!).rankRates)).toEqual([
    0.35, 0.3, 0.2, 0.1, 0.04, 0.01,
  ])
  expect(pool(1, 'premium')).toBeNull()
  expect(pool(4, 'job', 'support')).toBeNull()
  expect(odds(pool(4, 'job', 'guardian')!).rankRates.F).toBeCloseTo(0.2 / 0.203)
  expect(standard.jobs.swordsman).toBeCloseTo(0.6 / 6)
})
test('rank then job then individual weight; excluded, limited and rate-ups are honored', () => {
  const b = structuredClone(book)
  const kael = b.heroes.find((h) => h.id === 'kael')!
  b.heroes.push(
    { ...kael, id: 'weighted', recruitment_weight: 300 },
    { ...kael, id: 'another-fighter' },
    { ...kael, id: 'excluded', recruitment_enabled: false },
    { ...kael, id: 'limited-fixture', is_limited: true },
  )
  const oddsD = odds(pool(4, 'standard', '', 0, b)!)
  expect(oddsD.byRank.D.fighter).toBeCloseTo(1 / 6)
  expect(oddsD.heroes.weighted / oddsD.heroes.kael).toBeCloseTo(3)
  expect(oddsD.heroes.excluded).toBeUndefined()
  expect(oddsD.heroes['limited-fixture']).toBeUndefined()
  const cfg = b.recruitment.banners.limited
  Object.assign(cfg, {
    enabled: true,
    starts_at: '2026-01-01T00:00:00Z',
    ends_at: '2026-02-01T00:00:00Z',
    limited_characters: ['limited-fixture'],
    featured_characters: ['weighted'],
    featured_jobs: ['fighter'],
    rate_up: 2,
    group: 'standard',
  })
  for (const h of b.heroes) h.available_banners.push('limited')
  const event = pool(4, 'limited', '', Date.UTC(2026, 0, 2), b)!
  const eventOdds = odds(event)
  expect(event.group).toBe('standard')
  expect(eventOdds.heroes.weighted / eventOdds.heroes.kael).toBeCloseTo(6)
  expect(eventOdds.byRank.D.fighter).toBeCloseTo(2 / 7)
  expect(eventOdds.heroes['limited-fixture']).toBeGreaterThan(0)
  expect(pool(4, 'limited', '', Date.UTC(2026, 1, 1), b)).toBeNull()
  expect(pool(4, 'limited', '', Date.UTC(2025, 11, 31), b)).toBeNull()
  b.recruitment.jobs.fighter.weight = 0
  expect(() => validate(b)).toThrow()
})
test('pity prioritizes the highest due floor without lowering a natural rank; carries across tens', () => {
  const p = pool(4, 'standard')!
  const all = { B: 9, A: 29, S: 49, SS: 149, SSS: 299 }
  expect(draw(p, all, () => 0)).toMatchObject({
    hero: { rank: 'SSS' },
    pity_triggered: 'SSS',
  })
  expect(Object.values(all)).toEqual([0, 0, 0, 0, 0])
  expect(draw(p, { B: 9 }, () => 0.99999).hero.rank).toBe('SSS')
  const counters: Record<string, number> = {}
  const rolls = Array.from({ length: 300 }, () => draw(p, counters, () => 0))
  expect(rolls[9].hero.rank).toBe('B')
  expect(rolls[29].hero.rank).toBe('A')
  expect(rolls[49].hero.rank).toBe('S')
  expect(rolls[149].hero.rank).toBe('SS')
  expect(rolls[299].hero.rank).toBe('SSS')
})

test('starter D guarantee carries from singles into a batch and publishes its conditional odds', () => {
  const starter = pool(1, 'standard')!
  const counters: Record<string, number> = {}
  for (let i = 0; i < 9; i++) expect(draw(starter, counters, () => 0).hero.rank).toBe('F')
  expect(odds(starter).floors).toEqual([{rank: 'D', draws: 10, rankRates: {D: 1}}])
  const batch = Array.from({length: 10}, () => draw(starter, counters, () => 0))
  expect(batch[0]).toMatchObject({hero: {rank: 'D'}, pity_triggered: 'D'})
  expect(counters.D).toBe(9)
  draw(starter, counters, () => 0.999)
  expect(counters.D).toBe(0)
  expect(odds(pool(2, 'standard')!).floors.some((floor) => floor.rank === 'D')).toBe(false)
})

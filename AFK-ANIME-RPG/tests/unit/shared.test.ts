import { describe, expect, it } from 'vitest'
import {
  defaultConfig,
  evolutionGrades,
  recruitmentPreview,
  validateConfig,
} from '../../packages/game-config/dist'
import {
  JOB_TREE,
  fromIsometric,
  rankRequiredJobTier,
  resolveJobNode,
  toIsometric,
} from '../../packages/shared-utils/dist'
import { canNavigate, SCENES } from '../../apps/game-client/src/navigation'
import { strings } from '../../apps/game-client/src/strings'

describe('shared game configuration', () => {
  it('places Red IV between Red III and Black on the 23-grade ladder', () => {
    expect(evolutionGrades).toHaveLength(23)
    expect(new Set(evolutionGrades.map((grade) => grade.id)).size).toBe(23)
    expect(evolutionGrades.every((grade, index) => grade.order === index + 1)).toBe(true)
    expect(evolutionGrades.slice(-3).map((grade) => grade.name.en)).toEqual(['Red III', 'Red IV', 'Black'])
  })
  it('applies Job caps on the server-side preview, preserving exactly 100% per banner', () => {
    const rules = recruitmentPreview()
    expect(rules.enabled).toBe(false)
    expect(rules.jobCaps).toEqual({ 1: 'D', 2: 'B', 3: 'S', 4: 'SSS' })
    expect(rules.promotion.map((rule) => rule.level)).toEqual([
      1,
      10,
      30,
      50,
      70,
      90,
      120,
      150,
      null,
    ])
    for (const banner of rules.banners) {
      for (const tier of [1, 2, 3, 4] as const) {
        const rates = banner.ratesByJob[tier]
        expect(rates.reduce((sum, rate) => sum + rate.basisPoints, 0)).toBe(
          10000,
        )
        const allowed = rules.ranks.indexOf(rules.jobCaps[tier])
        expect(
          rates.slice(allowed + 1).every((rate) => rate.basisPoints === 0),
        ).toBe(true)
      }
    }
  })
  it('loads the six bilingual development jobs', () => {
    expect(defaultConfig.channel).toBe('development')
    expect(defaultConfig.jobs).toHaveLength(6)
    expect(
      defaultConfig.jobs.every(
        (job) => job.tier === 1 && job.names.vi && job.names.en,
      ),
    ).toBe(true)
  })
  it('rejects malformed and duplicate IDs', () => {
    expect(() => validateConfig({ ...defaultConfig, version: 'bad' })).toThrow()
    const config = structuredClone(defaultConfig)
    config.jobs[1].id = config.jobs[0].id
    expect(() => validateConfig(config)).toThrow(/Duplicate ID/)
  })
  it('rejects unknown parents, skills and monsters', () => {
    expect(() =>
      validateConfig({
        ...defaultConfig,
        jobs: [
          ...defaultConfig.jobs,
          {
            id: 'knight',
            tier: 2,
            parentId: 'missing-job',
            names: { vi: 'Kỵ sĩ', en: 'Knight' },
            skillIds: ['missing-skill'],
          },
        ],
        campaign: [
          { id: 'stage-one', order: 1, monsterIds: ['missing-monster'] },
        ],
      }),
    ).toThrow(/Unknown monster/)
  })
})
describe('client foundations', () => {
  it('permits only the specified scene transitions', () => {
    expect(new Set(Object.values(SCENES)).size).toBe(7)
    expect(canNavigate(SCENES.login, SCENES.activities)).toBe(true)
    expect(canNavigate(SCENES.menu, SCENES.activities)).toBe(true)
    expect(canNavigate(SCENES.activities, SCENES.boot)).toBe(false)
    expect(canNavigate(SCENES.boot, SCENES.preload)).toBe(true)
    expect(canNavigate(SCENES.preload, SCENES.login)).toBe(true)
    expect(canNavigate(SCENES.login, SCENES.world)).toBe(false)
    expect(canNavigate(SCENES.menu, SCENES.world)).toBe(true)
    expect(canNavigate(SCENES.world, SCENES.menu)).toBe(true)
  })
  it('round trips isometric coordinates', () => {
    const { x, y } = toIsometric(7, -3, 64, 32)
    expect(fromIsometric(x, y, 64, 32)).toEqual({ col: 7, row: -3 })
  })
  it('uses the same text keys in both locales', () => {
    expect(Object.keys(strings.en)).toEqual(Object.keys(strings.vi))
  })
  it('defines the complete 42-class GDD job tree mapped to F–SSS tiers', () => {
    expect(JOB_TREE).toHaveLength(6)
    const totalJobs = JOB_TREE.reduce(
      (sum, base) =>
        sum + 1 + base.branches.reduce((bSum, br) => bSum + br.steps.length, 0),
      0,
    )
    expect(totalJobs).toBe(42)
    expect(rankRequiredJobTier('D')).toBe(1)
    expect(rankRequiredJobTier('B')).toBe(2)
    expect(rankRequiredJobTier('S')).toBe(3)
    expect(rankRequiredJobTier('SSS')).toBe(4)
    expect(resolveJobNode('swordsman', 4, 0, 'vi').title).toBe('Kiếm Thánh')
    expect(resolveJobNode('swordsman', 4, 1, 'en').title).toBe('Paladin')
  })
})

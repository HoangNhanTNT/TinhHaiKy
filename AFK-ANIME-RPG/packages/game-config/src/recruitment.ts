import type { HeroRank, JobTier, RecruitmentRules } from '@afk/shared-types'
import { recruitmentRules } from '@afk/shared-validation'
import input from './recruitment.json'

export const recruitment: RecruitmentRules = recruitmentRules.parse(input)

export function recruitmentPreview() {
  const banners = recruitment.banners.map(({ weights, ...banner }) => {
    const ratesByJob: Partial<
      Record<JobTier, { rank: HeroRank; basisPoints: number }[]>
    > = {}
    for (const tier of [1, 2, 3, 4] as const) {
      const cap = recruitment.ranks.indexOf(recruitment.jobCaps[tier])
      const denominator = weights
        .slice(0, cap + 1)
        .reduce((sum, value) => sum + value, 0)
      const raw = weights.map((weight, index) =>
        index <= cap ? (weight * 10000) / denominator : 0,
      )
      const rates = raw.map(Math.floor)
      const descending = raw
        .map((value, index) => ({ index, remainder: value - rates[index] }))
        .sort((a, b) => b.remainder - a.remainder)
      const remainder = 10000 - rates.reduce((sum, value) => sum + value, 0)
      for (const entry of descending.slice(0, remainder)) rates[entry.index]++
      ratesByJob[tier] = recruitment.ranks.map((rank, index) => ({
        rank,
        basisPoints: rates[index],
      }))
    }
    return {
      ...banner,
      ratesByJob: ratesByJob as Record<
        JobTier,
        { rank: HeroRank; basisPoints: number }[]
      >,
    }
  })
  return {
    version: recruitment.version,
    channel: recruitment.channel,
    enabled: recruitment.enabled,
    ranks: recruitment.ranks,
    promotion: recruitment.promotion,
    jobCaps: recruitment.jobCaps,
    banners,
  }
}

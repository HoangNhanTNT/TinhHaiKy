import { afkRules } from '@afk/game-config'
import type { AfkChest } from '@afk/shared-types'

interface Milestone {
  stage: number
  finishedAt: Date | null
}
interface LastClaim {
  claimedAt: Date
  goldRemainder: number
  experienceRemainder: number
}
const minute = 60_000
function rates(stage: number) {
  return {
    goldPerMinute: stage
      ? afkRules.goldBase + stage * afkRules.goldPerStage
      : 0,
    experiencePerMinute: stage
      ? afkRules.experienceBase + stage * afkRules.experiencePerStage
      : 0,
  }
}

// Only first-clear records, in stage order, can change the earning rate.
export function accrue(
  milestones: Milestone[],
  last: LastClaim | null,
  now: number,
) {
  const stage = milestones.at(-1)?.stage ?? 0
  const start =
    last?.claimedAt.getTime() ?? milestones[0]?.finishedAt?.getTime() ?? null
  const elapsedMs =
    start === null ? 0 : Math.max(0, Math.min(afkRules.capMs, now - start))
  const end = (start ?? now) + elapsedMs
  let goldUnits = last?.goldRemainder ?? 0
  let experienceUnits = last?.experienceRemainder ?? 0
  for (let i = 0; start !== null && i < milestones.length; i++) {
    const at = milestones[i].finishedAt
    if (!at) continue
    const next = milestones[i + 1]?.finishedAt?.getTime() ?? end
    const duration = Math.max(
      0,
      Math.min(next, end) - Math.max(start, at.getTime()),
    )
    const rate = rates(milestones[i].stage)
    goldUnits += duration * rate.goldPerMinute
    experienceUnits += duration * rate.experiencePerMinute
  }
  const chest: AfkChest = {
    stage,
    periodStart: start,
    elapsedMs,
    capMs: afkRules.capMs,
    ...rates(stage),
    gold: Math.floor(goldUnits / minute),
    experience: Math.floor(experienceUnits / minute),
  }
  return {
    chest,
    goldRemainder: goldUnits % minute,
    experienceRemainder: experienceUnits % minute,
  }
}

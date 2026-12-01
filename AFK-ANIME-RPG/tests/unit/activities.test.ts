import { describe, expect, it } from 'vitest'
import {
  BayCombat,
  TIER_UNLOCKS,
  activityEncounter,
  allowedActivity,
  emptyActivity,
  settleActivity,
  replayActivity,
} from '../../packages/shared-utils/src'
import type { ActivityKind } from '../../packages/shared-utils/src'
const team = [0, 1, 2, 3, 4, 5]
function battle(kind: ActivityKind, level: number, cleared: number) {
  const model = new BayCombat(1, team, activityEncounter(kind, level, cleared))
  model.command('auto', 1)
  while (model.status === 'fighting') model.step()
  return model
}
describe('Tower and material dungeons', () => {
  it('climbs all 500 floors in sequence with a boss on each tenth floor', () => {
    let state = emptyActivity()
    for (let level = 1; level <= 500; level++) {
      expect(allowedActivity('tower', level + 1, state.towerCleared)).toBe(
        false,
      )
      expect(allowedActivity('tower', level, state.towerCleared)).toBe(true)
      const model = battle('tower', level, state.towerCleared)
      expect(model.encounter?.groups.flat().includes('warden')).toBe(
        level % 10 === 0,
      )
      expect(model.status, 'Floor ' + level).toBe('victory')
      state = settleActivity('tower', level, true, state).progress
      expect(settleActivity('tower', level, true, state).reward.gold).toBe(0)
    }
    expect(state.towerCleared).toBe(500)
    expect(allowedActivity('tower', 501, 500)).toBe(false)
  }, 30000)
  it('unlocks 30 repeatable material encounters and reproduces their outcomes', () => {
    for (const kind of ['archive', 'forge', 'vault'] as const)
      for (let i = 0; i < TIER_UNLOCKS.length; i++) {
        const cleared = TIER_UNLOCKS[i],
          level = i + 1
        expect(allowedActivity(kind, level, cleared)).toBe(true)
        if (i) expect(allowedActivity(kind, level, cleared - 1)).toBe(false)
        const model = battle(kind, level, cleared)
        expect(model.status).toBe('victory')
        const copy = new BayCombat(
          1,
          team,
          activityEncounter(kind, level, cleared),
        )
        expect(replayActivity(copy, model.tick, [[0, 'auto', 1]])).toBe(true)
        const result = settleActivity(kind, level, true, emptyActivity())
        expect(
          result.reward[
            kind === 'archive'
              ? 'expBooks'
              : kind === 'forge'
                ? 'rankBooks'
                : 'gold'
          ],
        ).toBeGreaterThan(0)
        expect(
          settleActivity(kind, level, false, emptyActivity()).progress,
        ).toEqual(emptyActivity())
      }
  })
})

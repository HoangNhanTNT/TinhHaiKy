import { describe, expect, it } from 'vitest'
import { BayCombat } from '../../apps/game-client/src/bay-combat'
import { bayStages, waves } from '../../packages/shared-utils/dist'
import { originalFormation } from '../../apps/game-client/src/bay-data'

function finish(stage: number, interrupt: boolean) {
  const battle = new BayCombat(stage, originalFormation)
  let atWarning = false
  for (let tick = 0; tick < 2800 && battle.status === 'fighting'; tick++) {
    if (battle.castLeft > 0 && interrupt && battle.allies[1].rage === 100) {
      atWarning = battle.use(1) || atWarning
    }
    battle.step()
  }
  return { battle, atWarning }
}
describe('Blackwater Bay', () => {
  it('all fifteen stages are playable using the same simulation as the server', () => {
    expect(bayStages).toHaveLength(15)
    expect(waves).toHaveLength(15)
    for (let stage = 1; stage <= 15; stage++) {
      const m = new BayCombat(stage, originalFormation)
      m.command('auto', 1)
      while (m.status === 'fighting') m.step()
      expect(m.status, 'stage ' + stage).toBe('victory')
    }
  })
  it.each([1, 2, 3, 4, 5])(
    'six heroes can clear stage %i with autonomous attacks',
    (stage) => {
      const { battle } = finish(stage, false)
      expect(battle.status).toBe('victory')
      expect(battle.allies).toHaveLength(6)
    },
  )
  it('a saved Guard Break cancels a real sweep and spends rage', () => {
    const held = finish(5, true)
    const missed = finish(5, false).battle
    expect(held.atWarning).toBe(true)
    expect(held.battle.interrupts).toBeGreaterThan(0)
    expect(held.battle.sweeps).toBeLessThan(missed.sweeps)
    expect(
      held.battle.allies.reduce((sum, u) => sum + u.hp, 0),
    ).toBeGreaterThan(missed.allies.reduce((sum, u) => sum + u.hp, 0))
  })
  it('rejects insufficient rage and an ultimate after defeat', () => {
    const battle = new BayCombat(3, originalFormation)
    expect(battle.use(1)).toBe(false)
    battle.allies.forEach((unit) => {
      unit.hp = 0
    })
    battle.step()
    expect(battle.status).toBe('defeat')
    expect(battle.use(1)).toBe(false)
  })
})

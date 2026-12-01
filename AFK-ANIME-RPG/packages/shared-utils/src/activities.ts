import { BayCombat, type BayCommand, type Encounter } from './bay-combat'
import type { EnemyKind } from './bay-rules'

export const TOWER_LIMIT = 500
export const TIER_UNLOCKS = [
  0, 10, 25, 50, 100, 150, 225, 300, 400, 500,
] as const
export const activityKinds = ['tower', 'archive', 'forge', 'vault'] as const
export type ActivityKind = (typeof activityKinds)[number]
export interface ActivityWallet {
  gold: number
  expBooks: number
  rankBooks: number
}
export interface ActivityProgress extends ActivityWallet {
  towerCleared: number
}
export interface ActivityReceipt {
  victory: boolean
  reward: ActivityWallet
  progress: ActivityProgress
}
export const emptyActivity = (): ActivityProgress => ({
  towerCleared: 0,
  gold: 0,
  expBooks: 0,
  rankBooks: 0,
})
export function allowedActivity(
  kind: ActivityKind,
  level: number,
  cleared: number,
) {
  if (!Number.isInteger(level) || level < 1) return false
  return kind === 'tower'
    ? level <= TOWER_LIMIT && level <= cleared + 1
    : level <= TIER_UNLOCKS.length && cleared >= TIER_UNLOCKS[level - 1]
}
export function activityLoot(
  kind: ActivityKind,
  level: number,
): ActivityWallet {
  const boss = level % 10 === 0
  return {
    gold:
      kind === 'vault' ? 260 * level : kind === 'tower' ? 50 + level * 6 : 0,
    expBooks:
      kind === 'archive'
        ? 3 + level * 2
        : kind === 'tower'
          ? 1 + Math.floor(level / 25)
          : 0,
    rankBooks:
      kind === 'forge'
        ? 1 + level
        : kind === 'tower' && boss
          ? 2 + level / 10
          : 0,
  }
}
export function settleActivity(
  kind: ActivityKind,
  level: number,
  won: boolean,
  state: ActivityProgress,
): ActivityReceipt {
  const first = kind !== 'tower' || level === state.towerCleared + 1
  const reward =
    won && first
      ? activityLoot(kind, level)
      : { gold: 0, expBooks: 0, rankBooks: 0 }
  const progress = {
    towerCleared: won && kind === 'tower' && first ? level : state.towerCleared,
    gold: state.gold + reward.gold,
    expBooks: state.expBooks + reward.expBooks,
    rankBooks: state.rankBooks + reward.rankBooks,
  }
  return { victory: won, reward, progress }
}
export function activityEncounter(
  kind: ActivityKind,
  level: number,
  cleared: number,
): Encounter {
  const boss = kind === 'tower' ? level % 10 === 0 : level % 5 === 0
  const difficulty = kind === 'tower' ? level : TIER_UNLOCKS[level - 1] + 1
  const rank = 1 + Math.min(cleared, difficulty) * 0.009
  const enemyScale = 1 + difficulty * 0.009
  const packs: EnemyKind[][] = [
    ['raider', 'gunner', 'raider'],
    ['raider', 'diver', 'gunner'],
    ['gunner', 'raider', 'gunner', 'raider'],
  ]
  const pack: EnemyKind[] =
    kind === 'archive'
      ? ['gunner', 'raider', 'gunner']
      : kind === 'forge'
        ? ['raider', 'diver', 'raider']
        : kind === 'vault'
          ? ['diver', 'gunner', 'diver']
          : packs[(level - 1) % packs.length]
  const groups: EnemyKind[][] = [pack]
  if (boss) groups.push(['warden', 'raider'])
  else if (difficulty > 25 && level % 3 === 0)
    groups.push(['gunner', 'diver', 'raider'])
  return {
    groups,
    allyScale: rank,
    enemyHp: enemyScale * (0.87 + Math.min(0.42, difficulty * 0.002)),
    enemyAttack: enemyScale * (0.85 + Math.min(0.23, difficulty * 0.0016)),
  }
}
export function replayActivity(
  model: BayCombat,
  ticks: number,
  commands: BayCommand[],
) {
  let i = 0
  while (model.tick < ticks && model.status === 'fighting') {
    while (i < commands.length && commands[i][0] === model.tick) {
      const [, command, value] = commands[i++]
      model.command(command, value)
    }
    model.step()
  }
  return (
    i === commands.length && model.tick === ticks && model.status !== 'fighting'
  )
}

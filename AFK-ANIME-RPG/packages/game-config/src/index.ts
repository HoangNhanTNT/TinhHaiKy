import type { GameConfig } from '@afk/shared-types'
import { gameConfig } from '@afk/shared-validation'
import input from './default.json'

export function validateConfig(value: unknown): GameConfig {
  return gameConfig.parse(value)
}
export const defaultConfig = validateConfig(input)
export { default as evolutionGrades } from './evolution-grades.json'
export { recruitment, recruitmentPreview } from './recruitment'

export const afkRules = {
  capMs: 8 * 60 * 60 * 1000,
  goldBase: 12,
  goldPerStage: 3,
  experienceBase: 2,
  experiencePerStage: 1,
} as const

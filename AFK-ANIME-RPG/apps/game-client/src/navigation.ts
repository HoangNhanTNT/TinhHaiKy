export const SCENES = {
  activities: 'ActivitiesScene',
  bay: 'BayScene',
  boot: 'BootScene',
  preload: 'PreloadScene',
  login: 'LoginScene',
  menu: 'MainMenuScene',
  world: 'GameWorldScene',
} as const
export type SceneName = (typeof SCENES)[keyof typeof SCENES]
const edges: Record<SceneName, SceneName[]> = {
  BootScene: ['PreloadScene'],
  PreloadScene: ['LoginScene'],
  LoginScene: ['MainMenuScene', 'BayScene','ActivitiesScene'],
  MainMenuScene: ['GameWorldScene', 'LoginScene', 'BayScene','ActivitiesScene'],
  ActivitiesScene: ['LoginScene','MainMenuScene'],
  BayScene: ['LoginScene', 'MainMenuScene'],
  GameWorldScene: ['MainMenuScene', 'LoginScene'],
}
export const canNavigate = (from: SceneName, to: SceneName) =>
  edges[from].includes(to)

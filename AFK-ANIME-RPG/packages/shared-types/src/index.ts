export type Id = string
export type Locale = 'vi' | 'en'
export type Gender = 'male' | 'female'
export type JobTier = 1 | 2 | 3 | 4
export type JobBranch = 0 | 1
export type SessionKind = 'PLAYER' | 'ADMIN'
export type BattleSpeed = 1 | 2 | 3
export type HeroRank = 'F' | 'E' | 'D' | 'C' | 'B' | 'A' | 'S' | 'SS' | 'SSS'
export type BannerId = 'standard' | 'event'
export interface PromotionRule {
  rank: HeroRank
  level: number | null
  quest: boolean
  job4Challenge: boolean
}
export interface RecruitmentBanner {
  id: BannerId
  cost: number
  guarantee: number
}
export interface RecruitmentRules {
  version: string
  channel: 'development' | 'release'
  enabled: false
  ranks: HeroRank[]
  promotion: PromotionRule[]
  jobCaps: Record<JobTier, HeroRank>
  banners: Array<RecruitmentBanner & { weights: number[] }>
}
export type RecruitmentPreview = Omit<RecruitmentRules, 'banners'> & {
  banners: Array<
    RecruitmentBanner & {
      ratesByJob: Record<JobTier, { rank: HeroRank; basisPoints: number }[]>
    }
  >
}
export type LocalText = Record<Locale, string>
export type FormationSlots = [
  Id | null,
  Id | null,
  Id | null,
  Id | null,
  Id | null,
  Id | null,
]
export interface Player {
  id: Id
  accountId: Id
  serverId: Id
}
export interface Hero {
  id: Id
  jobId: Id
  level: number
}
export interface MainCharacter extends Hero {
  name: string
  gender: Gender
  playerId: Id
}
export interface HeroFormation {
  playerId: Id
  mainCharacterId: Id
  slots: FormationSlots
}
export interface JobClass {
  id: Id
  names: LocalText
  tier: JobTier
  parentId?: Id
  skillIds: Id[]
}
export interface Skill {
  id: Id
  names: LocalText
}
export interface Monster {
  id: Id
  names: LocalText
}
export interface Item {
  id: Id
  names: LocalText
}
export interface Equipment {
  id: Id
  itemId: Id
  heroId: Id | null
}
export interface CampaignStage {
  id: Id
  order: number
  monsterIds: Id[]
}
export interface BattleSession {
  id: Id
  playerId: Id
  stageId: Id
  status: 'pending' | 'running' | 'finished'
}
export type BattleCommand =
  | { type: 'select-target'; battleId: Id; targetId: Id }
  | { type: 'activate-ultimate'; battleId: Id; heroId: Id }
  | { type: 'set-speed'; battleId: Id; speed: BattleSpeed }
export type BattleEvent =
  | { type: 'started'; battleId: Id }
  | { type: 'finished'; battleId: Id; result: 'victory' | 'defeat' }
export interface AFKReward {
  experience: number
  gold: number
  itemIds: Id[]
}
export type ConfigCategory =
  | 'heroes'
  | 'maps'
  | 'combat'
  | 'ai'
  | 'afk'
  | 'equipment'
  | 'summon'
  | 'events'
  | 'localization'
export interface GameConfig {
  version: string
  channel: 'development' | 'release'
  jobs: JobClass[]
  skills: Skill[]
  monsters: Monster[]
  items: Item[]
  campaign: CampaignStage[]
  reserved: Record<ConfigCategory, Record<string, unknown>>
}
export interface PublicUser {
  id: Id
  email: string
}
export interface AdminProfile extends PublicUser {
  displayName: string
  roles: string[]
  permissions: string[]
}
export interface AuthResult {
  accessToken: string
  user: PublicUser | AdminProfile
}
export interface HealthReport {
  status: 'ok' | 'degraded'
  database: 'up' | 'down'
  redis: 'up' | 'down'
  version: string
}
export type ApiResponse<T> =
  | { data: T }
  | { error: { code: string; message: string } }

export interface AfkChest {
  stage: number
  periodStart: number | null
  elapsedMs: number
  capMs: number
  gold: number
  experience: number
  goldPerMinute: number
  experiencePerMinute: number
}
export interface AfkSettlement {
  chest: AfkChest
  reward: { gold: number; experience: number }
  wallet: { gold: number; experience: number }
}

export interface OnlineHeroRecord {
  heroId: string
  evolution: number
  fragments: number
  pulls: number
}

export interface OnlineRollItem {
  id: string
  rank: HeroRank
  level: number
  isNew: boolean
  fragments: number
}

export interface OnlineRollRecord {
  id: string
  banner: BannerId
  jobTier: JobTier
  count: number
  pityBefore: number
  pityAfter: number
  heroes: OnlineRollItem[]
  createdAt: string
}

export interface OnlineQuestStatus {
  key: 'bay-5' | 'tower-1' | 'recruit-1' | 'arena-1' | 'boss-1'
  progress: number
  target: number
  rewardDiamonds: number
  rewardGold: number
  rewardTickets: number
  claimed: boolean
}

export interface OnlineProfile {
  accountId: string
  displayName: string
  heroGender: Gender
  jobId: string
  jobTier: JobTier
  jobBranch: JobBranch
  heroRank: HeroRank
  level: number
  levelExp: number
  levelNext: number
  power: number
  gold: number
  experience: number
  diamonds: number
  expBooks: number
  rankBooks: number
  starShards: number
  tickets: number
  pity: number
  stamina: number
  staminaLimit: number
  bayClears: number
  towerCleared: number
  arenaRating: number
  arenaWins: number
  arenaLosses: number
  formation: number[]
  heroes: OnlineHeroRecord[]
  rollHistory: OnlineRollRecord[]
  quests: OnlineQuestStatus[]
}

export interface OnlinePlayerSummary {
  accountId: string
  displayName: string
  heroRank: HeroRank
  jobTier: JobTier
  level: number
  power: number
  arenaRating: number
  location: string
}

export interface ArenaOpponent {
  accountId: string
  displayName: string
  heroRank: HeroRank
  jobTier: JobTier
  level: number
  power: number
  arenaRating: number
  arenaWins: number
  arenaLosses: number
  online: boolean
  self: boolean
}

export interface ArenaMatchRecord {
  id: string
  opponentName: string
  opponentRank: HeroRank
  won: boolean
  ratingDelta: number
  challengerPower: number
  defenderPower: number
  createdAt: string
}

export interface WorldBossContributor {
  accountId: string
  displayName: string
  heroRank: HeroRank
  damage: number
  hits: number
  self: boolean
}

export interface WorldBossSnapshot {
  season: number
  name: string
  hp: number
  maxHp: number
  myDamage: number
  myHits: number
  contributors: WorldBossContributor[]
}

export interface HarborChatItem {
  id: string
  accountId: string
  senderName: string
  senderRank: HeroRank
  text: string
  createdAt: string
}

export interface DuelInvitePayload {
  inviteId: string
  fromAccountId: string
  fromName: string
  fromRank: HeroRank
  fromPower: number
}

export interface DuelResultPayload {
  matchId: string
  winnerAccountId: string
  winnerName: string
  loserName: string
  challengerPower: number
  defenderPower: number
  ratingDelta: number
  summary: string
}

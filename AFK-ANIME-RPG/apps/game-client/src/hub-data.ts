import { bayStages } from '@afk/shared-utils'
import type { OnlineQuestStatus } from '@afk/shared-types'
type Local = readonly [string, string]
export type { Local }

export const STARTER_JOBS = [
  { id: 'swordsman', name: ['Kiếm sĩ', 'Swordsman'] },
  { id: 'fighter', name: ['Đấu sĩ', 'Fighter'] },
  { id: 'rogue', name: ['Thích khách', 'Rogue'] },
  { id: 'mage', name: ['Pháp sư', 'Mage'] },
  { id: 'archer', name: ['Cung thủ', 'Archer'] },
  { id: 'priest', name: ['Tu sĩ', 'Priest'] },
] as const

export const team = [
  {
    name: 'Hải Lam',
    job: ['Kiếm sư', 'Swordmaster'],
    art: 'swordsman-female.png',
    skillIcon: 'swordsman-ult.webp',
    skill: ['Liệt Trảm', 'Crescent Slash'],
    power: 7860,
  },
  {
    name: 'Kael',
    job: ['Đấu sĩ', 'Fighter'],
    art: 'kael.webp',
    skillIcon: 'kael-ult.webp',
    skill: ['Phá Thế', 'Guard Break'],
    power: 4850,
  },
  {
    name: 'Sable',
    job: ['Thích khách', 'Rogue'],
    art: 'sable.webp',
    skillIcon: 'sable-ult.webp',
    skill: ['Ảnh Kích', 'Shadow Strike'],
    power: 2980,
  },
  {
    name: 'Orin',
    job: ['Pháp sư', 'Mage'],
    art: 'orin.webp',
    skillIcon: 'orin-ult.webp',
    skill: ['Tinh Lạc', 'Starfall'],
    power: 4230,
  },
  {
    name: 'Nera',
    job: ['Cung thủ', 'Archer'],
    art: 'nera.webp',
    skillIcon: 'nera-ult.webp',
    skill: ['Xuyên Vân', 'Piercing Shot'],
    power: 2960,
  },
  {
    name: 'Lyra',
    job: ['Tu sĩ', 'Priest'],
    art: 'lyra.webp',
    skillIcon: 'lyra-ult.webp',
    skill: ['Thủy Ân', 'Tidal Grace'],
    power: 1980,
  },
] as const

export const regions = [
  {
    id: 'harbor',
    label: ['Vịnh Triều Đen', 'Blackwater Bay'],
    unlock: 0,
    place: [20, 66],
    stages: bayStages,
  },
  {
    id: 'woods',
    label: ['Rừng Sương Mù', 'Mistwood'],
    unlock: 15,
    place: [53, 43],
    stages: [
      {
        name: ['Lối Mòn Cổ', 'Oldwood Trail'],
        power: 27400,
        gold: 4900,
        first: 45,
      },
      {
        name: ['Tàn Tích Rễ Cây', 'Rootbound Ruins'],
        power: 35500,
        gold: 8900,
        first: 130,
        boss: true,
      },
    ],
  },
  {
    id: 'veil',
    label: ['Dãy Hắc Vân', 'Nightveil Range'],
    unlock: 17,
    place: [82, 22],
    stages: [
      {
        name: ['Cổng Hắc Vân', 'Nightveil Gate'],
        power: 41000,
        gold: 9200,
        first: 150,
        boss: true,
      },
    ],
  },
] as const satisfies ReadonlyArray<{
  id: string
  label: Local
  unlock: number
  place: readonly [number, number]
  stages: ReadonlyArray<{
    name: Local
    power: number
    gold: number
    first: number
    boss?: boolean
  }>
}>

export const QUEST_LABELS: Record<OnlineQuestStatus['key'], Local> = {
  'bay-5': ['Vượt 5 ải chiến dịch Vịnh Triều Đen', 'Clear 5 Blackwater Bay stages'],
  'tower-1': ['Chinh phục ít nhất 1 tầng Tháp Bóng Tối', 'Clear at least 1 Tower of Darkness floor'],
  'recruit-1': ['Chiêu mộ tướng tại Thương Hội hôm nay', 'Recruit a hero at the Merchant Guild today'],
  'arena-1': ['Tham chiến Đấu Trường PvP hôm nay', 'Fight a PvP Arena match today'],
  'boss-1': ['Tấn công Boss Thế Giới hôm nay', 'Attack the World Boss today'],
}

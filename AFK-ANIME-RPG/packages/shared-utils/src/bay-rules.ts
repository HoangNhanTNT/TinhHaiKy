export type EnemyKind = 'raider' | 'gunner' | 'diver' | 'warden'
export const enemies = {
  raider: {
    name: ['Hải tặc', 'Raider'],
    hp: 285,
    atk: 16,
    range: 11,
    icon: '⚔',
  },
  gunner: {
    name: ['Tay nỏ', 'Arbalist'],
    hp: 220,
    atk: 21,
    range: 39,
    icon: '➶',
  },
  diver: {
    name: ['Kẻ tập kích', 'Ambusher'],
    hp: 295,
    atk: 22,
    range: 11,
    icon: '✧',
  },
  warden: {
    name: ['Hộ Vệ', 'Warden'],
    hp: 1970,
    atk: 28,
    range: 15,
    icon: '⚓',
  },
} as const
export const heroes = [
  {
    icon: '⚔',
    hp: 590,
    atk: 24,
    range: 11,
    color: 0xffdc89,
    skill: ['Liệt Trảm', 'Crescent Slash'],
  },
  {
    icon: '✊',
    hp: 730,
    atk: 18,
    range: 10,
    color: 0xffa96f,
    skill: ['Phá Thế', 'Guard Break'],
  },
  {
    icon: '✧',
    hp: 405,
    atk: 22,
    range: 12,
    color: 0xd8a4ff,
    skill: ['Ảnh Kích', 'Shadow Strike'],
  },
  {
    icon: '✦',
    hp: 380,
    atk: 22,
    range: 39,
    color: 0x9fb7ff,
    skill: ['Tinh Lạc', 'Starfall'],
  },
  {
    icon: '➶',
    hp: 420,
    atk: 24,
    range: 42,
    color: 0xadeda9,
    skill: ['Xuyên Vân', 'Piercing Shot'],
  },
  {
    icon: '✚',
    hp: 410,
    atk: 16,
    range: 36,
    color: 0x91e8e0,
    skill: ['Thủy Ân', 'Tidal Grace'],
  },
] as const
export const waves: EnemyKind[][][] = [
  [['raider', 'raider', 'raider']],
  [['raider', 'raider', 'gunner', 'gunner']],
  [['diver', 'raider', 'gunner', 'diver']],
  [
    ['raider', 'gunner', 'raider'],
    ['diver', 'raider', 'gunner'],
  ],
  [['raider', 'raider', 'gunner'], ['warden']],
  [
    ['gunner', 'raider', 'gunner', 'diver'],
    ['gunner', 'gunner', 'raider'],
  ],
  [
    ['diver', 'diver', 'gunner'],
    ['raider', 'gunner', 'diver'],
  ],
  [
    ['raider', 'raider', 'gunner', 'gunner'],
    ['diver', 'raider', 'gunner', 'raider'],
  ],
  [
    ['gunner', 'diver', 'gunner'],
    ['raider', 'diver'],
    ['gunner', 'gunner'],
  ],
  [
    ['raider', 'gunner', 'diver'],
    ['warden', 'raider'],
  ],
  [
    ['diver', 'gunner', 'raider', 'diver'],
    ['gunner', 'gunner', 'raider'],
  ],
  [
    ['raider', 'gunner', 'raider'],
    ['diver', 'diver', 'gunner'],
    ['raider', 'gunner'],
  ],
  [
    ['gunner', 'gunner', 'raider', 'raider'],
    ['diver', 'raider', 'diver', 'gunner'],
  ],
  [
    ['diver', 'gunner', 'raider'],
    ['raider', 'gunner', 'gunner'],
    ['diver', 'gunner', 'raider'],
  ],
  [
    ['diver', 'raider', 'gunner'],
    ['raider', 'gunner'],
    ['warden', 'gunner'],
  ],
]

export interface BayStage {
  name: readonly [string, string]
  power: number
  gold: number
  first: number
  boss?: boolean
  exp: number
}
export const bayStages: BayStage[] = (
  [
    {
      name: ['Bến Hải Đăng', 'Beacon Dock'],
      power: 9500,
      gold: 3200,
      first: 30,
    },
    {
      name: ['Bãi đá Thủy Triều', 'Tidecut Shoal'],
      power: 12300,
      gold: 3600,
      first: 30,
    },
    {
      name: ['Cảng Đổ Nát', 'Sunken Wharf'],
      power: 15100,
      gold: 3900,
      first: 35,
    },
    {
      name: ['Đảo Gió Đông', 'Eastwind Isle'],
      power: 19200,
      gold: 4200,
      first: 35,
    },
    {
      name: ['Hộ Vệ Vực Sâu', 'Abyssal Warden'],
      power: 23600,
      gold: 7800,
      first: 100,
      boss: true,
    },
    {
      name: ['Xưởng Đóng Tàu', 'Shipwright Yard'],
      power: 26500,
      gold: 6900,
      first: 51,
    },
    {
      name: ['Lạch Sương Trắng', 'Whitefog Inlet'],
      power: 28500,
      gold: 7300,
      first: 52,
    },
    {
      name: ['Pháo Đài Cát', 'Sand Fort'],
      power: 30500,
      gold: 7700,
      first: 53,
    },
    {
      name: ['Luồng Nước Xiết', 'Riptide Channel'],
      power: 32500,
      gold: 8100,
      first: 54,
    },
    {
      name: ['Cửa Thành San Hô', 'Coral Gate'],
      power: 34500,
      gold: 8500,
      first: 150,
      boss: true,
    },
    {
      name: ['Bến Tàu Ma', 'Ghost Wharf'],
      power: 36500,
      gold: 8900,
      first: 56,
    },
    {
      name: ['Rạn Đá Ngầm', 'Hidden Reef'],
      power: 38500,
      gold: 9300,
      first: 57,
    },
    {
      name: ['Đầm Sao Rơi', 'Starfall Lagoon'],
      power: 40500,
      gold: 9700,
      first: 58,
    },
    {
      name: ['Eo Biển Bão Tố', 'Storm Strait'],
      power: 42500,
      gold: 10100,
      first: 59,
    },
    {
      name: ['Vương Tọa Hắc Triều', 'Blacktide Throne'],
      power: 44500,
      gold: 10500,
      first: 150,
      boss: true,
    },
  ] as const
).map((stage, i) => ({
  ...stage,
  exp: 120 + (i + 1) * 35 + ('boss' in stage ? 180 : 0),
}))

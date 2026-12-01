type Locale = 'vi' | 'en'
type JobTier = 1 | 2 | 3 | 4
type JobBranch = 0 | 1
type HeroRank = 'F' | 'E' | 'D' | 'C' | 'B' | 'A' | 'S' | 'SS' | 'SSS'

export type BaseJobId = 'swordsman' | 'fighter' | 'mage' | 'priest' | 'archer' | 'rogue'

export interface JobStepDef {
  tier: JobTier
  rankBand: readonly HeroRank[]
  id: string
  names: Record<Locale, string>
  technique: Record<Locale, string>
}

export interface JobBranchDef {
  branch: JobBranch
  names: Record<Locale, string>
  steps: readonly [JobStepDef, JobStepDef, JobStepDef]
}

export interface BaseJobTreeDef {
  id: BaseJobId
  role: Record<Locale, string>
  names: Record<Locale, string>
  technique: Record<Locale, string>
  rankBand: readonly HeroRank[]
  branches: readonly [JobBranchDef, JobBranchDef]
}

export interface JobTierBandSpec {
  tier: JobTier
  ranks: readonly HeroRank[]
  cap: HeroRank
  bandLabel: string
  promoteGoldCost: number
}

export const JOB_TIER_BANDS: Record<JobTier, JobTierBandSpec> = {
  1: { tier: 1, ranks: ['F', 'E', 'D'], cap: 'D', bandLabel: 'F – D', promoteGoldCost: 0 },
  2: { tier: 2, ranks: ['C', 'B'], cap: 'B', bandLabel: 'C – B', promoteGoldCost: 1500 },
  3: { tier: 3, ranks: ['A', 'S'], cap: 'S', bandLabel: 'A – S', promoteGoldCost: 3000 },
  4: { tier: 4, ranks: ['SS', 'SSS'], cap: 'SSS', bandLabel: 'SS – SSS', promoteGoldCost: 4500 },
}

export const RANK_REQUIRED_JOB_TIER: Record<HeroRank, JobTier> = {
  F: 1,
  E: 1,
  D: 1,
  C: 2,
  B: 2,
  A: 3,
  S: 3,
  SS: 4,
  SSS: 4,
}

export function rankRequiredJobTier(rank: HeroRank): JobTier {
  return RANK_REQUIRED_JOB_TIER[rank] ?? 1
}

export const JOB_TREE: readonly BaseJobTreeDef[] = [
  {
    id: 'swordsman',
    role: { vi: 'Tiên phong', en: 'Vanguard' },
    names: { vi: 'Kiếm Sĩ', en: 'Swordsman' },
    technique: { vi: 'Trảm kích', en: 'Slash' },
    rankBand: ['F', 'E', 'D'],
    branches: [
      {
        branch: 0,
        names: { vi: 'Nhánh Kiếm Đạo', en: 'Blade Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'swordmaster',
            names: { vi: 'Kiếm Sư', en: 'Swordmaster' },
            technique: { vi: 'Kiếm khí', en: 'Aura Slash' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'blade-master',
            names: { vi: 'Kiếm Tông', en: 'Blade Master' },
            technique: { vi: 'Song trảm', en: 'Twin Cleave' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'sword-saint',
            names: { vi: 'Kiếm Thánh', en: 'Sword Saint' },
            technique: { vi: 'Thiên kiếm', en: 'Celestial Blade' },
          },
        ],
      },
      {
        branch: 1,
        names: { vi: 'Nhánh Thánh Vệ', en: 'Aegis Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'knight',
            names: { vi: 'Hiệp Sĩ', en: 'Knight' },
            technique: { vi: 'Hộ thuẫn', en: 'Shield Wall' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'crusader',
            names: { vi: 'Thánh Kỵ Sĩ', en: 'Crusader' },
            technique: { vi: 'Thánh giáp', en: 'Holy Aegis' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'paladin',
            names: { vi: 'Thánh Điện Kỵ Sĩ', en: 'Paladin' },
            technique: { vi: 'Bất khuất', en: 'Unbroken Vow' },
          },
        ],
      },
    ],
  },
  {
    id: 'fighter',
    role: { vi: 'Đấu sĩ', en: 'Brawler' },
    names: { vi: 'Đấu Sĩ', en: 'Fighter' },
    technique: { vi: 'Chấn kích', en: 'Shockwave' },
    rankBand: ['F', 'E', 'D'],
    branches: [
      {
        branch: 0,
        names: { vi: 'Nhánh Cuồng Chiến', en: 'Fury Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'berserker',
            names: { vi: 'Cuồng Chiến Sĩ', en: 'Berserker' },
            technique: { vi: 'Cuồng chiến', en: 'Blood Frenzy' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'warlord',
            names: { vi: 'Chiến Tướng', en: 'Warlord' },
            technique: { vi: 'Nộ kích', en: 'Wrath Impact' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'warbringer',
            names: { vi: 'Chiến Thần', en: 'Warbringer' },
            technique: { vi: 'Thiên nộ', en: 'Titan Breaker' },
          },
        ],
      },
      {
        branch: 1,
        names: { vi: 'Nhánh Long Kỵ', en: 'Dragon Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'dragoon',
            names: { vi: 'Long Thương Thủ', en: 'Dragoon' },
            technique: { vi: 'Long kích', en: 'Dragon Thrust' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'dragon-knight',
            names: { vi: 'Long Kỵ Sĩ', en: 'Dragon Knight' },
            technique: { vi: 'Long hỏa', en: 'Wyrmfire' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'dragon-lord',
            names: { vi: 'Long Tôn', en: 'Dragon Lord' },
            technique: { vi: 'Long uy', en: 'Sovereign Roar' },
          },
        ],
      },
    ],
  },
  {
    id: 'mage',
    role: { vi: 'Sát thương phép', en: 'Arcane DPS' },
    names: { vi: 'Pháp Sư', en: 'Mage' },
    technique: { vi: 'Tinh hỏa', en: 'Starfire' },
    rankBand: ['F', 'E', 'D'],
    branches: [
      {
        branch: 0,
        names: { vi: 'Nhánh Nguyên Tố', en: 'Elemental Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'elementalist',
            names: { vi: 'Nguyên Tố Sư', en: 'Elementalist' },
            technique: { vi: 'Bão nguyên tố', en: 'Elemental Storm' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'elemental-master',
            names: { vi: 'Đại Nguyên Tố Sư', en: 'Elemental Master' },
            technique: { vi: 'Hỏa triều', en: 'Pyre Tide' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'arch-elementalist',
            names: { vi: 'Thượng Cổ Nguyên Tố', en: 'Arch Elementalist' },
            technique: { vi: 'Thiên thạch', en: 'Meteor Fall' },
          },
        ],
      },
      {
        branch: 1,
        names: { vi: 'Nhánh Hư Không', en: 'Void Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'sorcerer',
            names: { vi: 'Thuật Sĩ', en: 'Sorcerer' },
            technique: { vi: 'Hư ấn', en: 'Void Sigil' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'warlock',
            names: { vi: 'Hắc Pháp Sư', en: 'Warlock' },
            technique: { vi: 'Hút sinh lực', en: 'Soul Siphon' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'void-arcanist',
            names: { vi: 'Hư Không Hiền Giả', en: 'Void Arcanist' },
            technique: { vi: 'Vực hư không', en: 'Abyss Collapse' },
          },
        ],
      },
    ],
  },
  {
    id: 'priest',
    role: { vi: 'Hồi phục', en: 'Healer' },
    names: { vi: 'Tu Sĩ', en: 'Priest' },
    technique: { vi: 'Hồi quang', en: 'Radiant Mend' },
    rankBand: ['F', 'E', 'D'],
    branches: [
      {
        branch: 0,
        names: { vi: 'Nhánh Thánh Quang', en: 'Radiance Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'cleric',
            names: { vi: 'Giáo Sĩ', en: 'Cleric' },
            technique: { vi: 'Phúc lành', en: 'Sanctuary Blessing' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'high-priest',
            names: { vi: 'Đại Tư Tế', en: 'High Priest' },
            technique: { vi: 'Tịnh hóa', en: 'Tidal Purify' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'archbishop',
            names: { vi: 'Tổng Giám Mục', en: 'Archbishop' },
            technique: { vi: 'Thánh quang', en: 'Divine Dawn' },
          },
        ],
      },
      {
        branch: 1,
        names: { vi: 'Nhánh Tiên Tri', en: 'Astral Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'oracle',
            names: { vi: 'Chiêm Tinh Sư', en: 'Oracle' },
            technique: { vi: 'Tiên tri', en: 'Star Sight' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'prophet',
            names: { vi: 'Nhà Tiên Tri', en: 'Prophet' },
            technique: { vi: 'Thiên hộ', en: 'Astral Ward' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'seraph',
            names: { vi: 'Thiên Sứ Seraph', en: 'Seraph' },
            technique: { vi: 'Ân sủng', en: 'Seraphic Grace' },
          },
        ],
      },
    ],
  },
  {
    id: 'archer',
    role: { vi: 'Tầm xa', en: 'Marksman' },
    names: { vi: 'Cung Thủ', en: 'Archer' },
    technique: { vi: 'Liên xạ', en: 'Rapid Volley' },
    rankBand: ['F', 'E', 'D'],
    branches: [
      {
        branch: 0,
        names: { vi: 'Nhánh Xạ Thủ', en: 'Precision Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'sniper',
            names: { vi: 'Xạ Thủ Bắn Tỉa', en: 'Sniper' },
            technique: { vi: 'Xuyên giáp', en: 'Piercing Bolt' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'sharpshooter',
            names: { vi: 'Thần Xạ Thủ', en: 'Sharpshooter' },
            technique: { vi: 'Ưng nhãn', en: 'Hawkeye Lock' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'deadeye',
            names: { vi: 'Bách Phát Bách Trúng', en: 'Deadeye' },
            technique: { vi: 'Độc tiễn', en: 'Fatal Arrow' },
          },
        ],
      },
      {
        branch: 1,
        names: { vi: 'Nhánh Hoang Dã', en: 'Wilds Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'ranger',
            names: { vi: 'Kiểm Lâm', en: 'Ranger' },
            technique: { vi: 'Tên săn', en: 'Hunter Mark' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'beastmaster',
            names: { vi: 'Ngự Thú Sư', en: 'Beastmaster' },
            technique: { vi: 'Bầy sói', en: 'Pack Call' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'wildwarden',
            names: { vi: 'Thủ Vệ Hải Lâm', en: 'Wildwarden' },
            technique: { vi: 'Mưa tên', en: 'Gale Rain' },
          },
        ],
      },
    ],
  },
  {
    id: 'rogue',
    role: { vi: 'Đột kích', en: 'Assassin' },
    names: { vi: 'Thích Khách', en: 'Rogue' },
    technique: { vi: 'Ảnh kích', en: 'Shadow Strike' },
    rankBand: ['F', 'E', 'D'],
    branches: [
      {
        branch: 0,
        names: { vi: 'Nhánh Ám Sát', en: 'Shadow Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'assassin',
            names: { vi: 'Sát Thủ', en: 'Assassin' },
            technique: { vi: 'Ám sát', en: 'Ambush' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'shadowblade',
            names: { vi: 'Ảnh Kiếm', en: 'Shadowblade' },
            technique: { vi: 'Ảnh vũ', en: 'Phantom Dance' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'nightblade',
            names: { vi: 'Dạ Kiếm', en: 'Nightblade' },
            technique: { vi: 'Dạ sát', en: 'Midnight Fang' },
          },
        ],
      },
      {
        branch: 1,
        names: { vi: 'Nhánh Hải Đạo', en: 'Corsair Path' },
        steps: [
          {
            tier: 2,
            rankBand: ['C', 'B'],
            id: 'thief',
            names: { vi: 'Đạo Tặc', en: 'Thief' },
            technique: { vi: 'Đoạt thế', en: 'Quick Steal' },
          },
          {
            tier: 3,
            rankBand: ['A', 'S'],
            id: 'phantom-thief',
            names: { vi: 'Quái Đạo', en: 'Phantom Thief' },
            technique: { vi: 'Tàn ảnh', en: 'Mirage Step' },
          },
          {
            tier: 4,
            rankBand: ['SS', 'SSS'],
            id: 'treasure-hunter',
            names: { vi: 'Thợ Săn Kho Báu', en: 'Treasure Hunter' },
            technique: { vi: 'Kho báu', en: 'Grand Plunder' },
          },
        ],
      },
    ],
  },
]

export function getBaseJobTree(jobId: string): BaseJobTreeDef {
  return JOB_TREE.find((j) => j.id === jobId) ?? JOB_TREE[0]
}

export function resolveJobNode(
  jobId: string,
  tier: JobTier,
  branch: number,
  locale: Locale,
): {
  title: string
  technique: string
  rankBand: readonly HeroRank[]
  branchName: string
  baseName: string
} {
  const base = getBaseJobTree(jobId)
  const bIdx: JobBranch = branch === 1 ? 1 : 0
  const bDef = base.branches[bIdx]
  if (tier === 1) {
    return {
      title: base.names[locale],
      technique: base.technique[locale],
      rankBand: base.rankBand,
      branchName: base.role[locale],
      baseName: base.names[locale],
    }
  }
  const step = bDef.steps[tier - 2] ?? bDef.steps[0]
  return {
    title: step.names[locale],
    technique: step.technique[locale],
    rankBand: step.rankBand,
    branchName: bDef.names[locale],
    baseName: base.names[locale],
  }
}

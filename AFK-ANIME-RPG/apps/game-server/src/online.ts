import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  Get,
  HttpCode,
  Injectable,
  Module,
  NotFoundException,
  Post,
  Req,
  UseGuards,
  type OnModuleInit,
} from '@nestjs/common'
import { recruitmentPreview } from '@afk/game-config'
import { rankRequiredJobTier } from '@afk/shared-utils'
import type {
  ArenaMatchRecord,
  ArenaOpponent,
  BannerId,
  DuelResultPayload,
  Gender,
  HeroRank,
  JobBranch,
  JobTier,
  OnlineProfile,
  OnlineQuestStatus,
  OnlineRollItem,
  OnlineRollRecord,
  WorldBossSnapshot,
} from '@afk/shared-types'
import { Prisma } from '@prisma/client'
import { randomInt, randomUUID } from 'node:crypto'
import { AuthModule, PlayerGuard } from './auth'
import { Database } from './database'
import { data, type SessionRequest } from './http'
import {
  BOSS_ATTACK_STAMINA,
  BOSS_BASE_HP,
  EVOLUTION_COSTS,
  QUEST_DEFS,
  RANK_INITIAL_EVOLUTION,
  RANK_ORDER,
  STAMINA_LIMIT,
  TICKET_DIAMOND_PRICE,
  TICKET_GOLD_PRICE,
  computeLevel,
  computePower,
  computeStamina,
  defaultDisplayName,
  getHeroCatalog,
  simulatePvp,
  todayDayKey,
  validJobTier,
  validRank,
} from './online-shared'
import { WebSocketModule, WorldRealtimeHub } from './realtime'

const rules = recruitmentPreview()
const STARTER_JOBS = [
  'swordsman',
  'fighter',
  'rogue',
  'mage',
  'archer',
  'priest',
]

function isValidFormation(input: unknown): input is number[] {
  if (!Array.isArray(input) || input.length !== 6) return false
  const seen = new Set<number>()
  for (const n of input) {
    if (typeof n !== 'number' || !Number.isInteger(n) || n < 0 || n > 5)
      return false
    if (seen.has(n)) return false
    seen.add(n)
  }
  return true
}

@Injectable()
export class OnlineService implements OnModuleInit {
  constructor(
    private readonly db: Database,
    private readonly hub: WorldRealtimeHub,
  ) {}

  onModuleInit() {
    this.hub.registerDuelExecutor((challengerId, defenderId) =>
      this.executePvpByAccountIds(challengerId, defenderId),
    )
  }

  private async buildProfileTx(
    tx: Prisma.TransactionClient | Database,
    accountId: string,
  ): Promise<OnlineProfile> {
    const account = await tx.account.findUniqueOrThrow({
      where: { id: accountId },
      include: {
        user: { select: { email: true } },
        heroes: { orderBy: { createdAt: 'asc' } },
        rolls: { orderBy: { createdAt: 'desc' }, take: 30 },
      },
    })

    const staminaState = computeStamina(
      account.stamina,
      account.staminaUpdatedAt,
    )
    if (staminaState.changed) {
      await tx.account.update({
        where: { id: account.id },
        data: {
          stamina: staminaState.stamina,
          staminaUpdatedAt: staminaState.staminaUpdatedAt,
        },
      })
    }

    const displayName =
      account.displayName ||
      defaultDisplayName(account.user.email, account.id)
    if (!account.displayName) {
      await tx.account.update({
        where: { id: account.id },
        data: { displayName },
      })
    }

    const now = new Date()
    const dayKey = todayDayKey(now)
    const dayStart = new Date(`${dayKey}T00:00:00.000Z`)

    const [claims, todayRolls, todayArena, todayBoss] = await Promise.all([
      tx.accountQuestClaim.findMany({
        where: { accountId: account.id, dayKey },
      }),
      tx.accountRoll.count({
        where: { accountId: account.id, createdAt: { gte: dayStart } },
      }),
      tx.arenaMatch.count({
        where: { challengerId: account.id, createdAt: { gte: dayStart } },
      }),
      tx.worldBossHit.count({
        where: { accountId: account.id, lastHitAt: { gte: dayStart } },
      }),
    ])
    const claimedSet = new Set(claims.map((c) => c.questKey))

    const quests: OnlineQuestStatus[] = QUEST_DEFS.map((def) => {
      let progress = 0
      if (def.key === 'bay-5') progress = Math.min(def.target, account.bayClears)
      else if (def.key === 'tower-1')
        progress = Math.min(def.target, account.towerCleared)
      else if (def.key === 'recruit-1')
        progress = Math.min(def.target, todayRolls)
      else if (def.key === 'arena-1')
        progress = Math.min(def.target, todayArena)
      else if (def.key === 'boss-1')
        progress = Math.min(def.target, todayBoss)
      return {
        ...def,
        progress,
        claimed: claimedSet.has(def.key),
      }
    })

    const { level, levelExp, levelNext } = computeLevel(account.experience)
    const power = computePower(account, account.heroes)

    return {
      accountId: account.id,
      displayName,
      heroGender: account.heroGender === 'male' ? 'male' : 'female',
      jobId: STARTER_JOBS.includes(account.jobId) ? account.jobId : 'swordsman',
      jobTier: validJobTier(account.jobTier),
      jobBranch: (account.jobBranch === 1 ? 1 : 0) as JobBranch,
      heroRank: validRank(account.heroRank),
      level,
      levelExp,
      levelNext,
      power,
      gold: account.gold,
      experience: account.experience,
      diamonds: account.diamonds,
      expBooks: account.expBooks,
      rankBooks: account.rankBooks,
      starShards: account.starShards,
      tickets: account.tickets,
      pity: account.pity,
      stamina: staminaState.stamina,
      staminaLimit: STAMINA_LIMIT,
      bayClears: account.bayClears,
      towerCleared: account.towerCleared,
      arenaRating: account.arenaRating,
      arenaWins: account.arenaWins,
      arenaLosses: account.arenaLosses,
      formation: isValidFormation(account.formation)
        ? account.formation
        : [0, 1, 2, 3, 4, 5],
      heroes: account.heroes.map((h) => ({
        heroId: h.heroId,
        evolution: h.evolution,
        fragments: h.fragments,
        pulls: h.pulls,
      })),
      rollHistory: account.rolls.map(
        (r): OnlineRollRecord => ({
          id: r.id,
          banner: r.banner === 'event' ? 'event' : 'standard',
          jobTier: validJobTier(r.jobTier),
          count: r.count,
          pityBefore: r.pityBefore,
          pityAfter: r.pityAfter,
          heroes: Array.isArray(r.heroes)
            ? (r.heroes as unknown as OnlineRollItem[])
            : [],
          createdAt: r.createdAt.toISOString(),
        }),
      ),
      quests,
    }
  }

  async getProfileByUserId(userId: string) {
    const account = await this.db.account.findUniqueOrThrow({
      where: { userId },
      select: { id: true },
    })
    return this.buildProfileTx(this.db, account.id)
  }

  async updateProfile(
    userId: string,
    body: {
      displayName?: unknown
      heroGender?: unknown
      jobId?: unknown
      jobBranch?: unknown
      promoteJob?: unknown
      promoteRank?: unknown
    },
  ) {
    const profile = await this.db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE "userId" = ${userId}::uuid FOR UPDATE`
      const account = await tx.account.findUniqueOrThrow({
        where: { userId },
        include: { heroes: { select: { heroId: true, evolution: true } } },
      })

      const updates: Prisma.AccountUpdateInput = {}
      if (typeof body.displayName === 'string') {
        const clean = body.displayName.trim().replace(/\s+/g, ' ')
        if (clean.length < 2 || clean.length > 20)
          throw new BadRequestException('Display name must be 2–20 characters')
        updates.displayName = clean
      }
      if (body.heroGender === 'male' || body.heroGender === 'female') {
        updates.heroGender = body.heroGender as Gender
      }
      if (typeof body.jobId === 'string' && STARTER_JOBS.includes(body.jobId)) {
        updates.jobId = body.jobId
      }
      if (body.jobBranch === 0 || body.jobBranch === 1) {
        updates.jobBranch = body.jobBranch
      }
      let nextGold = account.gold
      let nextJobTier = account.jobTier
      if (body.promoteJob === true) {
        if (account.jobTier >= 4)
          throw new ConflictException('Already at Job 4')
        const goldCost = account.jobTier * 1500
        if (nextGold < goldCost)
          throw new ConflictException('Not enough gold to promote Job')
        nextGold -= goldCost
        nextJobTier = account.jobTier + 1
        updates.gold = nextGold
        updates.jobTier = nextJobTier
      }
      if (body.promoteRank === true) {
        const currentIdx = RANK_ORDER.indexOf(validRank(account.heroRank))
        if (currentIdx >= RANK_ORDER.length - 1)
          throw new ConflictException('Already at SSS rank')
        const nextRule = rules.promotion[currentIdx + 1]
        const reqJob = nextRule ? rankRequiredJobTier(nextRule.rank) : 4
        if (nextJobTier < reqJob)
          throw new ConflictException(
            `Requires Job ${reqJob} before promoting to rank ${nextRule?.rank ?? 'SSS'}`,
          )
        const goldCost = (currentIdx + 1) * 1200
        if (nextGold < goldCost)
          throw new ConflictException('Not enough gold to promote rank')
        if (nextRule && nextGold >= goldCost) {
          nextGold -= goldCost
          updates.gold = nextGold
          updates.heroRank = nextRule.rank
        }
      }

      if (Object.keys(updates).length > 0) {
        await tx.account.update({ where: { id: account.id }, data: updates })
      }
      return this.buildProfileTx(tx, account.id)
    })

    this.hub.updateAccountSummary(profile.accountId, {
      displayName: profile.displayName,
      heroRank: profile.heroRank,
      jobTier: profile.jobTier,
      level: profile.level,
      power: profile.power,
    })
    return profile
  }

  async saveFormation(userId: string, formation: unknown) {
    if (!isValidFormation(formation)) {
      throw new BadRequestException('Invalid formation')
    }
    const account = await this.db.account.update({
      where: { userId },
      data: { formation },
      select: { id: true },
    })
    return this.buildProfileTx(this.db, account.id)
  }

  async exchangeTicket(
    userId: string,
    currency: unknown,
    countInput: unknown,
  ) {
    const count = countInput === 10 ? 10 : 1
    const payWith = currency === 'diamonds' ? 'diamonds' : 'gold'
    return this.db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE "userId" = ${userId}::uuid FOR UPDATE`
      const account = await tx.account.findUniqueOrThrow({ where: { userId } })
      const cost =
        count * (payWith === 'diamonds' ? TICKET_DIAMOND_PRICE : TICKET_GOLD_PRICE)
      if (payWith === 'diamonds') {
        if (account.diamonds < cost)
          throw new ConflictException('Not enough diamonds')
        await tx.account.update({
          where: { id: account.id },
          data: {
            diamonds: account.diamonds - cost,
            tickets: account.tickets + count,
          },
        })
      } else {
        if (account.gold < cost) throw new ConflictException('Not enough gold')
        await tx.account.update({
          where: { id: account.id },
          data: {
            gold: account.gold - cost,
            tickets: account.tickets + count,
          },
        })
      }
      return this.buildProfileTx(tx, account.id)
    })
  }

  async recruit(
    userId: string,
    body: { id?: unknown; banner?: unknown; count?: unknown; jobTier?: unknown },
  ) {
    if (
      typeof body.id !== 'string' ||
      !/^[a-f0-9]{32}$/.test(body.id) ||
      (body.count !== 1 && body.count !== 10)
    ) {
      throw new BadRequestException('Invalid recruitment payload')
    }
    const orderId = body.id
    const count = body.count as 1 | 10
    const bannerId: BannerId = body.banner === 'event' ? 'event' : 'standard'
    const banner = rules.banners.find((b) => b.id === bannerId)!
    const catalog = getHeroCatalog()

    const result = await this.db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE "userId" = ${userId}::uuid FOR UPDATE`
      const account = await tx.account.findUniqueOrThrow({ where: { userId } })

      const existing = await tx.accountRoll.findUnique({
        where: { id: orderId },
      })
      if (existing) {
        if (existing.accountId !== account.id || existing.count !== count)
          throw new ConflictException('Recruitment order already used')
        const profile = await this.buildProfileTx(tx, account.id)
        return {
          roll: {
            id: existing.id,
            banner: (existing.banner === 'event' ? 'event' : 'standard') as BannerId,
            jobTier: validJobTier(existing.jobTier),
            count: existing.count,
            pityBefore: existing.pityBefore,
            pityAfter: existing.pityAfter,
            heroes: existing.heroes as unknown as OnlineRollItem[],
            createdAt: existing.createdAt.toISOString(),
          },
          profile,
        }
      }

      const useTickets = account.tickets >= count
      const diamondCost = banner.cost * count
      if (!useTickets && account.diamonds < diamondCost) {
        throw new ConflictException('Not enough recruitment orders or diamonds')
      }

      const tier: JobTier =
        body.jobTier === 1 ||
        body.jobTier === 2 ||
        body.jobTier === 3 ||
        body.jobTier === 4
          ? body.jobTier
          : bannerId === 'event'
            ? 4
            : validJobTier(account.jobTier)
      const cap = rules.jobCaps[tier]
      const rates = banner.ratesByJob[tier]
      const pityBefore = account.pity
      let pity = pityBefore
      const items: OnlineRollItem[] = []

      const existingHeroes = await tx.accountHero.findMany({
        where: { accountId: account.id },
      })
      const ownedMap = new Map(existingHeroes.map((h) => [h.heroId, { ...h }]))

      for (let i = 0; i < count; i++) {
        let rank: HeroRank = cap
        if (pity + 1 < banner.guarantee) {
          let pick = randomInt(10000)
          for (const r of rates) {
            pick -= r.basisPoints
            if (pick < 0) {
              rank = r.rank
              break
            }
          }
        }
        const pool = catalog.filter((h) => h.rank === rank)
        const picked = (pool.length ? pool : catalog)[
          randomInt(pool.length ? pool.length : catalog.length)
        ]
        const initEvo = RANK_INITIAL_EVOLUTION[picked.rank]
        const current = ownedMap.get(picked.id)
        if (!current) {
          const created = await tx.accountHero.create({
            data: {
              id: randomUUID(),
              accountId: account.id,
              heroId: picked.id,
              evolution: initEvo,
              fragments: 0,
              pulls: 1,
            },
          })
          ownedMap.set(picked.id, created)
          items.push({
            id: picked.id,
            rank: picked.rank,
            level: initEvo,
            isNew: true,
            fragments: 0,
          })
        } else {
          const frags = Math.min(initEvo * 20, 80)
          current.pulls += 1
          current.fragments += frags
          await tx.accountHero.update({
            where: { id: current.id },
            data: { pulls: current.pulls, fragments: current.fragments },
          })
          items.push({
            id: picked.id,
            rank: picked.rank,
            level: current.evolution,
            isNew: false,
            fragments: frags,
          })
        }
        pity = rank === cap ? 0 : pity + 1
      }

      await tx.account.update({
        where: { id: account.id },
        data: {
          tickets: useTickets ? account.tickets - count : account.tickets,
          diamonds: useTickets
            ? account.diamonds
            : account.diamonds - diamondCost,
          pity,
        },
      })

      const savedRoll = await tx.accountRoll.create({
        data: {
          id: orderId,
          accountId: account.id,
          banner: bannerId,
          jobTier: tier,
          count,
          pityBefore,
          pityAfter: pity,
          heroes: items as unknown as Prisma.InputJsonValue,
        },
      })

      const profile = await this.buildProfileTx(tx, account.id)
      return {
        roll: {
          id: savedRoll.id,
          banner: bannerId,
          jobTier: tier,
          count: savedRoll.count,
          pityBefore,
          pityAfter: pity,
          heroes: items,
          createdAt: savedRoll.createdAt.toISOString(),
        } satisfies OnlineRollRecord,
        profile,
      }
    })

    this.hub.updateAccountSummary(result.profile.accountId, {
      power: result.profile.power,
    })
    return result
  }

  async evolveHero(userId: string, heroId: unknown) {
    if (typeof heroId !== 'string' || !heroId)
      throw new BadRequestException('Invalid hero id')
    const profile = await this.db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE "userId" = ${userId}::uuid FOR UPDATE`
      const account = await tx.account.findUniqueOrThrow({ where: { userId } })
      const hero = await tx.accountHero.findUnique({
        where: { accountId_heroId: { accountId: account.id, heroId } },
      })
      if (!hero) throw new NotFoundException('Hero not owned')
      const cost =
        hero.evolution >= 1 && hero.evolution <= EVOLUTION_COSTS.length
          ? EVOLUTION_COSTS[hero.evolution - 1]
          : 0
      if (cost <= 0) throw new ConflictException('Already at max evolution')
      if (hero.fragments < cost)
        throw new ConflictException('Not enough fragments')
      await tx.accountHero.update({
        where: { id: hero.id },
        data: {
          fragments: hero.fragments - cost,
          evolution: hero.evolution + 1,
        },
      })
      return this.buildProfileTx(tx, account.id)
    })
    this.hub.updateAccountSummary(profile.accountId, { power: profile.power })
    return profile
  }

  async claimQuest(userId: string, questKey: unknown) {
    const def = QUEST_DEFS.find((q) => q.key === questKey)
    if (!def) throw new BadRequestException('Unknown quest')
    return this.db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE "userId" = ${userId}::uuid FOR UPDATE`
      const account = await tx.account.findUniqueOrThrow({ where: { userId } })
      const current = await this.buildProfileTx(tx, account.id)
      const status = current.quests.find((q) => q.key === def.key)
      if (!status || status.progress < status.target)
        throw new ConflictException('Quest not completed')
      if (status.claimed) throw new ConflictException('Quest already claimed')

      const dayKey = todayDayKey()
      await tx.accountQuestClaim.create({
        data: { accountId: account.id, questKey: def.key, dayKey },
      })
      await tx.account.update({
        where: { id: account.id },
        data: {
          diamonds: account.diamonds + def.rewardDiamonds,
          gold: account.gold + def.rewardGold,
          tickets: account.tickets + def.rewardTickets,
        },
      })
      return this.buildProfileTx(tx, account.id)
    })
  }

  async getArena(userId: string) {
    const self = await this.db.account.findUniqueOrThrow({
      where: { userId },
      select: { id: true },
    })
    const onlineIds = this.hub.onlineList().map((p) => p.accountId)
    const accountInclude = {
      user: { select: { email: true } },
      heroes: { select: { heroId: true, evolution: true } },
    } as const
    const [topAccounts, onlineAccounts, matches] = await Promise.all([
      this.db.account.findMany({
        orderBy: [{ arenaRating: 'desc' }, { createdAt: 'desc' }],
        take: 25,
        include: accountInclude,
      }),
      onlineIds.length
        ? this.db.account.findMany({
            where: { id: { in: onlineIds } },
            include: accountInclude,
          })
        : Promise.resolve([]),
      this.db.arenaMatch.findMany({
        where: {
          OR: [{ challengerId: self.id }, { defenderId: self.id }],
        },
        orderBy: { createdAt: 'desc' },
        take: 15,
        include: {
          challenger: {
            select: {
              id: true,
              displayName: true,
              heroRank: true,
              user: { select: { email: true } },
            },
          },
          defender: {
            select: {
              id: true,
              displayName: true,
              heroRank: true,
              user: { select: { email: true } },
            },
          },
        },
      }),
    ])
    const accountMap = new Map(
      [...onlineAccounts, ...topAccounts].map((acc) => [acc.id, acc]),
    )

    const opponents: ArenaOpponent[] = [...accountMap.values()]
      .map((acc) => ({
        accountId: acc.id,
        displayName:
          acc.displayName || defaultDisplayName(acc.user.email, acc.id),
        heroRank: validRank(acc.heroRank),
        jobTier: validJobTier(acc.jobTier),
        level: computeLevel(acc.experience).level,
        power: computePower(acc, acc.heroes),
        arenaRating: acc.arenaRating,
        arenaWins: acc.arenaWins,
        arenaLosses: acc.arenaLosses,
        online: this.hub.isOnline(acc.id),
        self: acc.id === self.id,
      }))
      .sort(
        (a, b) =>
          Number(b.online) - Number(a.online) || b.arenaRating - a.arenaRating,
      )

    const history: ArenaMatchRecord[] = matches.map((m) => {
      const isChallenger = m.challengerId === self.id
      const opp = isChallenger ? m.defender : m.challenger
      const won = m.winnerId === self.id
      return {
        id: m.id,
        opponentName:
          opp.displayName || defaultDisplayName(opp.user.email, opp.id),
        opponentRank: validRank(opp.heroRank),
        won,
        ratingDelta: won ? m.ratingDelta : -m.ratingDelta,
        challengerPower: m.challengerPower,
        defenderPower: m.defenderPower,
        createdAt: m.createdAt.toISOString(),
      }
    })

    return { opponents, history }
  }

  async executePvpByAccountIds(
    challengerAccountId: string,
    defenderAccountId: string,
  ): Promise<DuelResultPayload> {
    if (challengerAccountId === defenderAccountId)
      throw new BadRequestException('Cannot challenge yourself')

    const result = await this.db.$transaction(async (tx) => {
      const sorted = [challengerAccountId, defenderAccountId].sort()
      for (const id of sorted) {
        await tx.$queryRaw`SELECT id FROM "Account" WHERE id = ${id}::uuid FOR UPDATE`
      }
      const [challenger, defender] = await Promise.all([
        tx.account.findUnique({
          where: { id: challengerAccountId },
          include: {
            user: { select: { email: true } },
            heroes: { select: { heroId: true, evolution: true } },
          },
        }),
        tx.account.findUnique({
          where: { id: defenderAccountId },
          include: {
            user: { select: { email: true } },
            heroes: { select: { heroId: true, evolution: true } },
          },
        }),
      ])
      if (!challenger || !defender)
        throw new NotFoundException('Opponent not found')

      const cName =
        challenger.displayName ||
        defaultDisplayName(challenger.user.email, challenger.id)
      const dName =
        defender.displayName ||
        defaultDisplayName(defender.user.email, defender.id)
      const cPower = computePower(challenger, challenger.heroes)
      const dPower = computePower(defender, defender.heroes)
      const challengerWon = simulatePvp(cPower, dPower)
      const winnerId = challengerWon ? challenger.id : defender.id
      const delta = challengerWon ? 25 : 15

      await Promise.all([
        tx.account.update({
          where: { id: challenger.id },
          data: {
            arenaRating: Math.max(
              100,
              challenger.arenaRating + (challengerWon ? delta : -delta),
            ),
            arenaWins: challenger.arenaWins + (challengerWon ? 1 : 0),
            arenaLosses: challenger.arenaLosses + (challengerWon ? 0 : 1),
            gold: challenger.gold + (challengerWon ? 300 : 100),
            diamonds: challenger.diamonds + (challengerWon ? 15 : 0),
          },
        }),
        tx.account.update({
          where: { id: defender.id },
          data: {
            arenaRating: Math.max(
              100,
              defender.arenaRating + (challengerWon ? -delta : delta),
            ),
            arenaWins: defender.arenaWins + (challengerWon ? 0 : 1),
            arenaLosses: defender.arenaLosses + (challengerWon ? 1 : 0),
          },
        }),
      ])

      const match = await tx.arenaMatch.create({
        data: {
          id: randomUUID(),
          challengerId: challenger.id,
          defenderId: defender.id,
          winnerId,
          challengerPower: cPower,
          defenderPower: dPower,
          ratingDelta: delta,
        },
      })

      return {
        payload: {
          matchId: match.id,
          winnerAccountId: winnerId,
          winnerName: challengerWon ? cName : dName,
          loserName: challengerWon ? dName : cName,
          challengerPower: cPower,
          defenderPower: dPower,
          ratingDelta: delta,
          summary: `${cName} (${cPower}) vs ${dName} (${dPower})`,
        } satisfies DuelResultPayload,
        challengerRating: Math.max(
          100,
          challenger.arenaRating + (challengerWon ? delta : -delta),
        ),
        defenderRating: Math.max(
          100,
          defender.arenaRating + (challengerWon ? -delta : delta),
        ),
      }
    })

    this.hub.updateAccountSummary(challengerAccountId, {
      arenaRating: result.challengerRating,
    })
    this.hub.updateAccountSummary(defenderAccountId, {
      arenaRating: result.defenderRating,
    })
    return result.payload
  }

  async challengeArena(userId: string, targetAccountId: unknown) {
    if (typeof targetAccountId !== 'string' || !targetAccountId)
      throw new BadRequestException('Invalid target account')
    const challenger = await this.db.account.findUniqueOrThrow({
      where: { userId },
      select: { id: true },
    })
    const duel = await this.executePvpByAccountIds(
      challenger.id,
      targetAccountId,
    )
    this.hub.emitToAccount(targetAccountId, 'duel:result', duel)
    const [profile, arena] = await Promise.all([
      this.buildProfileTx(this.db, challenger.id),
      this.getArena(userId),
    ])
    return { duel, profile, arena }
  }

  private async ensureBossTx(tx: Prisma.TransactionClient | Database) {
    const existing = await tx.worldBoss.findUnique({ where: { id: 1 } })
    if (existing) return existing
    return tx.worldBoss.upsert({
      where: { id: 1 },
      create: {
        id: 1,
        season: 1,
        name: 'Hải Vương Vực Thẳm',
        hp: BOSS_BASE_HP,
        maxHp: BOSS_BASE_HP,
      },
      update: {},
    })
  }

  async getBoss(userId: string): Promise<WorldBossSnapshot> {
    const account = await this.db.account.findUniqueOrThrow({
      where: { userId },
      select: { id: true },
    })
    const boss = await this.ensureBossTx(this.db)
    const [hits, mine] = await Promise.all([
      this.db.worldBossHit.findMany({
        where: { season: boss.season },
        orderBy: { damage: 'desc' },
        take: 15,
        include: {
          account: {
            select: {
              id: true,
              displayName: true,
              heroRank: true,
              user: { select: { email: true } },
            },
          },
        },
      }),
      this.db.worldBossHit.findUnique({
        where: {
          accountId_season: { accountId: account.id, season: boss.season },
        },
      }),
    ])
    return {
      season: boss.season,
      name: boss.name,
      hp: boss.hp,
      maxHp: boss.maxHp,
      myDamage: mine?.damage ?? 0,
      myHits: mine?.hits ?? 0,
      contributors: hits.map((h) => ({
        accountId: h.accountId,
        displayName:
          h.account.displayName ||
          defaultDisplayName(h.account.user.email, h.account.id),
        heroRank: validRank(h.account.heroRank),
        damage: h.damage,
        hits: h.hits,
        self: h.accountId === account.id,
      })),
    }
  }

  async attackBoss(userId: string) {
    const outcome = await this.db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE "userId" = ${userId}::uuid FOR UPDATE`
      await tx.$executeRaw`INSERT INTO "WorldBoss" (id, season, name, hp, "maxHp") VALUES (1, 1, 'Hải Vương Vực Thẳm', ${BOSS_BASE_HP}, ${BOSS_BASE_HP}) ON CONFLICT DO NOTHING`
      await tx.$queryRaw`SELECT id FROM "WorldBoss" WHERE id = 1 FOR UPDATE`

      const account = await tx.account.findUniqueOrThrow({
        where: { userId },
        include: {
          user: { select: { email: true } },
          heroes: { select: { heroId: true, evolution: true } },
        },
      })
      const staminaState = computeStamina(
        account.stamina,
        account.staminaUpdatedAt,
      )
      if (staminaState.stamina < BOSS_ATTACK_STAMINA) {
        throw new ConflictException('Not enough stamina')
      }

      const boss = await tx.worldBoss.findUniqueOrThrow({ where: { id: 1 } })
      const power = computePower(account, account.heroes)
      const crit = randomInt(100) < 25
      const variance = (85 + randomInt(46)) / 100
      const damage = Math.max(
        500,
        Math.round(power * variance * (crit ? 1.65 : 1)),
      )
      const nextHp = Math.max(0, boss.hp - damage)
      const defeated = nextHp === 0

      await tx.worldBossHit.upsert({
        where: {
          accountId_season: { accountId: account.id, season: boss.season },
        },
        create: {
          accountId: account.id,
          season: boss.season,
          damage,
          hits: 1,
        },
        update: {
          damage: { increment: damage },
          hits: { increment: 1 },
          lastHitAt: new Date(),
        },
      })

      let updatedBoss = boss
      if (defeated) {
        const nextSeason = boss.season + 1
        const nextMax = BOSS_BASE_HP + (nextSeason - 1) * 150_000
        updatedBoss = await tx.worldBoss.update({
          where: { id: 1 },
          data: {
            season: nextSeason,
            hp: nextMax,
            maxHp: nextMax,
          },
        })
      } else {
        updatedBoss = await tx.worldBoss.update({
          where: { id: 1 },
          data: { hp: nextHp },
        })
      }

      const rewardGold = defeated ? 2500 : 250
      const rewardDiamonds = defeated ? 50 : 5
      const rewardShards = defeated ? 15 : 5
      await tx.account.update({
        where: { id: account.id },
        data: {
          stamina: staminaState.stamina - BOSS_ATTACK_STAMINA,
          staminaUpdatedAt:
            staminaState.stamina >= STAMINA_LIMIT
              ? new Date()
              : staminaState.staminaUpdatedAt,
          gold: account.gold + rewardGold,
          diamonds: account.diamonds + rewardDiamonds,
          starShards: account.starShards + rewardShards,
        },
      })

      const profile = await this.buildProfileTx(tx, account.id)
      return {
        damage,
        crit,
        defeated,
        rewardGold,
        rewardDiamonds,
        rewardShards,
        attackerName: profile.displayName,
        updatedBoss,
        profile,
      }
    })

    this.hub.broadcastBoss({
      season: outcome.updatedBoss.season,
      name: outcome.updatedBoss.name,
      hp: outcome.updatedBoss.hp,
      maxHp: outcome.updatedBoss.maxHp,
      attackerName: outcome.attackerName,
      damage: outcome.damage,
      defeated: outcome.defeated,
    })

    const boss = await this.getBoss(userId)
    return {
      damage: outcome.damage,
      crit: outcome.crit,
      defeated: outcome.defeated,
      rewardGold: outcome.rewardGold,
      rewardDiamonds: outcome.rewardDiamonds,
      rewardShards: outcome.rewardShards,
      boss,
      profile: outcome.profile,
    }
  }
}

@Controller('online')
@UseGuards(PlayerGuard)
class OnlineController {
  constructor(private readonly service: OnlineService) {}

  @Get('profile')
  async profile(@Req() req: SessionRequest) {
    return data(await this.service.getProfileByUserId(req.session.actorId))
  }

  @Post('profile')
  @HttpCode(200)
  async updateProfile(
    @Req() req: SessionRequest,
    @Body()
    body: {
      displayName?: unknown
      heroGender?: unknown
      jobId?: unknown
      jobBranch?: unknown
      promoteJob?: unknown
      promoteRank?: unknown
    },
  ) {
    return data(await this.service.updateProfile(req.session.actorId, body))
  }

  @Post('formation')
  @HttpCode(200)
  async saveFormation(
    @Req() req: SessionRequest,
    @Body() body: { formation?: unknown },
  ) {
    return data(
      await this.service.saveFormation(req.session.actorId, body?.formation),
    )
  }

  @Post('exchange-ticket')
  @HttpCode(200)
  async exchangeTicket(
    @Req() req: SessionRequest,
    @Body() body: { currency?: unknown; count?: unknown },
  ) {
    return data(
      await this.service.exchangeTicket(
        req.session.actorId,
        body?.currency,
        body?.count,
      ),
    )
  }

  @Post('recruit')
  @HttpCode(200)
  async recruit(
    @Req() req: SessionRequest,
    @Body()
    body: { id?: unknown; banner?: unknown; count?: unknown; jobTier?: unknown },
  ) {
    return data(await this.service.recruit(req.session.actorId, body))
  }

  @Post('evolve')
  @HttpCode(200)
  async evolve(
    @Req() req: SessionRequest,
    @Body() body: { heroId?: unknown },
  ) {
    return data(
      await this.service.evolveHero(req.session.actorId, body?.heroId),
    )
  }

  @Post('quests/claim')
  @HttpCode(200)
  async claimQuest(
    @Req() req: SessionRequest,
    @Body() body: { questKey?: unknown },
  ) {
    return data(
      await this.service.claimQuest(req.session.actorId, body?.questKey),
    )
  }

  @Get('arena')
  async arena(@Req() req: SessionRequest) {
    return data(await this.service.getArena(req.session.actorId))
  }

  @Post('arena/challenge')
  @HttpCode(200)
  async challenge(
    @Req() req: SessionRequest,
    @Body() body: { targetAccountId?: unknown },
  ) {
    return data(
      await this.service.challengeArena(
        req.session.actorId,
        body?.targetAccountId,
      ),
    )
  }

  @Get('boss')
  async boss(@Req() req: SessionRequest) {
    return data(await this.service.getBoss(req.session.actorId))
  }

  @Post('boss/attack')
  @HttpCode(200)
  async attackBoss(@Req() req: SessionRequest) {
    return data(await this.service.attackBoss(req.session.actorId))
  }
}

@Module({
  imports: [AuthModule, WebSocketModule],
  controllers: [OnlineController],
  providers: [OnlineService],
})
export class OnlineModule {}

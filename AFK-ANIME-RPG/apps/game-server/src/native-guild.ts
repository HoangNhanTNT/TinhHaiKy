import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  Get,
  HttpCode,
  Module,
  Post,
  Query,
  UnprocessableEntityException,
} from '@nestjs/common'
import { recruitmentPreview } from '@afk/game-config'
import type { JobTier } from '@afk/shared-types'
import type { Prisma } from '@prisma/client'
import { Database } from './database'
import { data } from './http'
import {
  advance,
  book,
  caps,
  draw,
  pool,
  previews,
  ranks,
  type Counters,
} from './guild-pool'

interface Order {
  id: string
  profileId: string
  job: JobTier
  count: number
  banner?: string
  chosenJob?: string
  sequence?: number
}
export type PityPools = Record<string, Counters>
interface Receipt {
  sequence?: number
  id: string
  heroes: string[]
  pity: number
  banner: string
  chosenJob: string
  picks: { id: string; pity_triggered: string; rank: string; job_id: string; star_level: number }[]
  pools: PityPools
  time: number
}
interface Stored extends Order {
  heroes: string[]
  nextPity: number
  details: Receipt | null
}
const isId = (v: unknown) => typeof v === 'string' && /^[a-f0-9]{32}$/.test(v)
const tiers = [1, 2, 3, 4]
async function legacyPools(
  tx: Prisma.TransactionClient,
  id: string,
): Promise<PityPools> {
  const pools: PityPools = { standard: {} }
  const old = await tx.$queryRaw<
    { job: JobTier; heroes: string[] }[]
  >`SELECT job,heroes FROM "NativeGuildRoll" WHERE "profileId"=${id} ORDER BY "createdAt",id`
  for (const record of old) {
    const p = pool(record.job, 'standard')
    if (p)
      for (const id of record.heroes) {
        const h = book.heroes.find((hero) => hero.id === id)
        if (h) advance(p, pools.standard, ranks.indexOf(h.rank))
      }
  }
  return pools
}
@Controller('native-guild')
class GuildController {
  constructor(private readonly db: Database) {}
  @Get('config')
  config(@Query('job') requested?: string) {
    const job = Number(requested ?? 1) as JobTier
    if (!tiers.includes(job)) throw new BadRequestException('Invalid job tier')
    const legacy = recruitmentPreview().banners.find(
      (b) => b.id === 'standard',
    )!
    return data({
      ranks,
      caps,
      banners: previews(job),
      tier: job,
      rates: legacy.ratesByJob,
      guarantee: legacy.guarantee,
    })
  }
  @Post('config')
  @HttpCode(200)
  async accountConfig(@Body() input: Pick<Order, 'profileId' | 'job'>) {
    if (!input || !isId(input.profileId) || !tiers.includes(input.job))
      throw new BadRequestException('Invalid profile')
    const [record] = await this.db.$queryRaw<
      { revision: number; pityPools: PityPools | null }[]
    >`SELECT revision,"pityPools" FROM "NativeGuildJourney" WHERE id=${input.profileId}`
    const pools = record
      ? (record.pityPools ?? (await legacyPools(this.db, input.profileId)))
      : {}
    return data({
      ...this.config(String(input.job)).data,
      pools,
      revision: record?.revision ?? 0,
    })
  }
  @Post('draw')
  @HttpCode(200)
  async recruit(@Body() order: Order) {
    if (
      !order ||
      !isId(order.id) ||
      !isId(order.profileId) ||
      ![1, 10].includes(order.count) ||
      !tiers.includes(order.job)
    )
      throw new BadRequestException('Invalid order')
    if (
      order.sequence !== undefined &&
      (!Number.isSafeInteger(order.sequence) || order.sequence < 1)
    )
      throw new BadRequestException('Invalid sequence')
    const banner = order.banner ?? 'standard',
      chosenJob = order.chosenJob ?? ''
    if (typeof banner !== 'string' || typeof chosenJob !== 'string')
      throw new BadRequestException('Invalid banner')
    const result = await this.db.$transaction(async (tx) => {
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${order.id},0))`
      const [stored] = await tx.$queryRaw<
        Stored[]
      >`SELECT * FROM "NativeGuildRoll" WHERE id=${order.id}`
      if (stored) {
        if (
          stored.job !== order.job ||
          stored.count !== order.count ||
          stored.profileId !== order.profileId ||
          stored.banner !== banner ||
          stored.chosenJob !== chosenJob ||
          (stored.details?.sequence ?? undefined) !== order.sequence
        )
          throw new ConflictException('Order mismatch')
        return (
          stored.details ?? {
            id: order.id,
            heroes: stored.heroes,
            pity: stored.nextPity,
          }
        )
      }
      const p = pool(order.job, banner, chosenJob)
      if (!p)
        throw new UnprocessableEntityException('Banner has no eligible pool')
      await tx.$executeRaw`INSERT INTO "NativeGuildJourney" (id) VALUES (${order.profileId}) ON CONFLICT DO NOTHING`
      const [journey] = await tx.$queryRaw<
        { pity: number; revision: number; pityPools: PityPools | null }[]
      >`SELECT revision,pity,"pityPools" FROM "NativeGuildJourney" WHERE id=${order.profileId} FOR UPDATE`
      // A forgotten receipt cannot become a new order when its sequence is replayed.
      if (
        order.sequence !== undefined
          ? order.sequence !== journey.revision + 1
          : journey.revision > 0
      )
        throw new UnprocessableEntityException('Outdated recruitment order')
      if (order.sequence === undefined) {
        const [window] = await tx.$queryRaw<{ count: number }[]>`SELECT count(*)::int AS count FROM "NativeGuildRoll" WHERE "profileId"=${order.profileId}`
        if (window.count >= book.recruitment.history_limit)
          throw new UnprocessableEntityException('Client update required to continue this profile')
      }
      const pools =
        journey.pityPools ?? (await legacyPools(tx, order.profileId))
      const counters = (pools[p.group] ??= {})
      const picks = Array.from({ length: order.count }, () => {
        const rolled = draw(p, counters)
        return { id: rolled.hero.id, rank: rolled.hero.rank, job_id: rolled.hero.job_id, star_level: book.ranks[rolled.hero.rank][0], pity_triggered: rolled.pity_triggered }
      })
      const receipt: Receipt = {
        sequence: order.sequence,
        id: order.id,
        heroes: picks.map((h) => h.id),
        pity: counters.B ?? 0,
        pools,
        banner,
        chosenJob,
        picks,
        time: Math.floor(Date.now() / 1000),
      }
      await tx.$executeRaw`UPDATE "NativeGuildJourney" SET revision=${order.sequence ?? journey.revision},pity=${receipt.pity},"pityPools"=${JSON.stringify(pools)}::jsonb WHERE id=${order.profileId}`
      await tx.$executeRaw`INSERT INTO "NativeGuildRoll" (id,"profileId",job,count,pity,heroes,"nextPity",banner,"chosenJob",details,"createdAt") VALUES
        (${order.id},${order.profileId},${order.job},${order.count},${journey.pity},${receipt.heroes},${receipt.pity},${banner},${chosenJob},${JSON.stringify(receipt)}::jsonb,clock_timestamp())`
      if (order.sequence !== undefined) {
        await tx.$executeRaw`DELETE FROM "NativeGuildRoll" WHERE id IN
          (SELECT id FROM "NativeGuildRoll" WHERE "profileId"=${order.profileId}
           ORDER BY "createdAt" DESC,id DESC OFFSET ${book.recruitment.history_limit})`
      }
      return receipt
    })
    return data(result)
  }
}
@Module({ controllers: [GuildController] })
export class NativeGuildModule {}

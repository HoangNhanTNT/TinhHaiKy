import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  Get,
  HttpCode,
  Module,
  Post,
} from '@nestjs/common'
import { recruitmentPreview } from '@afk/game-config'
import type { JobTier } from '@afk/shared-types'
import { randomInt } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { Database } from './database'
import { data } from './http'

const rules = recruitmentPreview()
const banner = rules.banners.find((item) => item.id === 'standard')!
interface Order {
  id: string
  profileId: string
  job: JobTier
  count: number
}
interface Roll extends Order {
  heroes: string[]
  nextPity: number
}
type Hero = { id: string; rank: string }
let roster: Hero[] | undefined

function draw(order: Order, currentPity: number) {
  roster ??= JSON.parse(
    readFileSync(
      process.env.NATIVE_GUILD_CATALOG ||
        resolve(__dirname, '../../../../data/guild/companions.json'),
      'utf8',
    ),
  ).heroes as Hero[]
  const cap = rules.jobCaps[order.job]
  const rates = banner.ratesByJob[order.job]
  let pity = currentPity
  const heroes: string[] = []
  for (let i = 0; i < order.count; i++) {
    let rank = cap
    if (pity + 1 < banner.guarantee) {
      let pick = randomInt(10000)
      for (const rate of rates) {
        pick -= rate.basisPoints
        if (pick < 0) {
          rank = rate.rank
          break
        }
      }
    }
    const pool = roster.filter((hero) => hero.rank === rank)
    if (!pool.length) throw new Error('Missing native guild rank ' + rank)
    heroes.push(pool[randomInt(pool.length)].id)
    pity = rank === cap ? 0 : pity + 1
  }
  return { heroes, nextPity: pity }
}

@Controller('native-guild')
class GuildController {
  constructor(private readonly db: Database) {}

  @Get('config')
  config() {
    return data({
      ranks: rules.ranks,
      caps: rules.jobCaps,
      rates: banner.ratesByJob,
      guarantee: banner.guarantee,
    })
  }

  @Post('draw')
  @HttpCode(200)
  async recruit(@Body() order: Order) {
    if (
      !order ||
      typeof order.profileId !== 'string' ||
      !/^[a-f0-9]{32}$/.test(order.profileId) ||
      typeof order.id !== 'string' ||
      !/^[a-f0-9]{32}$/.test(order.id) ||
      ![1, 10].includes(order.count) ||
      ![1, 2, 3, 4].includes(order.job)
    )
      throw new BadRequestException('Invalid recruitment order')
    const roll = await this.db.$transaction(async (tx) => {
      // Same request from a retry or another connection must return the original draw.
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${order.id}, 0))`
      const [stored] = await tx.$queryRaw<
        Roll[]
      >`SELECT * FROM "NativeGuildRoll" WHERE id = ${order.id}`
      if (stored) {
        if (
          stored.count !== order.count ||
          stored.job !== order.job ||
          stored.profileId !== order.profileId
        )
          throw new ConflictException('Recruitment order already exists')
        return stored
      }
      await tx.$executeRaw`INSERT INTO "NativeGuildJourney" (id) VALUES (${order.profileId}) ON CONFLICT DO NOTHING`
      const [journey] = await tx.$queryRaw<
        { pity: number }[]
      >`SELECT pity FROM "NativeGuildJourney" WHERE id = ${order.profileId} FOR UPDATE`
      const result = draw(order, journey.pity)
      await tx.$executeRaw`UPDATE "NativeGuildJourney" SET pity = ${result.nextPity} WHERE id = ${order.profileId}`
      await tx.$executeRaw`INSERT INTO "NativeGuildRoll" (id,"profileId",job,count,pity,heroes,"nextPity")
        VALUES (${order.id},${order.profileId},${order.job},${order.count},${journey.pity},${result.heroes},${result.nextPity})`
      return result
    })
    return data({ id: order.id, heroes: roll.heroes, pity: roll.nextPity })
  }
}

@Module({ controllers: [GuildController] })
export class NativeGuildModule {}

import {
  Body,
  ConflictException,
  Controller,
  Get,
  Header,
  HttpCode,
  Module,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common'
import type { Prisma } from '@prisma/client'
import { afkClaim } from '@afk/shared-validation'
import type { AfkSettlement } from '@afk/shared-types'
import { AuthModule, parse, PlayerGuard } from './auth'
import { lockAccount } from './account-balance'
import { accrue } from './afk-rewards'
import { Database } from './database'
import { data, type SessionRequest } from './http'

async function readChest(
  tx: Prisma.TransactionClient,
  account: { id: string; bayClears: number },
) {
  const milestones = await tx.bayAttempt.findMany({
    where: {
      accountId: account.id,
      victory: true,
      diamonds: { gt: 0 },
      stage: { lte: account.bayClears },
    },
    orderBy: { stage: 'asc' },
    select: { stage: true, finishedAt: true },
  })
  const last = await tx.afkClaim.findFirst({
    where: { accountId: account.id },
    orderBy: { periodStart: 'desc' },
  })
  const now = Date.now()
  return { milestones, now, ...accrue(milestones, last, now) }
}

@Controller('afk')
@UseGuards(PlayerGuard)
class AfkController {
  constructor(private db: Database) {}
  @Get()
  @Header('Cache-Control', 'no-store')
  async preview(@Req() req: SessionRequest) {
    return this.db.$transaction(async (tx) => {
      const account = await lockAccount(tx, req.session.actorId)
      return data((await readChest(tx, account)).chest)
    })
  }
  @Post('claim')
  @Header('Cache-Control', 'no-store')
  @HttpCode(200)
  async claim(@Req() req: SessionRequest, @Body() body: unknown) {
    const { periodStart } = parse(afkClaim, body)
    return this.db.$transaction(async (tx) => {
      const account = await lockAccount(tx, req.session.actorId)
      const { chest, now, milestones, goldRemainder, experienceRemainder } =
        await readChest(tx, account)
      const key = { accountId: account.id, periodStart: new Date(periodStart) }
      if (chest.periodStart !== periodStart) {
        const prior = await tx.afkClaim.findUnique({
          where: { accountId_periodStart: key },
        })
        if (!prior) throw new ConflictException('Refresh chest')
        return data({
          chest,
          reward: { gold: prior.gold, experience: prior.experience },
          wallet: { gold: account.gold, experience: account.experience },
        } satisfies AfkSettlement)
      }
      if (!chest.gold && !chest.experience)
        throw new ConflictException('Chest is empty')
      const reward = { gold: chest.gold, experience: chest.experience }
      const receipt = await tx.afkClaim.create({
        data: {
          ...key,
          claimedAt: new Date(now),
          ...reward,
          goldRemainder,
          experienceRemainder,
        },
      })
      const wallet = await tx.account.update({
        where: { id: account.id },
        data: {
          gold: { increment: reward.gold },
          experience: { increment: reward.experience },
        },
        select: { gold: true, experience: true },
      })
      return data({
        reward,
        wallet,
        chest: accrue(milestones, receipt, now).chest,
      } satisfies AfkSettlement)
    })
  }
}
@Module({ imports: [AuthModule], controllers: [AfkController] })
export class AfkModule {}

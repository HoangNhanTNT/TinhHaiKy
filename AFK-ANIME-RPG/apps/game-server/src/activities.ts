import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  Get,
  HttpCode,
  Module,
  NotFoundException,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common'
import {
  BayCombat,
  activityEncounter,
  allowedActivity,
  replayActivity,
  settleActivity,
  type ActivityKind,
} from '@afk/shared-utils'
import { activityStart, bayFinish } from '@afk/shared-validation'
import { lockAccount } from './account-balance'
import { Database } from './database'
import { AuthModule, PlayerGuard, parse } from './auth'
import { data, type SessionRequest } from './http'

const wallet = {
  towerCleared: true,
  gold: true,
  expBooks: true,
  rankBooks: true,
} as const
@Controller('activities')
@UseGuards(PlayerGuard)
class ActivitiesController {
  constructor(private db: Database) {}

  @Get('leaderboard')
  async leaders(@Req() req: SessionRequest) {
    const rows = await this.db.account.findMany({
      where: { towerCleared: { gt: 0 } },
      orderBy: [{ towerCleared: 'desc' }, { createdAt: 'asc' }, { id: 'asc' }],
      take: 20,
      select: { id: true, userId: true, towerCleared: true },
    })
    return data(
      rows.map((row) => ({
        alias: row.id.slice(0, 8).toUpperCase(),
        floor: row.towerCleared,
        self: row.userId === req.session.actorId,
      })),
    )
  }

  @Get()
  async get(@Req() req: SessionRequest) {
    return data(
      await this.db.account.findUniqueOrThrow({
        where: { userId: req.session.actorId },
        select: wallet,
      }),
    )
  }

  @Post('start')
  async start(@Req() req: SessionRequest, @Body() body: unknown) {
    const input = parse(activityStart, body)
    return this.db.$transaction(async (tx) => {
      const { id: accountId } = await lockAccount(tx, req.session.actorId)
      const { towerCleared } = await tx.account.findUniqueOrThrow({
        where: { id: accountId },
        select: { towerCleared: true },
      })
      const prior = await tx.activityAttempt.findUnique({
        where: { id: input.id },
      })
      if (prior) {
        if (
          prior.accountId !== accountId ||
          prior.kind !== input.kind ||
          prior.level !== input.level ||
          prior.finishedAt ||
          !prior.formation.every((n, i) => n === input.formation[i])
        )
          throw new ConflictException('Attempt unavailable')
        return data({ id: prior.id, mastery: prior.mastery })
      }
      if (!allowedActivity(input.kind, input.level, towerCleared))
        throw new ConflictException('Encounter locked')
      await tx.activityAttempt.updateMany({
        where: { accountId, finishedAt: null },
        data: { finishedAt: new Date(), victory: false },
      })
      await tx.activityAttempt.create({
        data: { ...input, accountId, mastery: towerCleared },
      })
      return data({ id: input.id, mastery: towerCleared })
    })
  }

  @Post('finish')
  @HttpCode(200)
  async finish(@Req() req: SessionRequest, @Body() body: unknown) {
    const input = parse(bayFinish, body)
    return this.db.$transaction(async (tx) => {
      const { id: accountId } = await lockAccount(tx, req.session.actorId)
      const attempt = await tx.activityAttempt.findFirst({
        where: { id: input.id, accountId },
      })
      if (!attempt) throw new NotFoundException('Unknown encounter')
      const progress = await tx.account.findUniqueOrThrow({
        where: { id: accountId },
        select: wallet,
      })
      if (attempt.finishedAt)
        return data({
          victory: attempt.victory,
          progress,
          reward: {
            gold: attempt.gold,
            expBooks: attempt.expBooks,
            rankBooks: attempt.rankBooks,
          },
        })
      const kind = attempt.kind as ActivityKind
      const model = new BayCombat(
        1,
        attempt.formation,
        activityEncounter(kind, attempt.level, attempt.mastery),
      )
      if (!replayActivity(model, input.ticks, input.commands))
        throw new BadRequestException('Invalid encounter replay')
      if (
        Date.now() - attempt.startedAt.getTime() + 150 <
        (model.elapsed * 1000) / 3
      )
        throw new ConflictException('Encounter in progress')
      const receipt = settleActivity(
        kind,
        attempt.level,
        model.status === 'victory',
        progress,
      )
      await tx.activityAttempt.update({
        where: { id: attempt.id },
        data: {
          ...receipt.reward,
          victory: receipt.victory,
          finishedAt: new Date(),
        },
      })
      if (receipt.victory)
        await tx.account.update({
          where: { id: accountId },
          data: {
            towerCleared: receipt.progress.towerCleared,
            gold: { increment: receipt.reward.gold },
            expBooks: { increment: receipt.reward.expBooks },
            rankBooks: { increment: receipt.reward.rankBooks },
          },
        })
      return data(receipt)
    })
  }
}
@Module({ imports: [AuthModule], controllers: [ActivitiesController] })
export class ActivitiesModule {}

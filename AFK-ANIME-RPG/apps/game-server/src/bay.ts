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
import { BayCombat, bayStages, type BayReceipt } from '@afk/shared-utils'
import { bayStart, bayFinish } from '@afk/shared-validation'
import { balances, lockAccount } from './account-balance'
import { Database } from './database'
import { AuthModule, PlayerGuard, parse } from './auth'
import { data, type SessionRequest } from './http'

function progress(account: {
  bayClears: number
  gold: number
  experience: number
  diamonds: number
}) {
  return {
    clears: account.bayClears,
    gold: account.gold,
    experience: account.experience,
    diamonds: account.diamonds,
  }
}
@Controller('campaign/bay')
@UseGuards(PlayerGuard)
class BayController {
  constructor(private db: Database) {}
  @Get()
  async get(@Req() req: SessionRequest) {
    return data(
      progress(
        await this.db.account.findUniqueOrThrow({
          where: { userId: req.session.actorId },
          select: balances,
        }),
      ),
    )
  }
  @Post('start')
  async start(@Body() body: unknown, @Req() req: SessionRequest) {
    const input = parse(bayStart, body)
    return this.db.$transaction(async (tx) => {
      const account = await lockAccount(tx, req.session.actorId)
      if (input.stage > account.bayClears + 1)
        throw new ConflictException('Stage locked')
      const prior = await tx.bayAttempt.findUnique({ where: { id: input.id } })
      if (prior) {
        if (
          prior.accountId !== account.id ||
          prior.stage !== input.stage ||
          !prior.formation.every((id, i) => id === input.formation[i])
        )
          throw new ConflictException('Battle identifier already used')
        return data({ id: prior.id })
      }
      return data(
        await tx.bayAttempt.create({
          data: { accountId: account.id, ...input },
          select: { id: true },
        }),
      )
    })
  }
  @Post('finish')
  @HttpCode(200)
  async finish(@Body() body: unknown, @Req() req: SessionRequest) {
    const input = parse(bayFinish, body)
    return this.db.$transaction(async (tx) => {
      let account = await lockAccount(tx, req.session.actorId)
      const attempt = await tx.bayAttempt.findFirst({
        where: { id: input.id, accountId: account.id },
      })
      if (!attempt) throw new NotFoundException('Unknown battle')
      let { victory, gold, experience, diamonds } = attempt
      if (victory === null) {
        const model = new BayCombat(attempt.stage, attempt.formation)
        let cursor = 0
        while (model.tick < input.ticks && model.status === 'fighting') {
          while (
            cursor < input.commands.length &&
            input.commands[cursor][0] === model.tick
          ) {
            const [, kind, value] = input.commands[cursor++]
            model.command(kind, value)
          }
          model.step()
        }
        if (
          cursor !== input.commands.length ||
          model.status === 'fighting' ||
          model.tick !== input.ticks
        )
          throw new BadRequestException('Invalid battle replay')
        if (
          Date.now() - attempt.startedAt.getTime() + 150 <
          (model.elapsed * 1000) / 3
        )
          throw new ConflictException('Battle still in progress')
        victory = model.status === 'victory'
        const stage = bayStages[attempt.stage - 1]
        const first = victory && attempt.stage === account.bayClears + 1
        gold = victory ? stage.gold : 0
        experience = victory ? stage.exp : 0
        diamonds = first ? stage.first : 0
        await tx.bayAttempt.update({
          where: { id: attempt.id },
          data: { victory, finishedAt: new Date(), gold, experience, diamonds },
        })
        if (victory)
          account = await tx.account.update({
            where: { id: account.id },
            select: balances,
            data: {
              bayClears: first ? attempt.stage : account.bayClears,
              gold: { increment: gold },
              experience: { increment: experience },
              diamonds: { increment: diamonds },
            },
          })
      }
      return data({
        progress: progress(account),
        victory,
        reward: { gold, experience, diamonds },
      } satisfies BayReceipt)
    })
  }
}
@Module({ imports: [AuthModule], controllers: [BayController] })
export class BayModule {}

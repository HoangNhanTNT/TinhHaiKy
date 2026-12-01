import { Injectable, Logger, Module } from '@nestjs/common'
import { IoAdapter } from '@nestjs/platform-socket.io'
import {
  ConnectedSocket,
  MessageBody,
  SubscribeMessage,
  WebSocketGateway,
  type OnGatewayConnection,
  type OnGatewayDisconnect,
  type OnGatewayInit,
} from '@nestjs/websockets'
import type { INestApplicationContext } from '@nestjs/common'
import type {
  DuelInvitePayload,
  DuelResultPayload,
  HarborChatItem,
  OnlinePlayerSummary,
} from '@afk/shared-types'
import { heartbeat } from '@afk/shared-validation'
import { randomUUID } from 'node:crypto'
import type { Namespace, ServerOptions, Socket } from 'socket.io'
import { AuthModule } from './auth'
import { AuthService } from './auth.service'
import type { Settings } from './config'
import { Database } from './database'
import {
  computeLevel,
  computePower,
  defaultDisplayName,
  validJobTier,
  validRank,
} from './online-shared'

export class OriginAdapter extends IoAdapter {
  constructor(
    app: INestApplicationContext,
    private readonly settings: Settings,
  ) {
    super(app)
  }
  override createIOServer(port: number, options?: ServerOptions) {
    const transport: Partial<ServerOptions> = {
      ...options,
      cors: { origin: this.settings.originList, credentials: true },
      allowRequest: (req, done) =>
        done(
          null,
          !req.headers.origin ||
            this.settings.originList.includes(req.headers.origin),
        ),
      maxHttpBufferSize: 8192,
    }
    return super.createIOServer(port, transport)
  }
}

interface PendingInvite {
  inviteId: string
  fromAccountId: string
  toAccountId: string
  createdAt: number
}

type DuelExecutor = (
  challengerAccountId: string,
  defenderAccountId: string,
) => Promise<DuelResultPayload>

@Injectable()
export class WorldRealtimeHub {
  private namespace?: Namespace
  private readonly clients = new Map<string, OnlinePlayerSummary>()
  private readonly invites = new Map<string, PendingInvite>()
  private duelExecutor?: DuelExecutor

  attach(namespace: Namespace) {
    this.namespace = namespace
  }

  registerDuelExecutor(fn: DuelExecutor) {
    this.duelExecutor = fn
  }

  async executeDuel(challengerId: string, defenderId: string) {
    if (!this.duelExecutor) throw new Error('Duel executor unavailable')
    return this.duelExecutor(challengerId, defenderId)
  }

  onlineList(): OnlinePlayerSummary[] {
    const byAccount = new Map<string, OnlinePlayerSummary>()
    for (const player of this.clients.values()) {
      byAccount.set(player.accountId, player)
    }
    return [...byAccount.values()].sort(
      (a, b) => b.arenaRating - a.arenaRating || b.power - a.power,
    )
  }

  isOnline(accountId: string) {
    for (const player of this.clients.values()) {
      if (player.accountId === accountId) return true
    }
    return false
  }

  setClient(socketId: string, summary: OnlinePlayerSummary) {
    this.clients.set(socketId, summary)
    this.broadcastPresence()
  }

  updateAccountSummary(
    accountId: string,
    patch: Partial<OnlinePlayerSummary>,
  ) {
    let changed = false
    for (const [sid, current] of this.clients.entries()) {
      if (current.accountId === accountId) {
        this.clients.set(sid, { ...current, ...patch })
        changed = true
      }
    }
    if (changed) this.broadcastPresence()
  }

  setLocation(socketId: string, location: string) {
    const current = this.clients.get(socketId)
    if (!current) return
    current.location = location.slice(0, 40)
    this.broadcastPresence()
  }

  removeClient(socketId: string) {
    if (this.clients.delete(socketId)) {
      this.broadcastPresence()
    }
  }

  getClient(socketId: string) {
    return this.clients.get(socketId)
  }

  saveInvite(invite: PendingInvite) {
    const now = Date.now()
    for (const [id, item] of this.invites.entries()) {
      if (now - item.createdAt > 60_000) this.invites.delete(id)
    }
    this.invites.set(invite.inviteId, invite)
  }

  takeInvite(inviteId: string) {
    const item = this.invites.get(inviteId)
    if (item) this.invites.delete(inviteId)
    return item
  }

  broadcastPresence() {
    this.namespace?.to('harbor').emit('presence:list', this.onlineList())
  }

  broadcastChat(message: HarborChatItem) {
    this.namespace?.to('harbor').emit('chat:message', message)
  }

  broadcastBoss(payload: {
    season: number
    name: string
    hp: number
    maxHp: number
    attackerName: string
    damage: number
    defeated: boolean
  }) {
    this.namespace?.to('harbor').emit('boss:updated', payload)
  }

  emitToAccount(accountId: string, event: string, payload: unknown) {
    if (!this.namespace) return
    for (const [sid, info] of this.clients.entries()) {
      if (info.accountId === accountId) {
        this.namespace.to(sid).emit(event, payload)
      }
    }
  }
}

@WebSocketGateway({ namespace: '/battle' })
class BattleGateway
  implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect
{
  private readonly log = new Logger(BattleGateway.name)
  constructor(
    private readonly auth: AuthService,
    private readonly db: Database,
    private readonly hub: WorldRealtimeHub,
  ) {}

  afterInit(namespace: Namespace) {
    this.hub.attach(namespace)
    namespace.use(async (client, next) => {
      const accessToken: unknown = client.handshake.auth.token
      if (typeof accessToken !== 'string' || accessToken.length > 4096)
        return next(new Error('Unauthorized'))
      try {
        client.data.session = await this.auth.validateAccess(
          accessToken,
          'PLAYER',
        )
        client.data.token = accessToken
        next()
      } catch {
        next(new Error('Unauthorized'))
      }
    })
  }

  async handleConnection(client: Socket) {
    try {
      const actorId = client.data.session?.actorId as string | undefined
      if (!actorId) return
      const account = await this.db.account.findUnique({
        where: { userId: actorId },
        include: {
          user: { select: { email: true } },
          heroes: { select: { heroId: true, evolution: true } },
        },
      })
      if (!account) return
      await client.join('harbor')
      const summary: OnlinePlayerSummary = {
        accountId: account.id,
        displayName:
          account.displayName ||
          defaultDisplayName(account.user.email, account.id),
        heroRank: validRank(account.heroRank),
        jobTier: validJobTier(account.jobTier),
        level: computeLevel(account.experience).level,
        power: computePower(account, account.heroes),
        arenaRating: account.arenaRating,
        location: 'Bến Viễn Chinh',
      }
      this.hub.setClient(client.id, summary)

      const [chatRows, boss] = await Promise.all([
        this.db.harborChatMessage.findMany({
          orderBy: { createdAt: 'desc' },
          take: 25,
        }),
        this.db.worldBoss.findUnique({ where: { id: 1 } }),
      ])
      client.emit('world:snapshot', {
        online: this.hub.onlineList(),
        chat: chatRows.reverse().map(
          (row): HarborChatItem => ({
            id: row.id,
            accountId: row.accountId,
            senderName: row.senderName,
            senderRank: validRank(row.senderRank),
            text: row.text,
            createdAt: row.createdAt.toISOString(),
          }),
        ),
        boss: boss
          ? {
              season: boss.season,
              name: boss.name,
              hp: boss.hp,
              maxHp: boss.maxHp,
            }
          : null,
      })
    } catch (error) {
      this.log.debug('Socket setup error: ' + String(error))
    }
  }

  handleDisconnect(client: Socket) {
    this.hub.removeClient(client.id)
    this.log.debug('Battle socket disconnected')
  }

  @SubscribeMessage('heartbeat')
  async heartbeat(
    @ConnectedSocket() client: Socket,
    @MessageBody() input: unknown,
  ) {
    const result = heartbeat.safeParse(input)
    if (!result.success)
      return { error: { code: 'INVALID_EVENT', message: 'Invalid heartbeat' } }
    const now = Date.now()
    if (now - (client.data.lastHeartbeat ?? 0) < 1000)
      return { error: { code: 'RATE_LIMITED', message: 'Heartbeat too soon' } }
    client.data.lastHeartbeat = now
    try {
      const { sessionId } = await this.auth.validateAccess(
        client.data.token,
        'PLAYER',
      )
      return {
        data: {
          nonce: result.data.nonce,
          sessionId,
          serverTime: new Date().toISOString(),
        },
      }
    } catch {
      client.disconnect(true)
      return undefined
    }
  }

  @SubscribeMessage('presence:location')
  location(
    @ConnectedSocket() client: Socket,
    @MessageBody() input: { location?: unknown },
  ) {
    if (typeof input?.location !== 'string' || !input.location.trim()) return
    this.hub.setLocation(client.id, input.location.trim())
  }

  @SubscribeMessage('chat:send')
  async chat(
    @ConnectedSocket() client: Socket,
    @MessageBody() input: { text?: unknown },
  ) {
    const sender = this.hub.getClient(client.id)
    if (!sender) return { error: { code: 'UNAUTHORIZED', message: 'Offline' } }
    const text = typeof input?.text === 'string' ? input.text.trim() : ''
    if (!text || text.length > 200)
      return { error: { code: 'INVALID_CHAT', message: '1-200 chars required' } }
    const now = Date.now()
    if (now - (client.data.lastChat ?? 0) < 800)
      return { error: { code: 'RATE_LIMITED', message: 'Chat too fast' } }
    client.data.lastChat = now

    const saved = await this.db.harborChatMessage.create({
      data: {
        id: randomUUID(),
        accountId: sender.accountId,
        senderName: sender.displayName,
        senderRank: sender.heroRank,
        text,
      },
    })
    const item: HarborChatItem = {
      id: saved.id,
      accountId: saved.accountId,
      senderName: saved.senderName,
      senderRank: validRank(saved.senderRank),
      text: saved.text,
      createdAt: saved.createdAt.toISOString(),
    }
    this.hub.broadcastChat(item)
    return { data: item }
  }

  @SubscribeMessage('duel:invite')
  inviteDuel(
    @ConnectedSocket() client: Socket,
    @MessageBody() input: { targetAccountId?: unknown },
  ) {
    const sender = this.hub.getClient(client.id)
    if (!sender) return { error: { code: 'UNAUTHORIZED', message: 'Offline' } }
    const targetId =
      typeof input?.targetAccountId === 'string' ? input.targetAccountId : ''
    if (!targetId || targetId === sender.accountId)
      return { error: { code: 'INVALID_TARGET', message: 'Invalid target' } }
    if (!this.hub.isOnline(targetId))
      return { error: { code: 'OFFLINE', message: 'Player is offline' } }
    const now = Date.now()
    if (now - (client.data.lastDuelInvite ?? 0) < 2500)
      return { error: { code: 'RATE_LIMITED', message: 'Wait before inviting' } }
    client.data.lastDuelInvite = now

    const inviteId = randomUUID()
    this.hub.saveInvite({
      inviteId,
      fromAccountId: sender.accountId,
      toAccountId: targetId,
      createdAt: now,
    })
    const payload: DuelInvitePayload = {
      inviteId,
      fromAccountId: sender.accountId,
      fromName: sender.displayName,
      fromRank: sender.heroRank,
      fromPower: sender.power,
    }
    this.hub.emitToAccount(targetId, 'duel:invited', payload)
    return { data: { inviteId } }
  }

  @SubscribeMessage('duel:respond')
  async respondDuel(
    @ConnectedSocket() client: Socket,
    @MessageBody() input: { inviteId?: unknown; accept?: unknown },
  ) {
    const responder = this.hub.getClient(client.id)
    if (!responder)
      return { error: { code: 'UNAUTHORIZED', message: 'Offline' } }
    const inviteId =
      typeof input?.inviteId === 'string' ? input.inviteId : ''
    const invite = this.hub.takeInvite(inviteId)
    if (!invite || invite.toAccountId !== responder.accountId)
      return { error: { code: 'EXPIRED', message: 'Invite expired' } }

    if (!input?.accept) {
      this.hub.emitToAccount(invite.fromAccountId, 'duel:declined', {
        inviteId,
        byName: responder.displayName,
      })
      return { data: { accepted: false } }
    }

    const result = await this.hub.executeDuel(
      invite.fromAccountId,
      invite.toAccountId,
    )
    this.hub.emitToAccount(invite.fromAccountId, 'duel:result', result)
    this.hub.emitToAccount(invite.toAccountId, 'duel:result', result)
    return { data: { accepted: true, result } }
  }
}

@Module({
  imports: [AuthModule],
  providers: [WorldRealtimeHub, BattleGateway],
  exports: [WorldRealtimeHub],
})
export class WebSocketModule {}

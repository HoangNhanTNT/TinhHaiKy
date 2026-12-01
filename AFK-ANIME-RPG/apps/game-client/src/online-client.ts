import { io, type Socket } from 'socket.io-client'
import type {
  DuelInvitePayload,
  DuelResultPayload,
  HarborChatItem,
  OnlinePlayerSummary,
} from '@afk/shared-types'

export interface WorldSnapshotPayload {
  online: OnlinePlayerSummary[]
  chat: HarborChatItem[]
  boss: {
    season: number
    name: string
    hp: number
    maxHp: number
  } | null
}

export interface BossBroadcastPayload {
  season: number
  name: string
  hp: number
  maxHp: number
  attackerName: string
  damage: number
  defeated: boolean
}

export interface OnlineRealtimeListeners {
  onSnapshot?: (snapshot: WorldSnapshotPayload) => void
  onPresence?: (players: OnlinePlayerSummary[]) => void
  onChat?: (message: HarborChatItem) => void
  onBoss?: (boss: BossBroadcastPayload) => void
  onDuelInvited?: (invite: DuelInvitePayload) => void
  onDuelDeclined?: (payload: { inviteId: string; byName: string }) => void
  onDuelResult?: (result: DuelResultPayload) => void
  onStatus?: (connected: boolean) => void
}

export class OnlineRealtimeClient {
  private socket: Socket | null = null
  private listeners: OnlineRealtimeListeners = {}

  setListeners(listeners: OnlineRealtimeListeners) {
    this.listeners = listeners
  }

  isConnected() {
    return Boolean(this.socket?.connected)
  }

  connect(token: string) {
    this.disconnect()
    if (!token) return
    const origin = import.meta.env.VITE_API_ORIGIN || window.location.origin
    const socket = io(`${origin}/battle`, {
      auth: { token },
      transports: ['websocket', 'polling'],
      reconnection: true,
      reconnectionDelay: 1500,
    })
    this.socket = socket
    socket.on('connect', () => this.listeners.onStatus?.(true))
    socket.on('disconnect', () => this.listeners.onStatus?.(false))
    socket.on('world:snapshot', (data: WorldSnapshotPayload) =>
      this.listeners.onSnapshot?.(data),
    )
    socket.on('presence:list', (players: OnlinePlayerSummary[]) =>
      this.listeners.onPresence?.(players),
    )
    socket.on('chat:message', (msg: HarborChatItem) =>
      this.listeners.onChat?.(msg),
    )
    socket.on('boss:updated', (boss: BossBroadcastPayload) =>
      this.listeners.onBoss?.(boss),
    )
    socket.on('duel:invited', (invite: DuelInvitePayload) =>
      this.listeners.onDuelInvited?.(invite),
    )
    socket.on('duel:declined', (payload: { inviteId: string; byName: string }) =>
      this.listeners.onDuelDeclined?.(payload),
    )
    socket.on('duel:result', (result: DuelResultPayload) =>
      this.listeners.onDuelResult?.(result),
    )
  }

  disconnect() {
    if (this.socket) {
      this.socket.disconnect()
      this.socket = null
    }
    this.listeners.onStatus?.(false)
  }

  setLocation(location: string) {
    this.socket?.emit('presence:location', { location })
  }

  sendChat(text: string): Promise<{ error?: { message: string } }> {
    return new Promise((resolve) => {
      if (!this.socket?.connected) {
        resolve({ error: { message: 'Socket disconnected' } })
        return
      }
      this.socket
        .timeout(4000)
        .emit('chat:send', { text }, (_err: unknown, res?: { error?: { message: string } }) => {
          resolve(res ?? {})
        })
    })
  }

  inviteDuel(targetAccountId: string): Promise<{ error?: { message: string } }> {
    return new Promise((resolve) => {
      if (!this.socket?.connected) {
        resolve({ error: { message: 'Socket disconnected' } })
        return
      }
      this.socket
        .timeout(4000)
        .emit(
          'duel:invite',
          { targetAccountId },
          (_err: unknown, res?: { error?: { message: string } }) => {
            resolve(res ?? {})
          },
        )
    })
  }

  respondDuel(
    inviteId: string,
    accept: boolean,
  ): Promise<{ error?: { message: string } }> {
    return new Promise((resolve) => {
      if (!this.socket?.connected) {
        resolve({ error: { message: 'Socket disconnected' } })
        return
      }
      this.socket
        .timeout(4000)
        .emit(
          'duel:respond',
          { inviteId, accept },
          (_err: unknown, res?: { error?: { message: string } }) => {
            resolve(res ?? {})
          },
        )
    })
  }
}

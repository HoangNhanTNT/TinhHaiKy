import type { AfkChest, AfkSettlement } from '@afk/shared-types'
import {
  waves,
  type BayProgress,
  type BayCommand,
  type BayReceipt,
} from '@afk/shared-utils'
export { enemies, heroes, waves, bayStages } from '@afk/shared-utils'
import { team, type Local } from './hub-data'
export const tactics: Local[] = [
  [
    'Sáu tướng tự đánh. Chạm tướng sáng viền khi đầy nộ để tung tuyệt kỹ.',
    'Your six heroes fight automatically. Tap a glowing hero to release their ultimate.',
  ],
  [
    'Chạm vào tay nỏ bên địch để cả đội tập trung hỏa lực vào hàng sau.',
    'Tap a crossbow enemy to focus your attacks on the back line.',
  ],
  [
    'Các thích khách tập kích hàng sau. Đổi Lyra sang vị trí an toàn trước trận.',
    'Ambushers dive the back line. Move Lyra to a safer position before battle.',
  ],
  [
    'Hai đợt liên tiếp. Giữ nộ cuối đợt đầu để tung tuyệt kỹ vào đợt sau.',
    'Two waves. Save rage at the end of the first for the next wave.',
  ],
  [
    'Giữ 100 nộ cho Kael. Bấm Phá Thế khi Hộ Vệ giơ mỏ neo để ngắt cú quét.',
    'Save 100 rage on Kael. Use Guard Break while the Warden raises its anchor.',
  ],
  ...waves
    .slice(5)
    .map(
      (wave): Local =>
        wave.some((group) => group.includes('warden'))
          ? [
              'Dồn hỏa lực vào hộ vệ và giữ Phá Thế để ngắt Quét neo.',
              'Focus the escort and save Guard Break for Anchor Sweep.',
            ]
          : [
              'Ưu tiên tay nỏ, giữ nộ khi sắp sang đợt mới.',
              'Focus arbalists and save rage for the next wave.',
            ],
    ),
]
export const crew = team
export const originalFormation = [0, 1, 2, 3, 4, 5]
export type BayApi = <T>(path: string, body?: unknown) => Promise<T>
export class BayHttpError extends Error {
  constructor(readonly status: number) {
    super('Campaign request failed')
  }
}
export class BaySave {
  account: BayProgress | null = null
  private get journal() {
    return this.prefix + 'receipt.'
  }
  constructor(
    private key: string,
    private api?: BayApi,
  ) {}
  get profileKey() {
    return this.key
  }
  get online() {
    return !!this.api
  }
  get limit() {
    return this.online ? waves.length : 5
  }
  async load() {
    if (!this.api) return
    for (const key of Object.keys(localStorage).filter((key) =>
      key.startsWith(this.journal),
    )) {
      const raw = localStorage.getItem(key)
      if (!raw) continue
      try {
        const body = JSON.parse(raw)
        if (!body || this.journal + body.id !== key)
          throw new SyntaxError('Invalid saved receipt')
        await this.send(body)
      } catch (error) {
        if (
          error instanceof SyntaxError ||
          (error instanceof BayHttpError &&
            [400, 404, 413].includes(error.status))
        ) {
          localStorage.removeItem(key)
        } else throw error
      }
    }
    this.account = await this.api<BayProgress>('campaign/bay')
  }
  get pendingChest(): number | null {
    const stored = sessionStorage.getItem(this.prefix + 'afk')
    return stored ? Number(stored) : null
  }
  previewChest() {
    return this.api!<AfkChest>('afk')
  }
  async collectChest(periodStart: number) {
    const key = this.prefix + 'afk'
    sessionStorage.setItem(key, String(periodStart))
    try {
      const result = await this.api!<AfkSettlement>('afk/claim', {
        periodStart,
      })
      if (this.account) Object.assign(this.account, result.wallet)
      sessionStorage.removeItem(key)
      return result
    } catch (error) {
      if (error instanceof BayHttpError && error.status === 409)
        sessionStorage.removeItem(key)
      throw error
    }
  }
  async start(id: string, stage: number, formation: number[]) {
    if (!this.api) return ''
    return (
      await this.api<{ id: string }>('campaign/bay/start', {
        id,
        stage,
        formation,
      })
    ).id
  }
  async finish(
    stage: number,
    id: string,
    ticks: number,
    commands: BayCommand[],
    won: boolean,
  ) {
    if (!this.api) {
      if (won && stage === this.clears + 1)
        localStorage.setItem(this.prefix + 'clear', String(stage))
      return null
    }
    const body = { id, ticks, commands }
    localStorage.setItem(this.journal + id, JSON.stringify(body))
    return this.send(body)
  }
  private async send(body: {
    id: string
    ticks: number
    commands: BayCommand[]
  }) {
    const receipt = await this.api!<BayReceipt>('campaign/bay/finish', body)
    this.account = receipt.progress
    localStorage.removeItem(this.journal + body.id)
    return receipt
  }
  private get prefix() {
    return 'thk.blackwater.v1.' + this.key + '.'
  }
  get clears() {
    if (this.online) return this.account?.clears ?? 0
    const count = Number(localStorage.getItem(this.prefix + 'clear'))
    return Number.isInteger(count) && count >= 0 && count <= waves.length
      ? count
      : 0
  }
  private serverFormation: number[] | null = null
  setServerFormation(slots: number[]) {
    if (
      slots.length === 6 &&
      originalFormation.every((id) => slots.includes(id))
    ) {
      this.serverFormation = [...slots]
      localStorage.setItem(this.prefix + 'slots', slots.join(','))
    }
  }
  get formation() {
    if (this.serverFormation) return [...this.serverFormation]
    const stored =
      localStorage
        .getItem(this.prefix + 'slots')
        ?.split(',')
        .map(Number) ?? []
    return stored.length === 6 &&
      originalFormation.every((id) => stored.includes(id))
      ? stored
      : [...originalFormation]
  }
  set formation(slots: number[]) {
    this.serverFormation = [...slots]
    localStorage.setItem(this.prefix + 'slots', slots.join(','))
    if (this.api) {
      void this.api('online/formation', { formation: slots }).catch(() => {})
    }
  }
}

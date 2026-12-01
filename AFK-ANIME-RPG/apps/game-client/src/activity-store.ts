import {
  emptyActivity,
  settleActivity,
  type ActivityKind,
  type ActivityProgress,
  type ActivityReceipt,
  type BayCommand,
} from '@afk/shared-utils'
import type { BayApi } from './bay-data'

interface Journal {
  id: string
  kind: ActivityKind
  level: number
  ticks: number
  commands: BayCommand[]
  won: boolean
}
export class ActivityStore {
  state: ActivityProgress = emptyActivity()
  private key: string
  constructor(
    readonly account: string,
    private api?: BayApi,
  ) {
    this.key = 'thk.activities.v1.' + account
  }
  get online() {
    return !!this.api
  }
  async leaderboard() {
    return this.api
      ? await this.api<{ alias: string; floor: number; self: boolean }[]>(
          'activities/leaderboard',
        )
      : this.state.towerCleared
        ? [{ alias: '', floor: this.state.towerCleared, self: true }]
        : []
  }
  async load() {
    for (const key of Object.keys(localStorage).filter((k) =>
      k.startsWith(this.key + '.pending.'),
    )) {
      const text = localStorage.getItem(key)
      if (text) await this.commit(JSON.parse(text))
    }
    this.state = this.api
      ? await this.api<ActivityProgress>('activities')
      : this.readGuest().state
  }
  private readGuest(): {
    state: ActivityProgress
    receipts: Record<string, ActivityReceipt>
  } {
    return (
      JSON.parse(localStorage.getItem(this.key) || 'null') ?? {
        state: emptyActivity(),
        receipts: {},
      }
    )
  }
  async start(
    id: string,
    kind: ActivityKind,
    level: number,
    formation: number[],
  ) {
    if (this.api)
      return (
        await this.api<{ mastery: number }>('activities/start', {
          id,
          kind,
          level,
          formation,
        })
      ).mastery
    return this.readGuest().state.towerCleared
  }
  async finish(entry: Journal) {
    localStorage.setItem(
      this.key + '.pending.' + entry.id,
      JSON.stringify(entry),
    )
    return this.commit(entry)
  }
  private async commit(entry: Journal) {
    let receipt: ActivityReceipt
    if (this.api)
      receipt = await this.api<ActivityReceipt>('activities/finish', {
        id: entry.id,
        ticks: entry.ticks,
        commands: entry.commands,
      })
    else {
      const apply = () => {
        const saved = this.readGuest()
        const old = saved.receipts[entry.id]
        if (old) return { ...old, progress: saved.state }
        const result = settleActivity(
          entry.kind,
          entry.level,
          entry.won,
          saved.state,
        )
        saved.state = result.progress
        saved.receipts[entry.id] = result
        // Keep pending journals replayable across tabs, prune acknowledgements only.
        for (const id of Object.keys(saved.receipts).slice(0, -40))
          if (!localStorage.getItem(this.key + '.pending.' + id))
            delete saved.receipts[id]
        localStorage.setItem(this.key, JSON.stringify(saved))
        return result
      }
      receipt = navigator.locks
        ? await navigator.locks.request(this.key, apply)
        : apply()
    }
    this.state = receipt.progress
    localStorage.removeItem(this.key + '.pending.' + entry.id)
    return receipt
  }
}

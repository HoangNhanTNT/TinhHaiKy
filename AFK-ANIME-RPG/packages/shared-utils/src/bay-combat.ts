import { enemies, heroes, waves, type EnemyKind } from './bay-rules'

export interface Fighter {
  id: number
  kind: EnemyKind | 'hero'
  x: number
  lane: number
  hp: number
  maxHp: number
  atk: number
  reach: number
  rage: number
  cooldown: number
  technique: number
  broken: number
}

export type StrikeKind = 'attack' | 'skill' | 'ultimate' | 'heal' | 'sweep'

export interface Strike {
  from: Fighter
  to: Fighter
  amount: number
  ultimate: boolean
  kind?: StrikeKind
}
export const STEP = 1 / 30
export interface Encounter {
  groups: EnemyKind[][]
  allyScale: number
  enemyHp: number
  enemyAttack: number
}

export class BayCombat {
  allies: Fighter[]
  foes: Fighter[] = []
  wave = 0
  private commandCount = 0
  tick = 0
  onCommand?: (command: BayCommand) => void
  command(kind: BayCommand[1], value: number) {
    if (this.status !== 'fighting' || this.commandCount >= 720) return
    if (kind === 'skill' && !this.use(value)) return
    if (kind === 'focus') {
      if (
        this.focus === value ||
        !this.foes.some((foe) => foe.id === value && foe.hp > 0)
      )
        return
      this.focus = value
    }
    if (kind === 'auto') {
      if (this.auto === Boolean(value)) return
      this.auto = Boolean(value)
    }
    this.commandCount++
    this.onCommand?.([this.tick, kind, value])
  }
  elapsed = 0
  status: 'fighting' | 'victory' | 'defeat' = 'fighting'
  focus = -1
  castLeft = 0
  castLane = 0
  interrupts = 0
  sweeps = 0
  auto = false
  onStrike?: (strike: Strike) => void
  onInterrupt?: (boss: Fighter, breaker: Fighter) => void
  private bossClock = 0
  private nextId = 6
  constructor(
    readonly stage: number,
    formation: number[],
    readonly encounter?: Encounter,
  ) {
    this.allies = heroes.map((data, id) => {
      const slot = formation.indexOf(id)
      return {
        id,
        kind: 'hero',
        lane: slot % 2,
        x: 35 - Math.floor(slot / 2) * 12,
        hp: Math.round(data.hp * (encounter?.allyScale ?? 1)),
        maxHp: Math.round(data.hp * (encounter?.allyScale ?? 1)),
        atk: data.atk * (encounter?.allyScale ?? 1),
        reach: data.range,
        rage: 25,
        cooldown: id * 0.15,
        technique: 3.5 + id * 0.36,
        broken: 0,
      }
    })
    this.spawn()
  }
  private spawn() {
    this.focus = -1
    this.castLeft = 0
    this.bossClock = 4.5
    this.foes = (this.encounter?.groups ?? waves[this.stage - 1])[this.wave].map((kind, i) => {
      const data = enemies[kind]
      const hp = Math.round(data.hp * (this.encounter?.enemyHp ?? (1 + (this.stage - 1) * 0.075)))
      return {
        id: this.nextId++,
        kind,
        lane: i % 2,
        x: kind === 'diver' ? 17 : 73 + Math.floor(i / 2) * 13,
        hp,
        maxHp: hp,
        atk: data.atk * (this.encounter?.enemyAttack ?? 1),
        reach: data.range,
        rage: 0,
        cooldown: 0.5 + i * 0.18,
        technique: 0,
        broken: 0,
      }
    })
  }
  private target(unit: Fighter, group: Fighter[]) {
    const live = group.filter((other) => other.hp > 0)
    if (unit.kind === 'hero') {
      const marked = live.find((other) => other.id === this.focus)
      if (marked) return marked
    }
    const distance = (other: Fighter) =>
      Math.abs(other.x - unit.x) + Math.abs(other.lane - unit.lane) * 9
    return live.sort((a, b) => distance(a) - distance(b))[0]
  }
  private strike(
    from: Fighter,
    to: Fighter,
    power: number,
    ultimate = false,
    kind: StrikeKind = ultimate ? 'ultimate' : power < 0 ? 'heal' : 'attack',
  ) {
    const initial = to.hp
    to.hp =
      power < 0
        ? Math.min(to.maxHp, to.hp - Math.round(power * (this.encounter?.allyScale ?? 1)))
        : Math.max(0, to.hp - Math.round(power * (to.broken > 0 ? 1.2 : 1)))
    if (power > 0 && to.kind === 'hero') to.rage = Math.min(100, to.rage + 8)
    this.onStrike?.({ from, to, amount: initial - to.hp, ultimate, kind })
  }
  use(id: number) {
    const unit = this.allies[id]
    if (!unit || unit.rage < 100 || unit.hp <= 0 || this.status !== 'fighting')
      return false
    const boss = this.foes.find((foe) => foe.kind === 'warden' && foe.hp > 0)
    const target = (id === 1 && boss) || this.target(unit, this.foes)
    if (!target) return false
    unit.rage = 0
    if (id === 1) {
      target.broken = 3
      if (target === boss && this.castLeft > 0) {
        this.castLeft = 0
        this.bossClock = 8
        this.interrupts++
        this.onInterrupt?.(boss, unit)
      }
    }
    if (id === 5)
      this.allies
        .filter((ally) => ally.hp > 0)
        .forEach((ally) => this.strike(unit, ally, -90, true, 'ultimate'))
    else if (id === 3)
      this.foes
        .filter((foe) => foe.hp > 0)
        .forEach((foe) => this.strike(unit, foe, unit.atk * 3, true, 'ultimate'))
    else this.strike(unit, target, unit.atk * (id === 4 ? 6 : 4), true, 'ultimate')
    return true
  }
  private act(unit: Fighter, group: Fighter[]) {
    if (unit.hp <= 0) return
    unit.cooldown -= STEP
    unit.technique -= STEP
    unit.broken = Math.max(0, unit.broken - STEP)
    if (unit.kind === 'warden' && this.castLeft > 0) return
    const target = this.target(unit, group)
    if (!target) return
    if (Math.abs(target.x - unit.x) > unit.reach) {
      unit.x += Math.sign(target.x - unit.x) * STEP * 9
      return
    }
    if (unit.cooldown > 0) return
    if (unit.kind === 'hero' && unit.technique <= 0) {
      unit.technique = 6 + unit.id * 0.3
      unit.cooldown = 0.75
      if (unit.id === 5) {
        this.allies
          .filter((ally) => ally.hp > 0 && ally.lane === unit.lane)
          .forEach((ally) => this.strike(unit, ally, -38, false, 'heal'))
      } else if (unit.id === 3) {
        group
          .filter((foe) => foe.hp > 0 && foe.lane === target.lane)
          .forEach((foe) => this.strike(unit, foe, unit.atk * 1.3, false, 'skill'))
      } else {
        this.strike(unit, target, unit.atk * 1.65, false, 'skill')
      }
      unit.rage = Math.min(100, unit.rage + 12)
      return
    }
    if (unit.id === 5) {
      const patient = this.allies
        .filter((ally) => ally.hp > 0)
        .sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0]
      if (patient && patient.hp < patient.maxHp * 0.88)
        this.strike(unit, patient, -32, false, 'heal')
      else this.strike(unit, target, unit.atk, false, 'attack')
    } else this.strike(unit, target, unit.atk, false, 'attack')
    unit.cooldown = unit.kind === 'hero' ? 1.02 + unit.id * 0.04 : 1.48
    if (unit.kind === 'hero') unit.rage = Math.min(100, unit.rage + 12)
  }
  step() {
    if (this.status !== 'fighting') return
    this.tick++
    this.elapsed += STEP
    const boss = this.foes.find((unit) => unit.kind === 'warden' && unit.hp > 0)
    if (boss) {
      if (this.castLeft > 0) {
        this.castLeft = Math.max(0, this.castLeft - STEP)
        if (this.castLeft === 0) {
          this.allies
            .filter((ally) => ally.hp > 0 && ally.lane === this.castLane)
            .forEach((ally) => this.strike(boss, ally, 175 * (this.encounter?.enemyAttack ?? 1), true, 'sweep'))
          this.sweeps++
          this.bossClock = 7
        }
      } else {
        this.bossClock -= STEP
        if (this.bossClock <= 0) {
          this.castLeft = 2
          const upper = this.allies.filter(
            (unit) => unit.hp > 0 && unit.lane === 0,
          ).length
          const lower = this.allies.filter(
            (unit) => unit.hp > 0 && unit.lane === 1,
          ).length
          this.castLane = upper >= lower ? 0 : 1
        }
      }
    }
    for (const unit of this.allies) {
      this.act(unit, this.foes)
      if (this.auto && (unit.id !== 1 || !boss || this.castLeft > 0))
        this.use(unit.id)
    }
    for (const foe of this.foes) this.act(foe, this.allies)
    if (this.foes.every((unit) => unit.hp === 0)) {
      if (this.wave + 1 === (this.encounter?.groups ?? waves[this.stage - 1]).length)
        this.status = 'victory'
      else {
        this.wave++
        this.spawn()
      }
    }
    if (
      this.status === 'fighting' &&
      (this.elapsed >= 90 || this.allies.every((unit) => unit.hp === 0))
    )
      this.status = 'defeat'
  }
}

export type BayCommand = [
  tick: number,
  kind: 'auto' | 'skill' | 'focus',
  value: number,
]
export interface BayProgress {
  clears: number
  gold: number
  experience: number
  diamonds: number
}
export interface BayReceipt {
  progress: BayProgress
  reward: { gold: number; experience: number; diamonds: number }
  victory: boolean
}

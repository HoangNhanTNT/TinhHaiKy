import { preloadBattleArt } from './battle-art'
import type { BayCommand, BayReceipt } from '@afk/shared-utils'
import Phaser from 'phaser'
import type { Locale } from '@afk/shared-types'
import { BayCombat, STEP } from './bay-combat'
import { BayField } from './bay-field'
import {
  BaySave,
  bayStages,
  crew,
  enemies,
  heroes,
  tactics,
  waves,
} from './bay-data'
import { art, button, local, translator } from './hub-components'
import { SCENES } from './navigation'
import './bay.css'

const SKILL_ICON_FILES = [
  'swordsman-ult.webp',
  'kael-ult.webp',
  'sable-ult.webp',
  'orin-ult.webp',
  'nera-ult.webp',
  'lyra-ult.webp',
]
const HERO_PORTRAIT_FILES = [
  'swordsman-female.png',
  'kael.webp',
  'sable.webp',
  'orin.webp',
  'nera.webp',
  'lyra.webp',
]

export interface BayLaunch {
  stage: number
  save: BaySave
  exit: () => void
}
export class BayScene extends Phaser.Scene {
  private run!: BayLaunch
  private model!: BayCombat
  private field?: BayField
  private slots: number[] = []
  private picked = -1
  private phase: 'ready' | 'playing' | 'result' = 'ready'
  private attempt = ''
  private commands: BayCommand[] = []
  private receipt: BayReceipt | null = null
  private busy = false
  private networkError = false
  private speed = 1
  private auto = false
  private autoNext = false
  private nextDelay = 0
  private carry = 0
  private hudStamp = ''
  private feedbackUntil = 0
  private cutinTimer?: number
  private reduceFx = false
  private view!: HTMLElement
  constructor(
    private language: () => Locale,
    private redraw: (fn: () => void) => void,
  ) {
    super(SCENES.bay)
  }
  preload() {
    preloadBattleArt(this)
  }
  create(data: BayLaunch) {
    this.run = data
    this.slots = data.save.formation
    this.auto = localStorage.getItem('thk.bay.auto-skill') === 'on'
    this.autoNext = localStorage.getItem('thk.preview.auto') === 'on'
    this.reduceFx = localStorage.getItem('thk.bay.fx') === 'reduced'
    this.speed = 1
    this.view = document.getElementById('view')!
    this.view.className = 'battle-view'
    this.view.innerHTML =
      '<div class="bay-shell"><div class="bay-heading"></div><div class="bay-arena"><div class="bay-alert" role="status"></div><div class="bay-cutin" aria-hidden="true"></div></div><div class="bay-hud"></div></div>'
    const canvas = document.getElementById('game-canvas')!
    const home = canvas.parentElement!
    this.view.querySelector('.bay-arena')!.prepend(canvas)
    const observer = new ResizeObserver(() => this.scale.refresh())
    observer.observe(canvas)
    this.scale.refresh()
    this.view.onclick = (event) => {
      const action = (event.target as HTMLElement).closest<HTMLButtonElement>(
        'button[data-action]',
      )?.dataset.action
      if (action) this.action(action)
    }
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
      window.clearTimeout(this.cutinTimer)
      observer.disconnect()
      home.prepend(canvas)
      this.field?.destroy()
      this.field = undefined
      this.view.classList.remove('battle-view')
      this.view.onclick = null
      this.scale.refresh()
    })
    this.prepare(data.stage)
    this.redraw(() => this.render())
    window.scrollTo(0, 0)
  }
  private prepare(stage: number) {
    this.run.stage = Phaser.Math.Clamp(
      stage,
      1,
      Math.min(this.run.save.limit, this.run.save.clears + 1),
    )
    this.phase = 'ready'
    this.attempt = crypto.randomUUID()
    this.receipt = null
    this.busy = false
    this.networkError = false
    this.commands = []
    this.picked = -1
    this.carry = 0
    this.feedbackUntil = 0
    this.clearCutin()
    this.field?.destroy()
    this.model = new BayCombat(this.run.stage, this.slots)
    this.model.onCommand = (command) => this.commands.push(command)
    this.field = new BayField(this, this.model, this.language)
    this.field.reduceFx = this.reduceFx
    this.field.onUltimate = (heroId) => this.showCutin(heroId)
    this.render()
  }
  private clearCutin() {
    window.clearTimeout(this.cutinTimer)
    const box = this.view?.querySelector<HTMLElement>('.bay-cutin')
    if (box) {
      box.classList.remove('active')
      box.innerHTML = ''
    }
  }
  private showCutin(heroId: number) {
    if (this.reduceFx || !this.view) return
    const box = this.view.querySelector<HTMLElement>('.bay-cutin')
    const data = heroes[heroId]
    const member = crew[heroId]
    if (!box || !data || !member) return
    window.clearTimeout(this.cutinTimer)
    box.innerHTML =
      '<img class="cutin-hero" src="' +
      art(HERO_PORTRAIT_FILES[heroId]) +
      '" alt=""><div><img class="cutin-icon" src="' +
      import.meta.env.BASE_URL +
      'assets/skills/' +
      SKILL_ICON_FILES[heroId] +
      '" alt=""><span><strong>' +
      member.name +
      '</strong><small>' +
      local(data.skill, this.language()) +
      '</small></span></div>'
    box.classList.remove('active')
    void box.offsetWidth
    box.classList.add('active')
    this.cutinTimer = window.setTimeout(() => this.clearCutin(), 1100)
  }
  private async begin() {
    this.busy = true
    this.networkError = false
    this.render()
    try {
      this.attempt = await this.run.save.start(
        this.attempt,
        this.run.stage,
        this.slots,
      )
      this.phase = 'playing'
      this.model.command('auto', Number(this.auto))
    } catch {
      this.networkError = true
    }
    this.busy = false
    this.render()
  }
  private async settle() {
    this.busy = true
    this.networkError = false
    this.render()
    try {
      this.receipt = await this.run.save.finish(
        this.run.stage,
        this.attempt,
        this.model.tick,
        this.commands,
        this.model.status === 'victory',
      )
    } catch {
      this.networkError = true
    }
    this.busy = false
    this.render()
  }
  private action(action: string) {
    const [verb, arg] = action.split(':')
    if (this.busy) return
    if (verb === 'save' && this.phase === 'result') {
      void this.settle()
      return
    }
    if (verb === 'exit') {
      this.run.exit()
      return
    }
    if (verb === 'stage' && this.phase === 'ready') this.prepare(Number(arg))
    if (verb === 'slot' && this.phase === 'ready') {
      const slot = Number(arg)
      if (this.picked < 0) this.picked = slot
      else {
        const first = this.picked
        ;[this.slots[first], this.slots[slot]] = [
          this.slots[slot],
          this.slots[first],
        ]
        this.run.save.formation = this.slots
        this.prepare(this.run.stage)
      }
    }
    if (verb === 'start' && this.phase === 'ready') {
      void this.begin()
      return
    }
    if (verb === 'skill' && this.phase === 'playing') {
      const before = this.model.interrupts
      this.model.command('skill', Number(arg))
      if (this.model.interrupts > before)
        this.feedbackUntil = this.model.elapsed + 4
    }
    if (verb === 'target' && this.phase === 'playing')
      this.model.command('focus', Number(arg))
    if (verb === 'speed') this.speed = (this.speed % 3) + 1
    if (verb === 'auto') {
      this.auto = !this.auto
      this.model.command('auto', Number(this.auto))
      localStorage.setItem('thk.bay.auto-skill', this.auto ? 'on' : 'off')
    }
    if (verb === 'fx') {
      this.reduceFx = !this.reduceFx
      if (this.field) this.field.reduceFx = this.reduceFx
      if (this.reduceFx) this.clearCutin()
      localStorage.setItem('thk.bay.fx', this.reduceFx ? 'reduced' : 'full')
    }
    if (verb === 'advance') {
      this.autoNext = !this.autoNext
      localStorage.setItem('thk.preview.auto', this.autoNext ? 'on' : 'off')
      this.nextDelay = 3
    }
    if (verb === 'retry' && this.phase === 'result')
      this.prepare(this.run.stage)
    if (
      verb === 'next' &&
      this.phase === 'result' &&
      this.model.status === 'victory' &&
      this.run.stage < this.run.save.limit
    )
      this.prepare(this.run.stage + 1)
    this.render()
  }
  private skillButtons() {
    const base = import.meta.env.BASE_URL + 'assets/skills/'
    return heroes
      .map((data, i) =>
        button(
          'skill:' + i,
          '<div class="bay-skill-head"><img class="bay-skill-icon" src="' +
            base +
            SKILL_ICON_FILES[i] +
            '" alt=""><div><strong>' +
            crew[i].name +
            '</strong><span>' +
            local(data.skill, this.language()) +
            '</span></div></div><small></small><progress max="100" value="0"></progress>',
          'bay-skill',
          'data-skill="' + i + '"',
        ),
      )
      .join('')
  }
  private render() {
    const t = translator(this.language()),
      stage = this.run.stage
    const title = local(bayStages[stage - 1].name, this.language())
    this.view.querySelector('.bay-heading')!.innerHTML =
      '<div><small>' +
      t('VỊNH TRIỀU ĐEN', 'BLACKWATER BAY') +
      ' &nbsp; / &nbsp; 1–' +
      stage +
      '</small><h1>' +
      title +
      '</h1></div>' +
      button('exit', t('Rời chiến dịch', 'Leave campaign'))
    const hud = this.view.querySelector('.bay-hud')!
    if (this.phase === 'ready') {
      const stages = bayStages
        .slice(0, this.run.save.limit)
        .map((_, i) =>
          button(
            'stage:' + (i + 1),
            '1–' + (i + 1) + (i < this.run.save.clears ? ' ✓' : ''),
            stage === i + 1 ? 'primary' : 'outline',
            i > this.run.save.clears ? 'disabled' : '',
          ),
        )
        .join('')
      const positions = [
        t('Trước', 'Front'),
        t('Giữa', 'Middle'),
        t('Sau', 'Rear'),
      ]
      hud.innerHTML =
        '<div class="bay-row">' +
        stages +
        '</div><p>' +
        local(tactics[stage - 1], this.language()) +
        '</p><div class="bay-crew">' +
        this.slots
          .map((id, slot) =>
            button(
              'slot:' + slot,
              '<div class="bay-skill-head"><img class="bay-skill-icon" src="' +
                art(HERO_PORTRAIT_FILES[id]) +
                '" alt=""><div><strong>' +
                crew[id].name +
                '</strong><span>' +
                positions[Math.floor(slot / 2)] +
                ' · ' +
                (slot % 2 === 0 ? '↑' : '↓') +
                '</span></div></div>',
              this.picked === slot ? 'bay-skill selected' : 'bay-skill',
            ),
          )
          .join('') +
        '</div><div class="bay-row"><small>' +
        (this.run.save.online
          ? t(
              '15 ải · Tiến độ và thưởng lưu theo tài khoản.',
              '15 stages · Progress and rewards saved to your account.',
            )
          : t(
              'Bản khách · 5 ải. Đăng nhập để chơi 15 ải và nhận thưởng.',
              'Guest trial · 5 stages. Sign in for 15 stages and rewards.',
            )) +
        '</small>' +
        button('start', t('Ra trận', 'Start battle'), 'primary') +
        '</div>'
    } else if (this.phase === 'playing') {
      hud.innerHTML =
        '<div class="bay-row"><strong data-clock></strong><div>' +
        button('speed', '×' + this.speed) +
        button(
          'auto',
          t('Tự dùng tuyệt kỹ', 'Auto ultimates') +
            ' · ' +
            (this.auto ? t('Bật', 'On') : t('Tắt', 'Off')),
        ) +
        button(
          'fx',
          t('Hiệu ứng', 'FX') +
            ' · ' +
            (this.reduceFx ? t('Gọn', 'Low') : t('Đầy đủ', 'Full')),
        ) +
        '</div></div><div class="bay-crew">' +
        this.skillButtons() +
        '</div><div class="bay-targets"></div>'
    } else {
      const won =
        (this.receipt?.victory ?? true) && this.model.status === 'victory'
      hud.innerHTML =
        '<h2>' +
        (won
          ? stage === this.run.save.limit
            ? t('Đã chinh phục Vịnh Triều Đen!', 'Blackwater Bay cleared!')
            : t('Chiến thắng', 'Victory')
          : t('Thất bại', 'Defeat')) +
        '</h2><p>' +
        t('Thời gian', 'Time') +
        ' ' +
        Math.ceil(this.model.elapsed) +
        's · ' +
        t('Tướng còn sống', 'Survivors') +
        ' ' +
        this.model.allies.filter((a) => a.hp > 0).length +
        '/6' +
        (stage % 5 === 0
          ? ' · ' +
            t('Ngắt chiêu', 'Interrupts') +
            ' ' +
            this.model.interrupts +
            ' · ' +
            t('Quét neo', 'Anchor sweeps') +
            ' ' +
            this.model.sweeps
          : '') +
        '</p>' +
        (this.receipt
          ? '<p data-receipt>' +
            t('Đã lưu', 'Saved') +
            ' · +' +
            this.receipt.reward.gold +
            ' ' +
            t('vàng', 'gold') +
            ' · +' +
            this.receipt.reward.experience +
            ' EXP' +
            (this.receipt.reward.diamonds
              ? ' · ' +
                t('Lần đầu', 'First clear') +
                ' +' +
                this.receipt.reward.diamonds +
                ' ◆'
              : '') +
            '</p>'
          : '') +
        '<div class="bay-row">' +
        button('retry', t('Chơi lại', 'Replay')) +
        (won && stage < this.run.save.limit
          ? button(
              'advance',
              t('Tự vượt ải', 'Auto Progression') +
                ' · ' +
                (this.autoNext ? t('Bật', 'On') : t('Tắt', 'Off')),
            ) + button('next', t('Ải tiếp theo', 'Next stage'), 'primary')
          : '') +
        '</div>'
    }
    if (this.busy || this.networkError) {
      const message = this.busy
        ? t('Đang đồng bộ…', 'Syncing…')
        : t('Chưa đồng bộ được với máy chủ.', 'Could not sync with the server.')
      if (this.phase === 'result')
        hud.innerHTML =
          '<p role="status">' +
          message +
          '</p>' +
          (!this.busy ? button('save', t('Thử lưu lại', 'Retry saving')) : '')
      else
        hud.insertAdjacentHTML(
          'beforeend',
          '<p role="status">' + message + '</p>',
        )
      if (this.busy)
        this.view.querySelectorAll('button').forEach((button) => {
          button.disabled = true
        })
    }
    this.hudStamp = ''
    this.sync()
  }
  private sync() {
    const m = this.model,
      t = translator(this.language())
    const alert = this.view.querySelector<HTMLElement>('.bay-alert')!
    const warning = this.phase === 'playing' && m.castLeft > 0
    alert.dataset.state = warning ? 'danger' : 'normal'
    const message = warning
      ? t('⚠ Quét neo · Bấm Phá Thế!', '⚠ Anchor sweep · Use Guard Break!')
      : this.phase === 'playing' && m.elapsed < this.feedbackUntil
        ? t('✦ Kael đã ngắt Quét neo', '✦ Kael interrupted Anchor Sweep')
        : this.phase === 'ready'
          ? t('Bố trí đội hình', 'Formation')
          : t('Đợt ', 'Wave ') +
            (m.wave + 1) +
            '/' +
            waves[this.run.stage - 1].length
    if (alert.textContent !== message) alert.textContent = message
    if (this.phase !== 'playing') return
    const clock = this.view.querySelector<HTMLElement>('[data-clock]')!
    const time =
      t('Còn ', 'Time left ') + Math.max(0, Math.ceil(90 - m.elapsed)) + 's'
    if (clock.textContent !== time) clock.textContent = time
    this.view
      .querySelectorAll<HTMLButtonElement>('[data-skill]')
      .forEach((btn, i) => {
        const unit = m.allies[i],
          disabled = unit.hp <= 0 || unit.rage < 100
        btn.disabled = disabled
        btn.classList.toggle('ready', !disabled)
        const label = unit.hp <= 0 ? t('Gục', 'Down') : unit.rage + '/100'
        const info = btn.querySelector('small')!
        if (info.textContent !== label) {
          info.textContent = label
          btn.querySelector('progress')!.value = unit.rage
        }
      })
    const foes = m.foes.filter((f) => f.hp > 0)
    const stamp = foes.map((f) => f.id).join(',') + '/' + m.focus
    if (this.hudStamp !== stamp) {
      this.hudStamp = stamp
      this.view.querySelector('.bay-targets')!.innerHTML =
        '<small>' +
        t('Mục tiêu', 'Focus') +
        '</small>' +
        foes
          .map((f) =>
            button(
              'target:' + f.id,
              enemies[f.kind as keyof typeof enemies].icon +
                ' ' +
                local(
                  enemies[f.kind as keyof typeof enemies].name,
                  this.language(),
                ),
              m.focus === f.id ? 'primary' : 'outline',
            ),
          )
          .join('')
    }
  }
  update(_time: number, delta: number) {
    if (!this.field || document.hidden) return
    if (
      this.phase === 'result' &&
      !this.busy &&
      !this.networkError &&
      (this.receipt?.victory ?? true) &&
      this.autoNext &&
      this.model.status === 'victory' &&
      this.run.stage < this.run.save.limit
    ) {
      this.nextDelay -= delta / 1000
      if (this.nextDelay <= 0) {
        this.prepare(this.run.stage + 1)
        this.action('start')
      }
    }
    if (this.phase === 'playing') {
      this.carry += (Math.min(delta, 120) / 1000) * this.speed
      const before = this.model.interrupts
      while (this.carry >= STEP && this.model.status === 'fighting') {
        this.model.step()
        this.carry -= STEP
      }
      if (this.model.interrupts > before)
        this.feedbackUntil = this.model.elapsed + 4
      if (this.model.status !== 'fighting') {
        this.phase = 'result'
        this.nextDelay = 3
        void this.settle()
      } else this.sync()
    }
    this.field.render(Math.min(delta, 120) / 1000)
  }
}

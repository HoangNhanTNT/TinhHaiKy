import Phaser from 'phaser'
import {
  BayCombat,
  STEP,
  TOWER_LIMIT,
  TIER_UNLOCKS,
  activityEncounter,
  activityLoot,
  allowedActivity,
  enemies,
  type ActivityKind,
  type ActivityReceipt,
  type ActivityWallet,
  type BayCommand,
} from '@afk/shared-utils'
import type { Locale } from '@afk/shared-types'
import { BayField } from './bay-field'
import { preloadBattleArt } from './battle-art'
import { ActivityStore } from './activity-store'
import { art, local } from './hub-components'
import { crew } from './bay-data'
import { SCENES } from './navigation'
import './activity-style.css'

const places = {
  tower: ['Tháp Bóng Tối', 'Tower of Darkness', 'night-observatory'],
  archive: ['Thư Viện Thủy Triều', 'Tide Archive', 'tide-archive'],
  forge: ['Lò Ấn Hải Tinh', 'Starseal Forge', 'rune-forge'],
  vault: ['Kho Vàng Đắm', 'Sunken Treasury', 'sunken-vault'],
} as const
const portraits = [
  'swordsman-female.png',
  'kael.webp',
  'sable.webp',
  'orin.webp',
  'nera.webp',
  'lyra.webp',
]
const packs = ['archive', 'forge', 'vault'] as const
const btn = (key: string, label: string, cls = '', attrs = '') =>
  '<button type="button" data-act="' +
  key +
  '" class="' +
  cls +
  '" ' +
  attrs +
  '>' +
  label +
  '</button>'
interface Launch {
  store: ActivityStore
  kind: ActivityKind
  exit: () => void
  formation: number[]
}
type Phase = 'loading' | 'menu' | 'battle' | 'result' | 'error'
export class ActivityScene extends Phaser.Scene {
  private run!: Launch
  private kind: ActivityKind = 'tower'
  private floor = 1
  private tier = 1
  private chapter = 0
  private phase: Phase = 'loading'
  private view!: HTMLElement
  private canvas!: HTMLElement
  private home!: HTMLElement
  private observer?: ResizeObserver
  private field?: BayField
  private model?: BayCombat
  private receipt?: ActivityReceipt
  private commands: BayCommand[] = []
  private attempt = ''
  private busy = false
  private problem = false
  private carry = 0
  private speed = 1
  private auto = true
  private stamp = 0
  private generation = 0
  constructor(
    private language: () => Locale,
    private redraw: (fn: () => void) => void,
  ) {
    super(SCENES.activities)
  }
  preload() {
    preloadBattleArt(this)
  }
  private t(vi: string, en: string) {
    return this.language() === 'vi' ? vi : en
  }
  private title(k = this.kind) {
    return places[k][this.language() === 'vi' ? 0 : 1]
  }
  private picture(k = this.kind) {
    return (
      "url('" +
      import.meta.env.BASE_URL +
      'assets/scenes/' +
      places[k][2] +
      ".webp')"
    )
  }
  private get store() {
    return this.run.store
  }
  private get level() {
    return this.kind === 'tower' ? this.floor : this.tier
  }
  private get cleared() {
    return this.store.state.towerCleared
  }
  private async showLeaders() {
    const box = document.createElement('dialog')
    box.className = 'act-ranks'
    const title = document.createElement('h2')
    title.textContent = this.store.online
      ? this.t('Bảng xếp hạng', 'Leaderboard')
      : this.t('Kỷ lục trên máy', 'Device record')
    const list = document.createElement('ol')
    const close = document.createElement('button')
    close.textContent = this.t('Đóng', 'Close')
    close.onclick = () => box.close()
    box.append(title, list, close)
    box.addEventListener('close', () => box.remove(), { once: true })
    this.view.append(box)
    box.showModal()
    list.textContent = this.t('Đang tải…', 'Loading…')
    try {
      const rows = await this.store.leaderboard()
      list.textContent = rows.length
        ? ''
        : this.t('Chưa có người vượt tầng.', 'No floors cleared yet.')
      for (const row of rows) {
        const item = document.createElement('li')
        item.textContent =
          (row.self
            ? this.t('Bạn', 'You')
            : this.t('Thuyền trưởng ', 'Captain ') + row.alias) +
          ' · ' +
          this.t('Tầng ', 'Floor ') +
          row.floor
        list.append(item)
      }
    } catch {
      list.textContent = this.t(
        'Chưa tải được bảng xếp hạng.',
        'Leaderboard unavailable.',
      )
    }
  }
  private label() {
    return (
      this.t(
        this.kind === 'tower' ? 'Tầng ' : 'Độ khó ',
        this.kind === 'tower' ? 'Floor ' : 'Tier ',
      ) + this.level
    )
  }
  create(data: Launch) {
    this.run = data
    this.attempt = ''
    this.kind = data.kind
    this.phase = 'loading'
    this.busy = false
    this.problem = false
    this.tier = 1
    this.model = undefined
    this.receipt = undefined
    this.view = document.getElementById('view')!
    this.canvas = document.getElementById('game-canvas')!
    this.home = this.canvas.parentElement!
    this.view.classList.remove('hub-view', 'battle-view')
    this.view.classList.add('activity-view')
    this.view.onclick = (e) => {
      const key = (e.target as HTMLElement).closest<HTMLButtonElement>(
        'button[data-act]',
      )?.dataset.act
      if (key) void this.action(key)
    }
    this.view.onchange = (e) => {
      this.attempt = ''
      this.problem = false
      const pick = e.target as HTMLSelectElement
      if (pick.dataset.chapter !== undefined) {
        this.chapter = Number(pick.value)
        this.floor = this.chapter * 10 + 1
      } else if (pick.dataset.tier !== undefined) this.tier = Number(pick.value)
      this.render()
    }
    this.observer = new ResizeObserver(() => this.scale.refresh())
    this.observer.observe(this.canvas)
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
      ++this.generation
      this.observer?.disconnect()
      this.home.prepend(this.canvas)
      this.field?.destroy()
      this.field = undefined
      this.view.onclick = null
      this.view.onchange = null
      this.view.classList.remove('activity-view')
      this.scale.refresh()
    })
    this.redraw(() => this.render())
    this.render()
    void this.loadProgress()
    window.scrollTo(0, 0)
  }
  private async loadProgress() {
    const token = ++this.generation
    this.phase = 'loading'
    this.render()
    try {
      await this.store.load()
      if (token !== this.generation) return
      this.floor = Math.min(TOWER_LIMIT, this.cleared + 1)
      this.chapter = Math.floor((this.floor - 1) / 10)
      this.phase = 'menu'
    } catch {
      if (token !== this.generation) return
      this.phase = 'error'
    }
    this.render()
  }
  private async start() {
    if (!allowedActivity(this.kind, this.level, this.cleared)) return
    const token = this.generation
    this.busy = true
    this.problem = false
    this.render()
    try {
      this.attempt ||= crypto.randomUUID()
      const mastery = await this.store.start(
        this.attempt,
        this.kind,
        this.level,
        this.run.formation,
      )
      if (token !== this.generation) return
      this.model = new BayCombat(
        1,
        this.run.formation,
        activityEncounter(this.kind, this.level, mastery),
      )
      this.commands = []
      this.model.onCommand = (c) => this.commands.push(c)
      this.model.command('auto', Number(this.auto))
      this.field?.destroy()
      this.field = new BayField(this, this.model, this.language)
      this.field.reduceFx = window.matchMedia(
        '(prefers-reduced-motion: reduce)',
      ).matches
      this.carry = 0
      this.stamp = 0
      this.receipt = undefined
      this.phase = 'battle'
      window.scrollTo(0, 0)
    } catch {
      this.problem = true
    }
    if (token === this.generation) {
      this.busy = false
      this.render()
    }
  }
  private async finish() {
    if (!this.model) return
    this.phase = 'result'
    this.busy = true
    this.problem = false
    this.render()
    const token = this.generation
    try {
      const receipt = await this.store.finish({
        id: this.attempt,
        kind: this.kind,
        level: this.level,
        ticks: this.model.tick,
        commands: this.commands,
        won: this.model.status === 'victory',
      })
      if (token !== this.generation) return
      this.receipt = receipt
    } catch {
      this.problem = true
    }
    if (token === this.generation) {
      this.busy = false
      this.render()
    }
  }
  private resetMenu() {
    this.field?.destroy()
    this.field = undefined
    this.model = undefined
    this.receipt = undefined
    this.attempt = ''
    this.problem = false
    this.phase = 'menu'
  }
  private async action(key: string) {
    const [verb, arg] = key.split(':')
    if (this.busy) return
    if (verb === 'exit') {
      this.run.exit()
      return
    }
    if (verb === 'leaders') {
      await this.showLeaders()
      return
    }
    if (verb === 'load') {
      await this.loadProgress()
      return
    }
    if (this.phase === 'battle' && this.model) {
      if (verb === 'ult') this.model.command('skill', Number(arg))
      if (verb === 'target') this.model.command('focus', Number(arg))
      if (verb === 'auto') {
        this.auto = !this.auto
        this.model.command('auto', Number(this.auto))
      }
      if (verb === 'speed') this.speed = (this.speed % 3) + 1
      this.sync()
      return
    }
    if (this.phase === 'result') {
      if (verb === 'save') {
        await this.finish()
        return
      }
      if (verb === 'again' || verb === 'next' || verb === 'menu') {
        if (verb === 'next') {
          this.floor = Math.min(TOWER_LIMIT, this.cleared + 1)
          this.chapter = Math.floor((this.floor - 1) / 10)
        }
        this.resetMenu()
        if (verb !== 'menu') {
          await this.start()
          return
        }
      }
    }
    if (this.phase !== 'menu') return
    if (
      verb === 'kind' &&
      (arg === 'tower' || packs.includes(arg as (typeof packs)[number]))
    ) {
      this.kind = arg as ActivityKind
      this.attempt = ''
      this.problem = false
    }
    if (verb === 'floor') {
      this.floor = Number(arg)
      this.attempt = ''
      this.problem = false
    }
    if (verb === 'current') {
      this.floor = Math.min(TOWER_LIMIT, this.cleared + 1)
      this.chapter = Math.floor((this.floor - 1) / 10)
    }
    if (verb === 'start') {
      await this.start()
      return
    }
    this.render()
  }
  private loot(w: ActivityWallet) {
    const entries = [
      [w.gold, this.t('Vàng', 'Gold')],
      [w.expBooks, this.t('Sách EXP', 'EXP books')],
      [w.rankBooks, this.t('Sách nâng bậc', 'Promotion books')],
    ] as const
    return (
      '<div class="act-loot">' +
      entries
        .map(([n, name]) =>
          n > 0
            ? '<span>' +
              name +
              ' <b>×' +
              n.toLocaleString(this.language()) +
              '</b></span>'
            : '',
        )
        .join('') +
      '</div>'
    )
  }
  private selector() {
    if (this.kind !== 'tower') {
      const titles = [
        this.t('Sách EXP', 'EXP books'),
        this.t('Sách nâng bậc', 'Promotion books'),
        this.t('Vàng', 'Gold'),
      ]
      return (
        '<div class="act-card"><h2>' +
        this.t('Chọn nguyên liệu', 'Choose a material') +
        '</h2><div class="act-packs">' +
        packs
          .map((k, i) =>
            btn(
              'kind:' + k,
              titles[i],
              'act-pack',
              'aria-pressed="' +
                (k === this.kind) +
                '" style="background-image:linear-gradient(#14263260,#142632ad),' +
                this.picture(k) +
                '"',
            ),
          )
          .join('') +
        '</div><label class="act-line">' +
        this.t('Độ khó', 'Difficulty') +
        '<select data-tier>' +
        TIER_UNLOCKS.map(
          (n, i) =>
            '<option value="' +
            (i + 1) +
            '" ' +
            (i + 1 === this.tier ? 'selected' : '') +
            '>' +
            this.t('Bậc ', 'Tier ') +
            (i + 1) +
            (n > this.cleared
              ? ' · ' + this.t('Cần tầng ', 'Floor ') + n
              : '') +
            '</option>',
        ).join('') +
        '</select></label></div>'
      )
    }
    const chapters = Array.from(
      { length: 50 },
      (_, i) =>
        '<option value="' +
        i +
        '" ' +
        (i === this.chapter ? 'selected' : '') +
        '>' +
        this.t('Tầng ', 'Floors ') +
        (10 * i + 1) +
        ' – ' +
        (10 * i + 10) +
        '</option>',
    ).join('')
    const floors = Array.from({ length: 10 }, (_, i) => {
      const n = 10 * this.chapter + i + 1
      const text =
        n <= this.cleared
          ? '✓'
          : n % 10 === 0
            ? 'BOSS'
            : n > this.cleared + 1
              ? this.t('Khóa', 'Locked')
              : this.t('Mở', 'Open')
      return btn(
        'floor:' + n,
        '<b>' + n + '</b><small>' + text + '</small>',
        '',
        'aria-pressed="' + (n === this.floor) + '"',
      )
    }).join('')
    return (
      '<div class="act-card"><div class="act-line"><select class="act-select" data-chapter aria-label="' +
      this.t('Dải tầng', 'Floor range') +
      '">' +
      chapters +
      '</select>' +
      btn('current', this.t('Tầng hiện tại', 'Current floor')) +
      '</div><div class="act-floors">' +
      floors +
      '</div></div>'
    )
  }
  private menu() {
    const tower = this.kind === 'tower',
      boss = tower ? this.floor % 10 === 0 : this.tier % 5 === 0
    const open = allowedActivity(this.kind, this.level, this.cleared)
    const reward =
      tower && this.floor <= this.cleared
        ? { gold: 0, expBooks: 0, rankBooks: 0 }
        : activityLoot(this.kind, this.level)
    const lock = tower
      ? this.t('Vượt tầng ', 'Clear floor ') + (this.floor - 1)
      : this.t('Cần vượt tầng ', 'Clear floor ') + TIER_UNLOCKS[this.tier - 1]
    const party = this.run.formation
      .map(
        (id) =>
          '<div><img alt="" src="' +
          art(portraits[id]) +
          '"><strong>' +
          crew[id].name +
          '</strong></div>',
      )
      .join('')
    return (
      '<div class="act-nav">' +
      btn(
        'kind:tower',
        this.t('Tháp Bóng Tối', 'Darkness Tower'),
        '',
        'aria-pressed="' + tower + '"',
      ) +
      btn(
        'kind:archive',
        this.t('Phó bản nguyên liệu', 'Material dungeons'),
        '',
        'aria-pressed="' + !tower + '"',
      ) +
      '</div><div class="act-layout"><div class="act-main"><div class="act-hero" style="background-image:' +
      this.picture() +
      '"><small>' +
      this.label() +
      (boss ? '   ◇   ' + this.t('Tầng trùm', 'Boss floor') : '') +
      '</small><h2>' +
      this.title() +
      '</h2><p>' +
      (tower
        ? this.t('Đã vượt ', 'Cleared ') + this.cleared + ' / 500'
        : this.t(
            'Thắng mỗi lượt để nhận nguyên liệu.',
            'Win each run to collect materials.',
          )) +
      '</p></div>' +
      this.selector() +
      '</div><div class="act-side"><div class="act-card"><h2>' +
      this.t('Đội xuất chiến', 'Battle party') +
      '</h2><div class="act-party">' +
      party +
      '</div></div><div class="act-card"><h2>' +
      this.t('Thưởng chiến thắng', 'Victory rewards') +
      '</h2>' +
      (tower && this.floor <= this.cleared
        ? this.t('Đã nhận thưởng tầng này.', 'Floor reward collected.')
        : this.loot(reward)) +
      '<small>' +
      (tower
        ? this.t(
            'Thưởng lần đầu. Mỗi 10 tầng có một thủ lĩnh.',
            'First clear reward. A boss guards every tenth floor.',
          )
        : this.t(
            'Có thể đánh lại để kiếm thêm.',
            'Repeat for additional materials.',
          )) +
      '</small></div><details class="act-card"><summary>' +
      this.t('Túi nguyên liệu', 'Material inventory') +
      '</summary>' +
      this.loot(this.store.state) +
      '</details>' +
      (tower
        ? btn(
            'leaders',
            this.store.online
              ? this.t('Bảng xếp hạng', 'Leaderboard')
              : this.t('Kỷ lục trên máy', 'Device record'),
          )
        : '') +
      '</div></div><div class="act-foot"><span>' +
      (open
        ? this.store.online
          ? this.t('Lưu theo tài khoản', 'Account save')
          : this.t('Bản khách · lưu trên máy', 'Guest · saved on device')
        : lock) +
      '</span>' +
      btn(
        'start',
        this.busy
          ? this.t('Đang mở…', 'Opening…')
          : this.t('Vào trận', 'Enter battle'),
        'act-play',
        open && !this.busy ? '' : 'disabled',
      ) +
      '</div>'
    )
  }
  private render() {
    if (this.canvas.parentElement !== this.home) this.home.prepend(this.canvas)
    let content = ''
    if (this.phase === 'loading')
      content =
        '<p>' + this.t('Đang tải tiến độ…', 'Loading progress…') + '</p>'
    else if (this.phase === 'error')
      content = btn('load', this.t('Tải lại tiến độ', 'Retry loading progress'))
    else if (this.phase === 'menu') content = this.menu()
    else if (this.phase === 'battle' && this.model) {
      content =
        '<div class="bay-arena" style="background-image:' +
        this.picture() +
        '"><div class="bay-alert" data-warning></div></div><div class="act-controls">' +
        btn('speed', '×' + this.speed) +
        btn('auto', 'Auto') +
        '<span data-clock></span></div><div class="act-live">' +
        crew
          .map((h, i) =>
            btn(
              'ult:' + i,
              h.name + ' <small></small><progress max="100"></progress>',
            ),
          )
          .join('') +
        '</div><div class="act-controls" data-targets></div>'
    } else {
      const won = this.receipt?.victory ?? this.model?.status === 'victory'
      content =
        '<div class="act-hero act-result" style="background-image:' +
        this.picture() +
        '"><small>' +
        this.title() +
        ' · ' +
        this.label() +
        '</small><h2>' +
        (won
          ? this.t('Chiến thắng', 'Victory')
          : this.t('Thất bại', 'Defeat')) +
        '</h2></div><div class="act-card">' +
        (this.busy
          ? this.t('Đang lưu…', 'Saving…')
          : this.receipt
            ? this.loot(this.receipt.reward)
            : '') +
        '<div class="act-controls">' +
        (this.problem
          ? btn('save', this.t('Thử lưu lại', 'Retry saving'))
          : this.receipt
            ? btn('menu', this.t('Chọn thử thách', 'Activities')) +
              (this.kind === 'tower' && won && this.floor < TOWER_LIMIT
                ? btn(
                    'next',
                    this.t('Tầng tiếp theo', 'Next floor'),
                    'act-play',
                  )
                : btn('again', this.t('Đấu lại', 'Battle again'), 'act-play'))
            : '') +
        '</div></div>'
    }
    this.view.innerHTML =
      '<section class="activity-shell"><div class="act-head"><div><h1>' +
      (this.phase === 'battle'
        ? this.title() + ' · ' + this.label()
        : this.t('Hoạt động', 'Activities')) +
      '</h1></div>' +
      btn('exit', this.t('Rời hoạt động', 'Leave activities')) +
      '</div>' +
      content +
      (this.problem
        ? '<p role="status" class="act-notice">' +
          this.t(
            'Chưa kết nối được máy chủ. Hãy thử lại.',
            'Connection unavailable. Please retry.',
          ) +
          '</p>'
        : '') +
      '</section>'
    if (this.phase === 'battle') {
      this.view.querySelector('.bay-arena')!.prepend(this.canvas)
      this.scale.refresh()
      this.sync()
    }
  }
  private sync() {
    const m = this.model
    if (!m || this.phase !== 'battle') return
    const get = (q: string) => this.view.querySelector<HTMLElement>(q)!
    get('[data-act=speed]').textContent = '×' + this.speed
    get('[data-act=auto]').textContent =
      this.t('Tự tung Nộ', 'Auto ultimate') +
      ' · ' +
      (this.auto ? this.t('Bật', 'On') : this.t('Tắt', 'Off'))
    get('[data-clock]').textContent = Math.floor(m.elapsed) + ' s'
    const warning = get('[data-warning]')
    warning.hidden = m.castLeft <= 0
    warning.dataset.state = 'danger'
    warning.textContent =
      this.t(
        'Quét neo · dùng Nộ của Kael để ngắt',
        'Anchor sweep · interrupt with Kael',
      ) +
      ' · ' +
      m.castLeft.toFixed(1) +
      ' s'
    for (const u of m.allies) {
      const b = this.view.querySelector<HTMLButtonElement>(
        '[data-act="ult:' + u.id + '"]',
      )!
      b.disabled = u.hp <= 0 || u.rage < 100
      b.querySelector('small')!.textContent =
        u.hp <= 0 ? '×' : Math.floor(u.rage) + '%'
      b.querySelector('progress')!.value = u.rage
    }
    const foes = m.foes.filter((f) => f.hp > 0 && f.kind !== 'hero')
    const host = get('[data-targets]'),
      token =
        foes.map((f) => f.id).join(',') + ';' + m.focus + ';' + this.language()
    if (host.dataset.token !== token) {
      host.dataset.token = token
      host.innerHTML = foes
        .map((f) =>
          btn(
            'target:' + f.id,
            local(
              enemies[f.kind as keyof typeof enemies].name,
              this.language(),
            ),
            '',
            'aria-pressed="' + (m.focus === f.id) + '"',
          ),
        )
        .join('')
    }
  }
  update(_at: number, delta: number) {
    if (this.phase !== 'battle' || !this.model || !this.field) return
    this.carry += (Math.min(delta, 180) * this.speed) / 1000
    while (this.carry >= STEP && this.model.status === 'fighting') {
      this.model.step()
      this.carry -= STEP
    }
    this.field.render(Math.min(delta, 120) / 1000)
    if (this.model.status !== 'fighting') {
      void this.finish()
      return
    }
    this.stamp += delta
    if (this.stamp > 90) {
      this.stamp = 0
      this.sync()
    }
  }
}

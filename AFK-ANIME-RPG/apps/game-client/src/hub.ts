import type {
  ApiResponse,
  AfkChest,
  AfkSettlement,
  ArenaMatchRecord,
  ArenaOpponent,
  BannerId,
  DuelInvitePayload,
  DuelResultPayload,
  Gender,
  HarborChatItem,
  HeroRank,
  JobBranch,
  JobTier,
  Locale,
  OnlinePlayerSummary,
  OnlineProfile,
  OnlineRollItem,
  OnlineRollRecord,
  RecruitmentPreview,
  WorldBossSnapshot,
} from '@afk/shared-types'
import {
  JOB_TIER_BANDS,
  apiUrl,
  getBaseJobTree,
  rankRequiredJobTier,
  resolveJobNode,
  type ActivityProgress,
} from '@afk/shared-utils'
import { QUEST_LABELS, STARTER_JOBS, regions } from './hub-data'
import {
  DEFAULT_GUARANTEE,
  GUILD_CATALOG,
  evolutionCost,
  evolutionLabel,
  guildHero,
  rankTierClass,
  rankWeight,
  type GuildHeroDef,
} from './guild-store'
import {
  GameIcons,
  ItemIcons,
  celestialEmblems,
  jobCrest,
} from './game-icons'
import {
  buildingHotspot,
  gameButton,
  gameProgressBar,
  notificationDot,
  resourcePill,
  rpgHeroCard,
  rpgItemSlot,
} from './game-ui'
import {
  amount,
  art,
  button,
  dialog,
  local,
  medal,
  meter,
  rankTag,
  skillArt,
  teamStrip,
  translator,
} from './hub-components'
import { BaySave, crew, type BayApi } from './bay-data'
import type { OnlineRealtimeClient } from './online-client'
import './hub.css'

export type HubPage =
  | 'hub'
  | 'adventure'
  | 'tower'
  | 'guild'
  | 'heroes'
  | 'formation'
  | 'arena'
  | 'inventory'
  | 'quests'
  | 'more'
type Overlay =
  | 'rank'
  | 'evolution'
  | 'afk'
  | 'event'
  | 'challenge-stage'
  | 'history'
  | 'rates'
  | 'recruit'
  | 'animation'
  | 'captain'
  | 'settings'
  | 'inbox'
  | 'duel-result'
  | null

const ALL_PAGES: HubPage[] = [
  'hub',
  'adventure',
  'tower',
  'guild',
  'heroes',
  'formation',
  'arena',
  'inventory',
  'quests',
  'more',
]

// Nautical map node positions (% across tide-chart.webp) for the 15 Blackwater Bay stages
const BAY_NODE_POSITIONS: ReadonlyArray<readonly [number, number]> = [
  [48, 63],
  [54, 59],
  [59, 64],
  [52, 70],
  [43, 73],
  [35, 67],
  [29, 57],
  [23, 51],
  [17, 56],
  [14, 46],
  [24, 38],
  [36, 33],
  [48, 28],
  [63, 25],
  [77, 22],
]

function randomHex32() {
  const bytes = new Uint8Array(16)
  crypto.getRandomValues(bytes)
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('')
}

function escapeHtml(text: string) {
  return text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
}

type ItemKey =
  | 'gold'
  | 'diamonds'
  | 'tickets'
  | 'starShards'
  | 'expBooks'
  | 'rankBooks'

export class HubUI {
  private grades: { order: number; name: Record<Locale, string> }[] = []
  private gradeState: 'idle' | 'loading' | 'error' = 'idle'
  private rules: RecruitmentPreview | null = null
  private loading = false
  private failed = false
  private overlay: Overlay = null
  private dialogTrigger = ''
  private regionIndex = 0
  private stageIndex = 0
  private save!: BaySave
  private chest: AfkChest | null = null
  private chestReward: AfkSettlement['reward'] | null = null
  private chestBusy = false
  private chestError = false
  private chestTimer?: number
  private chestVersion = 0
  private launch!: (stage: number) => void
  private materials: ActivityProgress | null = null

  private api?: BayApi
  private realtime?: OnlineRealtimeClient
  private onlineProfile: OnlineProfile | null = null
  private onlinePlayers: OnlinePlayerSummary[] = []
  private chatMessages: HarborChatItem[] = []
  private bossState: WorldBossSnapshot | null = null
  private arenaData: {
    opponents: ArenaOpponent[]
    history: ArenaMatchRecord[]
  } | null = null
  private incomingDuel: DuelInvitePayload | null = null
  private duelResult: DuelResultPayload | null = null
  private socketConnected = false
  private liveNotice = ''
  private busyAction = false
  private formationPick: number | null = null
  private previousFormation: number[] | null = null
  private selectedHeroId = 'hai-tran'
  private evolvedHeroId = ''
  private invFilter: 'all' | 'currency' | 'material' = 'all'
  private selectedItem: ItemKey = 'tickets'
  private chatOpen = false
  private fxReduced = localStorage.getItem('thk.ui.fx') === 'reduced'

  private selectedJobTier: JobTier = 4
  private summonPhase: 'idle' | 'charging' | 'revealing' | 'done' = 'idle'
  private summonTimer?: number
  private summonVersion = 0
  private summonEntry: OnlineRollRecord | null = null
  private summonError = ''
  private previewHeroIndex = 0

  private banner: BannerId = 'standard'
  private drawCount = 1
  private autoProgress = localStorage.getItem('thk.preview.auto') === 'on'
  private root: HTMLElement | null = null
  private page: HubPage = 'hub'
  private locale: Locale = 'vi'
  private navigate: (
    page: HubPage | 'yard' | 'signout' | 'materials',
  ) => void = () => {}

  connectOnline(api: BayApi, realtime: OnlineRealtimeClient) {
    this.api = api
    this.realtime = realtime
    this.socketConnected = realtime.isConnected()
    realtime.setListeners({
      onStatus: (connected) => {
        this.socketConnected = connected
        this.renderStatusBadge()
      },
      onSnapshot: (snap) => {
        this.socketConnected = true
        this.onlinePlayers = snap.online
        this.chatMessages = snap.chat
        if (snap.boss) {
          this.bossState = {
            ...(this.bossState ?? {
              myDamage: 0,
              myHits: 0,
              contributors: [],
            }),
            ...snap.boss,
          }
        }
        this.renderPreservingInputs()
      },
      onPresence: (players) => {
        this.socketConnected = true
        this.onlinePlayers = players
        if (this.page === 'hub' || this.page === 'arena' || this.chatOpen) {
          this.renderPreservingInputs()
        } else {
          this.renderStatusBadge()
        }
      },
      onChat: (msg) => {
        if (!this.chatMessages.some((m) => m.id === msg.id)) {
          this.chatMessages = [...this.chatMessages, msg].slice(-40)
        }
        this.patchChatFeed()
      },
      onBoss: (boss) => {
        this.bossState = {
          ...(this.bossState ?? {
            myDamage: 0,
            myHits: 0,
            contributors: [],
          }),
          season: boss.season,
          name: boss.name,
          hp: boss.hp,
          maxHp: boss.maxHp,
        }
        this.liveNotice = boss.defeated
          ? this.text(
              `${boss.attackerName} vừa hạ gục Boss Thế Giới! Mùa ${boss.season} đã mở!`,
              `${boss.attackerName} defeated the World Boss! Season ${boss.season} begins!`,
            )
          : this.text(
              `${boss.attackerName} gây ${this.n(boss.damage)} sát thương lên Boss Thế Giới`,
              `${boss.attackerName} dealt ${this.n(boss.damage)} damage to the World Boss`,
            )
        if (this.page === 'arena' && this.api) {
          void this.refreshBoss()
        } else {
          this.renderPreservingInputs()
        }
      },
      onDuelInvited: (invite) => {
        this.incomingDuel = invite
        this.renderPreservingInputs()
      },
      onDuelDeclined: (payload) => {
        this.liveNotice = this.text(
          `${payload.byName} đã từ chối lời mời giao hữu.`,
          `${payload.byName} declined your duel invite.`,
        )
        this.renderPreservingInputs()
      },
      onDuelResult: (result) => {
        this.incomingDuel = null
        this.duelResult = result
        this.overlay = 'duel-result'
        this.render()
        void this.refreshProfile()
        if (this.page === 'arena') void this.refreshArena()
      },
    })
    void this.refreshProfile()
    void this.refreshBoss()
  }

  private async refreshProfile() {
    if (!this.api) return
    try {
      const profile = await this.api<OnlineProfile>('online/profile')
      this.onlineProfile = profile
      this.save?.setServerFormation(profile.formation)
      if (this.save?.account) {
        this.save.account.gold = profile.gold
        this.save.account.diamonds = profile.diamonds
        this.save.account.experience = profile.experience
        this.save.account.clears = profile.bayClears
      }
      if (
        profile.heroes.length &&
        !profile.heroes.some((h) => h.heroId === this.selectedHeroId)
      ) {
        this.selectedHeroId = profile.heroes[0].heroId
      }
      this.renderPreservingInputs()
    } catch {
      // Keep current state on temporary failure
    }
  }

  private async refreshBoss() {
    if (!this.api) return
    try {
      this.bossState = await this.api<WorldBossSnapshot>('online/boss')
      if (this.page === 'arena' || this.page === 'hub') {
        this.renderPreservingInputs()
      }
    } catch {}
  }

  private async refreshArena() {
    if (!this.api) return
    try {
      this.arenaData = await this.api<{
        opponents: ArenaOpponent[]
        history: ArenaMatchRecord[]
      }>('online/arena')
      if (this.page === 'arena') this.renderPreservingInputs()
    } catch {}
  }

  setMaterials(state: ActivityProgress) {
    this.materials = state
    if (this.page === 'inventory' && this.root) this.render()
  }

  campaign(save: BaySave, launch: (stage: number) => void) {
    this.materials = null
    this.stopChest()
    this.stopSummon()
    this.chest = null
    this.chestReward = null
    this.save = save
    this.launch = launch
    this.overlay = null
    this.regionIndex = 0
    this.stageIndex = this.currentStageIndex()
  }

  mount(
    root: HTMLElement,
    page: HubPage,
    locale: Locale,
    navigate: HubUI['navigate'],
  ) {
    if (this.page !== page) {
      this.overlay = null
      this.formationPick = null
      this.evolvedHeroId = ''
    }
    this.root = root
    this.page = page
    this.locale = locale
    this.navigate = navigate
    this.realtime?.setLocation(this.labels()[page])
    this.render()
    if (!this.rules && !this.loading && !this.failed) void this.loadRules()
    if (this.api && !this.onlineProfile) void this.refreshProfile()
    if (page === 'arena') {
      void this.refreshArena()
      void this.refreshBoss()
    }
  }

  private async loadRules() {
    this.loading = true
    this.failed = false
    try {
      const response = await fetch(
        apiUrl(import.meta.env.VITE_API_ORIGIN ?? '', 'config/recruitment'),
      )
      if (!response.ok)
        throw new Error('Recruitment configuration is unavailable')
      const result: ApiResponse<RecruitmentPreview> = await response.json()
      if (!('data' in result))
        throw new Error('Recruitment configuration is unavailable')
      this.rules = result.data
    } catch {
      this.failed = true
    } finally {
      this.loading = false
      this.renderPreservingInputs()
    }
  }

  private async loadGrades() {
    if (this.gradeState === 'loading' || this.grades.length) return
    this.gradeState = 'loading'
    this.render()
    try {
      const response = await fetch(
        apiUrl(import.meta.env.VITE_API_ORIGIN ?? '', 'config/evolution-grades'),
      )
      if (!response.ok) throw new Error('Grade configuration unavailable')
      const result: ApiResponse<typeof this.grades> = await response.json()
      if (!('data' in result)) throw new Error('Missing grade configuration')
      this.grades = result.data
      this.gradeState = 'idle'
    } catch {
      this.gradeState = 'error'
    }
    this.render()
  }

  private text(vi: string, en: string) {
    return translator(this.locale)(vi, en)
  }
  private n(value: number) {
    return amount(value, this.locale)
  }
  private labels(): Record<HubPage, string> {
    const t = this.text.bind(this)
    return {
      hub: t('Bến Viễn Chinh', 'Expedition Harbor'),
      adventure: t('Bản Đồ Phiêu Lưu', 'Adventure Map'),
      tower: t('Tháp Bóng Tối', 'Tower of Darkness'),
      guild: t('Thương Hội', 'Merchant Guild'),
      heroes: t('Đồng Đội', 'Heroes'),
      formation: t('Đội Hình', 'Formation'),
      arena: t('Đấu Trường', 'Arena & Boss'),
      inventory: t('Túi Đồ', 'Inventory'),
      quests: t('Nhiệm Vụ', 'Quests'),
      more: t('Cài Đặt', 'Settings'),
    }
  }

  private renderStatusBadge() {
    const badge = this.root?.querySelector<HTMLElement>('[data-online-count]')
    if (badge) {
      badge.textContent = this.socketConnected
        ? this.text(
            `${Math.max(1, this.onlinePlayers.length)} trực tuyến`,
            `${Math.max(1, this.onlinePlayers.length)} online`,
          )
        : this.text('Đang kết nối', 'Connecting')
    }
  }

  private patchChatFeed() {
    const feed = this.root?.querySelector<HTMLElement>('[data-chat-feed]')
    if (!feed) return
    feed.innerHTML = this.chatFeedHtml()
    feed.scrollTop = feed.scrollHeight
  }

  private renderPreservingInputs() {
    if (!this.root?.isConnected || !this.root.classList.contains('hub-view'))
      return
    const popup = this.root.querySelector<HTMLDialogElement>('dialog.hub-dialog')
    if (popup?.open) return
    const chatInput =
      this.root.querySelector<HTMLInputElement>('input[name="chatText"]')
    const savedValue = chatInput?.value ?? ''
    const hadFocus = chatInput && document.activeElement === chatInput
    this.render()
    if (savedValue || hadFocus) {
      const nextInput =
        this.root.querySelector<HTMLInputElement>('input[name="chatText"]')
      if (nextInput) {
        nextInput.value = savedValue
        if (hadFocus) nextInput.focus()
      }
    }
  }

  private hasClaimableQuest(): boolean {
    return (
      this.onlineProfile?.quests.some(
        (q) => !q.claimed && q.progress >= q.target,
      ) ?? false
    )
  }

  private hasEvolvableHero(): boolean {
    return (
      this.onlineProfile?.heroes.some((h) => {
        const cost = evolutionCost(h.evolution)
        return cost > 0 && h.fragments >= cost
      }) ?? false
    )
  }

  private render() {
    if (!this.root?.isConnected || !this.root.classList.contains('hub-view'))
      return
    const t = this.text.bind(this)
    const labels = this.labels()
    const p = this.onlineProfile
    const claimable = this.hasClaimableQuest()
    const evolvable = this.hasEvolvableHero()
    const afkReady = this.save.clears > 0

    const dockItems: Array<{
      page: HubPage
      icon: string
      label: string
      notify?: boolean
    }> = [
      { page: 'hub', icon: GameIcons.harbor(), label: labels.hub },
      {
        page: 'heroes',
        icon: GameIcons.heroes(),
        label: labels.heroes,
        notify: evolvable,
      },
      { page: 'formation', icon: GameIcons.formation(), label: labels.formation },
      { page: 'adventure', icon: GameIcons.adventure(), label: labels.adventure },
      { page: 'inventory', icon: GameIcons.bag(), label: labels.inventory },
      { page: 'guild', icon: GameIcons.guild(), label: labels.guild },
    ]

    const dockHtml = dockItems
      .map((item) => {
        const active = item.page === this.page
        return (
          '<button type="button" data-action="nav:' +
          item.page +
          '" class="dock-btn' +
          (active ? ' active' : '') +
          '"' +
          (active ? ' aria-current="page"' : '') +
          '>' +
          item.icon +
          '<span>' +
          item.label +
          '</span>' +
          notificationDot(!!item.notify) +
          '</button>'
        )
      })
      .join('')

    const duelBanner = this.incomingDuel
      ? '<div class="duel-toast" role="alert"><span>' +
        GameIcons.arena() +
        ' ' +
        t(
          `<strong>${escapeHtml(this.incomingDuel.fromName)}</strong> (${this.incomingDuel.fromRank} · Lực chiến ${this.n(this.incomingDuel.fromPower)}) mời bạn giao hữu!`,
          `<strong>${escapeHtml(this.incomingDuel.fromName)}</strong> (${this.incomingDuel.fromRank} · Power ${this.n(this.incomingDuel.fromPower)}) challenges you!`,
        ) +
        '</span><div class="hub-actions">' +
        button('duel-accept:' + this.incomingDuel.inviteId, t('Chấp nhận', 'Accept'), 'primary') +
        button('duel-decline:' + this.incomingDuel.inviteId, t('Từ chối', 'Decline'), 'outline') +
        '</div></div>'
      : ''

    const noticeHtml = this.liveNotice
      ? '<div class="game-toast" role="status">' +
        escapeHtml(this.liveNotice) +
        '<button type="button" data-action="clear-notice" class="toast-x" aria-label="Dismiss">×</button></div>'
      : ''

    const leftRail =
      '<aside class="hud-rail hud-rail-left" aria-label="' +
      t('Chức năng nhanh', 'Quick actions') +
      '">' +
      '<button type="button" data-action="nav:quests" class="rail-btn' +
      (this.page === 'quests' ? ' active' : '') +
      '">' +
      GameIcons.quest() +
      '<span>' +
      t('Nhiệm Vụ', 'Quests') +
      '</span>' +
      notificationDot(claimable) +
      '</button>' +
      '<button type="button" data-action="open:event" class="rail-btn">' +
      GameIcons.shard() +
      '<span>' +
      t('Sự Kiện', 'Events') +
      '</span></button>' +
      '<button type="button" data-action="open:inbox" class="rail-btn">' +
      GameIcons.ticket() +
      '<span>' +
      t('Thư Tin', 'Mail') +
      '</span>' +
      notificationDot(!!this.incomingDuel) +
      '</button>' +
      '<button type="button" data-action="open:chest" class="rail-btn">' +
      GameIcons.chest() +
      '<span>' +
      t('Thưởng AFK', 'AFK') +
      '</span>' +
      notificationDot(afkReady) +
      '</button></aside>'

    const rightRail =
      '<aside class="hud-rail hud-rail-right" aria-label="' +
      t('Hoạt động trực tuyến', 'Online activities') +
      '">' +
      '<button type="button" data-action="nav:arena" class="rail-btn' +
      (this.page === 'arena' ? ' active' : '') +
      '">' +
      GameIcons.arena() +
      '<span>' +
      t('Đấu Trường', 'Arena') +
      '</span></button>' +
      '<button type="button" data-action="nav:tower" class="rail-btn">' +
      GameIcons.tower() +
      '<span>' +
      t('Tháp Tối', 'Tower') +
      '</span></button>' +
      '<button type="button" data-action="toggle-chat" class="rail-btn' +
      (this.chatOpen ? ' active' : '') +
      '">' +
      GameIcons.chat() +
      '<span>' +
      t(`Chat (${this.onlinePlayers.length})`, `Chat (${this.onlinePlayers.length})`) +
      '</span></button></aside>'

    const chatDrawer = this.chatOpen
      ? '<section class="chat-drawer" aria-label="' +
        t('Kênh chat & Thuyền trưởng trực tuyến', 'Harbor Chat & Online Captains') +
        '"><div class="chat-drawer-head"><strong>' +
        t(
          `Bến Cảng Trực Tuyến (${this.onlinePlayers.length})`,
          `Harbor Online (${this.onlinePlayers.length})`,
        ) +
        '</strong>' +
        button('toggle-chat', '×', 'icon', 'aria-label="Close"') +
        '</div><div class="drawer-captains">' +
        this.onlinePlayers
          .map((pl) => {
            const self = pl.accountId === p?.accountId
            return (
              '<div class="captain-chip">' +
              rankTag(pl.heroRank) +
              '<span>' +
              escapeHtml(pl.displayName) +
              (self ? t(' (Bạn)', ' (You)') : '') +
              ' · <em>' +
              escapeHtml(pl.location) +
              '</em></span>' +
              (!self
                ? gameButton(
                    'duel-invite:' + pl.accountId,
                    t('Giao hữu', 'Duel'),
                    'mini',
                  )
                : '') +
              '</div>'
            )
          })
          .join('') +
        '</div><div class="chat-feed" data-chat-feed>' +
        this.chatFeedHtml() +
        '</div><form class="chat-form" data-form="chat"><input name="chatText" maxlength="200" placeholder="' +
        t('Nhắn tin toàn server…', 'Message all captains…') +
        '" autocomplete="off"><button type="submit" class="g-btn is-gold is-mini">' +
        t('Gửi', 'Send') +
        '</button></form></section>'
      : ''

    this.root.innerHTML =
      '<div class="game-shell' +
      (this.fxReduced ? ' is-reduced-fx' : '') +
      '">' +
      '<div class="game-hud">' +
      this.profile() +
      '</div>' +
      '<div class="toast-stack">' +
      duelBanner +
      noticeHtml +
      '</div>' +
      leftRail +
      rightRail +
      chatDrawer +
      '<main class="game-stage page-' +
      this.page +
      '">' +
      this.screen() +
      '</main>' +
      '<nav class="game-dock" aria-label="' +
      t('Điều hướng chính', 'Main navigation') +
      '">' +
      dockHtml +
      '</nav>' +
      this.modal() +
      '</div>'

    this.root.onclick = (event) => {
      const target =
        event.target instanceof Element
          ? event.target.closest<HTMLButtonElement>('button[data-action]')
          : null
      if (target?.dataset.action) this.handle(target.dataset.action)
    }
    this.root.onsubmit = (event) => {
      const form = event.target as HTMLFormElement
      if (form.dataset.form === 'chat') {
        event.preventDefault()
        const input =
          form.querySelector<HTMLInputElement>('input[name="chatText"]')
        const text = input?.value.trim() ?? ''
        if (!text || !this.realtime) return
        if (input) input.value = ''
        void this.realtime.sendChat(text).then((res) => {
          if (res.error?.message) {
            this.liveNotice = res.error.message
            this.renderPreservingInputs()
          }
        })
      } else if (form.dataset.form === 'captain') {
        event.preventDefault()
        const data = new FormData(form)
        const rawBranch = Number(data.get('jobBranch'))
        void this.submitCaptainUpdate({
          displayName: data.get('displayName'),
          heroGender: data.get('heroGender'),
          jobId: data.get('jobId'),
          jobBranch: rawBranch === 1 ? 1 : 0,
        })
      }
    }

    // Drag-and-drop support on Formation tactical pads
    const stageEl = this.root.querySelector<HTMLElement>('.formation-arena')
    if (stageEl) {
      let dragIndex = -1
      stageEl.ondragstart = (ev) => {
        const el = (ev.target as HTMLElement).closest<HTMLElement>('[data-slot]')
        if (!el) return
        dragIndex = Number(el.dataset.slot)
        ev.dataTransfer?.setData('text/plain', String(dragIndex))
      }
      stageEl.ondragover = (ev) => {
        if ((ev.target as HTMLElement).closest('[data-slot]')) ev.preventDefault()
      }
      stageEl.ondrop = (ev) => {
        const target = (ev.target as HTMLElement).closest<HTMLElement>(
          '[data-slot]',
        )
        if (!target || dragIndex < 0) return
        ev.preventDefault()
        const dropIndex = Number(target.dataset.slot)
        if (
          Number.isInteger(dropIndex) &&
          dropIndex >= 0 &&
          dropIndex <= 5 &&
          dropIndex !== dragIndex
        ) {
          this.swapFormationSlots(dragIndex, dropIndex)
        }
        dragIndex = -1
      }
    }

    const feed = this.root.querySelector<HTMLElement>('[data-chat-feed]')
    if (feed) feed.scrollTop = feed.scrollHeight

    const popup = this.root.querySelector('dialog')
    if (popup) {
      popup.addEventListener('cancel', (event) => {
        event.preventDefault()
        this.closeDialog()
      })
      popup.showModal()
    }
  }

  private swapFormationSlots(a: number, b: number) {
    const current = [...(this.onlineProfile?.formation ?? this.save.formation)]
    this.previousFormation = [...current]
    ;[current[a], current[b]] = [current[b], current[a]]
    this.save.formation = current
    if (this.onlineProfile) this.onlineProfile.formation = current
    this.formationPick = null
    this.liveNotice = this.text(
      'Đã cập nhật vị trí đội hình lên máy chủ.',
      'Formation saved to server.',
    )
    this.render()
  }

  private stopChest() {
    window.clearTimeout(this.chestTimer)
    this.chestVersion++
    this.chestBusy = false
  }
  private drawChest() {
    const node = this.root?.querySelector<HTMLElement>('[data-afk]')
    if (!node) return
    const focused = node.contains(document.activeElement)
      ? (document.activeElement as HTMLElement)?.dataset.action
      : undefined
    node.innerHTML = this.chestContent()
    if (focused)
      node
        .querySelector<HTMLElement>('button[data-action="' + focused + '"]')
        ?.focus({ preventScroll: true })
  }
  private async updateChest(collect: boolean) {
    if (this.overlay !== 'afk' || this.chestBusy) return
    const version = this.chestVersion,
      save = this.save
    const cursor = save.pendingChest ?? this.chest?.periodStart
    this.chestBusy = true
    this.chestError = false
    window.clearTimeout(this.chestTimer)
    if (collect) this.drawChest()
    try {
      if (collect && cursor != null) {
        const result = await save.collectChest(cursor)
        if (this.save !== save) return
        if (version === this.chestVersion) {
          this.chestReward = result.reward
          this.chest = result.chest
        }
        await this.refreshProfile()
        this.render()
      } else {
        const chest = await save.previewChest()
        if (version === this.chestVersion) this.chest = chest
      }
    } catch {
      if (version === this.chestVersion) this.chestError = true
    } finally {
      if (version === this.chestVersion && this.overlay === 'afk') {
        this.chestBusy = false
        this.drawChest()
        if (
          !this.chestError &&
          this.chest?.stage &&
          this.chest.elapsedMs < this.chest.capMs
        )
          this.chestTimer = window.setTimeout(
            () => void this.updateChest(false),
            this.chest.gold ? 15000 : 4000,
          )
      }
    }
  }

  private chestContent() {
    const t = this.text.bind(this),
      chest = this.chest
    if (this.chestError)
      return (
        '<p role="status">' +
        t('Chưa đồng bộ được rương.', 'Could not sync your chest.') +
        '</p>' +
        button('refresh-afk', t('Thử lại', 'Retry'))
      )
    if (!chest)
      return (
        '<p role="status">' + t('Đang tải rương…', 'Loading chest…') + '</p>'
      )
    if (!chest.stage)
      return (
        '<p>' +
        t(
          'Vượt ải 1-1 Bến Hải Đăng để bắt đầu tích lũy vàng và EXP.',
          'Clear stage 1-1 Beacon Dock to start earning gold and EXP.',
        ) +
        '</p>' +
        button('nav:adventure', t('Đến bản đồ', 'Open map'), 'primary')
      )
    const seconds = Math.floor(chest.elapsedMs / 1000)
    const time = [
      Math.floor(seconds / 3600),
      Math.floor(seconds / 60) % 60,
      seconds % 60,
    ]
      .map((p) => String(p).padStart(2, '0'))
      .join(':')
    const notice = this.chestReward
      ? '<p class="reward-flash" role="status">' +
        t('Đã nhận', 'Collected') +
        ' · +' +
        this.n(this.chestReward.gold) +
        ' ' +
        t('Vàng', 'gold') +
        ' · +' +
        this.n(this.chestReward.experience) +
        ' EXP</p>'
      : ''
    return (
      notice +
      '<div class="chest-showcase">' +
      GameIcons.chest('chest-hero-icon') +
      '<div><p>' +
      t('Ải cao nhất', 'Highest stage') +
      ' · 1-' +
      chest.stage +
      '</p><small>' +
      this.n(chest.goldPerMinute) +
      ' ' +
      t('vàng/phút', 'gold/min') +
      ' · ' +
      this.n(chest.experiencePerMinute) +
      ' EXP/' +
      t('phút', 'min') +
      '</small></div></div>' +
      meter(chest.elapsedMs, chest.capMs, t('Thời gian tích lũy', 'Accrued time')) +
      '<small class="chest-timer">' +
      time +
      ' / 08:00:00</small><div class="reward-grid">' +
      medal(GameIcons.gold(), t('Vàng', 'Gold'), this.n(chest.gold)) +
      medal(GameIcons.book(), 'EXP', this.n(chest.experience)) +
      '</div>' +
      button(
        'collect-afk',
        t('Nhận thưởng', 'Collect rewards'),
        'primary',
        this.chestBusy || (!chest.gold && !chest.experience) ? 'disabled' : '',
      )
    )
  }

  private closeDialog() {
    if (this.overlay === 'afk') this.stopChest()
    if (this.overlay === 'recruit' || this.overlay === 'animation')
      this.stopSummon()
    this.overlay = null
    this.render()
    this.root
      ?.querySelector<HTMLButtonElement>(
        'button[data-action="' + this.dialogTrigger + '"]',
      )
      ?.focus({ preventScroll: true })
  }

  private stopSummon() {
    window.clearTimeout(this.summonTimer)
    this.summonVersion++
    this.summonPhase = 'idle'
  }

  private reducedMotion() {
    return (
      this.fxReduced ||
      (typeof window !== 'undefined' &&
        window.matchMedia?.('(prefers-reduced-motion: reduce)').matches)
    )
  }

  private patchDialog() {
    const popup = this.root?.querySelector<HTMLDialogElement>('dialog.hub-dialog')
    if (!popup?.open) {
      this.render()
      return
    }
    const tpl = document.createElement('template')
    tpl.innerHTML = this.modal()
    const next = tpl.content.querySelector('dialog.hub-dialog')
    if (!next) {
      this.render()
      return
    }
    const curTitle = popup.querySelector('.dialog-title h2')
    const nextTitle = next.querySelector('.dialog-title h2')
    if (curTitle && nextTitle) curTitle.innerHTML = nextTitle.innerHTML
    const curBody = popup.querySelector('.dialog-body')
    const nextBody = next.querySelector('.dialog-body')
    if (curBody && nextBody) curBody.innerHTML = nextBody.innerHTML
    const curFoot = popup.querySelector('.dialog-footer')
    const nextFoot = next.querySelector('.dialog-footer')
    if (curFoot && nextFoot) curFoot.innerHTML = nextFoot.innerHTML
  }

  private startAnimationSequence(entry: OnlineRollRecord, isPreview = false) {
    this.stopSummon()
    const version = this.summonVersion
    this.summonEntry = entry
    this.summonError = ''
    this.overlay = isPreview ? 'animation' : 'recruit'
    if (this.reducedMotion()) {
      this.summonPhase = 'done'
      this.patchDialog()
      return
    }
    this.summonPhase = 'charging'
    this.patchDialog()
    const chargeMs = 950
    const revealMs = entry.heroes.length > 1 ? 1300 : 650
    this.summonTimer = window.setTimeout(() => {
      if (version !== this.summonVersion) return
      this.summonPhase = 'revealing'
      this.patchDialog()
      this.summonTimer = window.setTimeout(() => {
        if (version !== this.summonVersion) return
        this.summonPhase = 'done'
        this.patchDialog()
      }, revealMs)
    }, chargeMs)
  }

  private async startRecruit(count: 1 | 10) {
    if (
      (this.summonPhase === 'charging' &&
        !this.summonEntry &&
        !this.summonError) ||
      !this.api
    )
      return
    this.stopSummon()
    const version = this.summonVersion
    this.drawCount = count
    this.summonEntry = null
    this.summonError = ''
    this.overlay = 'recruit'

    const profile = this.onlineProfile
    const bannerCost =
      (this.rules?.banners.find((b) => b.id === this.banner)?.cost ?? 120) *
      count
    if (profile && profile.tickets < count && profile.diamonds < bannerCost) {
      this.summonPhase = 'done'
      this.summonError = this.text(
        `Cần ${count} Lệnh Chiêu Mộ hoặc ${this.n(bannerCost)} Kim cương (hiện có ${profile.tickets} Lệnh · ${this.n(profile.diamonds)} Kim cương).`,
        `Need ${count} Orders or ${this.n(bannerCost)} Diamonds (have ${profile.tickets} Orders · ${this.n(profile.diamonds)} Diamonds).`,
      )
      this.patchDialog()
      return
    }

    this.summonPhase = 'charging'
    this.patchDialog()
    const startedAt = performance.now()
    try {
      const res = await this.api<{
        roll: OnlineRollRecord
        profile: OnlineProfile
      }>('online/recruit', {
        id: randomHex32(),
        banner: this.banner,
        count,
        jobTier: this.selectedJobTier,
      })
      if (version !== this.summonVersion) return
      this.onlineProfile = res.profile
      if (this.save?.account) {
        this.save.account.gold = res.profile.gold
        this.save.account.diamonds = res.profile.diamonds
      }
      this.summonEntry = res.roll
      this.renderPageContentOnly()
      const elapsed = performance.now() - startedAt
      const remainingCharge = this.reducedMotion()
        ? 0
        : Math.max(220, 950 - elapsed)
      if (remainingCharge === 0) {
        this.summonPhase = 'done'
        this.patchDialog()
        return
      }
      this.summonTimer = window.setTimeout(() => {
        if (version !== this.summonVersion) return
        this.summonPhase = 'revealing'
        this.patchDialog()
        const revealMs = count === 10 ? 1300 : 650
        this.summonTimer = window.setTimeout(() => {
          if (version !== this.summonVersion) return
          this.summonPhase = 'done'
          this.patchDialog()
        }, revealMs)
      }, remainingCharge)
    } catch {
      if (version !== this.summonVersion) return
      this.summonPhase = 'done'
      this.summonError = this.text(
        'Chiêu mộ thất bại (không đủ Lệnh/Kim cương hoặc mất kết nối).',
        'Recruitment failed (insufficient Orders/Diamonds or connection error).',
      )
      this.patchDialog()
    }
  }

  private renderPageContentOnly() {
    const stage = this.root?.querySelector<HTMLElement>('.game-stage')
    if (stage) stage.innerHTML = this.screen()
    const hud = this.root?.querySelector<HTMLElement>('.game-hud')
    if (hud) hud.innerHTML = this.profile()
  }

  private async submitCaptainUpdate(payload: {
    displayName?: unknown
    heroGender?: unknown
    jobId?: unknown
    jobBranch?: JobBranch
    promoteJob?: boolean
    promoteRank?: boolean
  }) {
    if (!this.api || this.busyAction) return
    this.busyAction = true
    try {
      const updated = await this.api<OnlineProfile>('online/profile', payload)
      this.onlineProfile = updated
      if (this.save?.account) this.save.account.gold = updated.gold
      this.liveNotice = this.text(
        'Đã lưu hồ sơ Thuyền trưởng.',
        'Captain profile saved.',
      )
      if (this.overlay === 'captain') this.overlay = null
      this.render()
    } catch (error) {
      const msg = error instanceof Error ? error.message : ''
      this.liveNotice = msg.includes('Requires Job')
        ? this.text(
            'Chưa đạt bậc Job yêu cầu — hãy chuyển chức trước khi thăng hạng!',
            msg,
          )
        : this.text(
            'Không thể cập nhật (tên 2–20 ký tự hoặc chưa đủ vàng).',
            'Update failed (name 2–20 chars or insufficient gold).',
          )
      this.render()
    } finally {
      this.busyAction = false
    }
  }

  private async handle(action: string) {
    const [verb, id] = action.split(':')
    if (verb === 'clear-notice') {
      this.liveNotice = ''
      this.render()
      return
    }
    if (verb === 'toggle-chat') {
      this.chatOpen = !this.chatOpen
      this.render()
      return
    }
    if (verb === 'toggle-fx') {
      this.fxReduced = !this.fxReduced
      localStorage.setItem('thk.ui.fx', this.fxReduced ? 'reduced' : 'full')
      this.render()
      return
    }
    if (verb === 'toggle-locale') {
      const btn = document.getElementById('locale') as HTMLButtonElement | null
      btn?.click()
      return
    }
    if (action === 'open:evolution' || action === 'retry-grades') {
      this.dialogTrigger = 'open:evolution'
      this.overlay = 'evolution'
      if (this.grades.length) this.render()
      else void this.loadGrades()
      return
    }
    if (action === 'open:afk' || action === 'open:chest') {
      this.dialogTrigger = action
      this.overlay = 'afk'
      this.stopChest()
      this.chest = null
      this.chestReward = null
      this.chestError = false
      this.render()
      void this.updateChest(this.save.pendingChest !== null)
      return
    }
    if (verb === 'collect-afk' || verb === 'refresh-afk') {
      void this.updateChest(
        verb === 'collect-afk' || this.save.pendingChest !== null,
      )
      return
    }
    if (verb === 'nav' && ALL_PAGES.includes(id as HubPage)) {
      this.stopSummon()
      this.overlay = null
      this.navigate(id as HubPage)
      return
    }
    if (verb === 'guild-event') {
      this.stopSummon()
      this.banner = 'event'
      this.overlay = null
      this.navigate('guild')
      return
    }
    if (verb === 'yard' || verb === 'signout' || verb === 'materials') {
      this.overlay = null
      this.navigate(verb)
      return
    }
    if (
      verb === 'battle' &&
      this.regionIndex === 0 &&
      this.stageIndex <= this.save.clears
    ) {
      this.overlay = null
      this.launch(this.stageIndex + 1)
      return
    }
    if (verb === 'close') {
      this.closeDialog()
      return
    }
    if (verb === 'reload-rates') {
      void this.loadRules()
      this.render()
      return
    }
    if (verb === 'select-hero' && id) {
      this.selectedHeroId = id
      this.evolvedHeroId = ''
      this.render()
      return
    }
    if (verb === 'inv-filter' && id) {
      this.invFilter = id as 'all' | 'currency' | 'material'
      this.render()
      return
    }
    if (verb === 'select-item' && id) {
      this.selectedItem = id as ItemKey
      this.render()
      return
    }
    if (verb === 'job-tier') {
      const next = Number(id) as JobTier
      if ([1, 2, 3, 4].includes(next)) {
        this.selectedJobTier = next
        this.render()
      }
      return
    }
    if (verb === 'exchange-ticket' && this.api && !this.busyAction) {
      const [currency, countStr] = (id ?? 'gold-1').split('-')
      this.busyAction = true
      try {
        const updated = await this.api<OnlineProfile>('online/exchange-ticket', {
          currency: currency === 'diamonds' ? 'diamonds' : 'gold',
          count: countStr === '10' ? 10 : 1,
        })
        this.onlineProfile = updated
        if (this.save?.account) {
          this.save.account.gold = updated.gold
          this.save.account.diamonds = updated.diamonds
        }
        this.liveNotice = this.text(
          'Đã đổi Lệnh Chiêu Mộ thành công!',
          'Purchased Recruitment Orders!',
        )
        this.render()
      } catch {
        this.liveNotice = this.text(
          'Chưa đủ Vàng hoặc Kim cương để đổi Lệnh.',
          'Not enough Gold or Diamonds.',
        )
        this.render()
      } finally {
        this.busyAction = false
      }
      return
    }
    if (verb === 'evolve' && id && this.api && !this.busyAction) {
      this.busyAction = true
      try {
        this.onlineProfile = await this.api<OnlineProfile>('online/evolve', {
          heroId: id,
        })
        this.evolvedHeroId = id
        this.liveNotice = this.text(
          'Tiến hóa thành công! Sức mạnh đồng đội đã tăng.',
          'Evolution succeeded! Companion power increased.',
        )
        this.render()
      } catch {
        this.liveNotice = this.text(
          'Chưa đủ mảnh để tiến hóa.',
          'Not enough shards to evolve.',
        )
        this.render()
      } finally {
        this.busyAction = false
      }
      return
    }
    if (verb === 'swap-slot') {
      const idx = Number(id)
      if (!Number.isInteger(idx) || idx < 0 || idx > 5) return
      if (this.formationPick === null) {
        this.formationPick = idx
        this.render()
        return
      }
      if (this.formationPick !== idx) {
        this.swapFormationSlots(this.formationPick, idx)
        return
      }
      this.formationPick = null
      this.render()
      return
    }
    if (verb === 'claim-quest' && id && this.api && !this.busyAction) {
      this.busyAction = true
      try {
        const updated = await this.api<OnlineProfile>('online/quests/claim', {
          questKey: id,
        })
        this.onlineProfile = updated
        if (this.save?.account) {
          this.save.account.gold = updated.gold
          this.save.account.diamonds = updated.diamonds
        }
        this.liveNotice = this.text(
          'Đã nhận thưởng nhiệm vụ!',
          'Quest reward claimed!',
        )
        this.render()
      } catch {
        this.liveNotice = this.text(
          'Nhiệm vụ chưa đủ điều kiện hoặc đã nhận.',
          'Quest not ready or already claimed.',
        )
        this.render()
      } finally {
        this.busyAction = false
      }
      return
    }
    if (verb === 'promote-job') {
      const branch =
        id === '1' ? 1 : id === '0' ? 0 : undefined
      void this.submitCaptainUpdate({
        promoteJob: true,
        ...(branch !== undefined ? { jobBranch: branch } : {}),
      })
      return
    }
    if (verb === 'select-branch' && (id === '0' || id === '1')) {
      void this.submitCaptainUpdate({
        jobBranch: id === '1' ? 1 : 0,
      })
      return
    }
    if (verb === 'promote-rank') {
      void this.submitCaptainUpdate({ promoteRank: true })
      return
    }
    if (verb === 'boss-attack' && this.api && !this.busyAction) {
      this.busyAction = true
      try {
        const res = await this.api<{
          damage: number
          crit: boolean
          defeated: boolean
          rewardGold: number
          rewardDiamonds: number
          rewardShards: number
          boss: WorldBossSnapshot
          profile: OnlineProfile
        }>('online/boss/attack', {})
        this.bossState = res.boss
        this.onlineProfile = res.profile
        if (this.save?.account) {
          this.save.account.gold = res.profile.gold
          this.save.account.diamonds = res.profile.diamonds
        }
        this.liveNotice = res.defeated
          ? this.text(
              `Đòn kết liễu ${this.n(res.damage)} sát thương! +${this.n(res.rewardGold)} Vàng, +${res.rewardDiamonds} Kim cương!`,
              `Killing blow for ${this.n(res.damage)} damage! +${this.n(res.rewardGold)} Gold, +${res.rewardDiamonds} Diamonds!`,
            )
          : this.text(
              `${res.crit ? 'Bạo kích! ' : ''}Gây ${this.n(res.damage)} sát thương · +${res.rewardGold} Vàng, +${res.rewardDiamonds} Kim cương`,
              `${res.crit ? 'Critical! ' : ''}Dealt ${this.n(res.damage)} damage · +${res.rewardGold} Gold, +${res.rewardDiamonds} Diamonds`,
            )
        this.render()
      } catch {
        this.liveNotice = this.text(
          'Không đủ 10 Thể lực để tấn công Boss.',
          'Need 10 Stamina to attack the World Boss.',
        )
        this.render()
      } finally {
        this.busyAction = false
      }
      return
    }
    if (verb === 'arena-challenge' && id && this.api && !this.busyAction) {
      this.busyAction = true
      try {
        const res = await this.api<{
          duel: DuelResultPayload
          profile: OnlineProfile
          arena: { opponents: ArenaOpponent[]; history: ArenaMatchRecord[] }
        }>('online/arena/challenge', { targetAccountId: id })
        this.onlineProfile = res.profile
        this.arenaData = res.arena
        this.duelResult = res.duel
        this.overlay = 'duel-result'
        if (this.save?.account) {
          this.save.account.gold = res.profile.gold
          this.save.account.diamonds = res.profile.diamonds
        }
        this.render()
      } catch {
        this.liveNotice = this.text(
          'Không thể thách đấu đối thủ này.',
          'Unable to challenge this opponent.',
        )
        this.render()
      } finally {
        this.busyAction = false
      }
      return
    }
    if (verb === 'duel-invite' && id && this.realtime) {
      void this.realtime.inviteDuel(id).then((res) => {
        this.liveNotice = res.error?.message
          ? res.error.message
          : this.text(
              'Đã gửi lời mời giao hữu trực tiếp!',
              'Live duel invite sent!',
            )
        this.renderPreservingInputs()
      })
      return
    }
    if (verb === 'duel-accept' && id && this.realtime) {
      void this.realtime.respondDuel(id, true).then(() => {
        this.incomingDuel = null
        this.renderPreservingInputs()
      })
      return
    }
    if (verb === 'duel-decline' && id && this.realtime) {
      void this.realtime.respondDuel(id, false).then(() => {
        this.incomingDuel = null
        this.renderPreservingInputs()
      })
      return
    }
    if (verb === 'skip-summon') {
      window.clearTimeout(this.summonTimer)
      this.summonVersion++
      if (this.summonEntry || this.summonError) {
        this.summonPhase = 'done'
        this.patchDialog()
      }
      return
    }
    if (verb === 'review-history' && id) {
      const entry = this.onlineProfile?.rollHistory.find(
        (item) => item.id === id,
      )
      if (entry) {
        this.stopSummon()
        this.summonEntry = entry
        this.summonError = ''
        this.summonPhase = 'done'
        this.overlay = 'recruit'
        this.patchDialog()
      }
      return
    }
    if (verb === 'goto-heroes') {
      this.stopSummon()
      this.overlay = null
      this.navigate('heroes')
      return
    }
    if (verb === 'region') {
      this.regionIndex = Number(id)
      this.stageIndex = this.currentStageIndex()
    }
    if (verb === 'stage') this.stageIndex = Number(id)
    if (verb === 'banner') this.banner = id as BannerId
    if (verb === 'auto') {
      this.autoProgress = !this.autoProgress
      localStorage.setItem('thk.preview.auto', this.autoProgress ? 'on' : 'off')
    }
    if ((verb === 'open' || verb === 'recruit') && this.overlay === null)
      this.dialogTrigger = action
    if (verb === 'recruit') {
      const count = Number(id) === 10 ? 10 : 1
      void this.startRecruit(count)
      return
    }
    if (verb === 'open' && id === 'animation') {
      const heroIds =
        this.banner === 'event'
          ? ['hai-tran', 'lyra', 'ha-san']
          : ['lyra', 'orin', 'sable']
      const picked =
        heroIds[this.previewHeroIndex % heroIds.length] ?? 'hai-tran'
      this.previewHeroIndex++
      const def = guildHero(picked) ?? GUILD_CATALOG[0]
      this.startAnimationSequence(
        {
          id: 'preview',
          banner: this.banner,
          jobTier: this.selectedJobTier,
          count: 1,
          pityBefore: 0,
          pityAfter: this.onlineProfile?.pity ?? 0,
          createdAt: new Date().toISOString(),
          heroes: [
            {
              id: def.id,
              rank: def.rank,
              level:
                def.rank === 'SSS' || def.rank === 'SS' || def.rank === 'S'
                  ? 4
                  : def.rank === 'A' || def.rank === 'B'
                    ? 3
                    : 1,
              isNew: true,
              fragments: 0,
            },
          ],
        },
        true,
      )
      return
    }
    if (verb === 'open') this.overlay = id as Overlay
    this.render()
  }

  private profile() {
    const t = this.text.bind(this)
    const p = this.onlineProfile
    const acc = this.save.account!
    const avatar = art(
      p?.heroGender === 'male' ? 'swordsman-male' : 'swordsman-female',
    )
    const name = p?.displayName ?? t('Thuyền trưởng', 'Captain')
    const level = p?.level ?? 1
    const rank = p?.heroRank ?? 'F'
    const jobId = p?.jobId ?? 'swordsman'
    const jobTier = p?.jobTier ?? 1
    const jobBranch = p?.jobBranch ?? 0
    const jobNode = resolveJobNode(jobId, jobTier, jobBranch, this.locale)
    const expVal = p?.levelExp ?? 0
    const expMax = p?.levelNext ?? 100
    const gold = p?.gold ?? acc.gold
    const diamonds = p?.diamonds ?? acc.diamonds
    const stamina = p?.stamina ?? 120
    const staminaMax = p?.staminaLimit ?? 120
    const tickets = p?.tickets ?? 0

    return (
      '<div class="hud-left">' +
      '<button type="button" data-action="open:captain" class="avatar-frame rank-ring-' +
      rank.toLowerCase() +
      '" title="' +
      t('Hồ sơ Thuyền trưởng', 'Captain Profile') +
      '">' +
      '<img src="' +
      avatar +
      '" alt="">' +
      '<span class="avatar-lv">Lv.' +
      level +
      '</span></button>' +
      '<div class="hud-identity">' +
      '<div class="hud-name-line"><strong>' +
      escapeHtml(name) +
      '</strong>' +
      button(
        'open:rank',
        rankTag(rank) + ' · ' + escapeHtml(jobNode.title) + ' (Job ' + jobTier + ')',
        'rank-control',
      ) +
      '<span class="online-badge" data-online-count>' +
      (this.socketConnected
        ? t(
            `${Math.max(1, this.onlinePlayers.length)} trực tuyến`,
            `${Math.max(1, this.onlinePlayers.length)} online`,
          )
        : t('Đang kết nối', 'Connecting')) +
      '</span></div>' +
      '<div class="xp-row">' +
      gameProgressBar(expVal, expMax, 'jade', t('EXP cấp độ', 'Level EXP')) +
      '<small>' +
      t('EXP chiến dịch', 'Campaign EXP') +
      ' · ' +
      this.n(acc.experience) +
      '</small></div></div></div>' +
      '<div class="hud-right hub-funds">' +
      resourcePill(GameIcons.gold(), this.n(gold), t('Vàng', 'Gold'), 'nav:inventory') +
      resourcePill(
        GameIcons.diamond(),
        this.n(diamonds),
        t('Kim cương', 'Diamonds'),
        'nav:inventory',
      ) +
      resourcePill(
        GameIcons.stamina(),
        stamina + '/' + staminaMax,
        t('Thể lực', 'Stamina'),
        'nav:arena',
      ) +
      resourcePill(
        GameIcons.ticket(),
        this.n(tickets),
        t('Lệnh', 'Orders'),
        'nav:guild',
      ) +
      '<button type="button" data-action="open:settings" class="gear-btn" aria-label="' +
      t('Cài đặt', 'Settings') +
      '" title="' +
      t('Cài đặt', 'Settings') +
      '">' +
      GameIcons.settings() +
      '</button></div>'
    )
  }

  private screen() {
    switch (this.page) {
      case 'hub':
        return this.home()
      case 'adventure':
        return this.adventure()
      case 'tower':
        return button('nav:tower', this.labels().tower, 'primary')
      case 'guild':
        return this.guild()
      case 'arena':
        return this.arena()
      default:
        return this.secondary()
    }
  }

  private chatFeedHtml() {
    if (!this.chatMessages.length) {
      return (
        '<p class="preview-note">' +
        this.text(
          'Chưa có tin nhắn. Hãy gửi lời chào tới các thuyền trưởng khác!',
          'No messages yet. Say hello to other captains!',
        ) +
        '</p>'
      )
    }
    return this.chatMessages
      .map(
        (m) =>
          '<div class="chat-line">' +
          rankTag(m.senderRank) +
          '<strong>' +
          escapeHtml(m.senderName) +
          '</strong><span>' +
          escapeHtml(m.text) +
          '</span></div>',
      )
      .join('')
  }

  private home() {
    const t = this.text.bind(this),
      labels = this.labels()
    const p = this.onlineProfile
    const claimable = this.hasClaimableQuest()
    const questDone =
      p?.quests.filter((q) => q.progress >= q.target).length ?? 0
    const questTotal = p?.quests.length ?? 5
    const boss = this.bossState
    const heroSprite = art(
      p?.heroGender === 'male' ? 'swordsman-male' : 'swordsman-female',
    )

    return (
      '<div class="harbor-lobby">' +
      '<div class="harbor-sky-layers" aria-hidden="true">' +
      '<div class="env-cloud c1"></div><div class="env-cloud c2"></div>' +
      '<svg class="env-bird b1" viewBox="0 0 36 14"><path d="M2 10Q9 2 18 8Q27 2 34 10" fill="none" stroke="#18323e" stroke-width="2" stroke-linecap="round"/></svg>' +
      '<svg class="env-bird b2" viewBox="0 0 36 14"><path d="M2 10Q9 2 18 8Q27 2 34 10" fill="none" stroke="#18323e" stroke-width="1.8" stroke-linecap="round"/></svg>' +
      '<div class="env-sea-shimmer"></div>' +
      '<div class="env-lantern l1"></div><div class="env-lantern l2"></div>' +
      '<span class="env-mote m1"></span><span class="env-mote m2"></span><span class="env-mote m3"></span><span class="env-mote m4"></span><span class="env-mote m5"></span>' +
      '</div>' +
      '<div class="lobby-crest"><span class="eyebrow">' +
      t('HẢI PHẬN TINH HẢI', 'THE STARBOUND COAST') +
      '</span><h1>' +
      labels.hub +
      '</h1></div>' +
      '<div class="harbor-landmarks">' +
      buildingHotspot({
        action: 'nav:tower',
        x: 11,
        y: 38,
        icon: GameIcons.tower(),
        title: t('Tháp Bóng Tối', 'Tower of Darkness'),
        subtitle: t(`Tầng ${p?.towerCleared ?? 0}/500`, `Floor ${p?.towerCleared ?? 0}/500`),
        tone: 'violet',
      }) +
      buildingHotspot({
        action: 'nav:adventure',
        x: 39,
        y: 46,
        icon: GameIcons.ship(),
        title: t('Tàu Viễn Chinh', 'Expedition Ship'),
        subtitle: t(`Vịnh Triều Đen · ${this.save.clears}/15`, `Blackwater Bay · ${this.save.clears}/15`),
        tone: 'jade',
      }) +
      buildingHotspot({
        action: 'nav:arena',
        x: 52,
        y: 19,
        icon: GameIcons.arena(),
        title: t('Thiên Cầu Đấu Trường', 'Arena & World Boss'),
        subtitle: boss
          ? `${this.n(boss.hp)} HP`
          : t('PvP & Co-op Boss', 'PvP & Co-op Boss'),
        tone: 'gold',
      }) +
      buildingHotspot({
        action: 'materials',
        x: 70,
        y: 50,
        icon: GameIcons.dungeon(),
        title: t('Cổng Phó Bản', 'Material Dungeons'),
        subtitle: t('Sách EXP · Nâng bậc', 'EXP & Rank Books'),
        tone: 'jade',
      }) +
      buildingHotspot({
        action: 'nav:guild',
        x: 86,
        y: 38,
        icon: GameIcons.guild(),
        title: t('Công Hội & Thương Hội', 'Merchant Guild'),
        subtitle: t(`${p?.tickets ?? 0} Lệnh Chiêu Mộ`, `${p?.tickets ?? 0} Orders`),
        notify: (p?.tickets ?? 0) > 0,
        tone: 'gold',
      }) +
      buildingHotspot({
        action: 'open:afk',
        x: 11,
        y: 74,
        icon: GameIcons.chest(),
        title: t('Rương Kho Báu AFK', 'AFK Treasure Chest'),
        subtitle: this.save.clears
          ? t('Đang tích lũy 8h', 'Accumulating 8h')
          : t('Mở sau ải 1-1', 'Unlocks at 1-1'),
        notify: this.save.clears > 0,
        tone: 'gold',
      }) +
      buildingHotspot({
        action: 'nav:quests',
        x: 24,
        y: 62,
        icon: GameIcons.quest(),
        title: t('Bảng Ủy Thác', 'Mission Board'),
        subtitle: `${questDone}/${questTotal}`,
        notify: claimable,
        tone: 'gold',
      }) +
      '</div>' +
      '<div class="harbor-captain">' +
      '<div class="captain-shadow"></div>' +
      '<img class="captain-sprite" src="' +
      heroSprite +
      '" alt="' +
      escapeHtml(p?.displayName ?? 'Captain') +
      '">' +
      '<div class="captain-plaque">' +
      rankTag(p?.heroRank ?? 'F') +
      '<strong>' +
      escapeHtml(p?.displayName ?? t('Thuyền trưởng', 'Captain')) +
      '</strong><span>' +
      t('Lực chiến', 'Power') +
      ' ' +
      this.n(p?.power ?? 2400) +
      '</span></div></div>' +
      '<div class="lobby-cta">' +
      gameButton(
        'nav:adventure',
        GameIcons.ship() + ' ' + t('Vào Vịnh Triều Đen', 'Enter Blackwater Bay'),
        'gold',
      ) +
      gameButton(
        'nav:guild',
        GameIcons.ticket() + ' ' + t('Chiêu Mộ', 'Recruit'),
        'jade',
      ) +
      '</div></div>'
    )
  }

  private arena() {
    const t = this.text.bind(this)
    const p = this.onlineProfile
    const boss = this.bossState
    const opponents = this.arenaData?.opponents ?? []
    const matches = this.arenaData?.history ?? []

    return (
      '<div class="scene-backdrop is-arena"><div class="scene-content"><div class="scene-head"><div><span class="eyebrow">' +
      t('CHIẾN TRƯỜNG LIÊN SERVER', 'ONLINE MULTIPLAYER') +
      '</span><h1>' +
      this.labels().arena +
      '</h1></div>' +
      medal(
        GameIcons.arena(),
        t('Điểm Đấu Trường', 'Arena Rating'),
        `${p?.arenaRating ?? 1000} (${p?.arenaWins ?? 0}W / ${p?.arenaLosses ?? 0}L)`,
      ) +
      '</div><div class="arena-layout"><section class="parchment-panel boss-altar"><div class="panel-head"><div><span class="eyebrow">' +
      t('BOSS THẾ GIỚI CO-OP', 'SHARED WORLD BOSS') +
      ' · ' +
      t(`Mùa ${boss?.season ?? 1}`, `Season ${boss?.season ?? 1}`) +
      '</span><h2>' +
      escapeHtml(boss?.name ?? 'Hải Vương Vực Thẳm') +
      '</h2></div>' +
      gameButton(
        'boss-attack',
        GameIcons.arena() +
          ' ' +
          t('Tấn công Boss (-10 Thể lực)', 'Attack Boss (-10 Stamina)'),
        'gold',
      ) +
      '</div>' +
      (boss
        ? gameProgressBar(boss.hp, boss.maxHp, 'boss', boss.name) +
          '<div class="boss-stats"><span>HP: <strong>' +
          this.n(boss.hp) +
          ' / ' +
          this.n(boss.maxHp) +
          '</strong></span><span>' +
          t(
            `Sát thương của bạn: ${this.n(boss.myDamage)} (${boss.myHits} lượt)`,
            `Your damage: ${this.n(boss.myDamage)} (${boss.myHits} hits)`,
          ) +
          '</span></div><h3>' +
          t('Bảng sát thương toàn server', 'Server Damage Rankings') +
          '</h3><ul class="leader-list">' +
          (boss.contributors.length
            ? boss.contributors
                .map(
                  (c) =>
                    '<li>' +
                    rankTag(c.heroRank) +
                    '<strong>' +
                    escapeHtml(c.displayName) +
                    (c.self ? t(' (Bạn)', ' (You)') : '') +
                    '</strong><small>' +
                    this.n(c.damage) +
                    ' DMG · ' +
                    c.hits +
                    '×</small></li>',
                )
                .join('')
            : '<li><strong>' +
              t(
                'Hãy là người đầu tiên tấn công Boss mùa này!',
                'Be the first to strike this season!',
              ) +
              '</strong></li>') +
          '</ul>'
        : '<p role="status">' + t('Đang tải Boss…', 'Loading Boss…') + '</p>') +
      '</section><section class="parchment-panel"><div class="panel-head"><h2>' +
      t('Đấu Trường PvP', 'PvP Arena') +
      '</h2></div><div class="online-list">' +
      (opponents.length
        ? opponents
            .map(
              (opp) =>
                '<div class="online-row">' +
                rankTag(opp.heroRank) +
                '<div class="online-meta"><strong>' +
                escapeHtml(opp.displayName) +
                (opp.self ? t(' (Bạn)', ' (You)') : '') +
                (opp.online ? '<span class="online-pip" aria-label="Online"></span>' : '') +
                '</strong><small>' +
                t('Điểm', 'Rating') +
                ' ' +
                opp.arenaRating +
                ' · Lv.' +
                opp.level +
                ' · ' +
                t('Lực chiến', 'Power') +
                ' ' +
                this.n(opp.power) +
                '</small></div>' +
                (!opp.self
                  ? '<div class="hub-actions">' +
                    gameButton(
                      'arena-challenge:' + opp.accountId,
                      t('Thách đấu', 'Challenge'),
                      'gold',
                      'is-mini',
                    ) +
                    (opp.online
                      ? gameButton(
                          'duel-invite:' + opp.accountId,
                          t('Mời live', 'Live duel'),
                          'jade',
                          'is-mini',
                        )
                      : '') +
                    '</div>'
                  : '') +
                '</div>',
            )
            .join('')
        : '<p role="status">' +
          t('Đang tải danh sách đối thủ…', 'Loading opponents…') +
          '</p>') +
      '</div><h3>' +
      t('Chiến báo gần đây', 'Recent Arena Matches') +
      '</h3><ul class="history-list">' +
      (matches.length
        ? matches
            .map(
              (m) =>
                '<li>' +
                rankTag(m.opponentRank) +
                '<strong>' +
                escapeHtml(m.opponentName) +
                '</strong><small>' +
                (m.won ? t('Thắng', 'Win') : t('Thua', 'Loss')) +
                ` (${m.ratingDelta > 0 ? '+' : ''}${m.ratingDelta})</small></li>`,
            )
            .join('')
        : '<li><strong>' +
          t('Chưa có trận PvP nào.', 'No PvP matches yet.') +
          '</strong></li>') +
      '</ul></section></div></div></div>'
    )
  }

  private currentStageIndex() {
    const region = regions[this.regionIndex]
    return Math.max(
      0,
      Math.min(region.stages.length - 1, this.save.clears - region.unlock),
    )
  }

  private adventure() {
    const t = this.text.bind(this)
    const region = regions[this.regionIndex],
      selected = region.stages[this.stageIndex]
    const order = region.unlock + this.stageIndex + 1
    const locked = order > this.save.clears + 1
    const stageNo = (i: number) => this.regionIndex + 1 + '–' + (i + 1)
    const allStages = this.save.limit
    const isHarbor = this.regionIndex === 0

    // Nautical chart nodes
    const chartNodes = region.stages
      .map((entry, idx) => {
        const stOrder = region.unlock + idx + 1
        const cleared = stOrder <= this.save.clears
        const isNext = stOrder === this.save.clears + 1
        const isLocked = stOrder > this.save.clears + 1
        const active = idx === this.stageIndex
        const pos = isHarbor
          ? BAY_NODE_POSITIONS[idx] ?? [50, 50]
          : [28 + idx * 24, 54 - idx * 8]
        return (
          '<button type="button" data-action="stage:' +
          idx +
          '" class="chart-node' +
          (cleared ? ' is-cleared' : '') +
          (isNext ? ' is-next' : '') +
          (isLocked ? ' is-locked' : '') +
          (active ? ' is-active' : '') +
          ('boss' in entry ? ' is-boss' : '') +
          '" style="--nx:' +
          pos[0] +
          '%;--ny:' +
          pos[1] +
          '%" aria-pressed="' +
          active +
          '" title="' +
          stageNo(idx) +
          ' · ' +
          local(entry.name, this.locale) +
          '">' +
          (isNext ? '<span class="ship-marker">' + GameIcons.ship() + '</span>' : '') +
          '<span class="node-seal">' +
          ('boss' in entry ? '☠' : cleared ? '✓' : idx + 1) +
          '</span><small>' +
          stageNo(idx) +
          '</small></button>'
        )
      })
      .join('')

    const pathPoints = region.stages
      .map((_, idx) => {
        const pos = isHarbor
          ? BAY_NODE_POSITIONS[idx] ?? [50, 50]
          : [28 + idx * 24, 54 - idx * 8]
        return `${pos[0]},${pos[1]}`
      })
      .join(' ')

    return (
      '<div class="scene-backdrop is-map"><div class="scene-content"><div class="scene-head"><div><span class="eyebrow">' +
      t('HẢI ĐỒ VIỄN CHINH', 'NAUTICAL CAMPAIGN CHART') +
      '</span><h1>' +
      this.labels().adventure +
      '</h1></div><div class="region-tabs">' +
      regions
        .map((entry, index) =>
          gameButton(
            'region:' + index,
            (this.save.clears < entry.unlock ? '🔒 ' : '') +
              local(entry.label, this.locale),
            index === this.regionIndex ? 'gold' : 'default',
            index === this.regionIndex ? 'active' : '',
          ),
        )
        .join('') +
      '</div></div>' +
      '<div class="nautical-layout">' +
      '<div class="nautical-chart" aria-label="' +
      t('Bản đồ hàng hải', 'Fantasy nautical chart') +
      '">' +
      '<svg class="chart-route" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><polyline points="' +
      pathPoints +
      '" fill="none" stroke="rgba(244, 212, 138, 0.72)" stroke-width="0.65" stroke-dasharray="1.8 1.4"/></svg>' +
      chartNodes +
      '<div class="chart-progress-chip">' +
      t('Tiến độ', 'Progress') +
      ': <strong>' +
      this.save.clears +
      ' / ' +
      allStages +
      '</strong></div></div>' +
      '<aside class="parchment-panel stage-scroll"><div class="panel-head"><div><span class="eyebrow">' +
      t('ẢI', 'STAGE') +
      ' ' +
      stageNo(this.stageIndex) +
      '</span><h2>' +
      local(selected.name, this.locale) +
      '</h2></div><span class="chip ' +
      ('boss' in selected ? 'boss' : '') +
      '">' +
      ('boss' in selected ? t('Thủ Lĩnh', 'Boss') : t('Hải Tặc', 'Skirmish')) +
      '</span></div>' +
      '<p class="power-req">' +
      t('Lực chiến đề xuất', 'Recommended power') +
      ': <strong>' +
      this.n(selected.power) +
      '</strong></p>' +
      '<div class="reward-grid">' +
      medal(GameIcons.gold(), t('Thưởng ải', 'Stage reward'), this.n(selected.gold)) +
      ('exp' in selected ? medal(GameIcons.book(), 'EXP', this.n(selected.exp)) : '') +
      medal(
        GameIcons.diamond(),
        order <= this.save.clears
          ? t('Lần đầu · Đã nhận', 'First clear · Claimed')
          : t('Thưởng lần đầu', 'First clear'),
        this.n(selected.first),
      ) +
      '</div>' +
      '<p class="preview-note">' +
      (locked
        ? t('Vượt ải trước để mở khóa hải trình.', 'Clear the previous stage to unlock.')
        : order <= this.save.clears
          ? t('Đã chinh phục — có thể quét lại nhận Vàng & EXP.', 'Conquered — replay anytime for Gold & EXP.')
          : t('Hải trình kế tiếp sẵn sàng xuất phát.', 'Next stage ready for battle.')) +
      '</p>' +
      '<div class="hub-actions">' +
      gameButton(
        this.regionIndex === 0 && !locked ? 'battle' : 'open:challenge-stage',
        GameIcons.arena() +
          ' ' +
          (this.regionIndex === 0 && !locked
            ? t('Chuẩn bị ra trận', 'Prepare for battle')
            : t('Xem chuẩn bị', 'View preparation')),
        'gold',
      ) +
      gameButton(
        'auto',
        t('Tự vượt ải', 'Auto Progression') +
          ' · ' +
          (this.autoProgress ? t('Bật', 'On') : t('Tắt', 'Off')),
        this.autoProgress ? 'jade' : 'default',
        '',
        'role="switch" aria-checked="' + this.autoProgress + '"',
      ) +
      '</div></aside></div></div></div>'
    )
  }

  private portraitHtml(def: GuildHeroDef, cls = '') {
    const src = import.meta.env.BASE_URL + 'assets/' + def.art
    if (def.spriteSheet) {
      return (
        '<span class="hero-art-sheet ' +
        cls +
        '" role="img" aria-label="' +
        def.name +
        '" style="background-image:url(\'' +
        src +
        '\')"></span>'
      )
    }
    return (
      '<img class="hero-art-img ' + cls + '" src="' + src + '" alt="' + def.name + '">'
    )
  }

  private guild() {
    const t = this.text.bind(this)
    const event = this.banner === 'event'
    const banner = this.rules?.banners.find((item) => item.id === this.banner)
    const p = this.onlineProfile
    const cap = this.rules?.jobCaps[this.selectedJobTier]
    const guarantee = banner?.guarantee ?? DEFAULT_GUARANTEE
    const ownedCount = p?.heroes.length ?? 0
    const tickets = p?.tickets ?? 0
    const pity = p?.pity ?? 0
    const featuredDef = guildHero(event ? 'hai-tran' : 'lyra') ?? GUILD_CATALOG[0]

    return (
      '<div class="scene-backdrop is-guild"><div class="scene-content"><div class="scene-head"><div><span class="eyebrow">' +
      t('SẢNH CÔNG HỘI · BẾN TRIỆU HỒI', 'MERCHANT GUILD · SUMMONING SANCTUARY') +
      '</span><h1>' +
      this.labels().guild +
      '</h1></div><div class="hub-actions">' +
      gameButton(
        'nav:heroes',
        GameIcons.heroes() + ' ' + t(`Sổ tướng (${ownedCount}/9)`, `Heroes (${ownedCount}/9)`),
      ) +
      gameButton(
        'open:rates',
        GameIcons.book() + ' ' + t('Tỷ lệ chiêu mộ', 'Rates'),
      ) +
      gameButton(
        'open:history',
        GameIcons.quest() + ' ' + t('Lịch sử chiêu mộ', 'Recruitment history'),
      ) +
      '</div></div>' +
      '<div class="guild-sanctuary">' +
      '<section class="guild-altar-stage' +
      (event ? ' is-event' : '') +
      '"><div class="banner-tabs">' +
      gameButton(
        'banner:standard',
        t('Chiêu mộ thường', 'Standard recruitment'),
        !event ? 'gold' : 'default',
        !event ? 'active' : '',
        'aria-pressed="' + !event + '"',
      ) +
      gameButton(
        'banner:event',
        t('Sự kiện giới hạn', 'Limited event'),
        event ? 'gold' : 'default',
        event ? 'active' : '',
        'aria-pressed="' + event + '"',
      ) +
      '</div>' +
      '<div class="altar-keyart">' +
      '<div class="altar-magic-circle" aria-hidden="true"></div>' +
      '<div class="altar-hero-figure">' +
      this.portraitHtml(featuredDef) +
      '</div>' +
      '<div class="altar-caption"><span class="eyebrow">' +
      (event
        ? t('LỄ HỘI THỦY TRIỀU · NỔI BẬT', 'TIDE FESTIVAL · FEATURED')
        : t('KHẾ ƯỚC VIỄN CHINH · THƯỜNG', 'EXPEDITION PACT · STANDARD')) +
      '</span><h2>' +
      (event
        ? t('Lễ Hội Thủy Triều', 'Tide Festival')
        : t('Khế Ước Viễn Chinh', 'Expedition Pact')) +
      '</h2><p>' +
      t(
        'Triệu hồi đồng đội qua Tinh Trận. Tướng trùng quy đổi mảnh nâng Sao – Trăng – Mặt Trời.',
        'Summon companions through the Star Portal. Duplicates yield Star/Moon/Sun shards.',
      ) +
      '</p>' +
      gameButton(
        'open:animation',
        GameIcons.shard() + ' ' + t('Xem hiệu ứng chiêu mộ', 'Preview recruitment animation'),
        'jade',
      ) +
      '</div></div></section>' +
      '<section class="parchment-panel summon-scroll"><div class="panel-head"><h2>' +
      t('Bàn Triệu Hồi', 'Summoning Desk') +
      '</h2>' +
      gameButton('open:rank', t('Xem hạng', 'View ranks'), 'mini') +
      '</div>' +
      '<div class="eligibility">' +
      medal(GameIcons.ticket(), t('Lệnh Chiêu Mộ', 'Recruitment Orders'), this.n(tickets)) +
      medal(GameIcons.heroes(), t('Sở hữu', 'Owned'), `${ownedCount} / ${GUILD_CATALOG.length}`) +
      medal(GameIcons.shard(), t('Hạng tuyển tối đa', 'Maximum recruit rank'), cap ? rankTag(cap) : '—') +
      '</div>' +
      '<div class="job-tier-row"><span>' +
      t('Ấn triệu hồi Job', 'Job Seal') +
      ':</span><div class="tier-pills">' +
      ([1, 2, 3, 4] as JobTier[])
        .map((tier) =>
          gameButton(
            'job-tier:' + tier,
            'Job ' + tier + ' · ' + JOB_TIER_BANDS[tier].bandLabel,
            this.selectedJobTier === tier ? 'jade' : 'mini',
            this.selectedJobTier === tier ? 'active' : '',
          ),
        )
        .join('') +
      '</div></div>' +
      '<div class="pity"><strong>' +
      t('Bảo đảm hạng tối đa', 'Guaranteed cap pity') +
      '</strong><small>' +
      pity +
      ' / ' +
      guarantee +
      '</small>' +
      gameProgressBar(Math.min(pity, guarantee), guarantee, 'gold', 'Pity') +
      '</div>' +
      '<div class="summon-cta-row">' +
      gameButton(
        'recruit:1',
        GameIcons.ticket() + ' ' + t('Chiêu mộ ×1', 'Recruit ×1') + ' (1)',
        'jade',
      ) +
      gameButton(
        'recruit:10',
        GameIcons.ticket() + ' ' + t('Chiêu mộ ×10', 'Recruit ×10') + ' (10)',
        'gold',
      ) +
      '</div>' +
      '<div class="merchant-strip"><span>' +
      t('Đổi Lệnh nhanh:', 'Quick exchange:') +
      '</span>' +
      gameButton('exchange-ticket:gold-1', t('1 Lệnh · 90 Vàng', '1 · 90 Gold'), 'wood', 'is-mini') +
      gameButton('exchange-ticket:diamonds-1', t('1 Lệnh · 120 Kim cương', '1 · 120 Diamonds'), 'wood', 'is-mini') +
      '</div>' +
      (banner
        ? '<div class="rate-grid is-compact">' +
          banner.ratesByJob[this.selectedJobTier]
            .map(
              (rate) =>
                '<div>' +
                rankTag(rate.rank) +
                '<strong>' +
                new Intl.NumberFormat(this.locale, {
                  style: 'percent',
                  maximumFractionDigits: 1,
                }).format(rate.basisPoints / 10000) +
                '</strong></div>',
            )
            .join('') +
          '</div>'
        : this.rulesState()) +
      '</section></div></div></div>'
    )
  }

  private rulesState() {
    return this.failed
      ? '<p>' +
          this.text(
            'Máy chủ tỷ lệ chưa sẵn sàng.',
            'The rates service is unavailable.',
          ) +
          '</p>' +
          button('reload-rates', this.text('Thử lại', 'Try again'))
      : '<p role="status">' +
          this.text(
            'Đang tải cấu hình máy chủ…',
            'Loading server configuration…',
          ) +
          '</p>'
  }

  private secondary() {
    const t = this.text.bind(this)
    const p = this.onlineProfile

    if (this.page === 'heroes') {
      const ownedMap = new Map((p?.heroes ?? []).map((h) => [h.heroId, h]))
      const selectedDef = guildHero(this.selectedHeroId) ?? GUILD_CATALOG[0]
      const selectedOwned = ownedMap.get(selectedDef.id)
      const frags = selectedOwned?.fragments ?? 0
      const evo = selectedOwned?.evolution ?? 1
      const cost = selectedOwned ? evolutionCost(evo) : 0
      const canEvolve = !!selectedOwned && cost > 0 && frags >= cost
      const evoTierClass = evo <= 5 ? 'is-star' : evo <= 10 ? 'is-moon' : 'is-sun'
      const justEvolved = this.evolvedHeroId === selectedDef.id

      return (
        '<div class="scene-backdrop is-heroes"><div class="scene-content"><div class="scene-head"><div><span class="eyebrow">' +
        t('SẢNH ANH HÙNG · TIẾN HÓA SAO – TRĂNG – MẶT TRỜI', 'COMPANION SANCTUARY · CELESTIAL EVOLUTION') +
        '</span><h1>' +
        this.labels().heroes +
        '</h1></div><div class="hub-actions">' +
        gameButton('nav:guild', GameIcons.ticket() + ' ' + t('Chiêu mộ thêm', 'Recruit'), 'gold') +
        gameButton('nav:formation', GameIcons.formation() + ' ' + t('Đội Hình', 'Formation')) +
        gameButton('open:evolution', GameIcons.shard() + ' ' + t('15 Bậc Tiến Hóa', '15 Grades')) +
        '</div></div>' +
        '<div class="heroes-sanctuary">' +
        '<div class="hero-shelf">' +
        GUILD_CATALOG.map((hero) => {
          const owned = ownedMap.get(hero.id)
          const c = owned ? evolutionCost(owned.evolution) : 0
          return rpgHeroCard({
            action: 'select-hero:' + hero.id,
            id: hero.id,
            name: hero.name,
            rank: hero.rank,
            job: hero.job,
            portraitHtml: this.portraitHtml(hero),
            evolution: owned?.evolution,
            owned: !!owned,
            selected: hero.id === selectedDef.id,
            canEvolve: !!owned && c > 0 && (owned.fragments ?? 0) >= c,
            badgeText: t('Chưa sở hữu', 'Locked'),
            rankTagHtml: rankTag(hero.rank),
          })
        }).join('') +
        '</div>' +
        '<section class="parchment-panel hero-detail-stage">' +
        '<div class="hero-pedestal ' +
        evoTierClass +
        (justEvolved ? ' is-evolved' : '') +
        '"><div class="evo-circle" aria-hidden="true"></div>' +
        '<div class="hero-detail-art">' +
        this.portraitHtml(selectedDef) +
        '</div>' +
        '<img class="hero-crest-overlay" src="' +
        ItemIcons.crestUrl() +
        '" alt="" aria-hidden="true" /></div>' +
        '<div class="hero-detail-info"><div class="panel-head"><div>' +
        rankTag(selectedDef.rank) +
        ' <h2>' +
        selectedDef.name +
        '</h2><small>' +
        jobCrest(selectedDef.job) +
        ' ' +
        (this.locale === 'vi' ? selectedDef.jobVi : selectedDef.job) +
        ' · ' +
        selectedDef.gender +
        '</small></div></div>' +
        (selectedOwned
          ? '<div class="evo-compare">' +
            '<div class="evo-box"><small>' +
            t('Cấp hiện tại', 'Current') +
            '</small>' +
            celestialEmblems(evo) +
            '<strong>' +
            evolutionLabel(evo, this.locale) +
            '</strong></div>' +
            (cost > 0
              ? '<span class="evo-arrow">➜</span><div class="evo-box"><small>' +
                t('Cấp kế tiếp', 'Next') +
                '</small>' +
                celestialEmblems(evo + 1) +
                '<strong>' +
                evolutionLabel(evo + 1, this.locale) +
                '</strong></div>'
              : '') +
            '</div>' +
            '<div class="shard-meter-row">' +
            GameIcons.shard() +
            '<div style="flex:1">' +
            gameProgressBar(
              cost > 0 ? Math.min(frags, cost) : 1,
              cost > 0 ? cost : 1,
              'gold',
              'Shards',
            ) +
            '</div><span>' +
            (cost > 0
              ? `${frags} / ${cost} ` + t('Mảnh', 'Shards')
              : t('Đạt tối đa 5 Mặt Trời', 'Max 5 Sun')) +
            '</span></div>' +
            (cost > 0
              ? gameButton(
                  'evolve:' + selectedDef.id,
                  GameIcons.shard() +
                    ' ' +
                    (canEvolve
                      ? t(`Tiến hóa (${cost} Mảnh)`, `Evolve (${cost} Shards)`)
                      : t(`Cần ${cost} Mảnh để tiến hóa`, `Need ${cost} Shards`)),
                  canEvolve ? 'gold' : 'default',
                  '',
                  canEvolve ? '' : 'disabled',
                )
              : '')
          : '<p class="preview-note">' +
            t(
              'Bạn chưa chiêu mộ đồng đội này. Hãy tới Thương Hội để triệu hồi!',
              'You have not recruited this companion yet. Visit the Merchant Guild!',
            ) +
            '</p>' +
            gameButton('nav:guild', GameIcons.ticket() + ' ' + t('Đi Chiêu Mộ', 'Go Recruit'), 'gold')) +
        '</div></section></div>' +
        '<details class="squad-drawer"><summary>' +
        t('Tổ đội chiến đấu mặc định (6 tướng)', 'Campaign Combat Squad (6 heroes)') +
        '</summary>' +
        teamStrip(this.locale, true) +
        '</details></div></div>'
      )
    }

    if (this.page === 'formation') {
      const slots = p?.formation ?? this.save.formation
      const renderSlot = (slotIdx: number, rowLabel: string) => {
        const heroIdx = slots[slotIdx]
        const member = crew[heroIdx]
        const selected = this.formationPick === slotIdx
        return (
          '<button type="button" draggable="true" data-slot="' +
          slotIdx +
          '" data-action="swap-slot:' +
          slotIdx +
          '" class="tactical-pad' +
          (selected ? ' is-selected' : '') +
          '">' +
          '<span class="pad-ring" aria-hidden="true"></span>' +
          '<img class="pad-sprite" src="' +
          art(member.art) +
          '" alt="">' +
          '<span class="pad-plate"><strong>' +
          member.name +
          '</strong><small>' +
          rowLabel +
          ' · ' +
          local(member.job, this.locale) +
          '</small></span></button>'
        )
      }

      return (
        '<div class="scene-backdrop is-formation"><div class="scene-content"><div class="scene-head"><div><span class="eyebrow">' +
        t('BÀN CHIẾN THUẬT · KÉO THẢ HOẶC CHẠM ĐỂ ĐỔI Ô', 'TACTICAL DECK · DRAG OR TAP TO SWAP') +
        '</span><h1>' +
        this.labels().formation +
        '</h1></div>' +
        medal(GameIcons.arena(), t('Tổng lực chiến', 'Total Power'), this.n(p?.power ?? 2400)) +
        '</div>' +
        '<div class="formation-arena">' +
        '<div class="tactical-column"><h3>' +
        t('Hàng Sau', 'Back Line') +
        '</h3>' +
        renderSlot(4, t('Sau 1', 'Back 1')) +
        renderSlot(5, t('Sau 2', 'Back 2')) +
        '</div><div class="tactical-column"><h3>' +
        t('Hàng Giữa', 'Mid Line') +
        '</h3>' +
        renderSlot(2, t('Giữa 1', 'Mid 1')) +
        renderSlot(3, t('Giữa 2', 'Mid 2')) +
        '</div><div class="tactical-column is-front"><h3>' +
        t('Hàng Trước', 'Front Line') +
        '</h3>' +
        renderSlot(0, t('Trước 1', 'Front 1')) +
        renderSlot(1, t('Trước 2', 'Front 2')) +
        '</div></div>' +
        (this.previousFormation
          ? '<p class="preview-note">' +
            t('Trước: ', 'Before: ') +
            this.previousFormation.map((i) => crew[i].name).join(' · ') +
            '  ➜  ' +
            t('Sau: ', 'After: ') +
            slots.map((i) => crew[i].name).join(' · ') +
            '</p>'
          : '') +
        '<div class="hub-actions">' +
        gameButton('nav:adventure', GameIcons.ship() + ' ' + t('Ra Khơi Vịnh Triều Đen', 'Enter Blackwater Bay'), 'gold') +
        gameButton('nav:arena', GameIcons.arena() + ' ' + t('Vào Đấu Trường', 'Enter Arena'), 'jade') +
        '</div></div></div>'
      )
    }

    if (this.page === 'inventory') {
      const items: Array<{
        key: ItemKey
        cat: 'currency' | 'material'
        rarity: 'common' | 'rare' | 'epic' | 'legend'
        icon: string
        name: string
        count: number
        desc: string
        cta?: string
      }> = [
        {
          key: 'tickets',
          cat: 'currency',
          rarity: 'legend',
          icon: GameIcons.ticket(),
          name: t('Lệnh Chiêu Mộ', 'Recruitment Orders'),
          count: p?.tickets ?? 0,
          desc: t('Dùng tại Công Hội để triệu hồi đồng đội mới.', 'Used at the Merchant Guild to summon companions.'),
          cta: gameButton('nav:guild', t('Đến Công Hội', 'Open Guild'), 'gold'),
        },
        {
          key: 'diamonds',
          cat: 'currency',
          rarity: 'epic',
          icon: GameIcons.diamond(),
          name: t('Kim Cương Tinh Hải', 'Starbound Diamonds'),
          count: p?.diamonds ?? this.save.account!.diamonds,
          desc: t('Tiền tệ quý hiếm dùng để chiêu mộ hoặc mua Lệnh.', 'Premium currency for summoning and Merchant Orders.'),
          cta: gameButton('exchange-ticket:diamonds-1', t('Đổi 1 Lệnh (120 Kim cương)', 'Buy 1 Order (120 Diamonds)'), 'gold'),
        },
        {
          key: 'gold',
          cat: 'currency',
          rarity: 'rare',
          icon: GameIcons.gold(),
          name: t('Vàng Cảng Biển', 'Harbor Gold'),
          count: p?.gold ?? this.save.account!.gold,
          desc: t('Dùng để thăng bậc Job, thăng hạng phiêu lưu và đổi Lệnh.', 'Used for Job/Rank promotion and buying Orders.'),
          cta: gameButton('exchange-ticket:gold-1', t('Đổi 1 Lệnh (90 Vàng)', 'Buy 1 Order (90 Gold)'), 'jade'),
        },
        {
          key: 'starShards',
          cat: 'material',
          rarity: 'epic',
          icon: GameIcons.shard(),
          name: t('Tinh Thạch', 'Star Shards'),
          count: p?.starShards ?? 0,
          desc: t('Rơi khi tấn công Boss Thế Giới toàn server.', 'Earned by fighting the shared World Boss.'),
          cta: gameButton('nav:arena', t('Đánh Boss Thế Giới', 'Fight World Boss'), 'jade'),
        },
        {
          key: 'expBooks',
          cat: 'material',
          rarity: 'rare',
          icon: ItemIcons.expTome(),
          name: t('Sách Kinh Nghiệm', 'EXP Books'),
          count: p?.expBooks ?? this.materials?.expBooks ?? 0,
          desc: t('Nhận từ Thư Viện Thủy Triều và Tháp Bóng Tối.', 'Earned from Tide Archive and Tower of Darkness.'),
          cta: gameButton('materials', t('Mở Phó Bản', 'Open Dungeons'), 'jade'),
        },
        {
          key: 'rankBooks',
          cat: 'material',
          rarity: 'legend',
          icon: ItemIcons.promoManual(),
          name: t('Sách Nâng Bậc', 'Promotion Books'),
          count: p?.rankBooks ?? this.materials?.rankBooks ?? 0,
          desc: t('Sách quý phục vụ rèn bậc thăng tiến nhân vật.', 'Rare manual for hero rank advancement.'),
          cta: gameButton('materials', t('Mở Phó Bản', 'Open Dungeons'), 'jade'),
        },
      ]

      const filtered = items.filter(
        (it) => this.invFilter === 'all' || it.cat === this.invFilter,
      )
      const activeItem =
        items.find((it) => it.key === this.selectedItem) ?? items[0]

      return (
        '<div class="scene-backdrop is-vault"><div class="scene-content"><div class="scene-head"><div><span class="eyebrow">' +
        t('KHO TÀNG & QUẦY THƯƠNG NHÂN', 'RPG INVENTORY & MERCHANT STALL') +
        '</span><h1>' +
        this.labels().inventory +
        '</h1></div><div class="hub-actions">' +
        gameButton('inv-filter:all', t('Tất cả', 'All'), this.invFilter === 'all' ? 'gold' : 'default', 'is-mini') +
        gameButton('inv-filter:currency', t('Tiền tệ', 'Currency'), this.invFilter === 'currency' ? 'gold' : 'default', 'is-mini') +
        gameButton('inv-filter:material', t('Nguyên liệu', 'Materials'), this.invFilter === 'material' ? 'gold' : 'default', 'is-mini') +
        '</div></div>' +
        '<div class="vault-layout"><div class="item-grid">' +
        filtered
          .map((it) =>
            rpgItemSlot({
              action: 'select-item:' + it.key,
              icon: it.icon,
              name: it.name,
              count: this.n(it.count),
              rarity: it.rarity,
              selected: it.key === activeItem.key,
            }),
          )
          .join('') +
        '</div><aside class="parchment-panel item-inspector"><div class="inspector-head">' +
        '<span class="inspector-icon tier-' +
        activeItem.rarity +
        '">' +
        activeItem.icon +
        '</span><div><h2>' +
        activeItem.name +
        '</h2><small>' +
        t('Hiện có: ', 'Owned: ') +
        '<strong>' +
        this.n(activeItem.count) +
        '</strong></small></div></div><p>' +
        activeItem.desc +
        '</p>' +
        (activeItem.cta ?? '') +
        '<hr class="ornate-divider"><h3>' +
        t('Quầy Thương Nhân', 'Harbor Merchant') +
        '</h3><div class="merchant-offers">' +
        gameButton('exchange-ticket:gold-1', t('Mua 1 Lệnh · 90 Vàng', 'Buy 1 Order · 90 Gold'), 'wood') +
        gameButton('exchange-ticket:gold-10', t('Mua 10 Lệnh · 900 Vàng', 'Buy 10 Orders · 900 Gold'), 'gold') +
        gameButton('open:afk', GameIcons.chest() + ' ' + t('Mở Rương AFK', 'Open AFK Chest'), 'jade') +
        '</div><hr class="ornate-divider"><h3>' +
        t('Báu Vật & Trang Bị Hạm Đội', 'Fleet Relics & Armory') +
        '</h3><div class="relic-vault-rack">' +
        '<span class="relic-chip' + (this.save.clears >= 1 ? ' is-unlocked' : '') + '" title="' + t('Thanh Hải Đao Ngọc', 'Jade Naval Cutlass') + '">' + ItemIcons.cutlass() + '<small>' + t('Hải Đao', 'Cutlass') + '</small></span>' +
        '<span class="relic-chip' + (this.save.clears >= 3 ? ' is-unlocked' : '') + '" title="' + t('Giáp Thủy Thủ', 'Mariner Coat') + '">' + ItemIcons.armor() + '<small>' + t('Chiến Giáp', 'Armor') + '</small></span>' +
        '<span class="relic-chip' + (this.save.clears >= 5 ? ' is-unlocked' : '') + '" title="' + t('La Bàn Cổ', 'Brass Compass') + '">' + ItemIcons.compass() + '<small>' + t('La Bàn', 'Compass') + '</small></span>' +
        '<span class="relic-chip' + ((p?.towerCleared ?? 0) >= 1 ? ' is-unlocked' : '') + '" title="' + t('Thủy Tinh Dược', 'Tidal Elixir') + '">' + ItemIcons.elixir() + '<small>' + t('Dược Thủy', 'Elixir') + '</small></span>' +
        '<span class="relic-chip' + ((p?.towerCleared ?? 0) >= 5 ? ' is-unlocked' : '') + '" title="' + t('Chìa Khóa Sao', 'Star Key') + '">' + ItemIcons.key() + '<small>' + t('Chìa Sao', 'Star Key') + '</small></span>' +
        '<span class="relic-chip' + (this.save.clears >= 10 ? ' is-unlocked' : '') + '" title="' + t('Nhẫn Huyết Ngọc', 'Crimson Signet') + '">' + ItemIcons.ring() + '<small>' + t('Nhẫn Ngọc', 'Signet') + '</small></span>' +
        '</div></aside></div></div></div>'
      )
    }

    if (this.page === 'quests') {
      const quests = p?.quests ?? []
      return (
        '<div class="scene-backdrop is-guild"><div class="scene-content"><div class="scene-head"><div><span class="eyebrow">' +
        t('BẢNG ỦY THÁC HẰNG NGÀY', 'DAILY HARBOR COMMISSIONS') +
        '</span><h1>' +
        this.labels().quests +
        '</h1></div></div><div class="parchment-panel"><div class="quest-list">' +
        quests
          .map((q) => {
            const done = q.progress >= q.target
            return (
              '<article><div><strong>' +
              local(QUEST_LABELS[q.key], this.locale) +
              '</strong>' +
              gameProgressBar(q.progress, q.target, 'gold', q.key) +
              '</div><b>' +
              q.progress +
              '/' +
              q.target +
              '</b><span>' +
              GameIcons.diamond('is-inline') + ' ' + q.rewardDiamonds +
              ' · ' + GameIcons.gold('is-inline') + ' ' + this.n(q.rewardGold) +
              ' · ' + GameIcons.ticket('is-inline') + ' ' + q.rewardTickets +
              '</span>' +
              (q.claimed
                ? '<span class="chip">' + t('Đã nhận', 'Claimed') + '</span>'
                : button(
                    'claim-quest:' + q.key,
                    t('Nhận thưởng', 'Claim'),
                    done ? 'primary' : 'outline',
                    done ? '' : 'disabled',
                  )) +
              '</article>'
            )
          })
          .join('') +
        '</div></div></div></div>'
      )
    }

    return (
      '<div class="scene-backdrop is-harbor"><div class="scene-content"><div class="parchment-panel"><h1>' +
      this.labels()[this.page] +
      '</h1>' +
      this.settingsContent() +
      '</div></div></div>'
    )
  }

  private settingsContent() {
    const t = this.text.bind(this)
    return (
      '<div class="hub-actions">' +
      gameButton('open:captain', t('Hồ sơ Thuyền trưởng', 'Captain Profile'), 'gold') +
      gameButton('open:rank', t('Hạng phiêu lưu', 'Adventure Rank'), 'jade') +
      gameButton(
        'toggle-locale',
        t('Đổi ngôn ngữ (English)', 'Switch Language (Tiếng Việt)'),
      ) +
      gameButton(
        'toggle-fx',
        t('Hiệu ứng môi trường: ', 'Environment FX: ') +
          (this.fxReduced ? t('Giảm', 'Reduced') : t('Đầy đủ', 'Full')),
      ) +
      gameButton('yard', t('Vào khu thử nghiệm', 'Enter development yard')) +
      gameButton('signout', t('Đăng xuất', 'Sign out'), 'wood') +
      '</div><p class="preview-note" data-hub-status role="status"></p>'
    )
  }

  private modal() {
    const t = this.text.bind(this),
      close = t('Đóng', 'Close')
    switch (this.overlay) {
      case 'settings':
        return dialog(t('Cài đặt & Hệ thống', 'Settings & System'), this.settingsContent(), close)
      case 'inbox':
        return dialog(
          t('Thư Tin & Chiến Báo', 'Harbor Mail & Notices'),
          this.incomingDuel
            ? '<p>' +
              t(
                `Lời mời giao hữu từ <strong>${escapeHtml(this.incomingDuel.fromName)}</strong>!`,
                `Duel invite from <strong>${escapeHtml(this.incomingDuel.fromName)}</strong>!`,
              ) +
              '</p><div class="hub-actions">' +
              button('duel-accept:' + this.incomingDuel.inviteId, t('Chấp nhận', 'Accept'), 'primary') +
              button('duel-decline:' + this.incomingDuel.inviteId, t('Từ chối', 'Decline'), 'outline') +
              '</div>'
            : '<p>' +
              (this.liveNotice
                ? escapeHtml(this.liveNotice)
                : t(
                    'Không có thư mới. Hãy kiểm tra Đấu Trường hoặc Boss Thế Giới!',
                    'No new mail. Check the Arena or World Boss!',
                  )) +
              '</p>',
          close,
        )
      case 'rates': {
        const banner = this.rules?.banners.find((b) => b.id === this.banner)
        const content = banner
          ? '<div class="rate-grid">' +
            banner.ratesByJob[this.selectedJobTier]
              .map(
                (rate) =>
                  '<div>' +
                  rankTag(rate.rank) +
                  '<strong>' +
                  new Intl.NumberFormat(this.locale, {
                    style: 'percent',
                    maximumFractionDigits: 2,
                  }).format(rate.basisPoints / 10000) +
                  '</strong></div>',
              )
              .join('') +
            '</div>'
          : this.rulesState()
        return dialog(
          t('Tỷ lệ chiêu mộ', 'Recruitment rates') + ' · Job ' + this.selectedJobTier,
          content,
          close,
        )
      }
      case 'captain': {
        const p = this.onlineProfile
        const currentJob = p?.jobId ?? 'swordsman'
        const currentBranch = p?.jobBranch ?? 0
        const baseTree = getBaseJobTree(currentJob)
        const currentGender: Gender = p?.heroGender ?? 'female'
        return dialog(
          t('Hồ sơ Thuyền trưởng', 'Captain Profile'),
          '<form class="captain-form" data-form="captain"><label>' +
            t('Tên hiển thị (hiển thị cho người chơi khác)', 'Captain Name (visible to others)') +
            '<input name="displayName" required minlength="2" maxlength="20" value="' +
            escapeHtml(p?.displayName ?? '') +
            '"></label><label>' +
            t('Giới tính nhân vật chính', 'Character Gender') +
            '<select name="heroGender"><option value="female"' +
            (currentGender === 'female' ? ' selected' : '') +
            '>' +
            t('Nữ', 'Female') +
            '</option><option value="male"' +
            (currentGender === 'male' ? ' selected' : '') +
            '>' +
            t('Nam', 'Male') +
            '</option></select></label><label>' +
            t('Nghề khởi đầu (Job 1)', 'Starter Job (Job 1)') +
            '<select name="jobId">' +
            STARTER_JOBS.map(
              (j) =>
                '<option value="' +
                j.id +
                '"' +
                (currentJob === j.id ? ' selected' : '') +
                '>' +
                local(j.name, this.locale) +
                '</option>',
            ).join('') +
            '</select></label><label>' +
            t('Nhánh chuyển chức (Job 2 – 3 – 4)', 'Advancement Branch (Job 2 – 3 – 4)') +
            '<select name="jobBranch">' +
            baseTree.branches
              .map(
                (b) =>
                  '<option value="' +
                  b.branch +
                  '"' +
                  (currentBranch === b.branch ? ' selected' : '') +
                  '>' +
                  escapeHtml(b.names[this.locale]) +
                  ' (' +
                  b.steps.map((s) => s.names[this.locale]).join(' → ') +
                  ')</option>',
              )
              .join('') +
            '</select></label><div class="hub-actions"><button type="submit" class="g-btn is-gold primary">' +
            t('Lưu hồ sơ', 'Save profile') +
            '</button>' +
            gameButton('open:rank', t('Mở Cây 42 Nghề & Hạng F–SSS', 'Open 42-Job Tree & Ranks'), 'jade') +
            '</div></form>',
          close,
        )
      }
      case 'duel-result': {
        const d = this.duelResult
        if (!d) return ''
        const iWon = d.winnerAccountId === this.onlineProfile?.accountId
        return dialog(
          iWon
            ? t('Chiến thắng Đấu Trường!', 'Arena Victory!')
            : t('Kết quả Đấu Trường', 'Arena Match Result'),
          '<div class="duel-result-box"><p><strong>' +
            escapeHtml(d.winnerName) +
            '</strong> ' +
            t('đã đánh bại', 'defeated') +
            ' <strong>' +
            escapeHtml(d.loserName) +
            '</strong></p><p>' +
            escapeHtml(d.summary) +
            '</p><p>' +
            t(
              `Điểm Đấu Trường: ${iWon ? '+' : '-'}${d.ratingDelta}`,
              `Arena Rating: ${iWon ? '+' : '-'}${d.ratingDelta}`,
            ) +
            '</p></div>',
          close,
        )
      }
      case 'evolution': {
        const list = document.createElement('ol')
        for (const grade of this.grades) {
          const item = document.createElement('li')
          item.value = grade.order
          item.textContent = grade.name[this.locale]
          list.append(item)
        }
        const content = this.grades.length
          ? list.outerHTML
          : this.gradeState === 'error'
            ? button('retry-grades', t('Tải lại danh sách', 'Reload grades'))
            : t('Đang tải danh sách…', 'Loading grades…')
        return dialog(t('Bậc tiến hóa', 'Evolution grades'), content, close)
      }
      case 'rank':
        return dialog(
          t('Cây Nghề Job 1–4 & Thang Hạng F–SSS', 'Job 1–4 Tree & F–SSS Ranks'),
          this.rankDetails(),
          close,
          'is-wide',
        )
      case 'afk':
        return dialog(
          t('Rương AFK', 'AFK chest'),
          '<div data-afk>' + this.chestContent() + '</div>',
          close,
        )
      case 'event':
        return dialog(
          t('Lễ Hội Thủy Triều', 'Tide Festival'),
          '<p>' +
            t(
              'Banner sự kiện giới hạn đang mở chiêu mộ trực tiếp bằng Lệnh hoặc Kim cương.',
              'The limited event banner is open for live recruitment.',
            ) +
            '</p>' +
            button(
              'guild-event',
              t('Đến Thương Hội', 'Open Merchant Guild'),
              'primary',
            ),
          close,
        )
      case 'history': {
        const records = this.onlineProfile?.rollHistory ?? []
        const bodyHtml = records.length
          ? '<ul class="history-list">' +
            records
              .map((entry) => {
                const top = [...entry.heroes].sort(
                  (a, b) => rankWeight(b.rank) - rankWeight(a.rank),
                )[0]
                const topHero = top ? guildHero(top.id) : undefined
                const timeText = new Date(entry.createdAt).toLocaleTimeString(
                  this.locale,
                  { hour: '2-digit', minute: '2-digit', second: '2-digit' },
                )
                return (
                  '<li>' +
                  (top ? rankTag(top.rank) : '') +
                  '<strong>' +
                  (topHero ? topHero.name : '—') +
                  (entry.heroes.length > 1
                    ? ' (+' + (entry.heroes.length - 1) + ')'
                    : '') +
                  '</strong><small>' +
                  (entry.banner === 'event'
                    ? t('Sự kiện', 'Event')
                    : t('Thường', 'Standard')) +
                  ' · Job ' +
                  entry.jobTier +
                  ' · ' +
                  timeText +
                  '</small>' +
                  button(
                    'review-history:' + entry.id,
                    t('Xem lại', 'Review'),
                    'outline',
                  ) +
                  '</li>'
                )
              })
              .join('') +
            '</ul>'
          : '<p>' +
            t(
              'Chưa có lượt chiêu mộ nào. Hãy thử Chiêu mộ ×1 hoặc ×10 tại Thương Hội!',
              'No recruitment pulls yet. Try Recruit ×1 or ×10 in the Merchant Guild!',
            ) +
            '</p>'
        return dialog(t('Lịch sử chiêu mộ', 'Recruitment history'), bodyHtml, close)
      }
      case 'challenge-stage': {
        const stage = regions[this.regionIndex].stages[this.stageIndex]
        const locked =
          regions[this.regionIndex].unlock + this.stageIndex + 1 >
          this.save.clears + 1
        return dialog(
          local(stage.name, this.locale),
          '<p>' +
            (locked
              ? t(
                  'Mở khóa bằng cách hoàn thành thử thách trước.',
                  'Complete the previous challenge to unlock.',
                )
              : t(
                  'Hoàn thành Vịnh Triều Đen (15 ải) để mở khóa vùng mới.',
                  'Complete Blackwater Bay (15 stages) to unlock new regions.',
                )) +
            '</p>' +
            teamStrip(this.locale),
          close,
        )
      }
      case 'recruit':
      case 'animation':
        return this.summonModal(this.overlay === 'animation')
      default:
        return ''
    }
  }

  private summonCardHtml(item: OnlineRollItem, index: number, single: boolean) {
    const t = this.text.bind(this)
    const def = guildHero(item.id)
    if (!def) return ''
    const tierCls = rankTierClass(item.rank)
    const highRank = rankWeight(item.rank) >= rankWeight('A')
    const statusBadge = item.isNew
      ? '<span class="summon-badge is-new">' + t('MỚI!', 'NEW!') + '</span>'
      : '<span class="summon-badge is-shard">+' +
        item.fragments +
        ' ' +
        t('Mảnh', 'Shards') +
        '</span>'
    return (
      '<article class="summon-card ' +
      tierCls +
      (highRank ? ' is-high' : '') +
      (single ? ' is-single' : '') +
      '" style="--i:' +
      index +
      '"><div class="summon-card-inner"><div class="summon-card-glow"></div><div class="summon-card-top">' +
      rankTag(item.rank) +
      statusBadge +
      '</div><div class="summon-card-art">' +
      this.portraitHtml(def) +
      '</div><div class="summon-card-meta"><strong>' +
      def.name +
      '</strong><small>' +
      (this.locale === 'vi' ? def.jobVi : def.job) +
      '</small>' +
      celestialEmblems(item.level) +
      '</div></div></article>'
    )
  }

  private summonModal(isPreview: boolean) {
    const t = this.text.bind(this),
      close = t('Đóng', 'Close')
    const entry = this.summonEntry
    const count = entry?.heroes.length ?? this.drawCount
    const title = isPreview
      ? t('Hiệu ứng chiêu mộ', 'Recruitment animation')
      : t('Chiêu mộ', 'Recruitment') + ' ×' + count

    if (this.summonError) {
      return dialog(
        title,
        '<div class="summon-error"><p role="status">' +
          this.summonError +
          '</p></div>',
        close,
        'summon-dialog',
        button(
          'exchange-ticket:gold-1',
          t('Đổi 1 Lệnh (90 Vàng)', 'Buy 1 Order (90 Gold)'),
          'primary',
        ),
      )
    }

    const topRank = entry?.heroes.length
      ? [...entry.heroes].sort(
          (a, b) => rankWeight(b.rank) - rankWeight(a.rank),
        )[0].rank
      : 'A'
    const tierCls = rankTierClass(topRank)

    if (this.summonPhase === 'charging' || !entry) {
      const stageHtml =
        '<div class="summon-stage is-charging ' +
        tierCls +
        '"><div class="summon-portal" aria-hidden="true">' +
        '<img class="summon-portal-img" src="' +
        ItemIcons.portalUrl() +
        '" alt="" />' +
        '<span class="portal-ring outer"></span><span class="portal-ring inner"></span><span class="portal-core"></span>' +
        '<span class="summon-spark s1"></span><span class="summon-spark s2"></span><span class="summon-spark s3"></span><span class="summon-spark s4"></span><span class="summon-spark s5"></span><span class="summon-spark s6"></span>' +
        '</div><p class="summon-status" role="status">' +
        (entry
          ? t(
              'Tinh Trận đã mở — đang triệu hồi đồng đội…',
              'Star Portal open — summoning companions…',
            )
          : t(
              'Đang kết nối Tinh Trận Công Hội…',
              'Connecting to the Guild Star Portal…',
            )) +
        '</p></div>'
      return dialog(
        title,
        stageHtml,
        close,
        'summon-dialog is-wide',
        entry ? button('skip-summon', t('Bỏ qua', 'Skip'), 'outline') : '',
      )
    }

    const single = entry.heroes.length === 1
    const newCount = entry.heroes.filter((r) => r.isNew).length
    const shardSum = entry.heroes.reduce((sum, r) => sum + r.fragments, 0)
    const guarantee =
      this.rules?.banners.find((b) => b.id === this.banner)?.guarantee ??
      DEFAULT_GUARANTEE
    const ticketsLeft = this.onlineProfile?.tickets ?? 0
    const revealClass =
      this.summonPhase === 'revealing' ? 'is-revealing' : 'is-done'

    const bodyHtml =
      '<div class="summon-stage ' +
      revealClass +
      ' ' +
      tierCls +
      '"><div class="summon-burst ' +
      tierCls +
      '" aria-hidden="true"></div><div class="summon-cards ' +
      (single ? 'is-single' : 'is-ten') +
      '">' +
      entry.heroes
        .map((item, idx) => this.summonCardHtml(item, idx, single))
        .join('') +
      '</div><div class="summon-summary">' +
      (isPreview
        ? '<span>' +
          t(
            'Hiệu ứng minh họa nghi thức Tinh Trận & lật thẻ.',
            'Sample showcase of the Star Portal & card-flip reveal.',
          ) +
          '</span>'
        : '<span>' +
          t(
            `Mới: ${newCount} · Mảnh sao: +${shardSum} · Bảo đảm: ${entry.pityAfter}/${guarantee} · Lệnh còn: ${ticketsLeft}`,
            `New: ${newCount} · Shards: +${shardSum} · Guarantee: ${entry.pityAfter}/${guarantee} · Orders left: ${ticketsLeft}`,
          ) +
          '</span>') +
      '</div></div>'

    let footerBtns = ''
    if (this.summonPhase === 'revealing') {
      footerBtns = button('skip-summon', t('Bỏ qua', 'Skip'), 'outline')
    } else if (!isPreview) {
      const nextCount = single ? 1 : 10
      footerBtns =
        button(
          'recruit:' + nextCount,
          t(`Chiêu mộ tiếp ×${nextCount}`, `Recruit ×${nextCount} again`),
          'primary',
        ) +
        button('goto-heroes', t('Xem sổ tướng', 'View heroes'), 'outline')
    } else {
      footerBtns = button(
        'open:animation',
        t('Phát lại hiệu ứng', 'Replay animation'),
        'primary',
      )
    }

    return dialog(
      title,
      bodyHtml,
      close,
      'summon-dialog' + (single ? '' : ' is-wide'),
      footerBtns,
    )
  }

  private rankDetails() {
    const t = this.text.bind(this)
    if (!this.rules) return this.rulesState()
    const p = this.onlineProfile
    const currentRank = p?.heroRank ?? 'F'
    const currentTier = p?.jobTier ?? 1
    const currentBranch: JobBranch = p?.jobBranch ?? 0
    const baseTree = getBaseJobTree(p?.jobId ?? 'swordsman')
    const activeNode = resolveJobNode(
      baseTree.id,
      currentTier,
      currentBranch,
      this.locale,
    )
    const rankIdx = this.rules.ranks.indexOf(currentRank)
    const nextRank =
      rankIdx < this.rules.ranks.length - 1
        ? this.rules.ranks[rankIdx + 1]
        : null
    const nextRankReqTier = nextRank ? rankRequiredJobTier(nextRank) : 4
    const nextJobCost = currentTier * 1500
    const nextRankCost = (rankIdx + 1) * 1200

    return (
      '<div class="job-tree-summary">' +
      '<div><small>' +
      t('Nghề hiện tại', 'Current Class') +
      '</small><strong>' +
      escapeHtml(activeNode.title) +
      ' · Job ' +
      currentTier +
      '/4</strong><small>' +
      t('Kỹ năng', 'Technique') +
      ': ' +
      escapeHtml(activeNode.technique) +
      ' · ' +
      t('Hạng mở khóa', 'Rank Band') +
      ': ' +
      JOB_TIER_BANDS[currentTier].bandLabel +
      '</small></div>' +
      '<div class="job-summary-right">' +
      rankTag(currentRank) +
      ' <span>Lv.' +
      (p?.level ?? 1) +
      '</span></div></div>' +
      '<div class="hub-actions">' +
      (currentTier < 4
        ? gameButton(
            'promote-job',
            t(
              `Thăng Job ${currentTier + 1} (${this.n(nextJobCost)} Vàng)`,
              `Promote Job ${currentTier + 1} (${this.n(nextJobCost)} Gold)`,
            ),
            'gold',
          )
        : '') +
      (nextRank
        ? gameButton(
            'promote-rank',
            t(
              `Thăng hạng ${nextRank} (${this.n(nextRankCost)} Vàng · Cần Job ${nextRankReqTier})`,
              `Promote Rank ${nextRank} (${this.n(nextRankCost)} Gold · Job ${nextRankReqTier})`,
            ),
            currentTier >= nextRankReqTier ? 'jade' : 'default',
            currentTier < nextRankReqTier ? 'disabled' : '',
          )
        : '') +
      '</div><h3 class="tree-subhead">' +
      t(
        `Cây Chuyển Chức · ${baseTree.names.vi} (${baseTree.role.vi})`,
        `Job Tree · ${baseTree.names.en} (${baseTree.role.en})`,
      ) +
      '</h3><div class="job-tree-grid">' +
      '<div class="job-node-card is-root' +
      (currentTier === 1 ? ' is-current' : ' is-done') +
      '"><header><span>Job 1</span>' +
      rankTag('F') +
      '–' +
      rankTag('D') +
      '</header><strong>' +
      escapeHtml(baseTree.names[this.locale]) +
      '</strong><small>' +
      escapeHtml(baseTree.technique[this.locale]) +
      '</small></div>' +
      '<div class="job-branch-cols">' +
      baseTree.branches
        .map((br) => {
          const isChosen = br.branch === currentBranch
          return (
            '<div class="job-branch-col' +
            (isChosen ? ' is-selected-branch' : '') +
            '"><div class="branch-head"><strong>' +
            escapeHtml(br.names[this.locale]) +
            '</strong>' +
            (isChosen
              ? '<span class="chip">' + t('Nhánh đang chọn', 'Active') + '</span>'
              : gameButton(
                  'select-branch:' + br.branch,
                  t('Chọn nhánh', 'Select'),
                  'mini',
                )) +
            '</div>' +
            br.steps
              .map((step) => {
                const band = JOB_TIER_BANDS[step.tier]
                const done = isChosen && currentTier >= step.tier
                const current = isChosen && currentTier === step.tier
                const nextHere = currentTier + 1 === step.tier
                return (
                  '<div class="job-node-card' +
                  (current ? ' is-current' : done ? ' is-done' : '') +
                  '"><header><span>Job ' +
                  step.tier +
                  '</span><span class="band-ranks">' +
                  step.rankBand.map((r) => rankTag(r)).join('') +
                  '</span></header><strong>' +
                  escapeHtml(step.names[this.locale]) +
                  '</strong><small>' +
                  escapeHtml(step.technique[this.locale]) +
                  ' · ' +
                  this.n(band.promoteGoldCost) +
                  ' ' +
                  t('Vàng', 'Gold') +
                  '</small>' +
                  (nextHere
                    ? gameButton(
                        'promote-job:' + br.branch,
                        t(
                          `Chuyển Job ${step.tier}`,
                          `Advance Job ${step.tier}`,
                        ),
                        'gold',
                        'is-mini',
                      )
                    : '') +
                  '</div>'
                )
              })
              .join('') +
            '</div>'
          )
        })
        .join('') +
      '</div></div><h3 class="tree-subhead">' +
      t('Thang 9 Hạng Phiêu Lưu (F → SSS)', '9-Rank Progression Ladder (F → SSS)') +
      '</h3><ol class="rank-list">' +
      this.rules.promotion
        .map((rule, idx) => {
          const reqTier = rankRequiredJobTier(rule.rank)
          const reached = rankIdx >= idx
          return (
            '<li class="' +
            (reached ? 'is-reached' : '') +
            '">' +
            rankTag(rule.rank) +
            '<strong>' +
            (rule.job4Challenge
              ? t('Thử thách đặc biệt Job 4', 'Special Job 4 challenge')
              : 'Lv. ' + rule.level) +
            ' · Job ' +
            reqTier +
            '</strong><small>' +
            (rule.quest
              ? t(`Mở ở Job ${reqTier}`, `Unlocked at Job ${reqTier}`)
              : t('Hạng khởi đầu', 'Starting rank')) +
            '</small></li>'
          )
        })
        .join('') +
      '</ol>'
    )
  }
}

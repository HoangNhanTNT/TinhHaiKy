import Phaser from 'phaser'
import '@fontsource/be-vietnam-pro/400.css'
import '@fontsource/be-vietnam-pro/500.css'
import '@fontsource/be-vietnam-pro/600.css'
import '@fontsource/be-vietnam-pro/700.css'
import '@fontsource/be-vietnam-pro/800.css'
import '@fontsource-variable/lora'
import '@fontsource-variable/lora/wght-italic.css'
import { apiUrl, toIsometric } from '@afk/shared-utils'
import type { ApiResponse, AuthResult, Locale } from '@afk/shared-types'
import { SCENES, canNavigate, type SceneName } from './navigation'
import { strings } from './strings'
import { HubUI, type HubPage } from './hub'
import { BayScene } from './bay-scene'
import { ActivityScene } from './activity-scene'
import { ActivityStore } from './activity-store'
import type { ActivityKind, ActivityProgress } from '@afk/shared-utils'
import { BayHttpError, BaySave, type BayApi } from './bay-data'
import { OnlineRealtimeClient } from './online-client'
import './design-tokens.css'
import './style.css'

const root = document.querySelector<HTMLDivElement>('#game-root')
if (!root) throw new Error('Game root element is required')
root.innerHTML =
  '<header class="site-bar"><strong>Tinh Hải Ký</strong><button id="locale" type="button"></button></header><main><div id="game-canvas" aria-hidden="true"></div><div id="view"></div></main>'
const view = root.querySelector<HTMLDivElement>('#view')!
const languageButton = root.querySelector<HTMLButtonElement>('#locale')!
let locale: Locale = localStorage.getItem('thk.locale') === 'en' ? 'en' : 'vi'
let redraw = () => {}
let user: AuthResult['user'] | null = null
let accessToken = ''
const realtime = new OnlineRealtimeClient()
const t = () => strings[locale]
function updateLanguage() {
  document.documentElement.lang = locale
  languageButton.textContent = t().language
}
updateLanguage()
languageButton.onclick = () => {
  locale = locale === 'vi' ? 'en' : 'vi'
  localStorage.setItem('thk.locale', locale)
  updateLanguage()
  redraw()
}

async function auth(path: string, body?: FormData) {
  const sent = body && Object.fromEntries(body)
  const response = await fetch(
    apiUrl(import.meta.env.VITE_API_ORIGIN ?? '', 'auth/' + path),
    {
      method: 'POST',
      credentials: 'include',
      headers: {
        ...(sent ? { 'Content-Type': 'application/json' } : {}),
        ...(accessToken ? { Authorization: 'Bearer ' + accessToken } : {}),
      },
      body: sent ? JSON.stringify(sent) : undefined,
    },
  )
  const result: ApiResponse<AuthResult> = await response.json()
  if (!response.ok || !('data' in result)) throw new Error(t().stale)
  if (path === 'logout') {
    user = null
    accessToken = ''
    realtime.disconnect()
  } else {
    user = result.data.user
    accessToken = result.data.accessToken
    realtime.connect(accessToken)
  }
}
function element<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  text: string,
  parent: HTMLElement,
) {
  const node = document.createElement(tag)
  node.textContent = text
  parent.append(node)
  return node
}
function button(
  parent: HTMLElement,
  text: string,
  action: () => void,
  secondary = false,
) {
  const node = element('button', text, parent)
  node.type = 'button'
  if (secondary) node.className = 'secondary'
  node.onclick = action
  return node
}
function card(title: string, description: string) {
  view.classList.remove('hub-view')
  view.onclick = null
  const panel = document.createElement('section')
  panel.className = 'panel'
  view.replaceChildren(panel)
  element('h1', title, panel)
  element('p', description, panel)
  return panel
}
function status(parent: HTMLElement, message: string) {
  const node = element('p', message, parent)
  node.className = 'status'
  node.setAttribute('role', 'status')
  return node
}
function go(scene: Phaser.Scene, sceneName: SceneName) {
  if (!canNavigate(scene.scene.key as SceneName, sceneName))
    throw new Error('Invalid scene transition')
  scene.scene.start(sceneName)
}
let refresh: Promise<void> | undefined
const accountApi: BayApi = async <T>(path: string, body?: unknown) => {
  const send = () =>
    fetch(apiUrl(import.meta.env.VITE_API_ORIGIN ?? '', path), {
      method: body ? 'POST' : 'GET',
      headers: {
        Authorization: 'Bearer ' + accessToken,
        ...(body ? { 'Content-Type': 'application/json' } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
      cache: 'no-store',
    })
  let response = await send()
  if (response.status === 401) {
    refresh ??= auth('refresh').finally(() => {
      refresh = undefined
    })
    await refresh
    response = await send()
  }
  if (!response.ok) throw new BayHttpError(response.status)
  return (await response.json()).data as T
}
async function loadCampaign(
  scene: Phaser.Scene,
  ready: (save: BaySave) => void,
) {
  const save = new BaySave(user?.id ?? 'guest', user ? accountApi : undefined)
  try {
    await save.load()
    if (scene.scene.isActive()) ready(save)
  } catch {
    if (!scene.scene.isActive()) return
    const show = () =>
      button(
        card(
          locale === 'vi' ? 'Chưa tải được tiến độ' : 'Progress unavailable',
          locale === 'vi'
            ? 'Kiểm tra kết nối rồi thử lại.'
            : 'Check your connection and retry.',
        ),
        t().retry,
        () => void loadCampaign(scene, ready),
      )
    redraw = show
    show()
  }
}
function launchBay(scene: Phaser.Scene, stage?: number, loaded?: BaySave) {
  if (!loaded) {
    void loadCampaign(scene, (save) => launchBay(scene, stage, save))
    return
  }
  const save = loaded
  if (user) realtime.setLocation('Vịnh Triều Đen')
  scene.scene.start(SCENES.bay, {
    stage: stage ?? Math.min(save.limit, save.clears + 1),
    save,
    exit: () =>
      go(
        scene.scene.manager.getScene(SCENES.bay),
        user ? SCENES.menu : SCENES.login,
      ),
  })
}
function launchActivity(scene: Phaser.Scene, kind: ActivityKind) {
  const account = user?.id ?? 'guest'
  const formation = new BaySave(account).formation
  if (user) {
    realtime.setLocation(kind === 'tower' ? 'Tháp Bóng Tối' : 'Phó Bản Nguyên Liệu')
  }
  scene.scene.start(SCENES.activities, {
    kind, formation, store: new ActivityStore(account, user ? accountApi : undefined),
    exit: () => go(scene.scene.manager.getScene(SCENES.activities), user ? SCENES.menu : SCENES.login),
  })
}
function credentials(
  form: HTMLFormElement,
  name: 'email' | 'password',
  text: string,
  register: boolean,
) {
  const label = element('label', text, form)
  const input = element('input', '', label)
  input.name = name
  input.type = name
  input.required = true
  input.maxLength = name === 'email' ? 254 : 128
  input.autocomplete =
    name === 'email' ? 'email' : register ? 'new-password' : 'current-password'
  if (name === 'password' && register) input.minLength = 12
}
const artwork = {
  male: 'assets/characters/swordsman-male.png',
  female: 'assets/characters/swordsman-female.png',
}

class BootScene extends Phaser.Scene {
  constructor() {
    super(SCENES.boot)
  }
  create() {
    go(this, SCENES.preload)
  }
}
class PreloadScene extends Phaser.Scene {
  private failed = false
  constructor() {
    super(SCENES.preload)
  }
  preload() {
    const panel = card(t().loading, '')
    panel.classList.add('voyage-loading')
    const progress = element('progress', '', panel)
    progress.max = 1
    progress.value = 0
    this.load.on(Phaser.Loader.Events.PROGRESS, (value: number) => {
      progress.value = value
    })
    this.load.once(Phaser.Loader.Events.FILE_LOAD_ERROR, () => {
      this.failed = true
    })
    this.load.setBaseURL(import.meta.env.BASE_URL)
    for (const [key, path] of Object.entries(artwork))
      this.load.image(key, path)
  }
  create() {
    if (this.failed) {
      const show = () =>
        button(card(t().artFailed, ''), t().retry, () => location.reload())
      redraw = show
      show()
      return
    }
    const show = () => card(t().loaded, '')
    redraw = show
    show()
    void auth('refresh')
      .catch(() => undefined)
      .finally(() => go(this, SCENES.login))
  }
}
class LoginScene extends Phaser.Scene {
  private register = false
  constructor() {
    super(SCENES.login)
  }
  create() {
    if (new URLSearchParams(location.search).get('play') === 'bay') {
      const url = new URL(location.href)
      url.searchParams.delete('play')
      history.replaceState(null, '', url)
      launchBay(this)
      return
    }
    const destination = new URL(location.href)
    const play = destination.searchParams.get('play')
    if (play === 'tower' || play === 'dungeons') {
      destination.searchParams.delete('play')
      history.replaceState(null,'',destination)
      launchActivity(this, play === 'tower' ? 'tower' : 'archive')
      return
    }
    if (user) {
      go(this, SCENES.menu)
      return
    }
    const show = () => {
      const panel = card(t().welcome, t().intro)
      button(
        panel,
        locale === 'vi' ? 'Chơi thử Vịnh Triều Đen' : 'Play Blackwater Bay',
        () => launchBay(this),
      )
      button(panel, locale === 'vi' ? 'Tháp Bóng Tối · 500 tầng' : 'Darkness Tower · 500 floors', () => launchActivity(this,'tower'), true)
      button(panel, locale === 'vi' ? 'Phó bản nguyên liệu' : 'Material dungeons', () => launchActivity(this,'archive'), true)
      const form = element('form', '', panel)
      credentials(form, 'email', t().email, this.register)
      credentials(form, 'password', t().password, this.register)
      const submit = element(
        'button',
        this.register ? t().register : t().login,
        form,
      )
      const feedback = status(panel, '')
      button(
        panel,
        this.register ? t().login : t().register,
        () => {
          this.register = !this.register
          show()
        },
        true,
      )
      form.onsubmit = async (event) => {
        event.preventDefault()
        const inputs = new FormData(form)
        submit.disabled = true
        try {
          await auth(this.register ? 'register' : 'login', inputs)
          go(this, SCENES.menu)
        } catch {
          feedback.textContent = t().stale
          submit.disabled = false
        }
      }
    }
    redraw = show
    show()
  }
}
class MainMenuScene extends Phaser.Scene {
  private readonly hub = new HubUI()
  private page: HubPage = 'hub'
  constructor() {
    super(SCENES.menu)
  }
  create() {
    if (!user) {
      go(this, SCENES.login)
      return
    }
    void loadCampaign(this, (save) => this.showHub(save))
  }
  private showHub(save: BaySave) {
    this.hub.campaign(save, (stage) => {
      this.page = 'adventure'
      launchBay(this, stage, save)
    })
    this.hub.connectOnline(accountApi, realtime)
    void accountApi<ActivityProgress>('activities').then(state => {
      if(this.scene.isActive()) this.hub.setMaterials(state)
    }).catch(() => {})
    const show = () =>
      this.hub.mount(view, this.page, locale, (page) => {
        if (page === 'tower' || page === 'materials') {
          launchActivity(this,page === 'tower' ? 'tower' : 'archive')
          return
        }
        if (page === 'yard') {
          go(this, SCENES.world)
          return
        }
        if (page === 'signout') {
          void auth('logout')
            .then(() => {
              this.page = 'hub'
              go(this, SCENES.login)
            })
            .catch(() => {
              const feedback = view.querySelector('[data-hub-status]')
              if (feedback) feedback.textContent = t().stale
            })
          return
        }
        const changed = this.page !== page
        this.page = page
        show()
        if (changed) window.scrollTo(0, 0)
      })
    view.classList.add('hub-view')
    redraw = show
    show()
  }
}
class GameWorldScene extends Phaser.Scene {
  constructor() {
    super(SCENES.world)
  }
  create() {
    if (!user) {
      go(this, SCENES.login)
      return
    }
    const tiles = this.add.graphics()
    const guards = [
      this.add.image(0, 0, 'male'),
      this.add.image(0, 0, 'female'),
    ]
    const draw = () => {
      const { width, height } = this.scale.gameSize
      const centerX = width < 720 ? width / 2 : width * 0.71
      const centerY = width < 720 ? height * 0.72 : height * 0.52
      const tileW = Math.max(24, Math.min(74, width / 12))
      const tileH = tileW / 2
      tiles.clear()
      for (let row = 0; row < 6; row++)
        for (let col = 0; col < 6; col++) {
          const { x, y } = toIsometric(col - 2.5, row - 2.5, tileW, tileH)
          const dx = x + centerX,
            dy = y + centerY
          tiles
            .fillStyle((row + col) % 2 === 0 ? 0x294b55 : 0x213c49)
            .lineStyle(1, 0x60958e, 0.45)
          const corners = [
            new Phaser.Geom.Point(dx, dy - tileH / 2),
            new Phaser.Geom.Point(dx + tileW / 2, dy),
            new Phaser.Geom.Point(dx, dy + tileH / 2),
            new Phaser.Geom.Point(dx - tileW / 2, dy),
          ]
          tiles.fillPoints(corners, true).strokePoints(corners, true)
        }
      guards.forEach((art, index) => {
        const targetHeight = tileW * 1.65
        art
          .setOrigin(0.5, 1)
          .setPosition(
            centerX + (index - 0.5) * tileW * 1.2,
            centerY + 5 + index * 12,
          )
        art.setScale(targetHeight / art.height)
      })
    }
    this.cameras.main.setRoundPixels(true)
    draw()
    this.scale.on(Phaser.Scale.Events.RESIZE, draw)
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () =>
      this.scale.off(Phaser.Scale.Events.RESIZE, draw),
    )
    const show = () =>
      button(card(t().worldName, t().worldNote), t().back, () =>
        go(this, SCENES.menu),
      )
    redraw = show
    show()
  }
}
try {
  const game = new Phaser.Game({
    parent: 'game-canvas',
    type: Phaser.AUTO,
    transparent: true,
    scale: { mode: Phaser.Scale.RESIZE, width: '100%', height: '100%' },
    scene: [
      BootScene,
      PreloadScene,
      LoginScene,
      MainMenuScene,
      GameWorldScene,
      new ActivityScene(() => locale, fn => { redraw = fn }),
      new BayScene(
        () => locale,
        (fn) => {
          redraw = fn
        },
      ),
    ],
  })
  window.addEventListener(
    'pagehide',
    (event) => {
      if (!event.persisted) {
        realtime.disconnect()
        game.destroy(true)
      }
    },
    { once: true },
  )
} catch {
  button(card(t().artFailed, ''), t().retry, () => location.reload())
}

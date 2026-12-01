import Phaser from 'phaser'
import type { Locale } from '@afk/shared-types'
import type { BayCombat, Fighter, Strike, StrikeKind } from './bay-combat'
import { crew, enemies, heroes } from './bay-data'
import { local } from './hub-components'

const CANVAS_FONT = '"Be Vietnam Pro", "Segoe UI", system-ui, sans-serif'

const HERO_SHEETS = [
  'female-sheet',
  'kael-sheet',
  'sable-sheet',
  'orin-sheet',
  'nera-sheet',
  'lyra-sheet',
]
const HERO_FALLBACKS = ['female', 'kael', 'sable', 'orin', 'nera', 'lyra']
// Tile order in the original six-signature plate, indexed by the campaign hero.
const SIGNATURE_FRAME = [0, 1, 5, 2, 4, 3] as const
const ENEMY_SHEETS: Record<string, string> = {
  raider: 'raider-sheet',
  gunner: 'gunner-sheet',
  diver: 'diver-sheet',
  warden: 'warden-sheet',
}

interface Piece {
  sprite: Phaser.GameObjects.Sprite | Phaser.GameObjects.Image
  name: Phaser.GameObjects.Text
  brokenIcon: Phaser.GameObjects.Image | null
  sheet: boolean
}

interface UnitAnim {
  pose: number
  poseUntil: number
  lungeX: number
  flashUntil: number
  prevX: number
  movingUntil: number
}

interface VfxInst {
  sprite: Phaser.GameObjects.Sprite
  signature?: number
  age: number
  life: number
  fromX: number
  fromY: number
  toX: number
  toY: number
  travel: boolean
  dropY: number
  scale: number
}

interface PopupInst {
  text: Phaser.GameObjects.Text
  age: number
  life: number
  vy: number
}

interface GhostInst {
  sprite: Phaser.GameObjects.Sprite
  age: number
  life: number
}

export class BayField {
  private pieces = new Map<number, Piece>()
  private anims = new Map<number, UnitAnim>()
  private screenX = new Map<number, number>()
  private graphics: Phaser.GameObjects.Graphics
  private effects: Array<{ hit: Strike; age: number }> = []
  private vfx: VfxInst[] = []
  private popups: PopupInst[] = []
  private ghosts: GhostInst[] = []
  private lastUltStamp = ''
  private lastSweepTick = -1
  onUltimate?: (heroId: number) => void
  reduceFx = false

  constructor(
    private scene: Phaser.Scene,
    private battle: BayCombat,
    private locale: () => Locale,
  ) {
    this.graphics = scene.add.graphics().setDepth(1)
    battle.onStrike = (hit) => this.handleStrike(hit)
    battle.onInterrupt = (boss) => this.handleInterrupt(boss)
    void document.fonts?.ready.then(() => {
      for (const piece of this.pieces.values()) {
        if (piece.name.scene) piece.name.updateText()
      }
    })
  }

  private anim(id: number, x: number): UnitAnim {
    let state = this.anims.get(id)
    if (!state) {
      state = {
        pose: 0,
        poseUntil: 0,
        lungeX: 0,
        flashUntil: 0,
        prevX: x,
        movingUntil: 0,
      }
      this.anims.set(id, state)
    }
    return state
  }

  private vfxKeyFor(hit: Strike, kind: StrikeKind): string {
    if (kind === 'sweep') return 'vfx-anchor-sweep'
    if (kind === 'heal' || hit.amount < 0) return 'vfx-heal-aqua'
    if (hit.from.kind === 'hero') {
      return [
        'vfx-slash-teal',
        'vfx-impact-gold',
        'vfx-shadow-cross',
        'vfx-starfall',
        'vfx-arrow-gale',
        'vfx-heal-aqua',
      ][hit.from.id]
    }
    if (hit.from.kind === 'gunner') return 'vfx-arrow-gale'
    if (hit.from.kind === 'diver') return 'vfx-shadow-cross'
    return 'vfx-cutlass-red'
  }

  private handleStrike(hit: Strike) {
    this.effects.push({ hit, age: 0 })
    const model = this.battle
    const kind: StrikeKind =
      hit.kind ??
      (hit.ultimate ? 'ultimate' : hit.amount < 0 ? 'heal' : 'attack')
    const now = model.elapsed

    // Trigger attacker animation pose + forward lunge
    const fromAnim = this.anim(hit.from.id, hit.from.x)
    const isStrong = kind === 'ultimate' || kind === 'sweep'
    fromAnim.pose =
      isStrong ? 4 : kind === 'skill' ? 3 : kind === 'heal' ? 2 : 2
    fromAnim.poseUntil = now + (isStrong ? 0.56 : kind === 'skill' ? 0.44 : 0.32)
    fromAnim.lungeX =
      (hit.from.kind === 'hero' ? 1 : -1) *
      (isStrong ? 20 : kind === 'skill' ? 13 : 8)

    if (kind === 'ultimate' && hit.from.kind === 'hero') {
      const stamp = `${model.tick}:${hit.from.id}`
      if (this.lastUltStamp !== stamp) {
        this.lastUltStamp = stamp
        this.onUltimate?.(hit.from.id)
      }
    }

    // Trigger victim hit pose + recoil + popup
    if (hit.amount > 0) {
      const toAnim = this.anim(hit.to.id, hit.to.x)
      if (now >= toAnim.poseUntil || toAnim.pose === 0 || toAnim.pose === 1) {
        toAnim.pose = 5
        toAnim.poseUntil = now + 0.28
      }
      toAnim.flashUntil = now + 0.07
      toAnim.lungeX = (hit.to.kind === 'hero' ? -1 : 1) * (isStrong ? 12 : 6)
    }

    const start = this.point(hit.from)
    const end = this.point(hit.to)

    // Sable shadow dash afterimage on skill/ultimate
    if (
      !this.reduceFx &&
      hit.from.kind === 'hero' &&
      hit.from.id === 2 &&
      (kind === 'skill' || kind === 'ultimate') &&
      this.scene.textures.exists('sable-sheet')
    ) {
      const ghost = this.scene.add
        .sprite(start.x, start.y, 'sable-sheet', 1)
        .setOrigin(0.5, 1)
        .setScale(this.spriteScale(false))
        .setTint(0xc66cff)
        .setAlpha(0.65)
        .setDepth(start.y - 1)
      this.ghosts.push({ sprite: ghost, age: 0, life: 0.26 })
    }

    // Spawn VFX sprite from packed spritesheets
    const vfxKey = this.vfxKeyFor(hit, kind)
    const signature = hit.from.kind === 'hero' && (hit.from.id !== 5 || hit.amount < 0)
      && this.scene.textures.exists('tidal-signatures') ? SIGNATURE_FRAME[hit.from.id] : undefined
    if (!this.reduceFx && this.vfx.length < (isStrong ? 28 : 19) && this.scene.textures.exists(vfxKey)) {
      const { width, height } = this.scene.scale.gameSize
      const unitScale = Math.min(width * 0.11, height * 0.3) / 210
      const mult =
        kind === 'sweep'
          ? 1.5
          : kind === 'ultimate'
            ? 1.25
            : kind === 'skill'
              ? 0.76
              : 0.40
      const effectScale = unitScale * mult * (signature !== undefined ? 0.67 : 1)
      const isTravel =
        vfxKey === 'vfx-arrow-gale' ||
        (hit.from.kind === 'hero' && hit.from.id === 3 && kind === 'attack')
      const isSkyDrop = vfxKey === 'vfx-starfall' && !isTravel
      const vfxSprite = this.scene.add
        .sprite(
          isTravel ? start.x : end.x,
          isTravel ? start.y - 24 : end.y - (isSkyDrop ? 58 : 24),
          signature !== undefined ? 'tidal-signatures' : vfxKey,
          signature ?? 0,
        )
        .setScale(effectScale)
        .setDepth(height + 5)
      if (hit.from.kind !== 'hero' && vfxKey === 'vfx-arrow-gale') {
        vfxSprite.setFlipX(true).setTint(0x88e6ff)
      } else if (hit.from.kind === 'diver') {
        vfxSprite.setTint(0xd77eff)
      }
      this.vfx.push({
        sprite: vfxSprite,
        signature,
        age: 0,
        life: isTravel ? 0.22 : isStrong ? 0.44 : 0.34,
        fromX: start.x,
        fromY: start.y - 24,
        toX: end.x,
        toY: end.y - 24,
        travel: isTravel,
        dropY: isSkyDrop ? 38 : 0,
        scale: effectScale,
      })
    }

    // Subtle camera shake on Anchor Sweep
    if (
      !this.reduceFx &&
      kind === 'sweep' &&
      this.lastSweepTick !== model.tick
    ) {
      this.lastSweepTick = model.tick
      this.scene.cameras.main.shake(180, 0.008)
    }

    // Floating combat number popup
    if (!this.reduceFx && hit.amount !== 0) {
      const label = hit.amount < 0 ? '+' + -hit.amount : '-' + hit.amount + (isStrong ? '!' : '')
      const color =
        hit.amount < 0
          ? '#7effcb'
          : isStrong
            ? '#ffe07d'
            : hit.from.kind === 'hero'
              ? '#b4f0ff'
              : '#ff968a'
      this.spawnPopup(
        end.x,
        end.y - 42,
        label,
        color,
        isStrong || hit.amount < 0 ? 15 : 12,
      )
    }
  }

  private handleInterrupt(boss: Fighter) {
    const bossAnim = this.anim(boss.id, boss.x)
    bossAnim.pose = 5
    bossAnim.poseUntil = this.battle.elapsed + 0.68
    bossAnim.flashUntil = this.battle.elapsed + 0.09
    bossAnim.lungeX = 16
    const p = this.point(boss)
    const msg =
      this.locale() === 'vi' ? 'NGẮT CHIÊU!' : 'INTERRUPTED!'
    this.spawnPopup(p.x, p.y - 72, msg, '#ffdf78', 14)
    if (!this.reduceFx) {
      this.scene.cameras.main.shake(140, 0.006)
    }
  }

  private spawnPopup(
    x: number,
    y: number,
    caption: string,
    color: string,
    fontSize: number,
  ) {
    const { width, height } = this.scene.scale.gameSize
    const safeX = Phaser.Math.Clamp(x, 44, Math.max(44, width - 54))
    const safeY = Phaser.Math.Clamp(y, 34, Math.max(34, height - 12))
    const text = this.scene.add
      .text(safeX, safeY, caption, {
        fontFamily: CANVAS_FONT,
        fontStyle: 'bold',
        fontSize: `${fontSize}px`,
        color,
        stroke: '#0b1620',
        strokeThickness: 4,
        padding: { top: 4, bottom: 2 },
      })
      .setOrigin(0.5, 1)
      .setDepth(height + 10)
    this.popups.push({ text, age: 0, life: 0.65, vy: -36 })
  }

  private spriteScale(boss: boolean) {
    const { width, height } = this.scene.scale.gameSize
    const size = Math.min(
      width * (boss ? 0.21 : 0.114),
      height * (boss ? 0.51 : 0.31),
    )
    return size / 212
  }

  private point(unit: Fighter) {
    const { width, height } = this.scene.scale.gameSize
    const spread = unit.kind === 'hero' ? ((unit.id % 3) - 1) * 1.1 : 0
    return {
      x:
        this.screenX.get(unit.id) ??
        width * (0.045 + (unit.x + spread) * 0.0091),
      y: height * (0.59 + unit.lane * 0.24 + ((unit.id % 3) - 1) * 0.037),
    }
  }

  render(delta: number) {
    const { width, height } = this.scene.scale.gameSize
    const model = this.battle
    const g = this.graphics.clear()

    // Animated Boss Anchor Sweep Danger Zone
    if (model.castLeft > 0) {
      const y = height * (0.59 + model.castLane * 0.24)
      const pulse = 0.22 + 0.14 * Math.abs(Math.sin(model.elapsed * 9))
      g.fillStyle(0xf14d4e, pulse).fillRect(
        0,
        y - height * 0.14,
        width,
        height * 0.2,
      )
      g.lineStyle(2.5, 0xffae82, 0.95).lineBetween(
        0,
        y + height * 0.06,
        width,
        y + height * 0.06,
      )
      g.lineStyle(1.5, 0xffd199, 0.75).lineBetween(
        0,
        y - height * 0.14,
        width,
        y - height * 0.14,
      )
      // Inward chevrons distinguish a sweep warning even without its red tint.
      for (let x = width * 0.08; x < width; x += width * 0.12) {
        const edge = y + height * 0.06
        g.lineStyle(2, 0xffdb99, 0.9)
          .lineBetween(x - 4, edge + 4, x, edge - 2)
          .lineBetween(x, edge - 2, x + 4, edge + 4)
      }
    }

    const fighters = [...model.allies, ...model.foes].filter(
      (unit) => unit.hp > 0,
    )
    this.screenX.clear()
    const gap = Math.min(width * 0.115, height * 0.28)
    for (const lane of [0, 1]) {
      const row = fighters
        .filter((unit) => unit.lane === lane)
        .sort((a, b) => a.x - b.x || a.id - b.id)
      const positions = row.map((unit) => this.point(unit).x)
      // Keep the units on either side of a melee clash legible on narrow screens.
      for (let i = 1; i < row.length; i++)
        positions[i] = Math.max(positions[i], positions[i - 1] + gap)
      const shift = Math.max(0, (positions.at(-1) ?? 0) - width + gap * 0.75)
      row.forEach((unit, i) => this.screenX.set(unit.id, positions[i] - shift))
    }

    const live = new Set(fighters.map((unit) => unit.id))
    for (const [id, piece] of this.pieces) {
      if (live.has(id)) continue
      piece.sprite.destroy()
      piece.name.destroy()
      piece.brokenIcon?.destroy()
      this.pieces.delete(id)
    }

    for (const unit of fighters) {
      const ally = unit.kind === 'hero'
      const boss = unit.kind === 'warden'
      const color = ally ? heroes[unit.id].color : 0xffaa8e
      const size = Math.min(
        width * (boss ? 0.2 : 0.109),
        height * (boss ? 0.49 : 0.3),
      )
      const { x, y } = this.point(unit)
      const st = this.anim(unit.id, unit.x)

      // Detect movement between render frames
      if (Math.abs(unit.x - st.prevX) > 0.02) {
        st.movingUntil = model.elapsed + 0.14
        st.prevX = unit.x
      }
      st.lungeX *= Math.pow(0.0015, delta)
      if (Math.abs(st.lungeX) < 0.2) st.lungeX = 0

      // Determine active animation frame (0..5)
      let frameIndex = 0
      if (boss && model.castLeft > 0) {
        frameIndex = 3 // Boss Anchor Sweep windup!
      } else if (model.elapsed < st.poseUntil) {
        frameIndex = st.pose
      } else if (model.elapsed < st.movingUntil) {
        frameIndex = 1 // Move/stride
      }

      let piece = this.pieces.get(unit.id)
      if (!piece) {
        const sheetKey = ally
          ? HERO_SHEETS[unit.id]
          : (ENEMY_SHEETS[unit.kind] ?? 'raider-sheet')
        const hasSheet = this.scene.textures.exists(sheetKey)
        const sprite = hasSheet
          ? this.scene.add
              .sprite(0, 0, sheetKey, 0)
              .setOrigin(0.5, 1)
          : this.scene.add
              .image(
                0,
                0,
                ally
                  ? HERO_FALLBACKS[unit.id]
                  : boss
                    ? 'warden'
                    : 'raider',
              )
              .setOrigin(0.5, 1)

        if (!ally)
          sprite
            .setInteractive({ useHandCursor: true })
            .on('pointerdown', () => {
              model.command('focus', unit.id)
            })

        const brokenIcon =
          !ally && this.scene.textures.exists('status-broken')
            ? this.scene.add
                .image(0, 0, 'status-broken')
                .setOrigin(0.5, 0.5)
                .setVisible(false)
            : null

        piece = {
          sprite,
          name: this.scene.add
            .text(0, 0, '', {
              fontFamily: CANVAS_FONT,
              fontStyle: 'bold',
              color: '#ffffff',
              stroke: '#10212d',
              strokeThickness: 3,
              padding: { top: 4, bottom: 2 },
            })
            .setOrigin(0.5, 0),
          brokenIcon,
          sheet: hasSheet,
        }
        this.pieces.set(unit.id, piece)
      }

      if (piece.sheet && piece.sprite instanceof Phaser.GameObjects.Sprite) {
        piece.sprite.setFrame(frameIndex)
      }

      const selected = model.focus === unit.id
      const drawX = x + st.lungeX
      g.fillStyle(0x071019, 0.55).fillEllipse(drawX, y, size * 0.74, size * 0.17)
      if (selected || boss)
        g.lineStyle(2, selected ? 0xffdf77 : 0xdb7964).strokeEllipse(
          drawX,
          y,
          size * 0.9,
          size * 0.19,
        )

      // Subtle motion polish: breathing idle / stride bounce / windup tremor
      const isMoving = frameIndex === 1
      const bob = isMoving
        ? -Math.abs(Math.sin(model.elapsed * 14 + unit.id)) * 4.5
        : boss && model.castLeft > 0
          ? Math.sin(model.elapsed * 32) * 1.6
          : Math.sin(model.elapsed * 3.6 + unit.id) * 1.6
      const shakeX =
        boss && model.castLeft > 0 ? Math.cos(model.elapsed * 38) * 1.8 : 0

      const baseScale = piece.sheet
        ? this.spriteScale(boss)
        : size / piece.sprite.height
      const breathScale =
        frameIndex === 0
          ? 1 + Math.sin(model.elapsed * 3.6 + unit.id) * 0.018
          : 1
      piece.sprite
        .setPosition(drawX + shakeX, y + bob)
        .setScale(baseScale, baseScale * breathScale)
        .setDepth(y)

      // Tint feedback: hit flash, Guard Break orange, or ready ultimate subtle aura
      if (model.elapsed < st.flashUntil) {
        piece.sprite.setTintFill(0xffffff)
      } else {
        piece.sprite.clearTint()
        if (unit.broken > 0) piece.sprite.setTint(0xffc192)
        else if (!piece.sheet) {
          if (unit.kind === 'diver') piece.sprite.setTint(0xd395eb)
          else if (unit.kind === 'gunner') piece.sprite.setTint(0xaed6eb)
        }
      }

      const name = ally
        ? crew[unit.id].name
        : local(enemies[unit.kind as keyof typeof enemies].name, this.locale())
      piece.name
        .setText(name)
        .setPosition(drawX, y + 3)
        .setFontSize(width < 500 ? 9 : 12)
        .setDepth(height + 2)

      const bar = Math.min(size * 0.76, 60)
      g.fillStyle(0x12232b, 0.95).fillRoundedRect(
        drawX - bar / 2,
        y - size - 6,
        bar,
        4,
        2,
      )
      g.fillStyle(color).fillRoundedRect(
        drawX - bar / 2,
        y - size - 6,
        (bar * unit.hp) / unit.maxHp,
        4,
        2,
      )

      // Rage bar beneath hero HP bar
      if (ally) {
        g.fillStyle(0x0c1821, 0.85).fillRoundedRect(
          drawX - bar / 2,
          y - size - 1,
          bar,
          2,
          1,
        )
        g.fillStyle(unit.rage >= 100 ? 0xffe484 : 0xe0a94f).fillRoundedRect(
          drawX - bar / 2,
          y - size - 1,
          (bar * unit.rage) / 100,
          2,
          1,
        )
      }

      if (piece.brokenIcon) {
        piece.brokenIcon
          .setVisible(unit.broken > 0)
          .setPosition(drawX + bar / 2 + 10, y - size - 4)
          .setDisplaySize(16, 16)
          .setDepth(height + 3)
      }
    }

    // Update animated VFX sprite sheets
    for (const item of this.vfx) {
      item.age += delta
      const p = Math.min(1, item.age / item.life)
      const frame = Math.min(3, Math.floor(p * 4))
      item.sprite.setFrame(item.signature ?? frame)
      if (item.travel) {
        const curX = Phaser.Math.Linear(item.fromX, item.toX, p)
        const curY = Phaser.Math.Linear(item.fromY, item.toY, p)
        item.sprite.setPosition(curX, curY)
      } else if (item.dropY > 0) {
        item.sprite.setPosition(
          item.toX,
          item.toY - item.dropY * (1 - p),
        )
      }
      const pop = p < 0.2 ? 0.75 + p * 1.4 : 1.03 - (p - 0.2) * 0.1
      item.sprite.setScale(item.scale * pop).setAlpha(p > 0.75 ? (1 - p) * 4 : 1)
      if (item.age >= item.life) item.sprite.destroy()
    }
    this.vfx = this.vfx.filter((item) => item.age < item.life)

    // Update Sable shadow ghosts
    for (const ghost of this.ghosts) {
      ghost.age += delta
      const left = Math.max(0, 1 - ghost.age / ghost.life)
      ghost.sprite.setAlpha(left * 0.6)
      if (ghost.age >= ghost.life) ghost.sprite.destroy()
    }
    this.ghosts = this.ghosts.filter((ghost) => ghost.age < ghost.life)

    // Update floating damage / heal / status popups
    for (const pop of this.popups) {
      pop.age += delta
      const p = pop.age / pop.life
      pop.text.y += pop.vy * delta
      pop.vy *= Math.pow(0.2, delta)
      pop.text.setAlpha(p > 0.65 ? Math.max(0, 1 - (p - 0.65) / 0.35) : 1)
      if (pop.age >= pop.life) pop.text.destroy()
    }
    this.popups = this.popups.filter((pop) => pop.age < pop.life)

    // Keep subtle crisp impact lines/rings for readability
    for (const effect of this.effects) {
      effect.age += delta
      const { hit, age } = effect
      const start = this.point(hit.from),
        end = this.point(hit.to)
      const color =
        hit.amount < 0
          ? 0x7cffcb
          : hit.ultimate
            ? 0xffdf81
            : hit.from.kind === 'hero'
              ? 0xa9edff
              : 0xff917f
      const alpha = Math.max(0, 1 - age / 0.28)
      g.lineStyle(hit.ultimate ? 4 : 1.5, color, alpha * 0.75).lineBetween(
        start.x,
        start.y - 22,
        end.x,
        end.y - 22,
      )
      g.lineStyle(2, color, alpha * 0.8).strokeCircle(
        end.x,
        end.y - 22,
        4 + age * 38,
      )
    }
    this.effects = this.effects.filter((effect) => effect.age < 0.28)
  }

  destroy() {
    for (const piece of this.pieces.values()) {
      piece.sprite.destroy()
      piece.name.destroy()
      piece.brokenIcon?.destroy()
    }
    for (const item of this.vfx) item.sprite.destroy()
    for (const pop of this.popups) pop.text.destroy()
    for (const ghost of this.ghosts) ghost.sprite.destroy()
    this.pieces.clear()
    this.anims.clear()
    this.vfx = []
    this.popups = []
    this.ghosts = []
    this.graphics.destroy()
  }
}

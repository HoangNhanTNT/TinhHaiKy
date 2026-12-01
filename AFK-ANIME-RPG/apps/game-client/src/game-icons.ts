import type { HeroRank } from '@afk/shared-types'

const BASE = () => import.meta.env.BASE_URL

function wrap(svg: string, cls = '') {
  return `<span class="g-icon${cls ? ' ' + cls : ''}" aria-hidden="true">${svg}</span>`
}

function imgIcon(relPath: string, cls = '') {
  return `<span class="g-icon${cls ? ' ' + cls : ''}" aria-hidden="true"><img src="${BASE()}assets/${relPath}" alt="" decoding="async" /></span>`
}

export const GameIcons = {
  gold: (cls = '') => imgIcon('ui/coin.png', cls),
  diamond: (cls = '') => imgIcon('ui/diamond.png', cls),
  stamina: (cls = '') => imgIcon('ui/stamina.png', cls),
  ticket: (cls = '') => imgIcon('ui/scroll.png', cls),
  shard: (cls = '') => imgIcon('ui/shard.png', cls),
  harbor: (cls = '') => imgIcon('ui/nav-harbor.png', cls),
  heroes: (cls = '') => imgIcon('ui/nav-arena.png', cls),
  adventure: (cls = '') => imgIcon('ui/nav-map.png', cls),
  bag: (cls = '') => imgIcon('ui/satchel.png', cls),
  guild: (cls = '') => imgIcon('ui/nav-guild.png', cls),
  tower: (cls = '') => imgIcon('ui/nav-tower.png', cls),
  arena: (cls = '') => imgIcon('ui/nav-arena.png', cls),
  formation: (cls = '') =>
    wrap(
      `<svg viewBox="0 0 24 24" fill="none"><rect x="4" y="5" width="7" height="6" rx="1.2" fill="#1D4A57" stroke="#E8C680" stroke-width="1.3"/><rect x="13" y="5" width="7" height="6" rx="1.2" fill="#1D4A57" stroke="#78D8C8" stroke-width="1.3"/><rect x="4" y="13" width="7" height="6" rx="1.2" fill="#1D4A57" stroke="#78D8C8" stroke-width="1.3"/><rect x="13" y="13" width="7" height="6" rx="1.2" fill="#1D4A57" stroke="#E8C680" stroke-width="1.3"/></svg>`,
      cls,
    ),
  chest: (cls = '') => imgIcon('ui/nav-chest.png', cls),
  quest: (cls = '') => imgIcon('ui/scroll.png', cls),
  dungeon: (cls = '') => imgIcon('ui/nav-tower.png', cls),
  settings: (cls = '') =>
    wrap(
      `<svg viewBox="0 0 24 24" fill="none"><circle cx="12" cy="12" r="3.2" stroke="#F4D89A" stroke-width="1.5"/><path d="M12 3.5V5.5M12 18.5V20.5M3.5 12H5.5M18.5 12H20.5M6 6L7.4 7.4M16.6 16.6L18 18M18 6L16.6 7.4M7.4 16.6L6 18" stroke="#F4D89A" stroke-width="1.5" stroke-linecap="round"/></svg>`,
      cls,
    ),
  chat: (cls = '') =>
    wrap(
      `<svg viewBox="0 0 24 24" fill="none"><path d="M4.5 6.5C4.5 5.4 5.4 4.5 6.5 4.5H17.5C18.6 4.5 19.5 5.4 19.5 6.5V14.5C19.5 15.6 18.6 16.5 17.5 16.5H10L5.5 19.8V16.5H6.5C5.4 16.5 4.5 15.6 4.5 14.5V6.5Z" fill="#153342" stroke="#78D8C8" stroke-width="1.5"/><path d="M8.5 9.5H15.5M8.5 12.5H13" stroke="#F3E3C0" stroke-width="1.4" stroke-linecap="round"/></svg>`,
      cls,
    ),
  ship: (cls = '') => imgIcon('ui/nav-map.png', cls),
  book: (cls = '') => imgIcon('items/exp-tome.png', cls),
}

export const ItemIcons = {
  cutlass: (cls = '') => imgIcon('items/cutlass.png', cls),
  armor: (cls = '') => imgIcon('items/armor.png', cls),
  compass: (cls = '') => imgIcon('items/compass.png', cls),
  expTome: (cls = '') => imgIcon('items/exp-tome.png', cls),
  promoManual: (cls = '') => imgIcon('items/promo-manual.png', cls),
  elixir: (cls = '') => imgIcon('items/elixir.png', cls),
  chest: (cls = '') => imgIcon('items/chest.png', cls),
  key: (cls = '') => imgIcon('items/key.png', cls),
  ring: (cls = '') => imgIcon('items/ring.png', cls),
  portalUrl: () => `${BASE()}assets/ui/portal-mandala.png`,
  crestUrl: () => `${BASE()}assets/ui/portrait-crest.png`,
}

export function jobCrest(job: string): string {
  const key = job.toLowerCase()
  if (key.includes('sword'))
    return wrap(
      `<svg viewBox="0 0 20 20" fill="none"><path d="M4 16L15.5 4.5M12.5 3.5H16.5V7.5M6 12L8 14" stroke="#8AE6D8" stroke-width="1.7" stroke-linecap="round"/></svg>`,
    )
  if (key.includes('fight'))
    return wrap(
      `<svg viewBox="0 0 20 20" fill="none"><path d="M5 10.5C5 7.5 7.2 5.5 10 5.5C12.8 5.5 15 7.5 15 10.5V14.5H5V10.5Z" fill="#B55A32" stroke="#FFE09B" stroke-width="1.4"/></svg>`,
    )
  if (key.includes('rogue'))
    return wrap(
      `<svg viewBox="0 0 20 20" fill="none"><path d="M4 15L14 5M16 15L6 5" stroke="#D29BFF" stroke-width="1.7" stroke-linecap="round"/></svg>`,
    )
  if (key.includes('mage'))
    return wrap(
      `<svg viewBox="0 0 20 20" fill="none"><circle cx="10" cy="8" r="3.5" fill="#77B8FF" stroke="#E5F4FF" stroke-width="1.3"/><path d="M10 11.5V17" stroke="#E8C680" stroke-width="1.6" stroke-linecap="round"/></svg>`,
    )
  if (key.includes('arch'))
    return wrap(
      `<svg viewBox="0 0 20 20" fill="none"><path d="M6 4C12 6 12 14 6 16M5 10H16M13.5 7.5L16 10L13.5 12.5" stroke="#A6EDB9" stroke-width="1.5" stroke-linecap="round"/></svg>`,
    )
  return wrap(
    `<svg viewBox="0 0 20 20" fill="none"><path d="M10 3.5L12 8.2L16.8 10L12 11.8L10 16.5L8 11.8L3.2 10L8 8.2L10 3.5Z" fill="#9AF2D8" stroke="#FFFFFF" stroke-width="1"/></svg>`,
  )
}

export function celestialEmblems(evolution: number): string {
  const clamped = Math.max(1, Math.min(15, evolution)) - 1
  const tier = Math.floor(clamped / 5) // 0=Star, 1=Moon, 2=Sun
  const count = (clamped % 5) + 1
  const file =
    tier === 0 ? 'ui/evo-star.png' : tier === 1 ? 'ui/evo-moon.png' : 'ui/evo-sun.png'
  const items: string[] = []
  for (let i = 0; i < count; i++) {
    items.push(
      `<img class="cel-icon" src="${BASE()}assets/${file}" alt="" decoding="async" />`,
    )
  }
  return `<span class="celestial-row" aria-label="Tier ${tier + 1} · ${count}">${items.join('')}</span>`
}

export function rankColor(rank: HeroRank): string {
  return `var(--rank-${rank.toLowerCase()})`
}

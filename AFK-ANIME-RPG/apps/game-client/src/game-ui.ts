import type { HeroRank } from '@afk/shared-types'
import { celestialEmblems, jobCrest } from './game-icons'

export function gameButton(
  action: string,
  label: string,
  variant: 'default' | 'gold' | 'jade' | 'wood' | 'mini' = 'default',
  extraClass = '',
  attr = '',
) {
  const vCls =
    variant === 'gold'
      ? 'is-gold primary'
      : variant === 'jade'
        ? 'is-jade'
        : variant === 'wood'
          ? 'is-wood'
          : variant === 'mini'
            ? 'is-mini'
            : ''
  return (
    `<button type="button" data-action="${action}" class="g-btn ${vCls} ${extraClass}" ${attr}>` +
    label +
    '</button>'
  )
}

export function resourcePill(
  icon: string,
  value: string,
  label: string,
  action?: string,
) {
  const inner = `${icon}<span class="res-copy"><small>${label}</small><strong>${value}</strong></span>`
  if (action) {
    return `<button type="button" class="res-pill is-clickable" data-action="${action}" title="${label}">${inner}</button>`
  }
  return `<div class="res-pill" title="${label}">${inner}</div>`
}

export function notificationDot(active: boolean) {
  return active ? '<span class="g-dot" aria-hidden="true"></span>' : ''
}

export function gameProgressBar(
  value: number,
  max: number,
  tone: 'jade' | 'boss' | 'gold' = 'jade',
  label = '',
) {
  const pct = max > 0 ? Math.max(0, Math.min(100, (value / max) * 100)) : 0
  return `<div class="g-bar is-${tone}" role="progressbar" aria-valuenow="${value}" aria-valuemax="${max}" aria-label="${label}"><div class="g-bar-fill" style="width:${pct.toFixed(1)}%"></div></div>`
}

export function buildingHotspot(opts: {
  action: string
  x: number
  y: number
  icon: string
  title: string
  subtitle: string
  badge?: string
  notify?: boolean
  tone?: 'gold' | 'jade' | 'violet'
}) {
  return (
    `<button type="button" class="hotspot is-${opts.tone ?? 'gold'}" data-action="${opts.action}" style="--hx:${opts.x}%;--hy:${opts.y}%">` +
    `<span class="hotspot-beacon">${opts.icon}${notificationDot(!!opts.notify)}</span>` +
    `<span class="hotspot-plate"><strong>${opts.title}</strong><small>${opts.subtitle}</small>${opts.badge ? `<em>${opts.badge}</em>` : ''}</span>` +
    `</button>`
  )
}

export function rpgHeroCard(opts: {
  action?: string
  id: string
  name: string
  rank: HeroRank
  job: string
  portraitHtml: string
  evolution?: number
  owned: boolean
  selected?: boolean
  canEvolve?: boolean
  badgeText?: string
  rankTagHtml: string
}) {
  const tag = opts.action ? 'button' : 'article'
  const attrs = opts.action
    ? `type="button" data-action="${opts.action}"`
    : ''
  return (
    `<${tag} ${attrs} class="rpg-card rank-border-${opts.rank.toLowerCase()}${opts.owned ? ' is-owned' : ' is-locked'}${opts.selected ? ' is-selected' : ''}">` +
    `<div class="rpg-card-top">${opts.rankTagHtml}<span class="rpg-card-job">${jobCrest(opts.job)}</span>${notificationDot(!!opts.canEvolve)}</div>` +
    `<div class="rpg-card-art">${opts.portraitHtml}</div>` +
    `<div class="rpg-card-foot"><strong>${opts.name}</strong>` +
    (opts.owned && opts.evolution
      ? celestialEmblems(opts.evolution)
      : `<small>${opts.badgeText ?? ''}</small>`) +
    `</div></${tag}>`
  )
}

export function rpgItemSlot(opts: {
  action?: string
  icon: string
  name: string
  count: string
  rarity: 'common' | 'rare' | 'epic' | 'legend'
  selected?: boolean
}) {
  const tag = opts.action ? 'button' : 'div'
  const attrs = opts.action
    ? `type="button" data-action="${opts.action}"`
    : ''
  return (
    `<${tag} ${attrs} class="item-slot tier-${opts.rarity}${opts.selected ? ' is-selected' : ''}" title="${opts.name}">` +
    `<span class="item-slot-icon">${opts.icon}</span>` +
    `<span class="item-slot-qty">${opts.count}</span>` +
    `<small class="item-slot-name">${opts.name}</small>` +
    `</${tag}>`
  )
}

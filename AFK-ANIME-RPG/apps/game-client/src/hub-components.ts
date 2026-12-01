import type { HeroRank, Locale } from '@afk/shared-types'
import { team, type Local } from './hub-data'
import { jobCrest } from './game-icons'
import { gameButton } from './game-ui'

export function translator(locale: Locale) {
  return (vi: string, en: string) => (locale === 'vi' ? vi : en)
}
export const local = (copy: Local, locale: Locale) =>
  copy[locale === 'vi' ? 0 : 1]
export const amount = (value: number, locale: Locale) =>
  new Intl.NumberFormat(locale).format(value)
export const rankTag = (rank: HeroRank) =>
  '<span class="rank rank-' + rank.toLowerCase() + '">' + rank + '</span>'
export const art = (key: string) =>
  import.meta.env.BASE_URL +
  'assets/characters/' +
  (/\.(png|webp|jpg)$/i.test(key) ? key : key + '.png')
export const skillArt = (file: string) =>
  import.meta.env.BASE_URL + 'assets/skills/' + file

export function meter(value: number, max: number, label: string) {
  const pct = max > 0 ? Math.max(0, Math.min(100, (value / max) * 100)) : 0
  return (
    '<div class="g-bar is-jade" role="progressbar" aria-valuenow="' +
    value +
    '" aria-valuemax="' +
    max +
    '" aria-label="' +
    label +
    '"><div class="g-bar-fill" style="width:' +
    pct.toFixed(1) +
    '%"></div></div>'
  )
}

export function medal(mark: string, label: string, value: string) {
  return (
    '<div class="hub-medal"><i aria-hidden="true">' +
    mark +
    '</i><div><small>' +
    label +
    '</small><strong>' +
    value +
    '</strong></div></div>'
  )
}

export function button(
  action: string,
  label: string,
  style = 'outline',
  attr = '',
) {
  const variant =
    style === 'primary'
      ? 'gold'
      : style === 'jade'
        ? 'jade'
        : style === 'wood'
          ? 'wood'
          : 'default'
  return gameButton(action, label, variant, style, attr)
}

export function tile(
  action: string,
  kind: string,
  mark: string,
  title: string,
  detail: string,
) {
  return (
    '<button type="button" class="destination ' +
    kind +
    '" data-action="' +
    action +
    '"><i aria-hidden="true">' +
    mark +
    '</i><span><strong>' +
    title +
    '</strong><small>' +
    detail +
    '</small></span><b aria-hidden="true">›</b></button>'
  )
}

export function teamStrip(locale: Locale, detail = false) {
  return (
    '<div class="team-grid">' +
    team
      .map(
        (member) =>
          '<article class="rpg-mini-card"><span class="team-avatar"><img src="' +
          art(member.art) +
          '" alt=""></span><strong>' +
          member.name +
          '</strong>' +
          (detail
            ? '<small>' +
              jobCrest(member.job[1]) +
              ' ' +
              local(member.job, locale) +
              ' · ' +
              amount(member.power, locale) +
              '</small><span class="team-skill"><img src="' +
              skillArt(member.skillIcon) +
              '" alt=""><em>' +
              local(member.skill, locale) +
              '</em></span>'
            : '') +
          '</article>',
      )
      .join('') +
    '</div>'
  )
}

export function dialog(
  title: string,
  content: string,
  closeLabel: string,
  extraClass = '',
  footerButtons = '',
) {
  return (
    '<dialog class="hub-dialog game-dialog' +
    (extraClass ? ' ' + extraClass : '') +
    '"><span class="dialog-crest" aria-hidden="true"></span><div class="dialog-title"><h2>' +
    title +
    '</h2>' +
    button('close', '×', 'icon', 'aria-label="' + closeLabel + '"') +
    '</div><div class="dialog-body">' +
    content +
    '</div><div class="hub-actions dialog-footer">' +
    footerButtons +
    button('close', closeLabel) +
    '</div></dialog>'
  )
}

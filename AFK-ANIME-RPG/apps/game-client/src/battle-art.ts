import type Phaser from 'phaser'

export function preloadBattleArt(scene: Phaser.Scene) {
  const base = import.meta.env.BASE_URL + 'assets/'
  if (!scene.textures.exists('tidal-signatures'))
    scene.load.spritesheet(
      'tidal-signatures',
      base + 'vfx/tidal-signatures.webp',
      {
        frameWidth: 320,
        frameHeight: 320,
      },
    )
  for (const id of [
    'kael',
    'sable',
    'orin',
    'nera',
    'lyra',
    'raider',
    'warden',
  ])
    if (!scene.textures.exists(id))
      scene.load.image(id, base + 'characters/' + id + '.webp')
  for (const [key, file] of [
    ['female-sheet', 'swordsman-female-sheet.webp'],
    ['kael-sheet', 'kael-sheet.webp'],
    ['sable-sheet', 'sable-sheet.webp'],
    ['orin-sheet', 'orin-sheet.webp'],
    ['nera-sheet', 'nera-sheet.webp'],
    ['lyra-sheet', 'lyra-sheet.webp'],
    ['raider-sheet', 'raider-sheet.webp'],
    ['gunner-sheet', 'gunner-sheet.webp'],
    ['diver-sheet', 'diver-sheet.webp'],
    ['warden-sheet', 'warden-sheet.webp'],
  ])
    if (!scene.textures.exists(key))
      scene.load.spritesheet(key, base + 'characters/' + file, {
        frameWidth: 256,
        frameHeight: 256,
      })
  for (const key of [
    'vfx-slash-teal',
    'vfx-impact-gold',
    'vfx-heal-aqua',
    'vfx-arrow-gale',
    'vfx-starfall',
    'vfx-shadow-cross',
    'vfx-cutlass-red',
    'vfx-anchor-sweep',
  ])
    if (!scene.textures.exists(key))
      scene.load.spritesheet(key, base + 'vfx/' + key + '.webp', {
        frameWidth: 256,
        frameHeight: 256,
      })
  for (const icon of ['status-broken', 'warden-sweep'])
    if (!scene.textures.exists(icon))
      scene.load.image(icon, base + 'skills/' + icon + '.webp')
}

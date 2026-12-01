import { z } from 'zod'

export const email = z
  .email()
  .max(254)
  .transform((value) => value.toLowerCase())
export const password = z.string().min(12).max(128)
export const registration = z.strictObject({ email, password })
export const credentials = z.strictObject({
  email,
  password: z.string().min(1).max(128),
})
export const heartbeat = z.strictObject({ nonce: z.string().min(1).max(64) })
const rank = z.enum(['F', 'E', 'D', 'C', 'B', 'A', 'S', 'SS', 'SSS'])
export const recruitmentRules = z
  .strictObject({
    version: z.string().regex(/^\d+\.\d+\.\d+$/),
    channel: z.enum(['development', 'release']),
    enabled: z.literal(false),
    ranks: z.array(rank).length(9),
    promotion: z
      .array(
        z.strictObject({
          rank,
          level: z.number().int().positive().nullable(),
          quest: z.boolean(),
          job4Challenge: z.boolean(),
        }),
      )
      .length(9),
    jobCaps: z.strictObject({ 1: rank, 2: rank, 3: rank, 4: rank }),
    banners: z
      .array(
        z.strictObject({
          id: z.enum(['standard', 'event']),
          cost: z.number().int().positive(),
          guarantee: z.number().int().positive(),
          weights: z.array(z.number().int().nonnegative()).length(9),
        }),
      )
      .length(2),
  })
  .superRefine((config, ctx) => {
    const issue = (path: PropertyKey[], message: string) =>
      ctx.addIssue({ code: 'custom', path, message })
    if (config.ranks.join(',') !== rank.options.join(','))
      issue(['ranks'], 'Expected ordered unique ranks F–SSS')
    if (new Set(config.banners.map((banner) => banner.id)).size !== 2)
      issue(['banners'], 'Expected both banners')
    config.promotion.forEach((entry, index) => {
      if (entry.rank !== config.ranks[index])
        issue(['promotion', index, 'rank'], 'Expected the corresponding rank')
      if (
        entry.rank === 'SSS'
          ? !entry.job4Challenge || !entry.quest || entry.level !== null
          : entry.level === null || entry.job4Challenge
      ) {
        issue(
          ['promotion', index],
          'Expected a level milestone or the SSS Job 4 challenge',
        )
      }
    })
    config.banners.forEach((banner, index) => {
      if (banner.weights.reduce((sum, weight) => sum + weight, 0) !== 10000)
        issue(
          ['banners', index, 'weights'],
          'Weights must total 10000 basis points',
        )
      for (const cap of Object.values(config.jobCaps)) {
        if (
          !banner.weights
            .slice(0, config.ranks.indexOf(cap) + 1)
            .some((weight) => weight > 0)
        ) {
          issue(
            ['banners', index, 'weights'],
            'Every Job must have at least one eligible positive weight',
          )
        }
      }
    })
  })
const id = z.string().regex(/^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$/)
const localText = z.strictObject({
  vi: z.string().min(1),
  en: z.string().min(1),
})
const entry = z.strictObject({ id, names: localText })
const job = entry.extend({
  tier: z.union([z.literal(1), z.literal(2), z.literal(3), z.literal(4)]),
  parentId: id.optional(),
  skillIds: z.array(id),
})
const stage = z.strictObject({
  id,
  order: z.number().int().positive(),
  monsterIds: z.array(id),
})
const reserved = z.record(z.string(), z.unknown())

export const gameConfig = z
  .strictObject({
    version: z.string().regex(/^\d+\.\d+\.\d+$/),
    channel: z.enum(['development', 'release']),
    jobs: z.array(job),
    skills: z.array(entry),
    monsters: z.array(entry),
    items: z.array(entry),
    campaign: z.array(stage),
    reserved: z.strictObject({
      heroes: reserved,
      maps: reserved,
      combat: reserved,
      ai: reserved,
      afk: reserved,
      equipment: reserved,
      summon: reserved,
      events: reserved,
      localization: reserved,
    }),
  })
  .superRefine((config, ctx) => {
    const issue = (path: PropertyKey[], message: string) =>
      ctx.addIssue({ code: 'custom', path, message })
    for (const category of [
      'jobs',
      'skills',
      'monsters',
      'items',
      'campaign',
    ] as const) {
      const seen = new Set<string>()
      config[category].forEach(({ id: key }, index) => {
        if (seen.has(key))
          issue([category, index, 'id'], 'Duplicate ID: ' + key)
        seen.add(key)
      })
    }
    const jobs = new Map(config.jobs.map((job) => [job.id, job]))
    const skills = new Set(config.skills.map((skill) => skill.id))
    const monsters = new Set(config.monsters.map((monster) => monster.id))
    if (config.jobs.filter((job) => job.tier === 1).length !== 6)
      issue(['jobs'], 'Expected six starter jobs')
    config.jobs.forEach((job, index) => {
      if (
        job.tier === 1
          ? job.parentId
          : !job.parentId || jobs.get(job.parentId)?.tier !== job.tier - 1
      ) {
        issue(
          ['jobs', index, 'parentId'],
          'Expected a parent from the previous tier, except for starter jobs',
        )
      }
      job.skillIds.forEach((key, skillIndex) => {
        if (!skills.has(key))
          issue(
            ['jobs', index, 'skillIds', skillIndex],
            'Unknown skill: ' + key,
          )
      })
    })
    const orders = new Set<number>()
    config.campaign.forEach((stage, index) => {
      if (orders.has(stage.order))
        issue(['campaign', index, 'order'], 'Duplicate stage order')
      orders.add(stage.order)
      stage.monsterIds.forEach((key, monsterIndex) => {
        if (!monsters.has(key))
          issue(
            ['campaign', index, 'monsterIds', monsterIndex],
            'Unknown monster: ' + key,
          )
      })
    })
  })

export const bayStart = z.strictObject({
  id: z.uuid(),
  stage: z.int().min(1).max(15),
  formation: z
    .array(z.int().min(0).max(5))
    .length(6)
    .refine((ids) => new Set(ids).size === 6),
})
const tick = z.int().min(0).max(2701)
export const bayFinish = z.strictObject({
  id: z.uuid(),
  ticks: tick,
  commands: z
    .array(
      z.union([
        z.tuple([tick, z.literal('skill'), z.int().min(0).max(5)]),
        z.tuple([tick, z.literal('focus'), z.int().min(6).max(40)]),
        z.tuple([tick, z.literal('auto'), z.int().min(0).max(1)]),
      ]),
    )
    .max(720),
})

export const afkClaim = z.strictObject({
  periodStart: z.int().positive().max(8640000000000000),
})
export const activityStart = bayStart.omit({ stage: true }).extend({
  kind: z.enum(['tower','archive','forge','vault']),
  level: z.int().min(1).max(500),
})

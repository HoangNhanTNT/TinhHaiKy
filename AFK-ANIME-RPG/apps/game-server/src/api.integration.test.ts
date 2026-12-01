import { BayCombat, bayStages, activityEncounter } from '@afk/shared-utils'
import { book } from './guild-pool'
import { randomUUID } from 'node:crypto'
import type { INestApplication } from '@nestjs/common'
import { Test } from '@nestjs/testing'
import type { AddressInfo } from 'node:net'
import { io, type Socket } from 'socket.io-client'
import request, { type Response } from 'supertest'
import { AppModule, configure } from './app'
import { hashPassword } from './auth.service'
import { Database } from './database'
import { RedisService } from './redis'

const prefix = '/api/v1'
const id = randomUUID()
const email = 'player-' + id + '@example.test'
const adminMail = 'admin-' + id + '@example.test'
const restrictedMail = 'restricted-' + id + '@example.test'
const pass = 'test-' + randomUUID()
const origin = 'http://127.0.0.1:5173'
let app: INestApplication
let db: Database
let address: string
let playerAccess: string
const sockets: Socket[] = []
const bearer = (token: string) => 'Bearer ' + token
function refreshHeader(response: Response) {
  const header: unknown = response.headers['set-cookie']
  const first: unknown = Array.isArray(header) ? header[0] : header
  if (typeof first !== 'string')
    throw new Error('No Set-Cookie header received')
  return first
}
const cookie = (response: Response) => refreshHeader(response).split(';')[0]
const http = () => request(app.getHttpServer())
beforeAll(async () => {
  const testDb = process.env.TEST_DATABASE_URL
  if (!testDb || !new URL(testDb).searchParams.get('schema')?.endsWith('_test'))
    throw new Error(
      'Set TEST_DATABASE_URL to a migrated schema ending in _test.',
    )
  process.env.DATABASE_URL = testDb
  const module = await Test.createTestingModule({
    imports: [AppModule],
  }).compile()
  app = module.createNestApplication({ bodyParser: false, logger: false })
  configure(app)
  await app.listen(0, '127.0.0.1')
  address =
    'http://127.0.0.1:' + (app.getHttpServer().address() as AddressInfo).port
  db = app.get(Database)
  const passwordHash = await hashPassword(pass)
  const permission = await db.adminPermission.upsert({
    where: { key: 'dashboard:read' },
    create: { key: 'dashboard:read' },
    update: {},
  })
  await db.adminUser.create({
    data: {
      email: adminMail,
      passwordHash,
      displayName: 'Integration admin',
      roles: {
        create: {
          key: id,
          name: 'Integration',
          permissions: { connect: { id: permission.id } },
        },
      },
    },
  })
  await db.adminUser.create({
    data: { email: restrictedMail, passwordHash, displayName: 'Restricted' },
  })
})
afterAll(async () => {
  sockets.forEach((socket) => socket.disconnect())
  if (db) {
    const admins = await db.adminUser.findMany({
      where: { email: { in: [adminMail, restrictedMail] } },
      select: { id: true },
    })
    await db.auditLog.deleteMany({
      where: { adminId: { in: admins.map((admin) => admin.id) } },
    })
    await db.adminUser.deleteMany({
      where: { id: { in: admins.map((admin) => admin.id) } },
    })
    await db.adminRole.deleteMany({ where: { key: id } })
    await db.user.deleteMany({ where: { email } })
  }
  await app?.close()
})

test('health checks real PostgreSQL and Redis, and the cache has namespaced keys', async () => {
  expect(await db.$queryRaw`SELECT 1 AS check`).toEqual([{ check: 1 }])
  const redis = app.get(RedisService)
  const key = redis.key('config', id)
  await redis.set(key, 'validated', 15)
  expect(await redis.get(key)).toBe('validated')
  const response = await http()
    .get(prefix + '/health')
    .expect(200)
  expect(response.body.data).toMatchObject({
    status: 'ok',
    database: 'up',
    redis: 'up',
  })
  const config = await http()
    .get(prefix + '/config/default')
    .expect(200)
  expect(config.body.data.jobs).toHaveLength(6)
  const recruitment = await http()
    .get(prefix + '/config/recruitment')
    .expect(200)
  expect(recruitment.body.data).toMatchObject({
    enabled: false,
    jobCaps: { 1: 'D', 2: 'B', 3: 'S', 4: 'SSS' },
  })
})

test('native guild caps rolls, owns pity and replays concurrent orders once', async () => {
  const profileId = randomUUID().replaceAll('-', '')
  const orderId = () => randomUUID().replaceAll('-', '')
  const endpoint = prefix + '/native-guild/draw'
  const config = (await http().get(prefix + '/native-guild/config').expect(200)).body.data
  try {
    expect(config.banners.standard.options.all.rankRates).toEqual({F:1/3,E:1/3,D:1/3})
    for (const [job,rank] of [[2,'B'],[3,'S'],[4,'SSS']] as const) {
      const forced=JSON.stringify({standard:{[rank]:299}})
      await db.$executeRaw`INSERT INTO "NativeGuildJourney" (id,"pityPools") VALUES (${profileId},${forced}::jsonb)
        ON CONFLICT (id) DO UPDATE SET "pityPools"=EXCLUDED."pityPools"`
      const order={id:orderId(),profileId,job,count:1,banner:'standard'}
      const [a,b]=await Promise.all([order,order].map(x=>http().post(endpoint).send(x).expect(200)))
      expect(book.heroes.find(h=>h.id===a.body.data.heroes[0])).toMatchObject({rank,job_tier:job})
      expect(a.body.data.picks[0].pity_triggered).toBe(rank)
      expect(a.body).toEqual(b.body)
      await http().post(endpoint).send({...order,banner:'premium'}).expect(409)
    }
    const jobOrder={id:orderId(),profileId,job:4,count:10,banner:'job',chosenJob:'guardian'}
    const byJob=(await http().post(endpoint).send(jobOrder).expect(200)).body.data
    expect(byJob.heroes.every((x:string)=>['hai-tran','torren'].includes(x))).toBe(true)
    await http().post(endpoint).send({...jobOrder,id:orderId(),chosenJob:'summoner'}).expect(422)
    await http().post(endpoint).send({...jobOrder,id:orderId(),banner:'limited',chosenJob:''}).expect(422)
    const order = { id: orderId(), profileId, job:1, count:10 }
    const batch = (await http().post(endpoint).send(order).expect(200)).body.data
    expect(batch.heroes).toHaveLength(10)
    expect(batch.heroes.every((hero:string) => book.heroes.some(h=>h.id===hero && h.job_tier===1))).toBe(true)
    const [journey] = await db.$queryRaw<{pity:number}[]>`SELECT pity FROM "NativeGuildJourney" WHERE id=${profileId}`
    expect(batch.pity).toBe(journey.pity)
    await http().post(endpoint).send({...order,id:orderId(),count:-1}).expect(400)
    const modern={...order,id:orderId(),sequence:1,count:1}
    const first=(await http().post(endpoint).send(modern).expect(200)).body
    expect((await http().post(endpoint).send(modern).expect(200)).body).toEqual(first)
    await http().post(endpoint).send({...modern,id:orderId()}).expect(422)
    const limit=100
    await db.$executeRaw`INSERT INTO "NativeGuildRoll"(id,"profileId",job,count,pity,heroes,"nextPity","createdAt")
      SELECT md5(${profileId}||n::text),${profileId},1,1,0,ARRAY['torren'],0,NOW()+interval '1 millisecond'
      FROM generate_series(1,${limit-1}::int) n`
    await http().post(endpoint).send({...modern,id:orderId(),sequence:2}).expect(200)
    const [size]=await db.$queryRaw<{count:number}[]>`SELECT COUNT(*)::int AS count FROM "NativeGuildRoll" WHERE "profileId"=${profileId}`
    expect(size.count).toBe(limit)
    await http().post(endpoint).send(modern).expect(422)
    expect((await http().post(prefix+'/native-guild/config').send({profileId,job:4}).expect(200)).body.data.revision).toBe(2)

  } finally {
    await db.$executeRaw`DELETE FROM "NativeGuildRoll" WHERE "profileId"=${profileId}`
    await db.$executeRaw`DELETE FROM "NativeGuildJourney" WHERE id=${profileId}`
  }
})

test('validate requests, register one account, and issue authenticated access', async () => {
  await http()
    .post(prefix + '/auth/register')
    .send({ email: 'bad', password: 'x', roles: ['admin'] })
    .expect(400)
  await http()
    .post(prefix + '/auth/register')
    .set('Origin', 'https://untrusted.example.test')
    .send({ email, password: pass })
    .expect(403)
  const registration = await http()
    .post(prefix + '/auth/register')
    .set('Origin', origin)
    .send({ email, password: pass })
    .expect(201)
  expect(refreshHeader(registration)).toMatch(/HttpOnly/)
  expect(registration.body.data.user.email).toBe(email)
  const record = await db.user.findUniqueOrThrow({
    where: { email },
    include: { accounts: true },
  })
  expect(record.passwordHash).toMatch(/^\$argon2id\$/)
  expect(record.accounts).toHaveLength(1)
  await http()
    .post(prefix + '/auth/register')
    .send({ email, password: pass })
    .expect(409)
  await http()
    .post(prefix + '/auth/login')
    .send({ email, password: 'incorrect' })
    .expect(401)
  const login = await http()
    .post(prefix + '/auth/login')
    .send({ email, password: pass })
    .expect(200)
  playerAccess = login.body.data.accessToken
  await http()
    .get(prefix + '/players/me')
    .expect(401)
  await http()
    .get(prefix + '/users/me')
    .set('Authorization', bearer(playerAccess))
    .expect(200)
  await http()
    .get(prefix + '/players/me')
    .set('Authorization', bearer(playerAccess))
    .expect(200)
  await http()
    .get(prefix + '/admin/me')
    .set('Authorization', bearer(playerAccess))
    .expect(401)
})

test('account campaign settles all fifteen stages, one receipt per fight and one bonus per stage', async () => {
  const path = prefix + '/campaign/bay'
  const post = (route: string, body: unknown) =>
    http()
      .post(path + route)
      .set('Authorization', bearer(playerAccess))
      .send(body as object)
  const formation = [0, 1, 2, 3, 4, 5]
  const start = async (stage: number) => {
    const input = { id: randomUUID(), stage, formation }
    const reply = await post('/start', input).expect(201)
    expect(reply.body.data.id).toBe(input.id)
    return input
  }
  const replay = (stage: number, id: string) => {
    const model = new BayCombat(stage, formation)
    model.command('auto', 1)
    while (model.status === 'fighting') model.step()
    expect(model.status).toBe('victory')
    return { id, commands: [[0, 'auto', 1]], ticks: model.tick }
  }
  await http().get(path).expect(401)
  await post('/start', { id: randomUUID(), stage: 2, formation }).expect(409)
  const totals = { gold: 0, experience: 0, diamonds: 0, clears: 0 }
  for (let stage = 1; stage <= bayStages.length; stage++) {
    const attempt = await start(stage)
    const payload = replay(stage, attempt.id)
    if (stage === 1) {
      await post('/start', attempt).expect(201)
      await post('/finish', { ...payload, ticks: 1 }).expect(400)
      await post('/finish', { ...payload, gold: 999 }).expect(400)
      await post('/finish', payload).expect(409)
    }
    // Advance only the test record's start time to cover all stages without real-time waits.
    await db.bayAttempt.update({
      where: { id: attempt.id },
      data: { startedAt: new Date(Date.now() - 120000) },
    })
    const cfg = bayStages[stage - 1]
    const expected = {
      gold: cfg.gold,
      experience: cfg.exp,
      diamonds: cfg.first,
    }
    const receipts = await Promise.all([
      post('/finish', payload),
      post('/finish', payload),
    ])
    for (const receipt of receipts) {
      expect(receipt.status).toBe(200)
      expect(receipt.body.data.reward).toEqual(expected)
    }
    totals.gold += cfg.gold
    totals.experience += cfg.exp
    totals.diamonds += cfg.first
    totals.clears = stage
    expect(receipts[0].body.data.progress).toEqual(totals)
  }
  const otherMail = 'bay-other-' + id + '@example.test'
  try {
    const other = await http()
      .post(prefix + '/auth/register')
      .send({ email: otherMail, password: pass })
      .expect(201)
    const token = bearer(other.body.data.accessToken)
    const first = await db.bayAttempt.findFirstOrThrow({
      where: { account: { user: { email } } },
    })
    await http()
      .post(path + '/finish')
      .set('Authorization', token)
      .send(replay(first.stage, first.id))
      .expect(404)
    const empty = await http().get(path).set('Authorization', token).expect(200)
    expect(empty.body.data).toEqual({
      clears: 0,
      gold: 0,
      experience: 0,
      diamonds: 0,
    })
    const ids = [randomUUID(), randomUUID()]
    for (const id of ids)
      await http()
        .post(path + '/start')
        .set('Authorization', token)
        .send({ stage: 1, id, formation })
        .expect(201)
    await db.bayAttempt.updateMany({
      where: { id: { in: ids } },
      data: { startedAt: new Date(Date.now() - 120000) },
    })
    const both = await Promise.all(
      ids.map((id) =>
        http()
          .post(path + '/finish')
          .set('Authorization', token)
          .send(replay(1, id))
          .expect(200),
      ),
    )
    expect(
      both.map((r) => r.body.data.reward.diamonds).sort((a, b) => a - b),
    ).toEqual([0, bayStages[0].first])
    const final = await http().get(path).set('Authorization', token).expect(200)
    expect(final.body.data).toEqual({
      clears: 1,
      gold: 2 * bayStages[0].gold,
      experience: 2 * bayStages[0].exp,
      diamonds: bayStages[0].first,
    })
  } finally {
    await db.user.deleteMany({ where: { email: otherMail } })
  }
  const repeat = await start(1)
  await db.bayAttempt.update({
    where: { id: repeat.id },
    data: { startedAt: new Date(Date.now() - 120000) },
  })
  const result = await post('/finish', replay(1, repeat.id)).expect(200)
  expect(result.body.data.reward).toEqual({
    gold: bayStages[0].gold,
    experience: bayStages[0].exp,
    diamonds: 0,
  })
  const stored = await http()
    .get(path)
    .set('Authorization', bearer(playerAccess))
    .expect(200)
  expect(stored.body.data).toEqual({
    ...totals,
    gold: totals.gold + bayStages[0].gold,
    experience: totals.experience + bayStages[0].exp,
  })
})

test('AFK chest caps the earning window, separates stage rates and pays a period once across sessions', async () => {
  const get = (token: string) =>
    http()
      .get(prefix + '/afk')
      .set('Authorization', bearer(token))
  const claim = (token: string, body: object) =>
    http()
      .post(prefix + '/afk/claim')
      .set('Authorization', bearer(token))
      .send(body)
  const mail = 'afk-' + id + '@example.test'
  const registration = await http()
    .post(prefix + '/auth/register')
    .send({ email: mail, password: pass })
    .expect(201)
  const token = registration.body.data.accessToken
  try {
    const login = await http()
      .post(prefix + '/auth/login')
      .send({ email: mail, password: pass })
      .expect(200)
    const second = login.body.data.accessToken
    await http()
      .get(prefix + '/afk')
      .expect(401)
    await http()
      .post(prefix + '/afk/claim')
      .send({ periodStart: 1 })
      .expect(401)
    expect((await get(token).expect(200)).body.data).toMatchObject({
      stage: 0,
      periodStart: null,
      gold: 0,
      experience: 0,
    })
    await claim(token, { periodStart: 1 }).expect(409)
    const account = await db.account.findUniqueOrThrow({
      where: { userId: registration.body.data.user.id },
    })
    const hour = 3600000,
      start = Date.now() - 10 * hour
    await db.account.update({
      where: { id: account.id },
      data: { bayClears: 3 },
    })
    await db.bayAttempt.createMany({
      data: [0, 2, 9].map((hours, i) => ({
        accountId: account.id,
        stage: i + 1,
        formation: [0, 1, 2, 3, 4, 5],
        victory: true,
        diamonds: 30,
        finishedAt: new Date(start + hour * hours),
      })),
    })
    const snapshot = (await get(token).expect(200)).body.data
    // Two hours at 1-1, six at 1-2. The chest was already full before 1-3.
    const reward = {
      gold: 2 * 60 * 15 + 6 * 60 * 18,
      experience: 2 * 60 * 3 + 6 * 60 * 4,
    }
    expect(snapshot).toMatchObject({
      ...reward,
      periodStart: start,
      elapsedMs: 8 * hour,
      capMs: 8 * hour,
      stage: 3,
      goldPerMinute: 21,
      experiencePerMinute: 5,
    })
    await claim(token, { periodStart: start, gold: 99999 }).expect(400)
    await claim(playerAccess, { periodStart: start }).expect(409)
    const body = { periodStart: start }
    const results = await Promise.all([
      claim(token, body).expect(200),
      claim(second, body).expect(200),
    ])
    for (const response of results)
      expect(response.body.data).toMatchObject({
        reward,
        wallet: reward,
        chest: { stage: 3 },
      })
    const retry = await claim(token, body).expect(200)
    expect(retry.body.data.wallet).toEqual(reward)
    expect(await db.afkClaim.count({ where: { accountId: account.id } })).toBe(
      1,
    )
    const balance = await http()
      .get(prefix + '/campaign/bay')
      .set('Authorization', bearer(second))
      .expect(200)
    expect(balance.body.data).toMatchObject({
      ...reward,
      clears: 3,
      diamonds: 0,
    })
    expect(retry.body.data.chest.periodStart).toBeGreaterThan(start + 8 * hour)
  } finally {
    await db.user.deleteMany({ where: { email: mail } })
  }
})

test('refresh rotates exactly once, previous value expires, and logout revokes access', async () => {
  const login = await http()
    .post(prefix + '/auth/login')
    .send({ email, password: pass })
    .expect(200)
  const previous = cookie(login)
  const attempts = await Promise.all(
    Array.from({ length: 2 }, () =>
      http()
        .post(prefix + '/auth/refresh')
        .set('Cookie', previous),
    ),
  )
  expect(attempts.map((result) => result.status).sort()).toEqual([200, 401])
  const winner = attempts.find((response) => response.status === 200)!
  const updated = cookie(winner)
  expect(updated).not.toBe(previous)
  await http()
    .post(prefix + '/auth/refresh')
    .set('Cookie', previous)
    .expect(401)
  await http()
    .post(prefix + '/auth/logout')
    .set('Cookie', updated)
    .expect(200)
  await http()
    .get(prefix + '/players/me')
    .set('Authorization', bearer(winner.body.data.accessToken))
    .expect(401)
})

test('admin authentication, permissions, and audit logging', async () => {
  await http()
    .post(prefix + '/admin/auth/login')
    .send({ email: adminMail, password: 'wrong' })
    .expect(401)
  const login = await http()
    .post(prefix + '/admin/auth/login')
    .send({ email: adminMail, password: pass })
    .expect(200)
  const token = bearer(login.body.data.accessToken)
  const me = await http()
    .get(prefix + '/admin/me')
    .set('Authorization', token)
    .expect(200)
  expect(me.body.data.permissions).toContain('dashboard:read')
  await http()
    .get(prefix + '/admin/dashboard')
    .set('Authorization', token)
    .expect(200)
  const limited = await http()
    .post(prefix + '/admin/auth/login')
    .send({ email: restrictedMail, password: pass })
    .expect(200)
  await http()
    .get(prefix + '/admin/dashboard')
    .set('Authorization', bearer(limited.body.data.accessToken))
    .expect(403)
  expect(
    await db.auditLog.findFirst({
      where: { adminId: me.body.data.id, action: 'admin.dashboard.read' },
    }),
  ).toBeTruthy()
  const next = await http()
    .post(prefix + '/admin/auth/refresh')
    .set('Cookie', cookie(login))
    .expect(200)
  await http()
    .post(prefix + '/admin/auth/logout')
    .set('Cookie', cookie(next))
    .expect(200)
})

test('battle transport rejects unauthenticated clients and validates heartbeat', async () => {
  const unauthorized = io(address + '/battle', {
    transports: ['websocket'],
    reconnection: false,
    timeout: 3000,
  })
  sockets.push(unauthorized)
  await expect(
    new Promise((resolve, reject) => {
      unauthorized.on('connect_error', resolve)
      unauthorized.on('connect', reject)
    }),
  ).resolves.toMatchObject({ message: 'Unauthorized' })
  const socket = io(address + '/battle', {
    transports: ['websocket'],
    reconnection: false,
    timeout: 3000,
    auth: { token: playerAccess },
  })
  sockets.push(socket)
  await new Promise<void>((resolve, reject) => {
    socket.on('connect', resolve)
    socket.on('connect_error', reject)
  })
  await expect(
    socket.timeout(3000).emitWithAck('heartbeat', { nonce: '' }),
  ).resolves.toMatchObject({ error: { code: 'INVALID_EVENT' } })
  await expect(
    socket.timeout(3000).emitWithAck('heartbeat', { nonce: 'verified' }),
  ).resolves.toMatchObject({
    data: { nonce: 'verified', sessionId: expect.any(String) },
  })
})

test('account tower and material settlement are sequential and idempotent', async () => {
  const path = prefix + '/activities'
  const post = (route: string, payload: object) => http().post(path+route).set('Authorization',bearer(playerAccess)).send(payload)
  await http().get(path).expect(401)
  const start = await http().get(path).set('Authorization',bearer(playerAccess)).expect(200)
  const formation=[0,1,2,3,4,5]
  await post('/start',{id:randomUUID(),kind:'tower',level:2,formation}).expect(409)
  await post('/start',{id:randomUUID(),kind:'forge',level:10,formation}).expect(409)
  let predicted = {...start.body.data}
  for (const kind of ['tower','tower','archive','forge','vault'] as const) {
    const id=randomUUID()
    await post('/start',{id,kind,level:1,formation}).expect(201)
    const model=new BayCombat(1,formation,activityEncounter(kind,1,predicted.towerCleared))
    model.command('auto',1)
    while(model.status==='fighting') model.step()
    await db.activityAttempt.update({where:{id},data:{startedAt:new Date(Date.now()-120000)}})
    await post('/finish',{id,ticks:1,commands:[]}).expect(400)
    const payload={id,ticks:model.tick,commands:[[0,'auto',1]]}
    const [first, retry]=await Promise.all([post('/finish',payload).expect(200),post('/finish',payload).expect(200)])
    expect(first.body.data).toEqual(retry.body.data)
    const {gold,expBooks,rankBooks}=first.body.data.reward
    if(kind==='tower'&&predicted.towerCleared===1) expect(gold+expBooks+rankBooks).toBe(0)
    else expect(gold+expBooks+rankBooks).toBeGreaterThan(0)
    predicted={towerCleared:1,gold:predicted.gold+gold,expBooks:predicted.expBooks+expBooks,rankBooks:predicted.rankBooks+rankBooks}
    expect(first.body.data.progress).toEqual(predicted)
  }
  const after=await http().get(path).set('Authorization',bearer(playerAccess)).expect(200)
  expect(after.body.data).toEqual(predicted)
  const leaders=await http().get(path+'/leaderboard').set('Authorization',bearer(playerAccess)).expect(200)
  expect(leaders.body.data).toContainEqual({alias:expect.stringMatching(/^[A-F0-9]{8}$/),floor:1,self:true})
})

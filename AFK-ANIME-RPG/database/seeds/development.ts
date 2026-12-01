import { Algorithm, hash } from '@node-rs/argon2'
import { Prisma, PrismaClient } from '@prisma/client'
import { defaultConfig } from '@afk/game-config'

const db = new PrismaClient()
async function seed() {
  if (process.env.NODE_ENV === 'production')
    throw new Error('Development seed is disabled in production')
  const email = process.env.SEED_ADMIN_EMAIL?.trim().toLowerCase()
  const password = process.env.SEED_ADMIN_PASSWORD
  if (
    (email || password) &&
    (!email ||
      !email.includes('@') ||
      !password ||
      password.length < 12 ||
      password.length > 128)
  ) {
    throw new Error(
      'Provide a valid SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD of 12–128 characters',
    )
  }
  const passwordHash = password
    ? await hash(password, {
        algorithm: Algorithm.Argon2id,
        memoryCost: 19456,
        timeCost: 2,
        parallelism: 1,
      })
    : null
  await db.$transaction(async (tx) => {
    await tx.gameServer.upsert({
      where: { slug: 'development' },
      create: { slug: 'development', name: 'Tinh Hải · Development' },
      update: {},
    })
    await tx.gameConfigVersion.upsert({
      where: { version: defaultConfig.version },
      create: {
        version: defaultConfig.version,
        snapshot: defaultConfig as unknown as Prisma.InputJsonValue,
      },
      update: {},
    })
    if (!email || !passwordHash) return
    const permission = await tx.adminPermission.upsert({
      where: { key: 'dashboard:read' },
      create: { key: 'dashboard:read' },
      update: {},
    })
    const role = await tx.adminRole.upsert({
      where: { key: 'developer' },
      create: {
        key: 'developer',
        name: 'Development administrator',
        permissions: { connect: { id: permission.id } },
      },
      update: { permissions: { connect: { id: permission.id } } },
    })
    await tx.adminUser.upsert({
      where: { email },
      create: {
        email,
        passwordHash,
        displayName: 'Development administrator',
        roles: { connect: { id: role.id } },
      },
      update: { roles: { connect: { id: role.id } } },
    })
  })
  console.log(
    email
      ? 'Development data and admin seeded'
      : 'Development data seeded; admin skipped',
  )
}
seed()
  .catch((error: unknown) => {
    console.error(
      'Seed failed:',
      error instanceof Prisma.PrismaClientKnownRequestError
        ? error.code
        : error instanceof Error && !error.message.includes('prisma')
          ? error.name
          : 'database error',
    )
    process.exitCode = 1
  })
  .finally(() => db.$disconnect())

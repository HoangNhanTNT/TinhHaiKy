import type { Prisma } from '@prisma/client'
export const balances = {
  id: true,
  bayClears: true,
  gold: true,
  experience: true,
  diamonds: true,
} as const
export async function lockAccount(
  tx: Prisma.TransactionClient,
  userId: string,
) {
  await tx.$queryRaw`SELECT id FROM "Account" WHERE "userId" = ${userId}::uuid FOR UPDATE`
  return tx.account.findUniqueOrThrow({ where: { userId }, select: balances })
}

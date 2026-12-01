import {
  ConflictException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common'
import { JwtService } from '@nestjs/jwt'
import { Prisma, type RefreshToken } from '@prisma/client'
import { Algorithm, hash, verify } from '@node-rs/argon2'
import { createHash, randomBytes } from 'node:crypto'
import { ACCESS_TTL_SECONDS, REFRESH_TTL_SECONDS } from '@afk/game-constants'
import type { SessionKind } from '@afk/shared-types'
import { Database } from './database'
import type { AccessSession } from './http'

const issuer = 'tinh-hai-ky'
const digest = (token: string) =>
  createHash('sha256').update(token).digest('hex')
const newToken = () => randomBytes(32).toString('base64url')
const uuid = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i
export const hashPassword = (password: string) =>
  hash(password, {
    algorithm: Algorithm.Argon2id,
    memoryCost: 19456,
    timeCost: 2,
    parallelism: 1,
  })
const fallback = hashPassword(randomBytes(32).toString('base64url'))

@Injectable()
export class AuthService {
  constructor(
    private readonly db: Database,
    private readonly jwt: JwtService,
  ) {}

  async register(email: string, password: string) {
    const passwordHash = await hashPassword(password)
    try {
      const refresh = newToken()
      const defaultName = email.split('@')[0]?.slice(0, 20) || 'Thuyền trưởng'
      const { user, session } = await this.db.$transaction(async (tx) => {
        const user = await tx.user.create({
          data: {
            email,
            passwordHash,
            accounts: { create: { displayName: defaultName } },
          },
          select: { id: true, email: true },
        })
        const session = await this.makeSession(tx, 'PLAYER', user.id, refresh)
        return { user, session }
      })
      return await this.tokens(session, refresh, user)
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      )
        throw new ConflictException('Email is already registered')
      throw error
    }
  }

  async login(kind: SessionKind, email: string, password: string) {
    const actor =
      kind === 'ADMIN'
        ? await this.db.adminUser.findUnique({ where: { email } })
        : await this.db.user.findUnique({ where: { email } })
    const valid = await verify(
      actor?.passwordHash ?? (await fallback),
      password,
    )
    if (!actor || !valid || ('enabled' in actor && !actor.enabled)) {
      if (kind === 'ADMIN') await this.audit('admin.login.failed', actor?.id)
      throw new UnauthorizedException('Invalid credentials')
    }
    const session = await this.open(kind, actor.id)
    if (kind === 'ADMIN') await this.audit('admin.login', actor.id)
    return session
  }

  async refresh(kind: SessionKind, token: string) {
    const currentDigest = digest(token)
    const now = new Date()
    const session = await this.db.refreshToken.findFirst({
      where: {
        digest: currentDigest,
        kind,
        revokedAt: null,
        expiresAt: { gt: now },
      },
    })
    if (!session) throw new UnauthorizedException('Invalid session')
    const actor = await this.actor(kind, this.actorId(session))
    const refresh = newToken()
    const result = await this.db.refreshToken.updateMany({
      where: {
        id: session.id,
        digest: currentDigest,
        revokedAt: null,
        expiresAt: { gt: new Date() },
      },
      data: { digest: digest(refresh) },
    })
    if (result.count !== 1) throw new UnauthorizedException('Invalid session')
    return this.tokens(session, refresh, actor)
  }

  async logout(kind: SessionKind, token: string, access?: AccessSession) {
    const session = await this.db.refreshToken.findFirst({
      where: {
        kind,
        ...(access ? { id: access.sessionId } : { digest: digest(token) }),
        revokedAt: null,
      },
    })
    if (!session) return
    await this.db.refreshToken.updateMany({
      where: { id: session.id, revokedAt: null },
      data: { revokedAt: new Date() },
    })
    if (kind === 'ADMIN')
      await this.audit('admin.logout', this.actorId(session))
  }

  async validateAccess(
    value: string,
    kind?: SessionKind,
  ): Promise<AccessSession> {
    let claims: { sub?: unknown; sid?: unknown; aud?: unknown }
    try {
      claims = await this.jwt.verifyAsync(value, {
        algorithms: ['HS256'],
        issuer,
        audience: kind ?? ['PLAYER', 'ADMIN'],
      })
    } catch {
      throw new UnauthorizedException('Invalid access token')
    }
    if (
      typeof claims.sub !== 'string' ||
      !uuid.test(claims.sub) ||
      typeof claims.sid !== 'string' ||
      !uuid.test(claims.sid) ||
      (claims.aud !== 'PLAYER' && claims.aud !== 'ADMIN')
    )
      throw new UnauthorizedException('Invalid access token')
    const session = await this.db.refreshToken.findFirst({
      where: {
        id: claims.sid,
        kind: claims.aud,
        revokedAt: null,
        expiresAt: { gt: new Date() },
      },
    })
    if (!session || this.actorId(session) !== claims.sub)
      throw new UnauthorizedException('Session expired')
    return { actorId: claims.sub, sessionId: claims.sid, kind: claims.aud }
  }

  async adminProfile(id: string) {
    const actor = await this.db.adminUser.findFirst({
      where: { id, enabled: true },
      include: { roles: { include: { permissions: true } } },
    })
    if (!actor) throw new UnauthorizedException('Invalid administrator')
    return {
      id: actor.id,
      email: actor.email,
      displayName: actor.displayName,
      roles: actor.roles.map((role) => role.key),
      permissions: [
        ...new Set(
          actor.roles.flatMap((role) =>
            role.permissions.map((permission) => permission.key),
          ),
        ),
      ],
    }
  }

  async audit(action: string, adminId?: string) {
    await this.db.auditLog.create({ data: { action, adminId } })
  }

  private async actor(kind: SessionKind, id: string) {
    if (kind === 'ADMIN') return this.adminProfile(id)
    const user = await this.db.user.findUnique({
      where: { id },
      select: { id: true, email: true },
    })
    if (!user) throw new UnauthorizedException('Invalid session')
    return user
  }

  private actorId(session: RefreshToken) {
    const value = session.kind === 'ADMIN' ? session.adminId : session.userId
    if (!value) throw new UnauthorizedException('Invalid session')
    return value
  }

  private async open(kind: SessionKind, id: string) {
    const actor = await this.actor(kind, id)
    const refresh = newToken()
    const session = await this.makeSession(this.db, kind, id, refresh)
    return this.tokens(session, refresh, actor)
  }

  private makeSession(
    db: Prisma.TransactionClient,
    kind: SessionKind,
    id: string,
    refresh: string,
  ) {
    return db.refreshToken.create({
      data: {
        kind,
        digest: digest(refresh),
        expiresAt: new Date(Date.now() + REFRESH_TTL_SECONDS * 1000),
        ...(kind === 'ADMIN' ? { adminId: id } : { userId: id }),
      },
    })
  }

  private async tokens(
    session: RefreshToken,
    refresh: string,
    user: Awaited<ReturnType<AuthService['actor']>>,
  ) {
    const accessToken = await this.jwt.signAsync(
      { sid: session.id },
      {
        subject: user.id,
        audience: session.kind,
        issuer,
        algorithm: 'HS256',
        expiresIn: ACCESS_TTL_SECONDS,
      },
    )
    return {
      result: { accessToken, user },
      refresh,
      expiresAt: session.expiresAt,
    }
  }
}

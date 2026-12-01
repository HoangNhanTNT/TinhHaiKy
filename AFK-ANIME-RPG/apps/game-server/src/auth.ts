import {
  BadRequestException,
  Body,
  Controller,
  ForbiddenException,
  HttpCode,
  Inject,
  Injectable,
  Module,
  Post,
  Req,
  Res,
  UnauthorizedException,
  type CanActivate,
  type ExecutionContext,
} from '@nestjs/common'
import { JwtModule } from '@nestjs/jwt'
import { Throttle } from '@nestjs/throttler'
import { credentials, registration } from '@afk/shared-validation'
import type { SessionKind } from '@afk/shared-types'
import type { Request, Response } from 'express'
import { SETTINGS, type Settings } from './config'
import { AuthService } from './auth.service'
import { data, type SessionRequest } from './http'

export function parse<T>(
  schema: {
    safeParse(input: unknown): { success: true; data: T } | { success: false }
  },
  input: unknown,
): T {
  const result = schema.safeParse(input)
  if (!result.success) throw new BadRequestException('Invalid request fields')
  return result.data
}
export function bearer(req: Request) {
  return req.headers.authorization?.match(/^Bearer ([^\s]+)$/i)?.[1] ?? ''
}

@Injectable()
export class PlayerGuard implements CanActivate {
  constructor(private readonly auth: AuthService) {}
  async canActivate(ctx: ExecutionContext) {
    const req = ctx.switchToHttp().getRequest<SessionRequest>()
    req.session = await this.auth.validateAccess(bearer(req), 'PLAYER')
    return true
  }
}

@Injectable()
export class AuthHttp {
  constructor(
    @Inject(SETTINGS) private readonly settings: Settings,
    readonly service: AuthService,
  ) {}
  ensureOrigin(req: Request) {
    const origin = req.headers.origin
    if (
      (origin && !this.settings.originList.includes(origin)) ||
      (!origin && req.headers['sec-fetch-site'] === 'cross-site')
    ) {
      throw new ForbiddenException('Origin is not allowed')
    }
  }
  cookieName(kind: SessionKind) {
    return kind === 'ADMIN' ? 'thk_admin_refresh' : 'thk_player_refresh'
  }
  private options(kind: SessionKind) {
    return {
      httpOnly: true,
      secure: this.settings.production,
      sameSite: 'lax' as const,
      path: kind === 'ADMIN' ? '/api/v1/admin/auth' : '/api/v1/auth',
    }
  }
  issue(
    res: Response,
    kind: SessionKind,
    value: Awaited<ReturnType<AuthService['refresh']>>,
  ) {
    res.cookie(this.cookieName(kind), value.refresh, {
      ...this.options(kind),
      expires: value.expiresAt,
    })
    res.setHeader('Cache-Control', 'no-store')
    return data(value.result)
  }
  read(req: Request, kind: SessionKind) {
    this.ensureOrigin(req)
    const name = this.cookieName(kind) + '='
    const raw =
      req.headers.cookie
        ?.split(';')
        .map((value) => value.trim())
        .find((value) => value.startsWith(name))
        ?.slice(name.length) ?? ''
    return /^[A-Za-z0-9_-]{43}$/.test(raw) ? raw : ''
  }
  async refresh(req: Request, res: Response, kind: SessionKind) {
    const token = this.read(req, kind)
    if (!token) throw new UnauthorizedException('Invalid session')
    return this.issue(res, kind, await this.service.refresh(kind, token))
  }
  async logout(req: Request, res: Response, kind: SessionKind) {
    const token = this.read(req, kind)
    const access = bearer(req)
    if (access) {
      const session = await this.service
        .validateAccess(access, kind)
        .catch((error) => {
          if (!(error instanceof UnauthorizedException)) throw error
          return undefined
        })
      if (session) await this.service.logout(kind, token, session)
      else if (token) await this.service.logout(kind, token)
    } else if (token) await this.service.logout(kind, token)
    res.clearCookie(this.cookieName(kind), this.options(kind))
    return data({ signedOut: true })
  }
}

@Throttle({ default: { limit: 12, ttl: 60000 } })
@Controller('auth')
export class AuthController {
  constructor(private readonly http: AuthHttp) {}
  @Post('register')
  async register(
    @Body() input: unknown,
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
  ) {
    this.http.ensureOrigin(req)
    const form = parse(registration, input)
    return this.http.issue(
      res,
      'PLAYER',
      await this.http.service.register(form.email, form.password),
    )
  }
  @Post('login')
  @HttpCode(200)
  async login(
    @Body() input: unknown,
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
  ) {
    this.http.ensureOrigin(req)
    const form = parse(credentials, input)
    return this.http.issue(
      res,
      'PLAYER',
      await this.http.service.login('PLAYER', form.email, form.password),
    )
  }
  @Post('refresh')
  @HttpCode(200)
  refresh(@Req() req: Request, @Res({ passthrough: true }) res: Response) {
    return this.http.refresh(req, res, 'PLAYER')
  }
  @Post('logout')
  @HttpCode(200)
  logout(@Req() req: Request, @Res({ passthrough: true }) res: Response) {
    return this.http.logout(req, res, 'PLAYER')
  }
}

@Module({
  imports: [
    JwtModule.registerAsync({
      inject: [SETTINGS],
      useFactory: (settings: Settings) => ({ secret: settings.jwtSecret }),
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, AuthHttp, PlayerGuard],
  exports: [AuthService, AuthHttp, PlayerGuard],
})
export class AuthModule {}

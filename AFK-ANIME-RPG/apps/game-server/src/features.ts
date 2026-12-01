import {
  Controller,
  ForbiddenException,
  Get,
  HttpCode,
  Inject,
  Injectable,
  Module,
  Post,
  Body,
  Req,
  Res,
  UseGuards,
  UnauthorizedException,
  type CanActivate,
  type ExecutionContext,
} from '@nestjs/common'
import { Throttle } from '@nestjs/throttler'
import { ADMIN_PERMISSIONS, VERSION } from '@afk/game-constants'
import type { HealthReport } from '@afk/shared-types'
import { defaultConfig, evolutionGrades, recruitmentPreview } from '@afk/game-config'
import { credentials } from '@afk/shared-validation'
import type { Request, Response } from 'express'
import { Database } from './database'
import { RedisService } from './redis'
import { AuthHttp, AuthModule, PlayerGuard, bearer, parse } from './auth'
import { AuthService } from './auth.service'
import { SETTINGS, type Settings } from './config'
import { data, type SessionRequest } from './http'

async function isUp(check: Promise<unknown>) {
  let timer: ReturnType<typeof setTimeout> | undefined
  try {
    return await Promise.race([
      check.then(
        () => true,
        () => false,
      ),
      new Promise<false>((resolve) => {
        timer = setTimeout(() => resolve(false), 2200)
      }),
    ])
  } finally {
    clearTimeout(timer)
  }
}

@Injectable()
export class HealthService {
  constructor(
    private readonly db: Database,
    private readonly redis: RedisService,
  ) {}
  async report(): Promise<HealthReport> {
    const [db, cache] = await Promise.all([
      isUp(this.db.$queryRaw`SELECT 1`),
      isUp(
        this.redis.ping().then((ok) => {
          if (!ok) throw new Error('Redis ping failed')
        }),
      ),
    ])
    return {
      status: db && cache ? 'ok' : 'degraded',
      database: db ? 'up' : 'down',
      redis: cache ? 'up' : 'down',
      version: VERSION,
    }
  }
}
@Controller('health')
class HealthController {
  constructor(private readonly health: HealthService) {}
  @Get()
  async get(@Res({ passthrough: true }) res: Response) {
    const report = await this.health.report()
    res.status(report.status === 'ok' ? 200 : 503)
    return data(report)
  }
}
@Module({
  controllers: [HealthController],
  providers: [HealthService],
  exports: [HealthService],
})
export class HealthModule {}

@Controller('players')
@UseGuards(PlayerGuard)
class PlayerController {
  constructor(private readonly db: Database) {}
  @Get('me')
  async me(@Req() req: SessionRequest) {
    const account = await this.db.account.findUnique({
      where: { userId: req.session.actorId },
      select: {
        id: true,
        profiles: { select: { id: true, accountId: true, serverId: true } },
      },
    })
    if (!account) throw new UnauthorizedException('Invalid account')
    return data(account)
  }
}
@Module({ imports: [AuthModule], controllers: [PlayerController] })
export class PlayersModule {}

@Controller('users')
@UseGuards(PlayerGuard)
class UsersController {
  constructor(private readonly db: Database) {}
  @Get('me')
  async me(@Req() req: SessionRequest) {
    const user = await this.db.user.findUnique({
      where: { id: req.session.actorId },
      select: { id: true, email: true },
    })
    if (!user) throw new UnauthorizedException('Invalid user')
    return data(user)
  }
}
@Module({ imports: [AuthModule], controllers: [UsersController] })
export class UsersModule {}

@Controller('config')
class ConfigController {
  @Get('evolution-grades')
  evolutionGrades() {
    return data(evolutionGrades)
  }
  @Get('default')
  get() {
    return data(defaultConfig)
  }
  @Get('recruitment')
  recruitment() {
    return data(recruitmentPreview())
  }
}
@Module({ controllers: [ConfigController] })
export class GameConfigModule {}

@Injectable()
class AdminGuard implements CanActivate {
  constructor(private readonly auth: AuthService) {}
  async canActivate(ctx: ExecutionContext) {
    const req = ctx.switchToHttp().getRequest<SessionRequest>()
    req.session = await this.auth.validateAccess(bearer(req), 'ADMIN')
    return true
  }
}

@Throttle({ default: { limit: 12, ttl: 60000 } })
@Controller('admin/auth')
class AdminAuthController {
  constructor(private readonly http: AuthHttp) {}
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
      'ADMIN',
      await this.http.service.login('ADMIN', form.email, form.password),
    )
  }
  @Post('refresh')
  @HttpCode(200)
  refresh(@Req() req: Request, @Res({ passthrough: true }) res: Response) {
    return this.http.refresh(req, res, 'ADMIN')
  }
  @Post('logout')
  @HttpCode(200)
  logout(@Req() req: Request, @Res({ passthrough: true }) res: Response) {
    return this.http.logout(req, res, 'ADMIN')
  }
}

@Controller('admin')
@UseGuards(AdminGuard)
class AdminController {
  constructor(
    private readonly auth: AuthService,
    private readonly health: HealthService,
    @Inject(SETTINGS) private readonly settings: Settings,
  ) {}
  @Get('me')
  async user(@Req() req: SessionRequest) {
    return data(await this.auth.adminProfile(req.session.actorId))
  }

  @Get('dashboard')
  async dashboard(@Req() req: SessionRequest) {
    const admin = await this.auth.adminProfile(req.session.actorId)
    if (!admin.permissions.includes(ADMIN_PERMISSIONS.dashboard)) {
      await this.auth.audit('admin.dashboard.denied', admin.id)
      throw new ForbiddenException('Missing dashboard permission')
    }
    await this.auth.audit('admin.dashboard.read', admin.id)
    return data({
      health: await this.health.report(),
      environment: this.settings.production ? 'production' : 'development',
      configVersion: defaultConfig.version,
    })
  }
}
@Module({
  imports: [AuthModule, HealthModule],
  controllers: [AdminAuthController, AdminController],
  providers: [AdminGuard],
})
export class AdminModule {}

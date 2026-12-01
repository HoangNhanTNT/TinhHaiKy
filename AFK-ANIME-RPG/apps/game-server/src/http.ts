import {
  Catch,
  HttpException,
  HttpStatus,
  Logger,
  type ArgumentsHost,
  type ExceptionFilter,
} from '@nestjs/common'
import type { Request, Response } from 'express'

export interface AccessSession {
  actorId: string
  sessionId: string
  kind: 'PLAYER' | 'ADMIN'
}
export type SessionRequest = Request & { session: AccessSession }
export const data = <T>(value: T) => ({ data: value })

@Catch()
export class HttpErrors implements ExceptionFilter {
  catch(error: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp()
    const response = ctx.getResponse<Response>()
    const bodyStatus =
      error && typeof error === 'object' && 'status' in error
        ? error.status
        : undefined
    const status =
      error instanceof HttpException
        ? error.getStatus()
        : bodyStatus === 400 || bodyStatus === 413
          ? bodyStatus
          : 500
    if (status >= 500)
      Logger.error('Request failed with status ' + status, HttpErrors.name)
    const fallback = HttpStatus[status] ?? 'REQUEST_FAILED'
    const message =
      status >= 500
        ? 'Service unavailable'
        : error instanceof HttpException
          ? error.message
          : 'Invalid request body'
    if (!response.headersSent)
      response.status(status).json({ error: { code: fallback, message } })
  }
}

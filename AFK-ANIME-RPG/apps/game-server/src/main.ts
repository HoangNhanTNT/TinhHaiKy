import 'reflect-metadata'
import { Logger } from '@nestjs/common'
import { NestFactory } from '@nestjs/core'
import { AppModule, configure } from './app'

async function main() {
  const app = await NestFactory.create(AppModule, {
    bodyParser: false,
    abortOnError: false,
  })
  const { port, host } = configure(app)
  app.enableShutdownHooks()
  await app.listen(port, host)
  Logger.log('API listening on ' + host + ':' + port, 'Bootstrap')
}

main().catch(() => {
  Logger.error(
    'API failed to start. Check the documented environment variables and port.',
    'Bootstrap',
  )
  process.exitCode = 1
})

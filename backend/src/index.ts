import { createBusinessEmpireServer } from './app';
import { env } from './config/env';
import { dataStore } from './lib/dataStore';
import { initFirebase } from './lib/firebase';
import { logger } from './lib/logger';
import { redis } from './lib/redis';

async function bootstrap() {
  initFirebase();
  await dataStore.ensureSeeded();
  await redis.connect();
  const { httpServer, gameServer } = createBusinessEmpireServer();

  await gameServer.listen(env.port, env.host);
  logger.info(`Business Empire server (Render + Firebase) listening on ${env.host}:${env.port}`);

  const shutdown = async () => {
    logger.info('Shutting down gracefully...');
    await gameServer.gracefullyShutdown(false);
    await redis.disconnect();
    httpServer.close(() => process.exit(0));
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

bootstrap().catch((err) => {
  logger.error({ err }, 'Fatal startup failure');
  process.exit(1);
});

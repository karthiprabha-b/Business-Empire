import { WebSocketTransport } from '@colyseus/ws-transport';
import { Server } from 'colyseus';
import cors from 'cors';
import express, { NextFunction, Request, Response } from 'express';
import rateLimit from 'express-rate-limit';
import helmet from 'helmet';
import http from 'http';
import { env } from './config/env';
import { dataStore } from './lib/dataStore';
import { getFirebaseMode } from './lib/firebase';
import { logger } from './lib/logger';
import { BusinessEmpireRoom } from './rooms/BusinessEmpireRoom';
import { adminRouter } from './routes/adminRoutes';
import { authRouter } from './routes/authRoutes';
import { roomRouter } from './routes/roomRoutes';
import { socialRouter } from './routes/socialRoutes';

export function createBusinessEmpireServer() {
  const app = express();

  app.set('trust proxy', 1);
  app.use(helmet({ crossOriginResourcePolicy: false }));
  app.use(cors({ origin: env.corsOrigin }));
  app.use(express.json({ limit: '2mb' }));

  app.use(
    '/api',
    rateLimit({
      windowMs: env.rateLimitWindowMs,
      max: env.rateLimitMaxRequests,
      standardHeaders: true,
      legacyHeaders: false,
    })
  );

  app.get('/', (_req, res) => {
    res.json({
      status: 'ok',
      service: 'business-empire-backend',
      database: `firebase_${getFirebaseMode()}`,
      health: '/health',
    });
  });

  app.get('/health', (_req, res) => {
    res.json({
      status: 'ok',
      service: 'business-empire-backend',
      host: 'render',
      database: `firebase_${getFirebaseMode()}`,
      timestamp: new Date().toISOString(),
    });
  });

  app.use('/api/auth', authRouter);
  app.use('/api', socialRouter);
  app.use('/api', roomRouter);
  app.use('/api/admin', adminRouter);

  app.use((err: Error, _req: Request, res: Response, _next: NextFunction) => {
    logger.error({ err: err.message, stack: err.stack }, 'Unhandled API error');
    void dataStore
      .create('game_error_logs', {
        severity: 'ERROR',
        source: 'EXPRESS_API',
        message: err.message,
        stackTrace: err.stack,
      })
      .catch(() => {});
    res.status(500).json({ error: env.nodeEnv === 'production' ? 'Internal server error' : err.message });
  });

  const httpServer = http.createServer(app);
  const gameServer = new Server({
    transport: new WebSocketTransport({
      server: httpServer,
    }),
  });

  gameServer.define('business_empire', BusinessEmpireRoom);

  return { app, httpServer, gameServer };
}

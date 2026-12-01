import dotenv from 'dotenv';
import path from 'path';

dotenv.config({ path: path.resolve(process.cwd(), '.env') });
dotenv.config({ path: path.resolve(process.cwd(), '../.env') });

export const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: parseInt(process.env.PORT || '2567', 10),
  host: process.env.HOST || '0.0.0.0',
  corsOrigin: process.env.CORS_ORIGIN || '*',
  renderExternalUrl: process.env.RENDER_EXTERNAL_URL || '',
  databaseUrl: process.env.DATABASE_URL || '',
  redisUrl: process.env.REDIS_URL || '',
  redisEnabled: process.env.REDIS_ENABLED === 'true',

  // Firebase Configuration
  firebaseProjectId: process.env.FIREBASE_PROJECT_ID || 'business-empire-a786e',
  firebaseClientEmail: process.env.FIREBASE_CLIENT_EMAIL || '',
  firebasePrivateKey: (process.env.FIREBASE_PRIVATE_KEY || '').replace(/\\n/g, '\n'),
  firebaseServiceAccountJson: process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '',
  firebaseServiceAccountPath: process.env.FIREBASE_SERVICE_ACCOUNT_PATH || '',
  firebaseDatabaseUrl:
    process.env.FIREBASE_DATABASE_URL ||
    'https://business-empire-a786e-default-rtdb.asia-southeast1.firebasedatabase.app',

  // Auth
  jwtSecret: process.env.JWT_SECRET || 'dev-business-empire-jwt-secret-key-2026',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',

  // Admin Bootstrap
  adminEmail: process.env.ADMIN_EMAIL || 'admin@businessempire.game',
  adminSecretKey: process.env.ADMIN_SECRET_KEY || 'dev-admin-bootstrap-key',

  // Rate Limiting & Security
  rateLimitWindowMs: parseInt(process.env.RATE_LIMIT_WINDOW_MS || '60000', 10),
  rateLimitMaxRequests: parseInt(process.env.RATE_LIMIT_MAX_REQUESTS || '300', 10),
  logLevel: process.env.LOG_LEVEL || 'info',
} as const;

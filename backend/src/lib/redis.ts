import Redis from 'ioredis';
import { env } from '../config/env';
import { logger } from './logger';

class RedisCoordinator {
  private client: Redis | null = null;
  private memoryStore = new Map<string, { value: string; expiresAt?: number }>();
  private connected = false;

  constructor() {
    if (env.redisEnabled && env.nodeEnv !== 'test') {
      try {
        this.client = new Redis(env.redisUrl, {
          maxRetriesPerRequest: 2,
          lazyConnect: true,
          retryStrategy: (times) => (times > 3 ? null : Math.min(times * 200, 1000)),
        });
        this.client.on('connect', () => {
          this.connected = true;
          logger.info('Redis connected');
        });
        this.client.on('error', (err) => {
          this.connected = false;
          logger.warn({ err: err.message }, 'Redis unavailable, falling back to in-memory cache');
        });
      } catch {
        this.client = null;
      }
    }
  }

  async connect(): Promise<void> {
    if (this.client && !this.connected) {
      try {
        await this.client.connect();
        this.connected = true;
      } catch {
        this.connected = false;
      }
    }
  }

  async get(key: string): Promise<string | null> {
    if (this.client && this.connected) {
      return this.client.get(key);
    }
    const entry = this.memoryStore.get(key);
    if (!entry) return null;
    if (entry.expiresAt && Date.now() > entry.expiresAt) {
      this.memoryStore.delete(key);
      return null;
    }
    return entry.value;
  }

  async set(key: string, value: string, ttlSeconds?: number): Promise<void> {
    if (this.client && this.connected) {
      if (ttlSeconds) {
        await this.client.set(key, value, 'EX', ttlSeconds);
      } else {
        await this.client.set(key, value);
      }
      return;
    }
    this.memoryStore.set(key, {
      value,
      expiresAt: ttlSeconds ? Date.now() + ttlSeconds * 1000 : undefined,
    });
  }

  async del(key: string): Promise<void> {
    if (this.client && this.connected) {
      await this.client.del(key);
      return;
    }
    this.memoryStore.delete(key);
  }

  async keys(pattern: string): Promise<string[]> {
    if (this.client && this.connected) {
      return this.client.keys(pattern);
    }
    const prefix = pattern.replace('*', '');
    return Array.from(this.memoryStore.keys()).filter((k) => k.startsWith(prefix));
  }

  isRedisConnected(): boolean {
    return this.connected;
  }

  async disconnect(): Promise<void> {
    if (this.client) {
      try {
        await this.client.quit();
      } catch {
        // ignore
      }
      this.connected = false;
    }
  }
}

export const redis = new RedisCoordinator();

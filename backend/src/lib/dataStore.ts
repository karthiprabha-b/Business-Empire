import bcrypt from 'bcryptjs';
import { v4 as uuid } from 'uuid';
import {
  BOARD_LAYOUT_48,
  CITIES_CATALOG,
  CURRENCY_RATES_SEED,
  ECONOMIC_EVENTS_SEED,
  INFRASTRUCTURE_CATALOG,
  STOCK_COMPANIES_SEED,
} from '../config/catalog';
import { env } from '../config/env';
import { getFirestore, getRealtimeDb } from './firebase';
import { logger } from './logger';

export interface StoredRecord {
  id: string;
  [key: string]: any;
}

class FirebaseDataStore {
  private memoryCollections = new Map<string, Map<string, StoredRecord>>();
  private seeded = false;

  private getMemCollection(name: string): Map<string, StoredRecord> {
    let col = this.memoryCollections.get(name);
    if (!col) {
      col = new Map<string, StoredRecord>();
      this.memoryCollections.set(name, col);
    }
    return col;
  }

  async getById<T extends StoredRecord = StoredRecord>(collection: string, id: string): Promise<T | null> {
    const rtdb = getRealtimeDb();
    if (rtdb) {
      const snap = await rtdb.ref(`${collection}/${id}`).get();
      if (!snap.exists()) return null;
      return { id, ...(snap.val() as Record<string, any>) } as T;
    }
    const db = getFirestore();
    if (db) {
      const snap = await db.collection(collection).doc(id).get();
      if (!snap.exists) return null;
      return { id: snap.id, ...(snap.data() as Record<string, any>) } as T;
    }
    return (this.getMemCollection(collection).get(id) as T | undefined) ?? null;
  }

  async list<T extends StoredRecord = StoredRecord>(
    collection: string,
    filter?: (doc: T) => boolean
  ): Promise<T[]> {
    const rtdb = getRealtimeDb();
    let docs: T[];
    if (rtdb) {
      const snap = await rtdb.ref(collection).get();
      if (!snap.exists()) {
        docs = [];
      } else {
        const val = snap.val() as Record<string, any>;
        docs = Object.entries(val).map(([id, item]) => ({ id, ...(item as Record<string, any>) }) as T);
      }
    } else {
      const db = getFirestore();
      if (db) {
        const snap = await db.collection(collection).get();
        docs = snap.docs.map((d: any) => ({ id: d.id, ...(d.data() as Record<string, any>) }) as T);
      } else {
        docs = Array.from(this.getMemCollection(collection).values()) as T[];
      }
    }
    return filter ? docs.filter(filter) : docs;
  }

  async findOne<T extends StoredRecord = StoredRecord>(
    collection: string,
    predicate: (doc: T) => boolean
  ): Promise<T | null> {
    const all = await this.list<T>(collection);
    return all.find(predicate) ?? null;
  }

  async set<T extends Record<string, any>>(
    collection: string,
    id: string,
    data: T
  ): Promise<T & { id: string }> {
    const now = new Date().toISOString();
    const record = JSON.parse(
      JSON.stringify({
        ...data,
        id,
        updatedAt: now,
        createdAt: (data as any).createdAt ?? now,
      })
    );

    const rtdb = getRealtimeDb();
    if (rtdb) {
      await rtdb.ref(`${collection}/${id}`).set(record);
      return record;
    }

    const db = getFirestore();
    if (db) {
      await db.collection(collection).doc(id).set(record, { merge: true });
    } else {
      this.getMemCollection(collection).set(id, record);
    }
    return record;
  }

  async create<T extends Record<string, any>>(
    collection: string,
    data: T,
    explicitId?: string
  ): Promise<T & { id: string }> {
    const id = explicitId || uuid();
    return this.set(collection, id, data);
  }

  async update(
    collection: string,
    id: string,
    patch: Record<string, any>
  ): Promise<StoredRecord | null> {
    const existing = await this.getById(collection, id);
    if (!existing) return null;
    const updated = JSON.parse(
      JSON.stringify({
        ...existing,
        ...patch,
        id,
        updatedAt: new Date().toISOString(),
      })
    );

    const rtdb = getRealtimeDb();
    if (rtdb) {
      await rtdb.ref(`${collection}/${id}`).set(updated);
      return updated;
    }

    const db = getFirestore();
    if (db) {
      await db.collection(collection).doc(id).set(updated, { merge: true });
    } else {
      this.getMemCollection(collection).set(id, updated);
    }
    return updated;
  }

  async delete(collection: string, id: string): Promise<void> {
    const rtdb = getRealtimeDb();
    if (rtdb) {
      await rtdb.ref(`${collection}/${id}`).remove();
      return;
    }
    const db = getFirestore();
    if (db) {
      await db.collection(collection).doc(id).delete();
    } else {
      this.getMemCollection(collection).delete(id);
    }
  }

  async ensureSeeded(): Promise<void> {
    if (this.seeded) return;
    this.seeded = true;

    try {
      const existingCities = await this.list('cities');
      if (existingCities.length === 0) {
        logger.info('Seeding Firebase database catalogs...');
        const citySlugToId = new Map<string, string>();
        for (const city of CITIES_CATALOG) {
          const created = await this.create('cities', { ...city, isActive: true }, city.slug);
          citySlugToId.set(city.slug, created.id);
        }

        for (const tile of BOARD_LAYOUT_48) {
          await this.create(
            'board_tiles',
            {
              ...tile,
              cityId: tile.citySlug ? citySlugToId.get(tile.citySlug) ?? null : null,
            },
            `tile_${tile.tileIndex}`
          );
        }

        for (const infra of INFRASTRUCTURE_CATALOG) {
          await this.create('infrastructure', { ...infra, isActive: true }, infra.code);
        }

        for (const stock of STOCK_COMPANIES_SEED) {
          await this.create('stock_companies', { ...stock, isActive: true }, stock.ticker);
        }

        for (const rate of CURRENCY_RATES_SEED) {
          await this.create('currency_rates', { ...rate }, rate.currencyCode);
        }

        for (const ev of ECONOMIC_EVENTS_SEED) {
          await this.create('economic_events', { ...ev, isActive: true }, ev.code);
        }

        const presets = [
          {
            id: 'preset_standard',
            name: 'Standard Global Match',
            description: 'Official 30-round Business Empire rules with all financial systems enabled.',
            isSystem: true,
            settings: {
              startingCash: 100000,
              maxRounds: 30,
              turnTimerSeconds: 90,
              startingBonus: 20000,
              stockMarketEnabled: true,
              currencyExchangeEnabled: true,
              globalEventsEnabled: true,
              tradingEnabled: true,
              auctionsEnabled: true,
              winningCondition: 'HIGHEST_NET_WORTH',
              bankruptcyMode: 'ELIMINATE_AND_AUCTION',
            },
          },
          {
            id: 'preset_blitz',
            name: 'Rapid Blitz (15 Rounds)',
            description: 'Fast-paced 15-round game with $150,000 starting capital and 45s turns.',
            isSystem: true,
            settings: {
              startingCash: 150000,
              maxRounds: 15,
              turnTimerSeconds: 45,
              startingBonus: 30000,
              stockMarketEnabled: true,
              currencyExchangeEnabled: false,
              globalEventsEnabled: true,
              tradingEnabled: true,
              auctionsEnabled: true,
              winningCondition: 'HIGHEST_NET_WORTH',
              bankruptcyMode: 'RESCUE_LOAN',
            },
          },
          {
            id: 'preset_billionaire',
            name: 'Target Billionaire ($2M)',
            description: 'Unlimited rounds race to reach $2,000,000 total net worth.',
            isSystem: true,
            settings: {
              startingCash: 120000,
              maxRounds: 0,
              turnTimerSeconds: 90,
              startingBonus: 25000,
              stockMarketEnabled: true,
              currencyExchangeEnabled: true,
              globalEventsEnabled: true,
              tradingEnabled: true,
              auctionsEnabled: true,
              winningCondition: 'TARGET_WEALTH',
              targetWealthAmount: 2000000,
              bankruptcyMode: 'ELIMINATE_AND_AUCTION',
            },
          },
          {
            id: 'preset_team4v4',
            name: 'Team Corporate War (4v4)',
            description: 'High-stakes Team Battle with shared treasury and team assistance.',
            isSystem: true,
            settings: {
              startingCash: 125000,
              maxRounds: 30,
              turnTimerSeconds: 90,
              startingBonus: 25000,
              teamSharedTreasury: true,
              teamAssistanceEnabled: true,
              stockMarketEnabled: true,
              currencyExchangeEnabled: true,
              globalEventsEnabled: true,
              winningCondition: 'TEAM_VICTORY',
              bankruptcyMode: 'RESTRUCTURE_AND_CONTINUE',
            },
          },
        ];

        for (const p of presets) {
          await this.create('match_presets', p, p.id);
        }
      }

      const existingAdmin = await this.findOne('users', (u) => u.email === env.adminEmail.toLowerCase());
      if (!existingAdmin) {
        const adminId = uuid();
        const passwordHash = await bcrypt.hash(env.adminSecretKey, 10);
        await this.create(
          'users',
          {
            email: env.adminEmail.toLowerCase(),
            username: 'EmpireAdmin',
            passwordHash,
            role: 'ADMIN',
            isBanned: false,
          },
          adminId
        );
        await this.create(
          'player_profiles',
          {
            userId: adminId,
            displayName: 'Empire Administrator',
            countryCode: 'US',
            preferredCurrency: 'BC',
            onlineStatus: 'OFFLINE',
            onboardingCompleted: true,
            soundEnabled: true,
            musicEnabled: true,
            soundVolume: 0.8,
            musicVolume: 0.5,
            level: 1,
            xp: 0,
            eloRating: 1200,
            matchesPlayed: 0,
            matchesWon: 0,
            totalNetWorthEarned: 0,
            highestNetWorth: 0,
          },
          adminId
        );
      }
    } catch (err) {
      logger.error({ err }, 'Error seeding Firebase dataStore');
    }
  }
}

export const dataStore = new FirebaseDataStore();

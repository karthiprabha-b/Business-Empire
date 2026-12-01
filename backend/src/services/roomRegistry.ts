import { RoomRuntimeState } from '../engine/types';
import { dataStore } from '../lib/dataStore';
import { isFirebaseConnected } from '../lib/firebase';
import { logger } from '../lib/logger';
import { redis } from '../lib/redis';

export interface ActiveRoomSummary {
  roomId: string;
  colyseusRoomId: string;
  roomCode: string;
  name: string;
  hostUserId: string;
  matchType: string;
  isPrivate: boolean;
  status: string;
  playerCount: number;
  maxPlayers: number;
  currentRound: number;
  allowSpectators: boolean;
  rules: Record<string, unknown>;
}

class RoomRegistry {
  private roomsByCode = new Map<string, RoomRuntimeState>();
  private colyseusIdByRoomId = new Map<string, string>();
  private idempotencyCache = new Map<string, { response: unknown; expiresAt: number }>();

  registerRoom(state: RoomRuntimeState, colyseusRoomId: string): void {
    this.roomsByCode.set(state.roomCode.toUpperCase(), state);
    this.colyseusIdByRoomId.set(state.roomId, colyseusRoomId);
    void this.cacheRoomSnapshot(state, colyseusRoomId);
  }

  unregisterRoom(roomCode: string, roomId: string): void {
    this.roomsByCode.delete(roomCode.toUpperCase());
    this.colyseusIdByRoomId.delete(roomId);
    void redis.del(`room:state:${roomId}`);
    void redis.del(`room:code:${roomCode.toUpperCase()}`);
  }

  getByCode(roomCode: string): RoomRuntimeState | undefined {
    return this.roomsByCode.get(roomCode.toUpperCase());
  }

  getByRoomId(roomId: string): RoomRuntimeState | undefined {
    for (const r of this.roomsByCode.values()) {
      if (r.roomId === roomId) return r;
    }
    return undefined;
  }

  getColyseusRoomId(roomId: string): string | undefined {
    return this.colyseusIdByRoomId.get(roomId);
  }

  listPublicRooms(): ActiveRoomSummary[] {
    const out: ActiveRoomSummary[] = [];
    for (const r of this.roomsByCode.values()) {
      if (r.rules.isPrivate && r.status === 'WAITING') continue;
      const playerCount = Object.values(r.players).filter((p) => !p.isSpectator).length;
      out.push({
        roomId: r.roomId,
        colyseusRoomId: this.colyseusIdByRoomId.get(r.roomId) ?? r.roomId,
        roomCode: r.roomCode,
        name: r.name,
        hostUserId: r.hostUserId,
        matchType: r.rules.matchType,
        isPrivate: r.rules.isPrivate,
        status: r.status,
        playerCount,
        maxPlayers: r.rules.maxPlayers,
        currentRound: r.currentRound,
        allowSpectators: r.rules.allowSpectators,
        rules: r.rules as unknown as Record<string, unknown>,
      });
    }
    return out;
  }

  listAllRoomsForAdmin(): ActiveRoomSummary[] {
    const out: ActiveRoomSummary[] = [];
    for (const r of this.roomsByCode.values()) {
      const playerCount = Object.values(r.players).filter((p) => !p.isSpectator).length;
      out.push({
        roomId: r.roomId,
        colyseusRoomId: this.colyseusIdByRoomId.get(r.roomId) ?? r.roomId,
        roomCode: r.roomCode,
        name: r.name,
        hostUserId: r.hostUserId,
        matchType: r.rules.matchType,
        isPrivate: r.rules.isPrivate,
        status: r.status,
        playerCount,
        maxPlayers: r.rules.maxPlayers,
        currentRound: r.currentRound,
        allowSpectators: r.rules.allowSpectators,
        rules: r.rules as unknown as Record<string, unknown>,
      });
    }
    return out;
  }

  async cacheRoomSnapshot(state: RoomRuntimeState, colyseusRoomId: string): Promise<void> {
    try {
      await redis.set(`room:code:${state.roomCode.toUpperCase()}`, colyseusRoomId, 86400);
      await redis.set(`room:state:${state.roomId}`, JSON.stringify(state), 86400);
      if (isFirebaseConnected()) {
        await dataStore.set('room_snapshots', state.roomId, {
          roomId: state.roomId,
          roomCode: state.roomCode,
          status: state.status,
          currentRound: state.currentRound,
          snapshotJson: JSON.stringify(state),
        });
      }
    } catch (err) {
      logger.warn({ err }, 'Failed to cache room snapshot');
    }
  }

  async recoverRoomSnapshot(roomId: string): Promise<RoomRuntimeState | null> {
    try {
      const raw = await redis.get(`room:state:${roomId}`);
      if (raw) return JSON.parse(raw) as RoomRuntimeState;
      const doc = await dataStore.getById('room_snapshots', roomId);
      if (doc?.snapshotJson) {
        return JSON.parse(String(doc.snapshotJson)) as RoomRuntimeState;
      }
      return null;
    } catch {
      return null;
    }
  }

  checkIdempotency(key: string): unknown | null {
    const entry = this.idempotencyCache.get(key);
    if (!entry) return null;
    if (Date.now() > entry.expiresAt) {
      this.idempotencyCache.delete(key);
      return null;
    }
    return entry.response;
  }

  storeIdempotency(key: string, response: unknown): void {
    this.idempotencyCache.set(key, {
      response,
      expiresAt: Date.now() + 5 * 60 * 1000,
    });
  }

  async persistMatchCompletion(state: RoomRuntimeState): Promise<void> {
    if (!state.matchResult) return;
    try {
      await dataStore.update('game_rooms', state.roomId, {
        status: 'COMPLETED',
        currentRound: state.currentRound,
        endedAt: new Date().toISOString(),
      });

      for (const r of state.matchResult.rankings) {
        const isWinner = state.matchResult.winnerPlayerIds.includes(r.userId);
        const eloDelta = isWinner ? 25 : -10;

        await dataStore.create('match_results', {
          roomId: state.roomId,
          roomName: state.name,
          matchType: state.rules.matchType,
          roomCode: state.roomCode,
          userId: r.userId,
          rank: r.rank,
          teamCode: r.teamCode,
          finalNetWorth: r.netWorth,
          cashBalance: r.cash,
          cityValue: r.cityValue,
          infraValue: r.infraValue,
          stockValue: r.stockValue,
          liabilities: r.liabilities,
          isWinner,
          eloDelta,
        });

        const profile = await dataStore.getById('player_profiles', r.userId);
        if (profile) {
          await dataStore.update('player_profiles', r.userId, {
            matchesPlayed: (profile.matchesPlayed || 0) + 1,
            matchesWon: (profile.matchesWon || 0) + (isWinner ? 1 : 0),
            eloRating: (profile.eloRating || 1200) + eloDelta,
            totalNetWorthEarned: (profile.totalNetWorthEarned || 0) + Math.max(0, r.netWorth),
            highestNetWorth: Math.max(profile.highestNetWorth || 0, r.netWorth),
          });
        }

        const lbId = `${r.userId}_GLOBAL_${state.rules.matchType}`;
        const existingLb = await dataStore.getById('leaderboard_entries', lbId);
        await dataStore.set('leaderboard_entries', lbId, {
          userId: r.userId,
          season: 'GLOBAL',
          mode: state.rules.matchType,
          eloRating: ((existingLb?.eloRating as number) ?? 1200) + eloDelta,
          wins: ((existingLb?.wins as number) ?? 0) + (isWinner ? 1 : 0),
          matches: ((existingLb?.matches as number) ?? 0) + 1,
          totalNetWorth: ((existingLb?.totalNetWorth as number) ?? 0) + Math.max(0, r.netWorth),
        });
      }
    } catch (err) {
      logger.warn({ err, roomId: state.roomId }, 'Non-fatal error persisting match completion to Firebase');
    }
  }
}

export const roomRegistry = new RoomRegistry();

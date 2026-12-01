import { Client as ColyseusClient, Room as ColyseusClientRoom } from 'colyseus.js';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createBusinessEmpireServer } from '../src/app';
import { RoomRuntimeState } from '../src/engine/types';

function decodeState(raw: Uint8Array): RoomRuntimeState {
  return JSON.parse(Buffer.from(raw).toString('utf8')) as RoomRuntimeState;
}

function sendJson(room: ColyseusClientRoom, type: string, payload: Record<string, unknown> = {}) {
  room.sendBytes(type, Buffer.from(JSON.stringify(payload), 'utf8'));
}

describe('Colyseus Real-Time Multiplayer Integration', () => {
  let port = 0;
  let serverInstance: ReturnType<typeof createBusinessEmpireServer>;

  beforeAll(async () => {
    process.env.NODE_ENV = 'test';
    serverInstance = createBusinessEmpireServer();
    await new Promise<void>((resolve) => {
      serverInstance.httpServer.listen(0, '127.0.0.1', () => {
        const addr = serverInstance.httpServer.address();
        port = typeof addr === 'object' && addr ? addr.port : 2567;
        resolve();
      });
    });
  });

  afterAll(async () => {
    await serverInstance.gameServer.gracefullyShutdown(false);
    await new Promise<void>((resolve) => serverInstance.httpServer.close(() => resolve()));
  });

  it('supports 8 real players joining one online match, rolling dice, buying cities, and reconnecting', async () => {
    const client = new ColyseusClient(`ws://127.0.0.1:${port}`);
    const latestStates = new Map<string, RoomRuntimeState>();
    const rooms: ColyseusClientRoom[] = [];

    // Player 1 creates the room
    const r1 = await client.create('business_empire', {
      roomId: 'mp-room-8p',
      roomCode: 'MP8888',
      name: '8-Player Championship',
      userId: 'u1',
      username: 'player1',
      displayName: 'Player 1',
      rules: { maxPlayers: 8, startingCash: 500000, startingBonus: 20000 },
    });
    r1.onMessage('state_sync', (bytes: Uint8Array) => {
      latestStates.set('u1', decodeState(bytes));
    });
    r1.onMessage('action_result', () => {});
    r1.onMessage('action_error', () => {});
    rooms.push(r1);

    // Players 2..8 join the exact same Colyseus room
    for (let i = 2; i <= 8; i++) {
      const uid = `u${i}`;
      const r = await client.joinById(r1.roomId, {
        userId: uid,
        username: `player${i}`,
        displayName: `Player ${i}`,
      });
      r.onMessage('state_sync', (bytes: Uint8Array) => {
        latestStates.set(uid, decodeState(bytes));
      });
      r.onMessage('action_result', () => {});
      r.onMessage('action_error', () => {});
      rooms.push(r);
    }

    await new Promise((r) => setTimeout(r, 150));
    const preStart = latestStates.get('u1')!;
    expect(Object.keys(preStart.players)).toHaveLength(8);
    expect(preStart.roomCode).toBe('MP8888');

    // Host starts match
    sendJson(r1, 'start_match');
    await new Promise((r) => setTimeout(r, 150));

    const started = latestStates.get('u8')!;
    expect(started.status).toBe('IN_PROGRESS');
    expect(started.turn.activePlayerId).toBe('u1');

    // Player 1 rolls dice synchronously across all 8 clients
    sendJson(r1, 'roll_dice', { idempotencyKey: 'roll-1' });
    await new Promise((r) => setTimeout(r, 150));

    const afterRoll = latestStates.get('u5')!;
    expect(afterRoll.turn.lastDice).toHaveLength(2);
    expect(afterRoll.players['u1'].boardPosition).toBeGreaterThan(0);

    // If landed on unowned city, Player 1 buys it
    if (afterRoll.pendingDecision?.type === 'BUY_OR_AUCTION_CITY' && afterRoll.pendingDecision.citySlug) {
      const slug = afterRoll.pendingDecision.citySlug;
      sendJson(r1, 'buy_city', { citySlug: slug, idempotencyKey: `buy-${slug}` });
      await new Promise((r) => setTimeout(r, 150));
      const afterBuy = latestStates.get('u2')!;
      expect(afterBuy.cities[slug].ownerId).toBe('u1');
    }

    // Reconnection test: Player 3 drops unconsented and reconnects with reconnectionToken
    const r3 = rooms[2];
    const token3 = r3.reconnectionToken;
    await r3.leave(false); // unconsented drop
    await new Promise((r) => setTimeout(r, 150));

    const stateDuringDisconnect = latestStates.get('u1')!;
    expect(stateDuringDisconnect.players['u3'].isConnected).toBe(false);

    const r3Reconnected = await client.reconnect(token3);
    r3Reconnected.onMessage('state_sync', (bytes: Uint8Array) => {
      latestStates.set('u3', decodeState(bytes));
    });
    r3Reconnected.onMessage('action_result', () => {});
    r3Reconnected.onMessage('action_error', () => {});
    sendJson(r3Reconnected, 'request_state');
    await new Promise((r) => setTimeout(r, 150));

    const stateAfterReconnect = latestStates.get('u3')!;
    expect(stateAfterReconnect.players['u3'].isConnected).toBe(true);
    expect(stateAfterReconnect.players['u3'].cash).toBe(500000);

    // Cleanly leave
    await Promise.all(
      [r1, rooms[1], r3Reconnected, ...rooms.slice(3)].map((r) => r.leave().catch(() => {}))
    );
  }, 15000);
});

import { matchMaker } from 'colyseus';
import { Router } from 'express';
import { v4 as uuid } from 'uuid';
import { z } from 'zod';
import {
  BOARD_LAYOUT_48,
  CITIES_CATALOG,
  CURRENCY_RATES_SEED,
  ECONOMIC_EVENTS_SEED,
  INFRASTRUCTURE_CATALOG,
  STOCK_COMPANIES_SEED,
} from '../config/catalog';
import { DEFAULT_GAME_RULES } from '../engine/types';
import { dataStore } from '../lib/dataStore';
import { requireAuth } from '../middleware/auth';
import { roomRegistry } from '../services/roomRegistry';

export const roomRouter = Router();

function generateRoomCode(): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = '';
  for (let i = 0; i < 6; i++) {
    code += chars[Math.floor(Math.random() * chars.length)];
  }
  return code;
}

roomRouter.get('/catalog', async (_req, res) => {
  try {
    const [cities, boardTiles, infrastructure, stocks, currencyRates, events, presets] = await Promise.all([
      dataStore.list('cities', (c) => c.isActive !== false),
      dataStore.list('board_tiles'),
      dataStore.list('infrastructure', (i) => i.isActive !== false),
      dataStore.list('stock_companies', (s) => s.isActive !== false),
      dataStore.list('currency_rates'),
      dataStore.list('economic_events', (e) => e.isActive !== false),
      dataStore.list('match_presets'),
    ]);

    if (cities.length > 0 && boardTiles.length === 48) {
      cities.sort((a, b) => (a.purchasePrice || 0) - (b.purchasePrice || 0));
      boardTiles.sort((a, b) => (a.tileIndex || 0) - (b.tileIndex || 0));
      res.json({ cities, boardTiles, infrastructure, stocks, currencyRates, events, presets });
      return;
    }
  } catch {
    // Fallback to static catalog
  }

  res.json({
    cities: CITIES_CATALOG,
    boardTiles: BOARD_LAYOUT_48,
    infrastructure: INFRASTRUCTURE_CATALOG,
    stocks: STOCK_COMPANIES_SEED,
    currencyRates: CURRENCY_RATES_SEED,
    events: ECONOMIC_EVENTS_SEED,
    presets: [],
  });
});

roomRouter.get('/rooms', requireAuth, async (_req, res) => {
  const rooms = roomRegistry.listPublicRooms();
  res.json({ rooms });
});

const createRoomSchema = z.object({
  name: z.string().min(2).max(48).default('Global Business Table'),
  rules: z.record(z.any()).optional(),
});

roomRouter.post('/rooms', requireAuth, async (req, res, next) => {
  try {
    const parsed = createRoomSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid room configuration' });
      return;
    }

    const mergedRules = { ...DEFAULT_GAME_RULES, ...(parsed.data.rules ?? {}) };
    const roomId = uuid();
    const roomCode = generateRoomCode();

    const colyseusRoom = await matchMaker.createRoom('business_empire', {
      roomId,
      roomCode,
      name: parsed.data.name,
      hostUserId: req.user!.id,
      userId: req.user!.id,
      rules: mergedRules,
    });

    await dataStore
      .create(
        'game_rooms',
        {
          roomCode,
          colyseusRoomId: colyseusRoom.roomId,
          name: parsed.data.name,
          hostUserId: req.user!.id,
          matchType: mergedRules.matchType,
          visibility: mergedRules.isPrivate ? 'PRIVATE' : 'PUBLIC',
          status: 'WAITING',
          maxPlayers: mergedRules.maxPlayers,
          allowSpectators: mergedRules.allowSpectators,
          settings: mergedRules,
        },
        roomId
      )
      .catch(() => {});

    res.status(201).json({
      roomId,
      colyseusRoomId: colyseusRoom.roomId,
      roomCode,
      name: parsed.data.name,
      rules: mergedRules,
    });
  } catch (err) {
    next(err);
  }
});

roomRouter.post('/rooms/join-by-code', requireAuth, async (req, res) => {
  const roomCode = String(req.body?.roomCode || '').trim().toUpperCase();
  if (!roomCode) {
    res.status(400).json({ error: 'Room code is required' });
    return;
  }

  const runtime = roomRegistry.getByCode(roomCode);
  if (!runtime) {
    res.status(404).json({ error: `No active room found with code ${roomCode}` });
    return;
  }

  const colyseusRoomId = roomRegistry.getColyseusRoomId(runtime.roomId);
  res.json({
    roomId: runtime.roomId,
    colyseusRoomId,
    roomCode: runtime.roomCode,
    name: runtime.name,
    status: runtime.status,
  });
});

roomRouter.post('/rooms/quick-match', requireAuth, async (req, res, next) => {
  try {
    const matchType = String(req.body?.matchType || 'PUBLIC_MATCHMAKING');
    const maxPlayers = Number(req.body?.maxPlayers || 4);

    const openRooms = roomRegistry
      .listPublicRooms()
      .filter(
        (r) =>
          !r.isPrivate &&
          r.status === 'WAITING' &&
          r.playerCount < r.maxPlayers &&
          (matchType === 'PUBLIC_MATCHMAKING' || r.matchType === matchType) &&
          r.maxPlayers === maxPlayers
      );

    if (openRooms.length > 0) {
      const target = openRooms[0];
      res.json({
        matched: true,
        roomId: target.roomId,
        colyseusRoomId: target.colyseusRoomId,
        roomCode: target.roomCode,
        name: target.name,
      });
      return;
    }

    const roomId = uuid();
    const roomCode = generateRoomCode();
    const teamSize = matchType === 'TEAM_BATTLE' ? Math.max(2, Math.floor(maxPlayers / 2)) : 0;
    const rules = {
      ...DEFAULT_GAME_RULES,
      matchType,
      maxPlayers,
      teamSize,
      isPrivate: false,
    };

    const colyseusRoom = await matchMaker.createRoom('business_empire', {
      roomId,
      roomCode,
      name: `Quick Match ${roomCode}`,
      hostUserId: req.user!.id,
      userId: req.user!.id,
      rules,
    });

    res.status(201).json({
      matched: false,
      roomId,
      colyseusRoomId: colyseusRoom.roomId,
      roomCode,
      name: `Quick Match ${roomCode}`,
      rules,
    });
  } catch (err) {
    next(err);
  }
});

roomRouter.post('/rooms/:roomId/invite', requireAuth, async (req, res, next) => {
  try {
    const targetUserId = String(req.body?.targetUserId || '');
    const room = roomRegistry.getByRoomId(String(req.params.roomId));
    if (!room) {
      res.status(404).json({ error: 'Room not found' });
      return;
    }
    await dataStore.create('notifications', {
      userId: targetUserId,
      type: 'ROOM_INVITE',
      title: 'Match Invitation',
      body: `${req.user!.username} invited you to join "${room.name}" (Code: ${room.roomCode})`,
      dataJson: {
        roomId: room.roomId,
        roomCode: room.roomCode,
        colyseusRoomId: roomRegistry.getColyseusRoomId(room.roomId),
      },
      isRead: false,
    });
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

roomRouter.get('/presets', requireAuth, async (req, res, next) => {
  try {
    const presets = await dataStore.list(
      'match_presets',
      (p) => p.isSystem === true || p.creatorId === req.user!.id
    );
    res.json({ presets });
  } catch (err) {
    next(err);
  }
});

roomRouter.post('/presets', requireAuth, async (req, res, next) => {
  try {
    const schema = z.object({
      name: z.string().min(2).max(60),
      description: z.string().max(200).optional(),
      settings: z.record(z.any()),
    });
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid preset payload' });
      return;
    }
    const preset = await dataStore.create('match_presets', {
      creatorId: req.user!.id,
      name: parsed.data.name,
      description: parsed.data.description,
      isSystem: false,
      settings: parsed.data.settings,
    });
    res.status(201).json({ preset });
  } catch (err) {
    next(err);
  }
});

roomRouter.get('/tournaments', async (_req, res, next) => {
  try {
    const tournaments = await dataStore.list('tournaments');
    const allParticipants = await dataStore.list('tournament_participants');
    const enriched = tournaments.map((t) => ({
      ...t,
      participants: allParticipants
        .filter((p) => p.tournamentId === t.id)
        .sort((a, b) => (b.points || 0) - (a.points || 0)),
    }));
    res.json({ tournaments: enriched });
  } catch (err) {
    next(err);
  }
});

roomRouter.post('/tournaments', requireAuth, async (req, res, next) => {
  try {
    const schema = z.object({
      name: z.string().min(3).max(80),
      description: z.string().min(3).max(300),
      maxParticipants: z.number().int().min(4).max(64).default(16),
      prizePoolBc: z.number().min(50000).default(500000),
    });
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid tournament data' });
      return;
    }
    const tournament = await dataStore.create('tournaments', {
      name: parsed.data.name,
      description: parsed.data.description,
      status: 'REGISTRATION',
      maxParticipants: parsed.data.maxParticipants,
      currentRound: 1,
      prizePoolBc: parsed.data.prizePoolBc,
      startsAt: new Date(Date.now() + 3600_000).toISOString(),
    });
    res.status(201).json({ tournament });
  } catch (err) {
    next(err);
  }
});

roomRouter.post('/tournaments/:id/join', requireAuth, async (req, res, next) => {
  try {
    const tournamentId = String(req.params.id);
    const tournament = await dataStore.getById('tournaments', tournamentId);
    if (!tournament) {
      res.status(404).json({ error: 'Tournament not found' });
      return;
    }
    const participants = await dataStore.list(
      'tournament_participants',
      (p) => p.tournamentId === tournamentId
    );
    if (participants.length >= (tournament.maxParticipants || 16)) {
      res.status(409).json({ error: 'Tournament is full' });
      return;
    }
    const existing = participants.find((p) => p.userId === req.user!.id);
    if (existing) {
      res.json({ participant: existing });
      return;
    }
    const participant = await dataStore.create('tournament_participants', {
      tournamentId,
      userId: req.user!.id,
      points: 0,
      eliminated: false,
      seed: participants.length + 1,
    });
    res.status(201).json({ participant });
  } catch (err) {
    next(err);
  }
});

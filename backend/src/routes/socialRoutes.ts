import { Router } from 'express';
import { z } from 'zod';
import { dataStore } from '../lib/dataStore';
import { requireAuth } from '../middleware/auth';

export const socialRouter = Router();

socialRouter.get('/profile', requireAuth, async (req, res, next) => {
  try {
    const profile = await dataStore.getById('player_profiles', req.user!.id);
    res.json({ profile });
  } catch (err) {
    next(err);
  }
});

socialRouter.put('/profile', requireAuth, async (req, res, next) => {
  try {
    const schema = z.object({
      displayName: z.string().min(2).max(32).optional(),
      bio: z.string().max(240).optional(),
      countryCode: z.string().length(2).optional(),
      preferredCurrency: z.string().min(2).max(4).optional(),
      onboardingCompleted: z.boolean().optional(),
      soundEnabled: z.boolean().optional(),
      musicEnabled: z.boolean().optional(),
      soundVolume: z.number().min(0).max(1).optional(),
      musicVolume: z.number().min(0).max(1).optional(),
      avatarUrl: z.string().max(500).optional(),
    });
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid profile fields' });
      return;
    }

    const profile = await dataStore.update('player_profiles', req.user!.id, parsed.data);
    res.json({ profile });
  } catch (err) {
    next(err);
  }
});

socialRouter.put('/presence', requireAuth, async (req, res, next) => {
  try {
    const schema = z.object({
      onlineStatus: z.enum(['ONLINE', 'IN_LOBBY', 'IN_GAME', 'AWAY', 'OFFLINE']),
    });
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid status' });
      return;
    }
    const profile = await dataStore.update('player_profiles', req.user!.id, {
      onlineStatus: parsed.data.onlineStatus,
    });
    res.json({ profile });
  } catch (err) {
    next(err);
  }
});

socialRouter.get('/friends', requireAuth, async (req, res, next) => {
  try {
    const userId = req.user!.id;
    const relations = await dataStore.list(
      'friends',
      (r) => r.requesterId === userId || r.addresseeId === userId
    );

    const friends = await Promise.all(
      relations.map(async (r) => {
        const otherId = r.requesterId === userId ? r.addresseeId : r.requesterId;
        const otherUser = await dataStore.getById('users', otherId);
        const otherProfile = await dataStore.getById('player_profiles', otherId);
        return {
          friendshipId: r.id,
          status: r.status,
          direction: r.requesterId === userId ? 'OUTGOING' : 'INCOMING',
          userId: otherId,
          username: otherUser?.username ?? 'Player',
          displayName: otherProfile?.displayName ?? otherUser?.username ?? 'Player',
          onlineStatus: otherProfile?.onlineStatus ?? 'OFFLINE',
          eloRating: otherProfile?.eloRating ?? 1200,
        };
      })
    );
    res.json({ friends });
  } catch (err) {
    next(err);
  }
});

socialRouter.post('/friends/request', requireAuth, async (req, res, next) => {
  try {
    const username = String(req.body?.username || '').trim();
    if (!username) {
      res.status(400).json({ error: 'Target username required' });
      return;
    }
    const target = await dataStore.findOne(
      'users',
      (u) => u.username.toLowerCase() === username.toLowerCase()
    );
    if (!target) {
      res.status(404).json({ error: 'Player not found' });
      return;
    }
    if (target.id === req.user!.id) {
      res.status(400).json({ error: 'Cannot add yourself as a friend' });
      return;
    }

    const existing = await dataStore.findOne(
      'friends',
      (f) =>
        (f.requesterId === req.user!.id && f.addresseeId === target.id) ||
        (f.requesterId === target.id && f.addresseeId === req.user!.id)
    );
    if (existing) {
      res.status(409).json({ error: `Friend request already ${String(existing.status).toLowerCase()}` });
      return;
    }

    const friendship = await dataStore.create('friends', {
      requesterId: req.user!.id,
      addresseeId: target.id,
      status: 'PENDING',
    });

    await dataStore.create('notifications', {
      userId: target.id,
      type: 'FRIEND_REQUEST',
      title: 'New Friend Request',
      body: `${req.user!.username} sent you a friend request.`,
      dataJson: { friendshipId: friendship.id, fromUserId: req.user!.id },
      isRead: false,
    });

    res.status(201).json({ friendship });
  } catch (err) {
    next(err);
  }
});

socialRouter.post('/friends/respond', requireAuth, async (req, res, next) => {
  try {
    const schema = z.object({
      friendshipId: z.string(),
      action: z.enum(['ACCEPT', 'REJECT', 'BLOCK']),
    });
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid friend response payload' });
      return;
    }

    const friendship = await dataStore.getById('friends', parsed.data.friendshipId);
    if (!friendship || friendship.addresseeId !== req.user!.id) {
      res.status(404).json({ error: 'Friend request not found' });
      return;
    }

    if (parsed.data.action === 'REJECT') {
      await dataStore.delete('friends', friendship.id);
      res.json({ deleted: true });
      return;
    }

    const updated = await dataStore.update('friends', friendship.id, {
      status: parsed.data.action === 'ACCEPT' ? 'ACCEPTED' : 'BLOCKED',
    });
    res.json({ friendship: updated });
  } catch (err) {
    next(err);
  }
});

socialRouter.get('/notifications', requireAuth, async (req, res, next) => {
  try {
    const notifications = (
      await dataStore.list('notifications', (n) => n.userId === req.user!.id)
    )
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .slice(0, 50);
    res.json({ notifications });
  } catch (err) {
    next(err);
  }
});

socialRouter.post('/notifications/:id/read', requireAuth, async (req, res, next) => {
  try {
    const n = await dataStore.getById('notifications', String(req.params.id));
    if (n && n.userId === req.user!.id) {
      await dataStore.update('notifications', n.id, { isRead: true });
    }
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

socialRouter.get('/match-history', requireAuth, async (req, res, next) => {
  try {
    const history = (
      await dataStore.list('match_results', (m) => m.userId === req.user!.id)
    )
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .slice(0, 30)
      .map((m) => ({
        ...m,
        room: { name: m.roomName, matchType: m.matchType, roomCode: m.roomCode },
      }));
    res.json({ history });
  } catch (err) {
    next(err);
  }
});

socialRouter.get('/leaderboard', async (req, res, next) => {
  try {
    const mode = typeof req.query.mode === 'string' && req.query.mode ? req.query.mode : undefined;
    const entries = (
      await dataStore.list('leaderboard_entries', (e) => !mode || e.mode === mode)
    )
      .sort((a, b) => (b.eloRating || 0) - (a.eloRating || 0) || (b.wins || 0) - (a.wins || 0))
      .slice(0, 50);

    const leaderboard = await Promise.all(
      entries.map(async (e, idx) => {
        const user = await dataStore.getById('users', e.userId);
        const profile = await dataStore.getById('player_profiles', e.userId);
        return {
          rank: idx + 1,
          userId: e.userId,
          username: user?.username ?? 'Player',
          displayName: profile?.displayName ?? user?.username ?? 'Player',
          mode: e.mode,
          eloRating: e.eloRating,
          wins: e.wins,
          matches: e.matches,
          totalNetWorth: Number(e.totalNetWorth || 0),
        };
      })
    );
    res.json({ leaderboard });
  } catch (err) {
    next(err);
  }
});

socialRouter.post('/reports', requireAuth, async (req, res, next) => {
  try {
    const schema = z.object({
      reportedUserId: z.string(),
      roomId: z.string().optional(),
      reason: z.string().min(3).max(120),
      details: z.string().max(500).optional(),
    });
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid report payload' });
      return;
    }
    const report = await dataStore.create('reported_players', {
      reporterUserId: req.user!.id,
      reportedUserId: parsed.data.reportedUserId,
      roomId: parsed.data.roomId,
      reason: parsed.data.reason,
      details: parsed.data.details,
      status: 'OPEN',
    });
    res.status(201).json({ report });
  } catch (err) {
    next(err);
  }
});

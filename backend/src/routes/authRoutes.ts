import bcrypt from 'bcryptjs';
import { Router } from 'express';
import { v4 as uuid } from 'uuid';
import { z } from 'zod';
import { dataStore } from '../lib/dataStore';
import { requireAuth, signAppToken } from '../middleware/auth';

export const authRouter = Router();

const registerSchema = z.object({
  email: z.string().email(),
  username: z.string().min(3).max(24).regex(/^[a-zA-Z0-9_]+$/),
  password: z.string().min(6).max(128),
  displayName: z.string().min(2).max(32).optional(),
  countryCode: z.string().length(2).optional(),
});

const loginSchema = z.object({
  identifier: z.string().min(2),
  password: z.string().min(1),
});

authRouter.post('/register', async (req, res, next) => {
  try {
    const parsed = registerSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid registration data', details: parsed.error.flatten() });
      return;
    }

    const { email, username, password, displayName, countryCode } = parsed.data;
    const normalizedEmail = email.toLowerCase();

    const existing = await dataStore.findOne(
      'users',
      (u) => u.email === normalizedEmail || u.username.toLowerCase() === username.toLowerCase()
    );
    if (existing) {
      res.status(409).json({ error: 'Email or username already registered' });
      return;
    }

    const id = uuid();
    const passwordHash = await bcrypt.hash(password, 10);

    const user = await dataStore.create(
      'users',
      {
        email: normalizedEmail,
        username,
        passwordHash,
        role: 'PLAYER' as const,
        isBanned: false,
        lastLoginAt: new Date().toISOString(),
      },
      id
    );

    const profile = await dataStore.create(
      'player_profiles',
      {
        userId: id,
        displayName: displayName || username,
        countryCode: countryCode || 'US',
        preferredCurrency: 'BC',
        onlineStatus: 'ONLINE',
        onboardingCompleted: false,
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
      id
    );

    const token = signAppToken({
      id: user.id,
      email: user.email,
      username: user.username,
      role: user.role,
    });

    res.status(201).json({
      token,
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        role: user.role,
        profile,
      },
    });
  } catch (err) {
    next(err);
  }
});

authRouter.post('/login', async (req, res, next) => {
  try {
    const parsed = loginSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Invalid credentials format' });
      return;
    }

    const { identifier, password } = parsed.data;
    const norm = identifier.toLowerCase();
    const user = await dataStore.findOne(
      'users',
      (u) => u.email === norm || u.username.toLowerCase() === norm
    );

    if (!user || !user.passwordHash) {
      res.status(401).json({ error: 'Invalid credentials' });
      return;
    }
    if (user.isBanned) {
      res.status(403).json({ error: `Account suspended: ${user.banReason || 'Policy violation'}` });
      return;
    }

    const valid = await bcrypt.compare(password, user.passwordHash);
    if (!valid) {
      res.status(401).json({ error: 'Invalid credentials' });
      return;
    }

    await dataStore.update('users', user.id, { lastLoginAt: new Date().toISOString() });
    const profile = await dataStore.update('player_profiles', user.id, { onlineStatus: 'ONLINE' });

    const token = signAppToken({
      id: user.id,
      email: user.email,
      username: user.username,
      role: user.role,
    });

    res.json({
      token,
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        role: user.role,
        profile,
      },
    });
  } catch (err) {
    next(err);
  }
});

authRouter.post('/guest', async (req, res, next) => {
  try {
    const rawName = typeof req.body?.displayName === 'string' ? req.body.displayName.trim() : '';
    const id = uuid();
    const suffix = id.slice(0, 6);
    const username = `Tycoon_${suffix}`;
    const email = `guest_${suffix}@guest.businessempire.game`;

    const user = await dataStore.create(
      'users',
      {
        email,
        username,
        role: 'PLAYER' as const,
        isBanned: false,
        lastLoginAt: new Date().toISOString(),
      },
      id
    );

    const profile = await dataStore.create(
      'player_profiles',
      {
        userId: id,
        displayName: rawName || username,
        countryCode: 'US',
        preferredCurrency: 'BC',
        onlineStatus: 'ONLINE',
        onboardingCompleted: false,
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
      id
    );

    const token = signAppToken({
      id: user.id,
      email: user.email,
      username: user.username,
      role: user.role,
    });

    res.status(201).json({
      token,
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        role: user.role,
        profile,
      },
    });
  } catch (err) {
    next(err);
  }
});

authRouter.get('/me', requireAuth, async (req, res, next) => {
  try {
    const user = await dataStore.getById('users', req.user!.id);
    if (!user) {
      res.status(404).json({ error: 'User not found' });
      return;
    }
    const profile = await dataStore.getById('player_profiles', user.id);
    res.json({
      id: user.id,
      email: user.email,
      username: user.username,
      role: user.role,
      profile,
    });
  } catch (err) {
    next(err);
  }
});

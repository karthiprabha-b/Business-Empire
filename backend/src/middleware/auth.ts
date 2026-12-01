import { NextFunction, Request, Response } from 'express';
import jwt from 'jsonwebtoken';
import { v4 as uuid } from 'uuid';
import { env } from '../config/env';
import { dataStore } from '../lib/dataStore';
import { getFirebaseAuth } from '../lib/firebase';

export interface AuthUser {
  id: string;
  email: string;
  username: string;
  role: 'PLAYER' | 'MODERATOR' | 'ADMIN';
}

declare global {
  namespace Express {
    interface Request {
      user?: AuthUser;
    }
  }
}

export function signAppToken(user: AuthUser): string {
  return jwt.sign(
    {
      sub: user.id,
      email: user.email,
      username: user.username,
      role: user.role,
    },
    env.jwtSecret,
    { expiresIn: env.jwtExpiresIn as jwt.SignOptions['expiresIn'] }
  );
}

export async function verifyToken(token: string): Promise<AuthUser | null> {
  // 1. Try app JWT first
  try {
    const decoded = jwt.verify(token, env.jwtSecret) as {
      sub: string;
      email: string;
      username: string;
      role?: AuthUser['role'];
    };
    if (decoded?.sub) {
      return {
        id: decoded.sub,
        email: decoded.email,
        username: decoded.username,
        role: decoded.role ?? 'PLAYER',
      };
    }
  } catch {
    // fallback to Firebase Auth ID Token verification
  }

  // 2. Try Firebase Auth ID token if Firebase Admin is configured
  const fbAuth = getFirebaseAuth();
  if (fbAuth) {
    try {
      const decoded = await fbAuth.verifyIdToken(token);
      if (decoded?.uid) {
        let user = await dataStore.findOne(
          'users',
          (u) => u.firebaseUid === decoded.uid || Boolean(decoded.email && u.email === decoded.email.toLowerCase())
        );
        if (!user) {
          const id = uuid();
          const email = (decoded.email || `${decoded.uid}@firebase.businessempire.game`).toLowerCase();
          const username = `Player_${decoded.uid.slice(0, 6)}`;
          user = await dataStore.create(
            'users',
            {
              email,
              username,
              firebaseUid: decoded.uid,
              role: 'PLAYER',
              isBanned: false,
            },
            id
          );
          await dataStore.create(
            'player_profiles',
            {
              userId: id,
              displayName: decoded.name || username,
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
        }
        return {
          id: user.id,
          email: user.email,
          username: user.username,
          role: user.role ?? 'PLAYER',
        };
      }
    } catch {
      return null;
    }
  }

  return null;
}

export async function requireAuth(req: Request, res: Response, next: NextFunction): Promise<void> {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    res.status(401).json({ error: 'Missing or invalid authorization token' });
    return;
  }
  const token = authHeader.slice(7).trim();
  const user = await verifyToken(token);
  if (!user) {
    res.status(401).json({ error: 'Invalid or expired token' });
    return;
  }
  req.user = user;
  next();
}

export async function requireAdmin(req: Request, res: Response, next: NextFunction): Promise<void> {
  await requireAuth(req, res, async () => {
    if (!req.user || (req.user.role !== 'ADMIN' && req.user.role !== 'MODERATOR')) {
      res.status(403).json({ error: 'Administrator privileges required' });
      return;
    }
    next();
  });
}

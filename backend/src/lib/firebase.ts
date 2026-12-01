import { applicationDefault, cert, Credential, getApps, initializeApp, ServiceAccount } from 'firebase-admin/app';
import { Auth, getAuth } from 'firebase-admin/auth';
import { Database, getDatabase } from 'firebase-admin/database';
import { Firestore, getFirestore as getAdminFirestore } from 'firebase-admin/firestore';
import fs from 'fs';
import path from 'path';
import { env } from '../config/env';
import { logger } from './logger';

let rtdbInstance: Database | null = null;
let firestoreInstance: Firestore | null = null;
let firebaseAuthInstance: Auth | null = null;
let initialized = false;

function resolveServiceAccountFromFile(): ServiceAccount | null {
  const candidates = [
    env.firebaseServiceAccountPath,
    path.resolve(process.cwd(), 'serviceAccountKey.json'),
    path.resolve(process.cwd(), '../serviceAccountKey.json'),
    '/etc/secrets/serviceAccountKey.json', // Render Secret Files mount path
  ].filter(Boolean);

  for (const candidate of candidates) {
    try {
      if (fs.existsSync(candidate)) {
        const raw = fs.readFileSync(candidate, 'utf8');
        return JSON.parse(raw) as ServiceAccount;
      }
    } catch {
      // ignore unreadable candidate
    }
  }
  return null;
}

export function initFirebase(): {
  rtdb: Database | null;
  firestore: Firestore | null;
  auth: Auth | null;
  enabled: boolean;
} {
  if (initialized) {
    return {
      rtdb: rtdbInstance,
      firestore: firestoreInstance,
      auth: firebaseAuthInstance,
      enabled: rtdbInstance !== null || firestoreInstance !== null,
    };
  }
  initialized = true;

  if (env.nodeEnv === 'test') {
    return { rtdb: null, firestore: null, auth: null, enabled: false };
  }

  try {
    let credential: Credential | undefined;

    if (env.firebaseServiceAccountJson) {
      const parsed = JSON.parse(env.firebaseServiceAccountJson) as ServiceAccount;
      credential = cert(parsed);
    } else {
      const fileAccount = resolveServiceAccountFromFile();
      if (fileAccount) {
        credential = cert(fileAccount);
      } else if (env.firebaseProjectId && env.firebaseClientEmail && env.firebasePrivateKey) {
        credential = cert({
          projectId: env.firebaseProjectId,
          clientEmail: env.firebaseClientEmail,
          privateKey: env.firebasePrivateKey,
        });
      } else if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
        credential = applicationDefault();
      }
    }

    if (!credential) {
      logger.warn('Firebase service account not configured — using in-memory store fallback');
      return { rtdb: null, firestore: null, auth: null, enabled: false };
    }

    const app =
      getApps().length > 0
        ? getApps()[0]
        : initializeApp({
            credential,
            ...(env.firebaseDatabaseUrl ? { databaseURL: env.firebaseDatabaseUrl } : {}),
          });

    if (env.firebaseDatabaseUrl) {
      rtdbInstance = getDatabase(app);
      logger.info({ databaseURL: env.firebaseDatabaseUrl }, 'Firebase Realtime Database connected');
    } else {
      firestoreInstance = getAdminFirestore(app);
      firestoreInstance.settings({ ignoreUndefinedProperties: true });
      logger.info('Firebase Cloud Firestore connected');
    }

    firebaseAuthInstance = getAuth(app);
    return {
      rtdb: rtdbInstance,
      firestore: firestoreInstance,
      auth: firebaseAuthInstance,
      enabled: true,
    };
  } catch (err) {
    logger.error({ err }, 'Failed to initialize Firebase Admin SDK — falling back to in-memory store');
    rtdbInstance = null;
    firestoreInstance = null;
    firebaseAuthInstance = null;
    return { rtdb: null, firestore: null, auth: null, enabled: false };
  }
}

export function getRealtimeDb(): Database | null {
  return initFirebase().rtdb;
}

export function getFirestore(): Firestore | null {
  return initFirebase().firestore;
}

export function getFirebaseAuth(): Auth | null {
  return initFirebase().auth;
}

export function isFirebaseConnected(): boolean {
  return initFirebase().enabled;
}

export function getFirebaseMode(): 'rtdb' | 'firestore' | 'memory' {
  const fb = initFirebase();
  if (fb.rtdb) return 'rtdb';
  if (fb.firestore) return 'firestore';
  return 'memory';
}

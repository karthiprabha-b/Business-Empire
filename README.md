# Business Empire — Global City Strategy Multiplayer Game

A production-quality online multiplayer global city ownership and business strategy board game built with **Flutter + Flame 2D** and **Node.js + TypeScript + Colyseus + Render + Firebase (Realtime Database / Firestore & Firebase Auth)**.

## Architecture Overview

- `backend/` — Authoritative Node.js/TypeScript game server (configured for **Render** via `render.yaml`):
  - Express REST API (`/api/auth`, `/api/rooms`, `/api/catalog`, `/api/tournaments`, `/api/leaderboard`, `/api/admin`)
  - Colyseus `BusinessEmpireRoom` (`@colyseus/core`, `@colyseus/ws-transport`)
  - **Firebase Realtime Database / Firestore** (`src/lib/firebase.ts`, `src/lib/dataStore.ts`) with automatic catalog seeding on startup (`ensureSeeded()`)
  - Modular game & economic engines (`src/engine/`)
- `frontend/` — Flutter Android/Web/Tablet application:
  - Material 3 light-first custom design system (`lib/core/theme/app_theme.dart`)
  - Riverpod state management (`lib/providers/app_providers.dart`)
  - GoRouter navigation (`lib/app_router.dart`)
  - Flame 2D square 48-tile board with illustrated landmarks & animated tokens (`lib/game/business_empire_board.dart`)
  - Colyseus 0.15 protocol client (`lib/core/network/colyseus_client.dart`)
- `render.yaml` — One-click Render Web Service blueprint.

## Deploy Backend to Render + Firebase

1. In Firebase Console (`business-empire-a786e`), go to **Project Settings -> Service Accounts -> Generate new private key** (JSON).
2. Push this repository to GitHub and create a **New Web Service** (or Blueprint from `render.yaml`) on Render:
   - **Root Directory**: `backend`
   - **Build Command**: `npm install && npm run build`
   - **Start Command**: `npm start`
   - **Health Check Path**: `/health`
   - **Environment Variables**:
     - `NODE_ENV=production`
     - `FIREBASE_PROJECT_ID=business-empire-a786e`
     - `FIREBASE_DATABASE_URL=https://business-empire-a786e-default-rtdb.asia-southeast1.firebasedatabase.app`
     - `FIREBASE_SERVICE_ACCOUNT_JSON=<paste entire JSON contents>`
     - `JWT_SECRET=<random 32+ char string>`
3. Build Android APK pointing to your Render URL:
   ```bash
   cd frontend
   flutter build apk --release --dart-define=API_BASE_URL=https://your-service.onrender.com
   ```
   (Or tap the server icon on the Sign In screen inside the APK to set and test your `.onrender.com` URL anytime.)

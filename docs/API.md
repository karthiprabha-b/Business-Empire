# Business Empire REST API Documentation

Base URL: `http://localhost:2567` (Android Emulator: `http://10.0.2.2:2567`)
Authentication: `Authorization: Bearer <jwt_or_supabase_token>`

## Auth
- `POST /api/auth/register` — `{ email, username, password, displayName?, countryCode? }`
- `POST /api/auth/login` — `{ identifier, password }`
- `POST /api/auth/guest` — `{ displayName? }`
- `GET /api/auth/me` — Returns current user & `PlayerProfile`

## Profile, Social & Leaderboards
- `GET /api/profile` / `PUT /api/profile` — Update displayName, bio, preferredCurrency, onboardingCompleted, audio settings
- `PUT /api/presence` — `{ onlineStatus: "ONLINE" | "IN_LOBBY" | "IN_GAME" | "AWAY" | "OFFLINE" }`
- `GET /api/friends`, `POST /api/friends/request`, `POST /api/friends/respond`
- `GET /api/notifications`, `POST /api/notifications/:id/read`
- `GET /api/match-history`, `GET /api/leaderboard?mode=...`
- `POST /api/reports` — Report a player

## Catalog, Matchmaking, Rooms & Tournaments
- `GET /api/catalog` — 40 cities, 48 board tiles, 15 infrastructure types, 12 stock companies, 7 currencies, economic events, presets
- `GET /api/rooms` — List public active/waiting rooms
- `POST /api/rooms` — Create room `{ name, rules }` -> returns `{ roomId, colyseusRoomId, roomCode }`
- `POST /api/rooms/join-by-code` — `{ roomCode }`
- `POST /api/rooms/quick-match` — `{ matchType, maxPlayers }`
- `POST /api/rooms/:roomId/invite` — `{ targetUserId }`
- `GET /api/presets`, `POST /api/presets`
- `GET /api/tournaments`, `POST /api/tournaments`, `POST /api/tournaments/:id/join`

## Admin Dashboard (Requires `ADMIN` or `MODERATOR` role)
Every mutation writes an entry to `admin_audit_logs`.
- `GET /api/admin/health`
- `GET / POST / PUT / DELETE /api/admin/cities`
- `GET / PUT /api/admin/infrastructure`
- `GET / POST / PUT /api/admin/events`
- `GET / PUT /api/admin/stocks`
- `GET /api/admin/matches`, `GET /api/admin/matches/:roomId/ledger`
- `GET /api/admin/users`, `POST /api/admin/users/:id/ban`
- `GET /api/admin/reports`, `POST /api/admin/reports/:id/resolve`
- `GET /api/admin/errors`, `GET /api/admin/audit-logs`

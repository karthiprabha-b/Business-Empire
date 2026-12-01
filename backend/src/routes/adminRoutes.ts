import { Router } from 'express';
import { dataStore } from '../lib/dataStore';
import { getFirebaseMode } from '../lib/firebase';
import { redis } from '../lib/redis';
import { requireAdmin } from '../middleware/auth';
import { roomRegistry } from '../services/roomRegistry';

export const adminRouter = Router();

adminRouter.use(requireAdmin);

async function logAdminAudit(
  adminUserId: string,
  action: string,
  entityType: string,
  entityId: string,
  beforeJson: unknown,
  afterJson: unknown
) {
  await dataStore.create('admin_audit_logs', {
    adminUserId,
    action,
    entityType,
    entityId,
    beforeJson: beforeJson ?? null,
    afterJson: afterJson ?? null,
  });
}

adminRouter.get('/cities', async (_req, res, next) => {
  try {
    const cities = (await dataStore.list('cities')).sort((a, b) => String(a.name).localeCompare(String(b.name)));
    res.json({ cities });
  } catch (err) {
    next(err);
  }
});

adminRouter.post('/cities', async (req, res, next) => {
  try {
    const city = await dataStore.create('cities', { ...req.body, isActive: true }, req.body?.slug);
    await logAdminAudit(req.user!.id, 'CREATE_CITY', 'City', city.id, null, city);
    res.status(201).json({ city });
  } catch (err) {
    next(err);
  }
});

adminRouter.put('/cities/:id', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    const before = await dataStore.getById('cities', id);
    const city = await dataStore.update('cities', id, req.body);
    await logAdminAudit(req.user!.id, 'UPDATE_CITY', 'City', id, before, city);
    res.json({ city });
  } catch (err) {
    next(err);
  }
});

adminRouter.delete('/cities/:id', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    const before = await dataStore.getById('cities', id);
    const city = await dataStore.update('cities', id, { isActive: false });
    await logAdminAudit(req.user!.id, 'DEACTIVATE_CITY', 'City', id, before, city);
    res.json({ city });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/infrastructure', async (_req, res, next) => {
  try {
    const infrastructure = (await dataStore.list('infrastructure')).sort((a, b) =>
      String(a.name).localeCompare(String(b.name))
    );
    res.json({ infrastructure });
  } catch (err) {
    next(err);
  }
});

adminRouter.put('/infrastructure/:id', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    const before = await dataStore.getById('infrastructure', id);
    const infra = await dataStore.update('infrastructure', id, req.body);
    await logAdminAudit(req.user!.id, 'UPDATE_INFRASTRUCTURE', 'Infrastructure', id, before, infra);
    res.json({ infrastructure: infra });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/events', async (_req, res, next) => {
  try {
    const events = (await dataStore.list('economic_events')).sort((a, b) =>
      String(a.title).localeCompare(String(b.title))
    );
    res.json({ events });
  } catch (err) {
    next(err);
  }
});

adminRouter.post('/events', async (req, res, next) => {
  try {
    const ev = await dataStore.create('economic_events', { ...req.body, isActive: true }, req.body?.code);
    await logAdminAudit(req.user!.id, 'CREATE_EVENT', 'EconomicEvent', ev.id, null, ev);
    res.status(201).json({ event: ev });
  } catch (err) {
    next(err);
  }
});

adminRouter.put('/events/:id', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    const before = await dataStore.getById('economic_events', id);
    const ev = await dataStore.update('economic_events', id, req.body);
    await logAdminAudit(req.user!.id, 'UPDATE_EVENT', 'EconomicEvent', id, before, ev);
    res.json({ event: ev });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/stocks', async (_req, res, next) => {
  try {
    const stocks = (await dataStore.list('stock_companies')).sort((a, b) =>
      String(a.ticker).localeCompare(String(b.ticker))
    );
    res.json({ stocks });
  } catch (err) {
    next(err);
  }
});

adminRouter.put('/stocks/:id', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    const before = await dataStore.getById('stock_companies', id);
    const stock = await dataStore.update('stock_companies', id, req.body);
    await logAdminAudit(req.user!.id, 'UPDATE_STOCK', 'StockCompany', id, before, stock);
    res.json({ stock });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/matches', async (_req, res) => {
  const activeRooms = roomRegistry.listAllRoomsForAdmin();
  res.json({ activeRooms });
});

adminRouter.get('/matches/:roomId/ledger', async (req, res) => {
  const room = roomRegistry.getByRoomId(String(req.params.roomId));
  if (room) {
    res.json({ ledger: room.ledger.slice(-200) });
    return;
  }
  const stored = await dataStore.list('financial_ledger', (l) => l.roomId === String(req.params.roomId));
  res.json({ ledger: stored.slice(-200) });
});

adminRouter.get('/users', async (_req, res, next) => {
  try {
    const users = await dataStore.list('users');
    res.json({ users: users.slice(0, 100) });
  } catch (err) {
    next(err);
  }
});

adminRouter.post('/users/:id/ban', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    const before = await dataStore.getById('users', id);
    const updated = await dataStore.update('users', id, {
      isBanned: Boolean(req.body?.isBanned ?? true),
      banReason: req.body?.reason ?? 'Violation of fair play rules',
    });
    await logAdminAudit(req.user!.id, 'BAN_USER', 'User', id, before, updated);
    res.json({ user: updated });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/reports', async (_req, res, next) => {
  try {
    const reports = (await dataStore.list('reported_players'))
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .slice(0, 100);
    res.json({ reports });
  } catch (err) {
    next(err);
  }
});

adminRouter.post('/reports/:id/resolve', async (req, res, next) => {
  try {
    const id = String(req.params.id);
    const report = await dataStore.update('reported_players', id, {
      status: String(req.body?.status || 'RESOLVED'),
      resolution: String(req.body?.resolution || 'Reviewed by administrator'),
    });
    await logAdminAudit(req.user!.id, 'RESOLVE_REPORT', 'ReportedPlayer', id, null, report);
    res.json({ report });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/errors', async (_req, res, next) => {
  try {
    const errors = (await dataStore.list('game_error_logs'))
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .slice(0, 100);
    res.json({ errors });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/audit-logs', async (_req, res, next) => {
  try {
    const logs = (await dataStore.list('admin_audit_logs'))
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .slice(0, 100);
    res.json({ logs });
  } catch (err) {
    next(err);
  }
});

adminRouter.get('/health', async (_req, res) => {
  const fbMode = getFirebaseMode();
  res.json({
    status: 'ok',
    uptimeSeconds: Math.floor(process.uptime()),
    memoryMb: Math.round(process.memoryUsage().rss / 1024 / 1024),
    database: fbMode === 'memory' ? 'memory_fallback' : `firebase_${fbMode}`,
    redis: redis.isRedisConnected() ? 'connected' : 'memory_cache',
    activeRooms: roomRegistry.listAllRoomsForAdmin().length,
    timestamp: new Date().toISOString(),
  });
});

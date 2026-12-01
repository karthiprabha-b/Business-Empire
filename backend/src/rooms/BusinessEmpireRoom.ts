import { Schema, type } from '@colyseus/schema';
import { Client, Room } from 'colyseus';
import { v4 as uuid } from 'uuid';
import { z } from 'zod';
import { depositToBank, repayLoan, takeLoan, withdrawFromBank } from '../engine/bankingService';
import {
  buildInfrastructure,
  buyUnownedCity,
  demolishInfrastructure,
  downgradeCityLevel,
  mortgageCity,
  redeemMortgage,
  sellCityToBank,
  upgradeCityLevel,
  upgradeInfrastructure,
} from '../engine/cityService';
import { exchangeCurrency } from '../engine/currencyService';
import { addFeed } from '../engine/economyEngine';
import {
  addPlayerToRoom,
  charterTravelToTile,
  createRoomRuntimeState,
  declineCityPurchase,
  endTurn,
  rollDiceAndMove,
  selectPlayerTeam,
  startMatch,
} from '../engine/gameEngine';
import { placeStockOrder } from '../engine/stockMarketService';
import {
  declareBankruptcy,
  resolveDistressWithEmergencyLoan,
  resolveDistressWithTeamAssistance,
  settleDistressPayment,
} from '../engine/taxAndBankruptcyService';
import {
  acceptTradeOffer,
  createTradeOffer,
  placeAuctionBid,
  rejectOrCancelTradeOffer,
  settleActiveAuction,
  startCityAuction,
} from '../engine/tradeAndAuctionService';
import { GameRulesConfig, RoomRuntimeState } from '../engine/types';
import { logger } from '../lib/logger';
import { verifyToken } from '../middleware/auth';
import { roomRegistry } from '../services/roomRegistry';

export class BusinessEmpireSchema extends Schema {
  @type('string') roomCode: string = '';
  @type('string') status: string = 'WAITING';
  @type('number') currentRound: number = 1;
}

interface RoomJoinOptions {
  token?: string;
  roomId?: string;
  roomCode?: string;
  name?: string;
  userId?: string;
  username?: string;
  displayName?: string;
  asSpectator?: boolean;
  teamCode?: 'ALPHA' | 'OMEGA';
  rules?: Partial<GameRulesConfig>;
}

interface ClientAuthContext {
  userId: string;
  username: string;
  displayName: string;
}

function generateRoomCode(): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = '';
  for (let i = 0; i < 6; i++) {
    code += chars[Math.floor(Math.random() * chars.length)];
  }
  return code;
}

function decodePayload(raw: unknown): Record<string, any> {
  if (!raw) return {};
  if (raw instanceof Uint8Array || Buffer.isBuffer(raw)) {
    try {
      const text = Buffer.from(raw).toString('utf8');
      return JSON.parse(text) as Record<string, any>;
    } catch {
      return {};
    }
  }
  if (typeof raw === 'string') {
    try {
      return JSON.parse(raw) as Record<string, any>;
    } catch {
      return {};
    }
  }
  if (typeof raw === 'object') {
    return raw as Record<string, any>;
  }
  return {};
}

export class BusinessEmpireRoom extends Room<BusinessEmpireSchema> {
  private runtime!: RoomRuntimeState;
  private clientToUserId = new Map<string, string>();
  private rateCounters = new Map<string, { count: number; resetAt: number }>();

  async onAuth(_client: Client, options: RoomJoinOptions): Promise<ClientAuthContext> {
    if (options.token) {
      const verified = await verifyToken(options.token);
      if (verified) {
        return {
          userId: verified.id,
          username: verified.username,
          displayName: options.displayName || verified.username,
        };
      }
      throw new Error('Unauthorized: Invalid authentication token');
    }

    // Allow explicit userId/username only in test/local dev mode when token isn't supplied
    if (process.env.NODE_ENV === 'production') {
      throw new Error('Authentication token required in production');
    }

    const userId = options.userId || uuid();
    const username = options.username || `Player_${userId.slice(0, 5)}`;
    return {
      userId,
      username,
      displayName: options.displayName || username,
    };
  }

  async onCreate(options: RoomJoinOptions): Promise<void> {
    this.setState(new BusinessEmpireSchema());
    this.autoDispose = false;

    const roomId = options.roomId || uuid();
    const recovered = await roomRegistry.recoverRoomSnapshot(roomId);

    if (recovered) {
      this.runtime = recovered;
    } else {
      const roomCode = (options.roomCode || generateRoomCode()).toUpperCase();
      const hostUserId = options.userId || uuid();
      this.runtime = createRoomRuntimeState({
        roomId,
        roomCode,
        name: options.name || `Empire Table ${roomCode}`,
        hostUserId,
        rules: options.rules,
      });
    }

    this.maxClients = Math.max(8, (this.runtime.rules.maxPlayers || 8) + 8); // Allow spectators
    this.state.roomCode = this.runtime.roomCode;
    this.state.status = this.runtime.status;
    this.state.currentRound = this.runtime.currentRound;

    await this.setMetadata({
      roomId: this.runtime.roomId,
      roomCode: this.runtime.roomCode,
      name: this.runtime.name,
      matchType: this.runtime.rules.matchType,
      isPrivate: this.runtime.rules.isPrivate,
      maxPlayers: this.runtime.rules.maxPlayers,
    });

    if (this.runtime.rules.isPrivate) {
      await this.setPrivate(true);
    }

    roomRegistry.registerRoom(this.runtime, this.roomId);

    // Server-authoritative simulation tick (1s) for turn timers & auction deadlines
    this.setSimulationInterval(() => this.onSimulationTick(), 1000);

    // Handle all room messages uniformly
    this.onMessage('*', (client, type, rawPayload) => {
      this.handleClientMessage(client, String(type), rawPayload);
    });

    logger.info({ roomId: this.runtime.roomId, roomCode: this.runtime.roomCode, colyseusId: this.roomId }, 'BusinessEmpireRoom created');
  }

  onJoin(client: Client, options: RoomJoinOptions, auth?: ClientAuthContext): void {
    const resolvedAuth: ClientAuthContext = auth ?? {
      userId: options.userId || uuid(),
      username: options.username || 'Player',
      displayName: options.displayName || options.username || 'Player',
    };
    this.clientToUserId.set(client.sessionId, resolvedAuth.userId);

    // Check if hostUserId was placeholder before first join
    if (Object.keys(this.runtime.players).length === 0 && !options.userId) {
      this.runtime.hostUserId = resolvedAuth.userId;
    }

    const res = addPlayerToRoom(this.runtime, {
      userId: resolvedAuth.userId,
      username: resolvedAuth.username,
      displayName: resolvedAuth.displayName,
      asSpectator: options.asSpectator,
      teamCode: options.teamCode,
    });

    if (!res.ok) {
      this.sendJson(client, 'action_error', { error: res.error });
      client.leave(4002);
      return;
    }

    this.broadcastState();
  }

  async onLeave(client: Client, consented: boolean): Promise<void> {
    const userId = this.clientToUserId.get(client.sessionId);
    if (!userId) return;

    const player = this.runtime.players[userId];
    if (player) {
      player.isConnected = false;
      this.broadcastState();
    }

    if (!consented && this.runtime.status === 'IN_PROGRESS') {
      try {
        // Reserve reconnection slot for 120 seconds
        const reconnectedClient = await this.allowReconnection(client, 120);
        this.clientToUserId.set(reconnectedClient.sessionId, userId);
        if (player) {
          player.isConnected = true;
          addFeed(this.runtime, `${player.displayName} reconnected to the match`, 'SYSTEM');
          this.broadcastState();
        }
        return;
      } catch {
        // Reconnection window expired
      }
    }

    this.clientToUserId.delete(client.sessionId);
  }

  onDispose(): void {
    if (this.runtime) {
      roomRegistry.unregisterRoom(this.runtime.roomCode, this.runtime.roomId);
    }
  }

  private onSimulationTick(): void {
    if (!this.runtime) return;
    const now = Date.now();
    let dirty = false;

    // 1. Check active auction deadline
    if (this.runtime.activeAuction && now >= this.runtime.activeAuction.endsAt) {
      settleActiveAuction(this.runtime);
      dirty = true;
    }

    // 2. Check turn timer expiration
    if (
      this.runtime.status === 'IN_PROGRESS' &&
      this.runtime.turn.activePlayerId &&
      !this.runtime.activeAuction &&
      this.runtime.turn.turnExpiresAt > 0 &&
      now >= this.runtime.turn.turnExpiresAt
    ) {
      const activeId = this.runtime.turn.activePlayerId;
      if (this.runtime.turn.phase === 'WAITING_FOR_ROLL' && this.runtime.rules.autoActionOnTimeout === 'AUTO_ROLL_AND_END') {
        rollDiceAndMove(this.runtime, activeId);
      }
      endTurn(this.runtime, activeId, true);
      addFeed(this.runtime, `Turn timer expired for ${this.runtime.players[activeId]?.displayName ?? 'player'}`, 'SYSTEM');
      dirty = true;
    }

    if (dirty) {
      this.syncSchemaAndBroadcast();
    }
  }

  private isRateLimited(userId: string): boolean {
    const now = Date.now();
    const entry = this.rateCounters.get(userId);
    if (!entry || now > entry.resetAt) {
      this.rateCounters.set(userId, { count: 1, resetAt: now + 5000 });
      return false;
    }
    entry.count += 1;
    return entry.count > 40;
  }

  private handleClientMessage(client: Client, type: string, rawPayload: unknown): void {
    const userId = this.clientToUserId.get(client.sessionId);
    if (!userId) return;
    if (this.isRateLimited(userId)) {
      this.sendJson(client, 'action_error', { type, error: 'Too many actions; please slow down.' });
      return;
    }

    const payload = decodePayload(rawPayload);

    // Idempotency protection against duplicate payments/bids
    const idempotencyKey = typeof payload.idempotencyKey === 'string' ? payload.idempotencyKey : null;
    if (idempotencyKey) {
      const cached = roomRegistry.checkIdempotency(`${this.runtime.roomId}:${userId}:${idempotencyKey}`);
      if (cached) {
        this.sendJson(client, 'action_result', cached as Record<string, unknown>);
        return;
      }
    }

    const result = this.dispatchAction(userId, type, payload);
    if (idempotencyKey && result.ok) {
      roomRegistry.storeIdempotency(`${this.runtime.roomId}:${userId}:${idempotencyKey}`, result);
    }

    if (!result.ok) {
      this.sendJson(client, 'action_error', { type, error: result.error });
      return;
    }

    this.sendJson(client, 'action_result', { type, ...result });
    this.syncSchemaAndBroadcast();

    if (this.runtime.status === 'COMPLETED' && this.runtime.matchResult) {
      void roomRegistry.persistMatchCompletion(this.runtime);
    }
  }

  private dispatchAction(
    userId: string,
    type: string,
    payload: Record<string, any>
  ): { ok: boolean; error?: string; data?: Record<string, unknown> } {
    const state = this.runtime;

    switch (type) {
      case 'request_state':
        return { ok: true };

      case 'player_ready': {
        const player = state.players[userId];
        if (!player) return { ok: false, error: 'Player not found' };
        player.isReady = Boolean(payload.isReady ?? !player.isReady);
        return { ok: true, data: { isReady: player.isReady } };
      }

      case 'select_team': {
        const parsed = z.object({ teamCode: z.enum(['ALPHA', 'OMEGA']) }).safeParse(payload);
        if (!parsed.success) return { ok: false, error: 'Invalid team code' };
        return selectPlayerTeam(state, userId, parsed.data.teamCode);
      }

      case 'update_rules': {
        if (userId !== state.hostUserId) return { ok: false, error: 'Only host can modify match settings' };
        if (state.status !== 'WAITING') return { ok: false, error: 'Cannot change settings after start' };
        Object.assign(state.rules, payload.rules ?? {});
        return { ok: true, data: { rules: state.rules } };
      }

      case 'start_match':
        return startMatch(state, userId);

      case 'roll_dice':
        return rollDiceAndMove(state, userId);

      case 'buy_city':
        return buyUnownedCity(state, userId, String(payload.citySlug || ''));

      case 'decline_city':
        return declineCityPurchase(state, userId, String(payload.citySlug || ''));

      case 'sell_city_bank':
        return sellCityToBank(state, userId, String(payload.citySlug || ''));

      case 'mortgage_city':
        return mortgageCity(state, userId, String(payload.citySlug || ''));

      case 'redeem_mortgage':
        return redeemMortgage(state, userId, String(payload.citySlug || ''));

      case 'build_infrastructure':
        return buildInfrastructure(
          state,
          userId,
          String(payload.citySlug || ''),
          String(payload.infrastructureCode || '')
        );

      case 'upgrade_infrastructure':
        return upgradeInfrastructure(
          state,
          userId,
          String(payload.citySlug || ''),
          String(payload.buildingId || '')
        );

      case 'demolish_infrastructure':
        return demolishInfrastructure(
          state,
          userId,
          String(payload.citySlug || ''),
          String(payload.buildingId || '')
        );

      case 'upgrade_city':
        return upgradeCityLevel(state, userId, String(payload.citySlug || ''));

      case 'downgrade_city':
        return downgradeCityLevel(state, userId, String(payload.citySlug || ''));

      case 'travel_choose_tile':
        return charterTravelToTile(state, userId, Number(payload.tileIndex));

      case 'bank_deposit':
        return depositToBank(state, userId, Number(payload.amount));

      case 'bank_withdraw':
        return withdrawFromBank(state, userId, Number(payload.amount));

      case 'bank_take_loan':
        return takeLoan(
          state,
          userId,
          Number(payload.amount),
          Number(payload.repaymentRounds || 6),
          Array.isArray(payload.collateralCitySlugs) ? payload.collateralCitySlugs : []
        );

      case 'bank_repay_loan':
        return repayLoan(state, userId, String(payload.loanId || ''), payload.amount ? Number(payload.amount) : undefined);

      case 'stock_order':
        return placeStockOrder(
          state,
          userId,
          String(payload.ticker || ''),
          payload.side === 'SELL' ? 'SELL' : 'BUY',
          payload.orderType === 'LIMIT' ? 'LIMIT' : 'MARKET',
          Number(payload.quantity),
          payload.limitPrice ? Number(payload.limitPrice) : undefined
        );

      case 'exchange_currency':
        return exchangeCurrency(
          state,
          userId,
          String(payload.fromCurrency || 'BC'),
          String(payload.toCurrency || 'USD'),
          Number(payload.amount)
        );

      case 'trade_create':
        return createTradeOffer(
          state,
          userId,
          String(payload.recipientId || ''),
          Array.isArray(payload.offeredItems) ? payload.offeredItems : [],
          Array.isArray(payload.requestedItems) ? payload.requestedItems : [],
          typeof payload.message === 'string' ? payload.message : undefined,
          typeof payload.parentOfferId === 'string' ? payload.parentOfferId : undefined
        );

      case 'trade_accept':
        return acceptTradeOffer(state, userId, String(payload.offerId || ''));

      case 'trade_reject':
        return rejectOrCancelTradeOffer(state, userId, String(payload.offerId || ''), 'REJECT');

      case 'trade_cancel':
        return rejectOrCancelTradeOffer(state, userId, String(payload.offerId || ''), 'CANCEL');

      case 'auction_start':
        return startCityAuction(
          state,
          String(payload.citySlug || ''),
          'PLAYER_INITIATED',
          userId,
          payload.startingBid ? Number(payload.startingBid) : undefined
        );

      case 'auction_bid':
        return placeAuctionBid(state, userId, Number(payload.amount));

      case 'distress_emergency_loan':
        return resolveDistressWithEmergencyLoan(state, userId);

      case 'distress_team_assist':
        return resolveDistressWithTeamAssistance(state, userId);

      case 'distress_settle':
        return settleDistressPayment(state, userId);

      case 'declare_bankruptcy':
        return declareBankruptcy(state, userId);

      case 'chat_message': {
        const content = String(payload.content || '').trim().slice(0, 400);
        if (!content) return { ok: false, error: 'Empty message' };
        const player = state.players[userId];
        const channel = payload.channel === 'TEAM' ? 'TEAM' : 'GLOBAL';
        state.chat.push({
          id: uuid(),
          userId,
          senderName: player?.displayName ?? 'Spectator',
          channel,
          teamCode: channel === 'TEAM' ? player?.teamCode ?? null : null,
          content,
          timestamp: Date.now(),
        });
        if (state.chat.length > 200) state.chat.shift();
        return { ok: true };
      }

      case 'end_turn':
        return endTurn(state, userId, false);

      default:
        return { ok: false, error: `Unknown action type: ${type}` };
    }
  }

  private syncSchemaAndBroadcast(): void {
    this.state.roomCode = this.runtime.roomCode;
    this.state.status = this.runtime.status;
    this.state.currentRound = this.runtime.currentRound;
    void roomRegistry.cacheRoomSnapshot(this.runtime, this.roomId);
    this.broadcastState();
  }

  private broadcastState(): void {
    const bytes = Buffer.from(JSON.stringify(this.runtime), 'utf8');
    for (const client of this.clients) {
      client.sendBytes('state_sync', bytes);
    }
  }

  private sendJson(client: Client, type: string, data: Record<string, unknown>): void {
    client.sendBytes(type, Buffer.from(JSON.stringify(data), 'utf8'));
  }
}

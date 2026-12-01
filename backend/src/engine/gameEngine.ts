import { randomInt } from 'crypto';
import { v4 as uuid } from 'uuid';
import {
  BOARD_LAYOUT_48,
  CITIES_CATALOG,
  CURRENCY_RATES_SEED,
  ECONOMIC_EVENTS_SEED,
  STOCK_COMPANIES_SEED,
} from '../config/catalog';
import { settleRoundBankingInterest } from './bankingService';
import { processRoundCityRevenueAndConstruction } from './cityService';
import { updateDynamicCurrencyRates } from './currencyService';
import {
  addFeed,
  applyGlobalEconomicEvent,
  calculateCityRentBreakdown,
  createInitialEconomyState,
  evaluateWinningConditions,
  recalculateAllNetWorths,
  recordLedger,
  roundMoney,
} from './economyEngine';
import { processRoundStockMarketAndDividends } from './stockMarketService';
import { calculatePlayerPeriodicTax, chargeObligationOrEnterDistress } from './taxAndBankruptcyService';
import { expireOldTrades, startCityAuction } from './tradeAndAuctionService';
import {
  BoardTileRuntime,
  CityRuntimeState,
  DEFAULT_GAME_RULES,
  GameRulesConfig,
  PlayerRuntimeState,
  RoomRuntimeState,
} from './types';

const TOKEN_COLORS = [
  '#2563EB', // Royal Blue
  '#DC2626', // Crimson
  '#059669', // Emerald
  '#D97706', // Amber
  '#7C3AED', // Violet
  '#DB2777', // Magenta
  '#0891B2', // Cyan
  '#4F46E5', // Indigo
];

const TOKEN_ICONS = ['crown', 'rocket', 'diamond', 'anchor', 'compass', 'star', 'bolt', 'shield'];

export function createRoomRuntimeState(params: {
  roomId: string;
  roomCode: string;
  name: string;
  hostUserId: string;
  rules?: Partial<GameRulesConfig>;
  customCities?: typeof CITIES_CATALOG;
}): RoomRuntimeState {
  const rules: GameRulesConfig = { ...DEFAULT_GAME_RULES, ...(params.rules ?? {}) };
  const cityCatalog = params.customCities ?? CITIES_CATALOG;
  const cityBySlug = new Map(cityCatalog.map((c) => [c.slug, c]));

  // Build 48-tile board; if host customized enabledCitySlugs, map them onto city slots
  const customSlugs = rules.enabledCitySlugs?.filter((s) => cityBySlug.has(s)) ?? [];
  let customIdx = 0;

  const boardTiles: BoardTileRuntime[] = [];
  const cities: Record<string, CityRuntimeState> = {};

  for (const tile of BOARD_LAYOUT_48) {
    if (tile.tileType === 'CITY') {
      const slug =
        customSlugs.length > 0
          ? customSlugs[customIdx++ % customSlugs.length]
          : tile.citySlug!;
      const c = cityBySlug.get(slug) ?? cityCatalog[0];
      boardTiles.push({
        tileIndex: tile.tileIndex,
        side: tile.side,
        positionOnSide: tile.positionOnSide,
        isCorner: tile.isCorner,
        tileType: 'CITY',
        label: c.name,
        subtitle: c.country,
        colorHex: c.colorHex,
        citySlug: c.slug,
      });

      if (!cities[c.slug]) {
        cities[c.slug] = {
          id: uuid(),
          slug: c.slug,
          name: c.name,
          country: c.country,
          continent: c.continent,
          regionGroup: c.regionGroup,
          imageKey: c.imageKey,
          colorHex: c.colorHex,
          tileIndex: tile.tileIndex,
          priceTier: c.priceTier,
          purchasePrice: c.purchasePrice,
          baseRent: c.baseRent,
          baseDevelopmentRevenue: c.baseDevelopmentRevenue,
          developmentCost: c.developmentCost,
          economicDemand: c.economicDemand,
          riskScore: c.riskScore,
          marketValuation: c.marketValuation,
          ownerId: null,
          ownershipState: 'UNOWNED',
          developmentLevel: 0,
          buildings: [],
          mortgagePrincipal: 0,
          mortgageRedemptionAmount: 0,
          accumulatedRevenue: 0,
          developmentHistory: [],
        };
      }
    } else {
      boardTiles.push({
        tileIndex: tile.tileIndex,
        side: tile.side,
        positionOnSide: tile.positionOnSide,
        isCorner: tile.isCorner,
        tileType: tile.tileType,
        label: tile.label,
        subtitle: tile.subtitle,
        colorHex: tile.colorHex,
      });
    }
  }

  const stocks: RoomRuntimeState['stocks'] = {};
  for (const s of STOCK_COMPANIES_SEED) {
    stocks[s.ticker] = {
      ticker: s.ticker,
      name: s.name,
      sector: s.sector,
      description: s.description,
      basePrice: s.basePrice,
      currentPrice: s.currentPrice,
      totalShares: s.totalShares,
      availableShares: s.totalShares,
      dividendYield: s.dividendYield,
      volatility: s.volatility,
      maxMovePercent: s.maxMovePercent,
      priceHistory: [s.currentPrice],
    };
  }

  const currencyRates: RoomRuntimeState['currencyRates'] = {};
  for (const r of CURRENCY_RATES_SEED) {
    currencyRates[r.currencyCode] = { ...r };
  }

  const teams: RoomRuntimeState['teams'] = {};
  if (rules.matchType === 'TEAM_BATTLE' || rules.teamSize > 0) {
    teams.ALPHA = {
      code: 'ALPHA',
      name: 'Team Alpha',
      colorHex: '#2563EB',
      sharedTreasury: 0,
      combinedScore: 0,
      playerIds: [],
    };
    teams.OMEGA = {
      code: 'OMEGA',
      name: 'Team Omega',
      colorHex: '#DC2626',
      sharedTreasury: 0,
      combinedScore: 0,
      playerIds: [],
    };
  }

  return {
    roomId: params.roomId,
    roomCode: params.roomCode,
    name: params.name,
    hostUserId: params.hostUserId,
    status: 'WAITING',
    rules,
    currentRound: 1,
    turnOrder: [],
    turn: {
      turnNumber: 0,
      activePlayerId: null,
      phase: 'WAITING_FOR_ROLL',
      lastDice: [],
      isDoubles: false,
      canRollAgain: false,
      turnStartedAt: 0,
      turnExpiresAt: 0,
    },
    economy: createInitialEconomyState(),
    boardTiles,
    cities,
    players: {},
    teams,
    stocks,
    stockOrders: [],
    currencyRates,
    tradeOffers: {},
    activeAuction: null,
    auctionHistory: [],
    pendingDecision: null,
    ledger: [],
    feed: [
      {
        id: uuid(),
        round: 1,
        message: `Match room "${params.name}" created. Waiting for players.`,
        category: 'SYSTEM',
        timestamp: Date.now(),
      },
    ],
    chat: [],
    matchResult: null,
  };
}

export function addPlayerToRoom(
  state: RoomRuntimeState,
  params: {
    userId: string;
    username: string;
    displayName: string;
    avatarUrl?: string;
    asSpectator?: boolean;
    teamCode?: 'ALPHA' | 'OMEGA';
  }
): { ok: boolean; error?: string; player?: PlayerRuntimeState } {
  const existing = state.players[params.userId];
  if (existing) {
    existing.isConnected = true;
    return { ok: true, player: existing };
  }

  const activePlayers = Object.values(state.players).filter((p) => !p.isSpectator);
  if (params.asSpectator) {
    if (!state.rules.allowSpectators) return { ok: false, error: 'Spectators are not allowed' };
  } else {
    if (state.status !== 'WAITING') return { ok: false, error: 'Match has already started' };
    if (activePlayers.length >= state.rules.maxPlayers) {
      return { ok: false, error: `Room is full (${state.rules.maxPlayers} players max)` };
    }
  }

  const seatIndex = params.asSpectator ? -1 : activePlayers.length;
  let teamCode: 'ALPHA' | 'OMEGA' | null = null;
  if (!params.asSpectator && Object.keys(state.teams).length > 0) {
    const alphaCount = state.teams.ALPHA?.playerIds.length ?? 0;
    const omegaCount = state.teams.OMEGA?.playerIds.length ?? 0;
    teamCode = params.teamCode ?? (alphaCount <= omegaCount ? 'ALPHA' : 'OMEGA');
    state.teams[teamCode].playerIds.push(params.userId);
  }

  const player: PlayerRuntimeState = {
    userId: params.userId,
    username: params.username,
    displayName: params.displayName,
    avatarUrl: params.avatarUrl,
    seatIndex,
    teamCode,
    tokenColor: TOKEN_COLORS[Math.max(0, seatIndex) % TOKEN_COLORS.length],
    tokenIcon: TOKEN_ICONS[Math.max(0, seatIndex) % TOKEN_ICONS.length],
    boardPosition: 0,
    cash: params.asSpectator ? 0 : state.rules.startingCash,
    reservedCash: 0,
    currencyBalances: {},
    bankDeposit: 0,
    bankInterestAccrued: 0,
    shareHoldings: {},
    loans: [],
    creditRating: 'A',
    receivables: 0,
    isReady: params.userId === state.hostUserId,
    isConnected: true,
    isSpectator: Boolean(params.asSpectator),
    isBankrupt: false,
    isRestricted: false,
    restrictedTurns: 0,
    consecutiveDoubles: 0,
    inFinancialDistress: false,
    distressAmountOwed: 0,
    distressCreditorId: null,
    netWorth: params.asSpectator ? 0 : state.rules.startingCash,
  };

  state.players[params.userId] = player;
  if (!player.isSpectator) {
    state.turnOrder.push(params.userId);
    addFeed(state, `${player.displayName} joined the match (Seat ${seatIndex + 1})`, 'SYSTEM');
  }

  recalculateAllNetWorths(state);
  return { ok: true, player };
}

export function selectPlayerTeam(
  state: RoomRuntimeState,
  userId: string,
  teamCode: 'ALPHA' | 'OMEGA'
): { ok: boolean; error?: string } {
  if (state.status !== 'WAITING') return { ok: false, error: 'Cannot switch teams after match start' };
  const player = state.players[userId];
  const targetTeam = state.teams[teamCode];
  if (!player || !targetTeam) return { ok: false, error: 'Player or team not found' };

  const maxPerTeam = state.rules.teamSize > 0 ? state.rules.teamSize : Math.ceil(state.rules.maxPlayers / 2);
  if (targetTeam.playerIds.length >= maxPerTeam && player.teamCode !== teamCode) {
    return { ok: false, error: `${targetTeam.name} is full` };
  }

  if (player.teamCode && state.teams[player.teamCode]) {
    state.teams[player.teamCode].playerIds = state.teams[player.teamCode].playerIds.filter((id) => id !== userId);
  }
  player.teamCode = teamCode;
  if (!targetTeam.playerIds.includes(userId)) {
    targetTeam.playerIds.push(userId);
  }
  return { ok: true };
}

export function startMatch(state: RoomRuntimeState, requesterId: string): { ok: boolean; error?: string } {
  if (requesterId !== state.hostUserId) return { ok: false, error: 'Only the host can start the match' };
  if (state.status !== 'WAITING') return { ok: false, error: 'Match is not in waiting state' };

  const activePlayers = state.turnOrder.map((id) => state.players[id]).filter(Boolean);
  if (activePlayers.length < 2) return { ok: false, error: 'At least 2 players are required to start' };

  if (Object.keys(state.teams).length > 0) {
    const alphaCount = state.teams.ALPHA.playerIds.length;
    const omegaCount = state.teams.OMEGA.playerIds.length;
    if (alphaCount === 0 || omegaCount === 0) {
      return { ok: false, error: 'Both Team Alpha and Team Omega must have at least 1 player' };
    }
  }

  state.status = 'IN_PROGRESS';
  state.currentRound = 1;
  const now = Date.now();
  state.turn = {
    turnNumber: 1,
    activePlayerId: state.turnOrder[0],
    phase: 'WAITING_FOR_ROLL',
    lastDice: [],
    isDoubles: false,
    canRollAgain: false,
    turnStartedAt: now,
    turnExpiresAt: now + state.rules.turnTimerSeconds * 1000,
  };

  addFeed(
    state,
    `Match started! Round 1 begins — ${state.players[state.turnOrder[0]].displayName}'s turn.`,
    'SYSTEM'
  );
  recalculateAllNetWorths(state);
  return { ok: true };
}

export function rollDiceAndMove(
  state: RoomRuntimeState,
  playerId: string,
  forcedDice?: number[]
): { ok: boolean; error?: string; data?: Record<string, unknown> } {
  if (state.status !== 'IN_PROGRESS') return { ok: false, error: 'Match is not in progress' };
  if (state.turn.activePlayerId !== playerId) return { ok: false, error: 'Not your turn' };
  if (state.turn.phase !== 'WAITING_FOR_ROLL') {
    return { ok: false, error: `Cannot roll dice during phase ${state.turn.phase}` };
  }

  const player = state.players[playerId];
  if (!player || player.isBankrupt) return { ok: false, error: 'Player cannot act' };

  // Handle restricted turn (Audit Zone)
  if (player.isRestricted && player.restrictedTurns > 0) {
    player.restrictedTurns -= 1;
    if (player.restrictedTurns === 0) player.isRestricted = false;
    state.turn.phase = 'ROLLED_ACTION';
    addFeed(state, `${player.displayName} served a regulatory audit turn.`, 'EVENT');
    return { ok: true, data: { restrictedSkip: true, dice: [], movedTo: player.boardPosition } };
  }

  // Server-authoritative cryptographic dice roll
  const dice: number[] =
    forcedDice && forcedDice.length === state.rules.diceCount
      ? forcedDice
      : Array.from({ length: state.rules.diceCount }, () => randomInt(1, state.rules.diceSides + 1));

  const totalRoll = dice.reduce((s, d) => s + d, 0);
  const isDoubles = dice.length >= 2 && dice.every((d) => d === dice[0]);

  state.turn.lastDice = dice;
  state.turn.isDoubles = isDoubles;

  if (isDoubles) {
    player.consecutiveDoubles += 1;
    if (player.consecutiveDoubles >= state.rules.consecutiveDoublesLimit) {
      player.consecutiveDoubles = 0;
      player.boardPosition = 12; // Audit Zone corner
      player.isRestricted = true;
      player.restrictedTurns = 1;
      state.turn.canRollAgain = false;
      state.turn.phase = 'ROLLED_ACTION';
      const penalty = state.rules.doublesPenaltyAmount;
      addFeed(
        state,
        `${player.displayName} rolled ${state.rules.consecutiveDoublesLimit} consecutive doubles! Sent to Audit Zone & fined $${penalty.toLocaleString()}`,
        'EVENT'
      );
      chargeObligationOrEnterDistress(state, playerId, penalty, null, 'REGULATORY_FINE', 'Consecutive doubles penalty');
      return {
        ok: true,
        data: { dice, isDoubles: true, threeDoublesPenalty: true, movedTo: 12 },
      };
    }
    state.turn.canRollAgain = true;
  } else {
    player.consecutiveDoubles = 0;
    state.turn.canRollAgain = false;
  }

  const startPos = player.boardPosition;
  const rawNext = startPos + totalRoll;
  const passedStart = rawNext >= 48;
  const endPos = rawNext % 48;
  player.boardPosition = endPos;

  if (passedStart) {
    const bonus = state.rules.startingBonus;
    player.cash = roundMoney(player.cash + bonus);
    recordLedger(state, {
      playerId,
      category: 'START_BONUS',
      direction: 'CREDIT',
      amount: bonus,
      currencyCode: state.rules.defaultCurrency,
      balanceAfter: player.cash,
      description: `Passed Global HQ (Start) — collected $${bonus.toLocaleString()}`,
    });
    addFeed(state, `${player.displayName} passed Global HQ and collected $${bonus.toLocaleString()}`, 'SYSTEM');
  }

  state.turn.phase = 'ROLLED_ACTION';
  const tile = state.boardTiles[endPos];
  const resolution = resolveLandedTile(state, playerId, endPos);

  recalculateAllNetWorths(state);

  return {
    ok: true,
    data: {
      dice,
      totalRoll,
      isDoubles,
      canRollAgain: state.turn.canRollAgain,
      startPos,
      endPos,
      passedStart,
      tile,
      resolution,
    },
  };
}

function resolveLandedTile(
  state: RoomRuntimeState,
  playerId: string,
  tileIndex: number
): Record<string, unknown> {
  const player = state.players[playerId];
  const tile = state.boardTiles[tileIndex];
  if (!player || !tile) return {};

  switch (tile.tileType) {
    case 'START': {
      return { type: 'START', message: 'Landed on Global HQ!' };
    }
    case 'CITY': {
      const city = tile.citySlug ? state.cities[tile.citySlug] : undefined;
      if (!city) return { type: 'EMPTY' };

      if (city.ownerId === null && city.ownershipState === 'UNOWNED') {
        state.pendingDecision = {
          type: 'BUY_OR_AUCTION_CITY',
          playerId,
          citySlug: city.slug,
        };
        return {
          type: 'UNOWNED_CITY',
          citySlug: city.slug,
          cityName: city.name,
          purchasePrice: city.purchasePrice,
        };
      }

      if (city.ownerId === playerId) {
        return { type: 'OWN_CITY', citySlug: city.slug, cityName: city.name };
      }

      const owner = city.ownerId ? state.players[city.ownerId] : null;
      // Team members don't charge each other rent in Team Battle unless rules specify otherwise
      if (owner && player.teamCode && owner.teamCode === player.teamCode) {
        return { type: 'TEAMMATE_CITY', citySlug: city.slug, ownerName: owner.displayName };
      }

      const rentBreakdown = calculateCityRentBreakdown(state, city);
      if (rentBreakdown.totalRent > 0 && owner) {
        const res = chargeObligationOrEnterDistress(
          state,
          playerId,
          rentBreakdown.totalRent,
          owner.userId,
          'CITY_RENT',
          `Rent paid to ${owner.displayName} for ${city.name}`
        );
        addFeed(
          state,
          `${player.displayName} landed on ${city.name} and ${res.paid ? 'paid' : 'owes'} $${rentBreakdown.totalRent.toLocaleString()} rent to ${owner.displayName}`,
          'RENT'
        );
        const { breakdown: _bd, ...rest } = res;
        return {
          type: 'PAY_RENT',
          citySlug: city.slug,
          ownerId: owner.userId,
          ownerName: owner.displayName,
          breakdown: rentBreakdown,
          ...rest,
        };
      }
      return { type: 'MORTGAGED_CITY', citySlug: city.slug };
    }

    case 'TAX': {
      const tax = calculatePlayerPeriodicTax(state, playerId);
      const minTax = Math.max(5000, tax.totalTax);
      const res = chargeObligationOrEnterDistress(
        state,
        playerId,
        minTax,
        null,
        'TAX_PAYMENT',
        `Paid ${tile.label} ($${minTax.toLocaleString()})`
      );
      addFeed(state, `${player.displayName} assessed $${minTax.toLocaleString()} at ${tile.label}`, 'TAX');
      const { breakdown: _bd, ...rest } = res;
      return { type: 'TAX', amount: minTax, breakdown: tax, ...rest };
    }

    case 'BANK': {
      const bonus = roundMoney(player.bankDeposit * 0.02 + 2500);
      player.cash = roundMoney(player.cash + bonus);
      recordLedger(state, {
        playerId,
        category: 'BANK_REBATE',
        direction: 'CREDIT',
        amount: bonus,
        currencyCode: state.rules.defaultCurrency,
        balanceAfter: player.cash,
        description: 'World Bank Executive Rebate',
      });
      addFeed(state, `${player.displayName} visited World Bank and received $${bonus.toLocaleString()} rebate`, 'BANK');
      return { type: 'BANK', bonus };
    }

    case 'AUCTION': {
      const unowned = Object.values(state.cities).filter((c) => c.ownerId === null && c.ownershipState === 'UNOWNED');
      if (unowned.length > 0 && state.rules.auctionsEnabled) {
        const target = unowned[randomInt(0, unowned.length)];
        startCityAuction(state, target.slug, 'CITY', null);
        return { type: 'AUCTION_STARTED', citySlug: target.slug, cityName: target.name };
      }
      return { type: 'AUCTION_NONE' };
    }

    case 'GLOBAL_EVENT': {
      if (state.rules.globalEventsEnabled) {
        const ev = applyGlobalEconomicEvent(state);
        return { type: 'GLOBAL_EVENT', event: ev };
      }
      return { type: 'GLOBAL_EVENT_DISABLED' };
    }

    case 'CHANCE':
    case 'BUSINESS_OPPORTUNITY': {
      const pool = ECONOMIC_EVENTS_SEED.filter((e) => !e.isGlobal);
      const card = pool[randomInt(0, pool.length)];
      const effects = card.effectsJson as Record<string, any>;
      if (typeof effects.cashDelta === 'number') {
        if (effects.cashDelta >= 0) {
          player.cash = roundMoney(player.cash + effects.cashDelta);
          recordLedger(state, {
            playerId,
            category: 'EVENT_CARD',
            direction: 'CREDIT',
            amount: effects.cashDelta,
            currencyCode: state.rules.defaultCurrency,
            balanceAfter: player.cash,
            description: `${card.title}: ${card.description}`,
          });
        } else {
          chargeObligationOrEnterDistress(
            state,
            playerId,
            Math.abs(effects.cashDelta),
            null,
            'EVENT_CARD_FEE',
            `${card.title}: ${card.description}`
          );
        }
      }
      if (typeof effects.moveToTile === 'number') {
        player.boardPosition = effects.moveToTile;
        if (effects.collectStartBonus) {
          player.cash = roundMoney(player.cash + state.rules.startingBonus);
        }
      }
      addFeed(state, `${player.displayName} drew "${card.title}": ${card.description}`, 'EVENT');
      return { type: 'EVENT_CARD', card };
    }

    case 'FREE_PARKING': {
      const dividend = 8000;
      player.cash = roundMoney(player.cash + dividend);
      recordLedger(state, {
        playerId,
        category: 'SUMMIT_DIVIDEND',
        direction: 'CREDIT',
        amount: dividend,
        currencyCode: state.rules.defaultCurrency,
        balanceAfter: player.cash,
        description: 'Global Summit Dividend',
      });
      addFeed(state, `${player.displayName} attended Global Summit and collected $${dividend.toLocaleString()}`, 'EVENT');
      return { type: 'FREE_PARKING', dividend };
    }

    case 'RESTRICTED': {
      player.isRestricted = true;
      player.restrictedTurns = 1;
      addFeed(state, `${player.displayName} entered Regulatory Audit Zone (1 turn pause)`, 'EVENT');
      return { type: 'RESTRICTED', turns: 1 };
    }

    case 'TRAVEL': {
      state.pendingDecision = { type: 'TRAVEL_CHOICE', playerId };
      return { type: 'TRAVEL_CHOICE' };
    }

    case 'CITY_BONUS': {
      const owned = Object.values(state.cities).filter((c) => c.ownerId === playerId);
      if (owned.length > 0) {
        const target = owned[0];
        target.marketValuation = roundMoney(target.marketValuation * 1.1);
        addFeed(state, `Development Grant boosted ${target.name} valuation by 10%!`, 'DEVELOPMENT');
        return { type: 'CITY_BONUS', citySlug: target.slug };
      }
      const grant = 10000;
      player.cash = roundMoney(player.cash + grant);
      return { type: 'CITY_BONUS_CASH', grant };
    }

    case 'MARKET_EXCHANGE': {
      state.economy.marketIndex = Math.min(200, roundMoney(state.economy.marketIndex + 2));
      addFeed(state, `${player.displayName} visited Stock & FX Exchange (Market Index +2)`, 'STOCK');
      return { type: 'MARKET_EXCHANGE', marketIndex: state.economy.marketIndex };
    }

    default:
      return { type: tile.tileType };
  }
}

export function declineCityPurchase(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): { ok: boolean; error?: string; auctionStarted?: boolean } {
  if (
    state.pendingDecision?.type !== 'BUY_OR_AUCTION_CITY' ||
    state.pendingDecision.playerId !== playerId ||
    state.pendingDecision.citySlug !== citySlug
  ) {
    return { ok: false, error: 'No pending city decision for this city' };
  }

  state.pendingDecision = null;
  if (state.rules.auctionsEnabled) {
    const res = startCityAuction(state, citySlug, 'CITY', null);
    return { ok: true, auctionStarted: res.ok };
  }
  return { ok: true, auctionStarted: false };
}

export function charterTravelToTile(
  state: RoomRuntimeState,
  playerId: string,
  targetTileIndex: number
): { ok: boolean; error?: string; resolution?: Record<string, unknown> } {
  if (state.pendingDecision?.type !== 'TRAVEL_CHOICE' || state.pendingDecision.playerId !== playerId) {
    return { ok: false, error: 'No pending travel decision' };
  }
  if (targetTileIndex < 0 || targetTileIndex >= 48) {
    return { ok: false, error: 'Invalid tile index' };
  }

  const player = state.players[playerId];
  state.pendingDecision = null;
  const passedStart = targetTileIndex < player.boardPosition;
  player.boardPosition = targetTileIndex;
  if (passedStart) {
    player.cash = roundMoney(player.cash + state.rules.startingBonus);
  }
  const resolution = resolveLandedTile(state, playerId, targetTileIndex);
  recalculateAllNetWorths(state);
  return { ok: true, resolution };
}

export function endTurn(
  state: RoomRuntimeState,
  playerId: string,
  isTimeout = false
): { ok: boolean; error?: string; roundCompleted?: boolean; matchCompleted?: boolean } {
  if (state.status !== 'IN_PROGRESS') return { ok: false, error: 'Match is not in progress' };
  if (state.turn.activePlayerId !== playerId) return { ok: false, error: 'Not your turn' };
  if (state.activeAuction && !isTimeout) {
    return { ok: false, error: 'Wait for the active auction to finish before ending your turn' };
  }
  if (state.players[playerId]?.inFinancialDistress && !isTimeout) {
    return { ok: false, error: 'Resolve financial distress or declare bankruptcy before ending your turn' };
  }

  // Clear any unacted pending decision cleanly on end turn/timeout
  if (state.pendingDecision?.playerId === playerId) {
    if (state.pendingDecision.type === 'BUY_OR_AUCTION_CITY' && state.pendingDecision.citySlug && state.rules.auctionsEnabled) {
      startCityAuction(state, state.pendingDecision.citySlug, 'CITY', null);
      if (!isTimeout) {
        return { ok: false, error: 'Declined city entered auction; resolve auction first' };
      }
    }
    state.pendingDecision = null;
  }

  // If player rolled doubles and can roll again (and not timed out)
  if (state.turn.canRollAgain && !isTimeout && !state.players[playerId]?.isBankrupt) {
    state.turn.canRollAgain = false;
    state.turn.phase = 'WAITING_FOR_ROLL';
    state.turn.turnStartedAt = Date.now();
    state.turn.turnExpiresAt = Date.now() + state.rules.turnTimerSeconds * 1000;
    addFeed(state, `${state.players[playerId].displayName} gets a bonus doubles roll!`, 'SYSTEM');
    return { ok: true, roundCompleted: false, matchCompleted: false };
  }

  expireOldTrades(state);

  // Advance to next non-bankrupt player
  const currentIdx = state.turnOrder.indexOf(playerId);
  let nextIdx = (currentIdx + 1) % state.turnOrder.length;
  let wrappedRound = nextIdx <= currentIdx;
  let guard = 0;

  while (guard < state.turnOrder.length) {
    const candidateId = state.turnOrder[nextIdx];
    const candidate = state.players[candidateId];
    if (candidate && !candidate.isBankrupt) {
      break;
    }
    nextIdx = (nextIdx + 1) % state.turnOrder.length;
    if (nextIdx === 0) wrappedRound = true;
    guard += 1;
  }

  let roundCompleted = false;
  if (wrappedRound) {
    roundCompleted = true;
    processRoundCityRevenueAndConstruction(state);
    settleRoundBankingInterest(state);
    processRoundStockMarketAndDividends(state);
    updateDynamicCurrencyRates(state);

    if (state.rules.globalEventsEnabled && state.currentRound % 4 === 0) {
      applyGlobalEconomicEvent(state);
    }

    state.currentRound += 1;
    addFeed(state, `Round ${state.currentRound - 1} completed! Round ${state.currentRound} begins.`, 'SYSTEM');
  }

  // Check winning conditions
  const result = evaluateWinningConditions(state);
  if (result) {
    state.status = 'COMPLETED';
    state.turn.phase = 'MATCH_OVER';
    state.turn.activePlayerId = null;
    state.matchResult = result;
    addFeed(state, `Match complete! Winner(s) determined.`, 'SYSTEM');
    return { ok: true, roundCompleted, matchCompleted: true };
  }

  const nextPlayerId = state.turnOrder[nextIdx];
  const now = Date.now();
  state.turn = {
    turnNumber: state.turn.turnNumber + 1,
    activePlayerId: nextPlayerId,
    phase: 'WAITING_FOR_ROLL',
    lastDice: [],
    isDoubles: false,
    canRollAgain: false,
    turnStartedAt: now,
    turnExpiresAt: now + state.rules.turnTimerSeconds * 1000,
  };

  return { ok: true, roundCompleted, matchCompleted: false };
}

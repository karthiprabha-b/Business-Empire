import { v4 as uuid } from 'uuid';
import { ECONOMIC_EVENTS_SEED } from '../config/catalog';
import {
  CityRuntimeState,
  EconomicCondition,
  EconomyState,
  LedgerEntryRuntime,
  MatchResultSummary,
  PlayerRuntimeState,
  RoomRuntimeState,
} from './types';

export function createInitialEconomyState(): EconomyState {
  return {
    condition: 'STABLE_MARKET',
    marketIndex: 100.0,
    inflationRate: 0.02,
    interestRateModifier: 0.0,
    tourismDemand: 1.0,
    industrialDemand: 1.0,
    constructionCostMultiplier: 1.0,
    operatingCostMultiplier: 1.0,
    rentMultiplier: 1.0,
    demandMultiplier: 1.0,
    sectorBoosts: {},
    buildingBoosts: {},
    latestEventTitle: 'Markets Open',
    latestEventDescription: 'Global markets open under stable macroeconomic conditions.',
  };
}

export function roundMoney(amount: number): number {
  return Math.round(amount * 100) / 100;
}

export function recordLedger(
  state: RoomRuntimeState,
  entry: Omit<LedgerEntryRuntime, 'id' | 'timestamp' | 'round'>
): void {
  state.ledger.push({
    ...entry,
    id: uuid(),
    round: state.currentRound,
    timestamp: Date.now(),
  });
  if (state.ledger.length > 1000) {
    state.ledger.shift();
  }
}

export function addFeed(
  state: RoomRuntimeState,
  message: string,
  category = 'GENERAL'
): void {
  state.feed.unshift({
    id: uuid(),
    round: state.currentRound,
    message,
    category,
    timestamp: Date.now(),
  });
  if (state.feed.length > 200) {
    state.feed.pop();
  }
}

export function countOwnedRegionCities(
  state: RoomRuntimeState,
  ownerId: string,
  regionGroup: string
): { ownedInRegion: number; totalInRegion: number } {
  const cities = Object.values(state.cities).filter((c) => c.regionGroup === regionGroup);
  const ownedInRegion = cities.filter((c) => c.ownerId === ownerId).length;
  return { ownedInRegion, totalInRegion: cities.length };
}

export function calculateCityRevenueBreakdown(
  state: RoomRuntimeState,
  city: CityRuntimeState
): {
  baseRevenue: number;
  buildingRevenue: number;
  tourismRevenue: number;
  businessRevenue: number;
  maintenanceCost: number;
  demandMultiplier: number;
  economicMultiplier: number;
  regionalBonusMultiplier: number;
  netRevenue: number;
} {
  if (city.ownershipState === 'MORTGAGED' || !city.ownerId) {
    return {
      baseRevenue: 0,
      buildingRevenue: 0,
      tourismRevenue: 0,
      businessRevenue: 0,
      maintenanceCost: 0,
      demandMultiplier: 1,
      economicMultiplier: 1,
      regionalBonusMultiplier: 1,
      netRevenue: 0,
    };
  }

  const baseRevenue = city.baseDevelopmentRevenue * (1 + city.developmentLevel * 0.25);
  let buildingRevenue = 0;
  let tourismRevenue = 0;
  let businessRevenue = 0;
  let maintenanceCost = 0;

  for (const b of city.buildings) {
    if (!b.isOperational) continue;
    const boost = state.economy.buildingBoosts[b.infrastructureCode] ?? 1.0;
    const levelMult = 1 + (b.upgradeLevel - 1) * 0.35;
    const rawRev = b.revenueGeneration * levelMult * boost;
    if (['HOTEL', 'STADIUM', 'ENTERTAINMENT_CENTER', 'AIRPORT'].includes(b.infrastructureCode)) {
      tourismRevenue += rawRev * state.economy.tourismDemand;
    } else if (['OFFICE_TOWER', 'COMMERCIAL', 'SHOPPING_MALL', 'TECH_PARK'].includes(b.infrastructureCode)) {
      businessRevenue += rawRev * state.economy.industrialDemand;
    } else {
      buildingRevenue += rawRev;
    }
    maintenanceCost += b.maintenanceCost * b.upgradeLevel * state.economy.operatingCostMultiplier;
  }

  const { ownedInRegion, totalInRegion } = countOwnedRegionCities(state, city.ownerId, city.regionGroup);
  const regionalBonusMultiplier =
    totalInRegion > 0 && ownedInRegion === totalInRegion ? 1.25 : 1 + Math.max(0, ownedInRegion - 1) * 0.05;

  const demandMultiplier = city.economicDemand * state.economy.demandMultiplier;
  const economicMultiplier = (state.economy.marketIndex / 100) * regionalBonusMultiplier;

  const gross =
    (baseRevenue + buildingRevenue + tourismRevenue + businessRevenue) *
    demandMultiplier *
    economicMultiplier;

  const netRevenue = Math.max(0, roundMoney(gross - maintenanceCost));

  return {
    baseRevenue: roundMoney(baseRevenue),
    buildingRevenue: roundMoney(buildingRevenue),
    tourismRevenue: roundMoney(tourismRevenue),
    businessRevenue: roundMoney(businessRevenue),
    maintenanceCost: roundMoney(maintenanceCost),
    demandMultiplier: roundMoney(demandMultiplier),
    economicMultiplier: roundMoney(economicMultiplier),
    regionalBonusMultiplier: roundMoney(regionalBonusMultiplier),
    netRevenue,
  };
}

export function calculateCityRentBreakdown(
  state: RoomRuntimeState,
  city: CityRuntimeState
): {
  baseRent: number;
  developmentMultiplier: number;
  buildingMultiplier: number;
  ownershipGroupBonus: number;
  economicModifier: number;
  totalRent: number;
} {
  if (!city.ownerId || city.ownershipState === 'MORTGAGED' || city.ownershipState === 'TEMPORARILY_RESTRICTED') {
    return {
      baseRent: 0,
      developmentMultiplier: 1,
      buildingMultiplier: 1,
      ownershipGroupBonus: 1,
      economicModifier: 1,
      totalRent: 0,
    };
  }

  const developmentMultiplier = 1 + city.developmentLevel * 0.45;
  const operationalCount = city.buildings.filter((b) => b.isOperational).length;
  const buildingMultiplier = 1 + operationalCount * 0.15;

  const { ownedInRegion, totalInRegion } = countOwnedRegionCities(state, city.ownerId, city.regionGroup);
  const ownershipGroupBonus = totalInRegion > 0 && ownedInRegion === totalInRegion ? 1.5 : 1 + Math.max(0, ownedInRegion - 1) * 0.1;

  const economicModifier = state.economy.rentMultiplier * (state.economy.marketIndex / 100);
  const totalRent = roundMoney(
    city.baseRent * developmentMultiplier * buildingMultiplier * ownershipGroupBonus * economicModifier
  );

  return {
    baseRent: city.baseRent,
    developmentMultiplier: roundMoney(developmentMultiplier),
    buildingMultiplier: roundMoney(buildingMultiplier),
    ownershipGroupBonus: roundMoney(ownershipGroupBonus),
    economicModifier: roundMoney(economicModifier),
    totalRent,
  };
}

export function getPlayerAssetsBreakdown(
  state: RoomRuntimeState,
  player: PlayerRuntimeState
): {
  cash: number;
  foreignCurrencyBc: number;
  bankDeposit: number;
  cityValue: number;
  infraValue: number;
  stockValue: number;
  receivables: number;
  loansOwed: number;
  mortgagesOwed: number;
  liabilities: number;
  netWorth: number;
  citiesOwned: number;
} {
  let foreignCurrencyBc = 0;
  for (const [code, bal] of Object.entries(player.currencyBalances)) {
    if (code === 'BC') continue;
    const rate = state.currencyRates[code]?.rateToBc ?? 1;
    foreignCurrencyBc += bal * rate;
  }

  let cityValue = 0;
  let infraValue = 0;
  let mortgagesOwed = 0;
  let citiesOwned = 0;

  for (const city of Object.values(state.cities)) {
    if (city.ownerId === player.userId) {
      citiesOwned += 1;
      cityValue += city.marketValuation;
      for (const b of city.buildings) {
        infraValue += b.constructionCost * (1 + (b.upgradeLevel - 1) * 0.5);
      }
      if (city.ownershipState === 'MORTGAGED') {
        mortgagesOwed += city.mortgageRedemptionAmount;
      }
    }
  }

  let stockValue = 0;
  for (const [ticker, holding] of Object.entries(player.shareHoldings)) {
    const company = state.stocks[ticker];
    if (company && holding.quantity > 0) {
      stockValue += holding.quantity * company.currentPrice;
    }
  }

  let loansOwed = 0;
  for (const loan of player.loans) {
    if (loan.status === 'ACTIVE' || loan.status === 'RESTRUCTURED') {
      loansOwed += loan.remainingBalance;
    }
  }

  const cashTotal = player.cash + player.reservedCash + foreignCurrencyBc;
  const liabilities = loansOwed + mortgagesOwed;
  const netWorth = roundMoney(
    cashTotal + player.bankDeposit + cityValue + infraValue + stockValue + player.receivables - liabilities
  );

  return {
    cash: roundMoney(cashTotal),
    foreignCurrencyBc: roundMoney(foreignCurrencyBc),
    bankDeposit: roundMoney(player.bankDeposit),
    cityValue: roundMoney(cityValue),
    infraValue: roundMoney(infraValue),
    stockValue: roundMoney(stockValue),
    receivables: roundMoney(player.receivables),
    loansOwed: roundMoney(loansOwed),
    mortgagesOwed: roundMoney(mortgagesOwed),
    liabilities: roundMoney(liabilities),
    netWorth,
    citiesOwned,
  };
}

export function recalculateAllNetWorths(state: RoomRuntimeState): void {
  for (const player of Object.values(state.players)) {
    if (player.isSpectator) continue;
    player.netWorth = getPlayerAssetsBreakdown(state, player).netWorth;
  }

  for (const team of Object.values(state.teams)) {
    let score = team.sharedTreasury;
    for (const pid of team.playerIds) {
      const p = state.players[pid];
      if (p) score += p.netWorth;
    }
    team.combinedScore = roundMoney(score);
  }
}

export function applyGlobalEconomicEvent(
  state: RoomRuntimeState,
  eventCode?: string
): { title: string; description: string; condition: EconomicCondition } {
  const globalPool = ECONOMIC_EVENTS_SEED.filter((e) => e.isGlobal);
  const chosen =
    (eventCode ? globalPool.find((e) => e.code === eventCode) : undefined) ??
    globalPool[Math.floor(Math.random() * globalPool.length)];

  const effects = chosen.effectsJson as Record<string, any>;
  const prevCondition = state.economy.condition;
  state.economy.condition = (chosen.condition as EconomicCondition) || prevCondition;
  state.economy.marketIndex = Math.max(
    40,
    Math.min(200, roundMoney(state.economy.marketIndex + (effects.marketIndexDelta ?? 0)))
  );
  state.economy.demandMultiplier = effects.demandMultiplier ?? 1.0;
  state.economy.rentMultiplier = effects.rentMultiplier ?? 1.0;
  state.economy.constructionCostMultiplier = effects.constructionCostMultiplier ?? 1.0;
  state.economy.operatingCostMultiplier = effects.operatingCostMultiplier ?? 1.0;
  state.economy.interestRateModifier = effects.interestRateDelta ?? 0;
  state.economy.sectorBoosts = effects.sectorBoost ?? {};
  state.economy.buildingBoosts = effects.buildingBoost ?? {};
  state.economy.latestEventTitle = chosen.title;
  state.economy.latestEventDescription = chosen.description;

  // Apply stock market impact
  for (const stock of Object.values(state.stocks)) {
    const sectorDelta = state.economy.sectorBoosts[stock.sector] ?? 0;
    const generalDelta = effects.stockImpact ?? 0;
    const totalPct = Math.max(
      -stock.maxMovePercent,
      Math.min(stock.maxMovePercent, sectorDelta + generalDelta)
    );
    if (totalPct !== 0) {
      stock.currentPrice = Math.max(5, roundMoney(stock.currentPrice * (1 + totalPct)));
      stock.priceHistory.push(stock.currentPrice);
      if (stock.priceHistory.length > 60) stock.priceHistory.shift();
    }
  }

  addFeed(state, `Global Economy: ${chosen.title} — ${chosen.description}`, 'ECONOMY');

  return {
    title: chosen.title,
    description: chosen.description,
    condition: state.economy.condition,
  };
}

export function evaluateWinningConditions(state: RoomRuntimeState): MatchResultSummary | null {
  const activePlayers = Object.values(state.players).filter((p) => !p.isSpectator);
  if (activePlayers.length === 0) return null;

  recalculateAllNetWorths(state);

  const nonBankrupt = activePlayers.filter((p) => !p.isBankrupt);
  let shouldEnd = false;

  // Bankruptcy victory (only 1 financially active player or 1 active team left)
  if (activePlayers.length > 1 && nonBankrupt.length <= 1) {
    shouldEnd = true;
  }

  // Target wealth check
  if (state.rules.winningCondition === 'TARGET_WEALTH') {
    if (nonBankrupt.some((p) => p.netWorth >= state.rules.targetWealthAmount)) {
      shouldEnd = true;
    }
  }

  // Global domination check
  if (state.rules.winningCondition === 'GLOBAL_DOMINATION') {
    const domCount = state.rules.dominationCitiesCount;
    for (const p of nonBankrupt) {
      const owned = Object.values(state.cities).filter((c) => c.ownerId === p.userId).length;
      if (owned >= domCount) {
        shouldEnd = true;
        break;
      }
    }
  }

  // Round limit check (maxRounds === 0 means unlimited)
  if (state.rules.maxRounds > 0 && state.currentRound > state.rules.maxRounds) {
    shouldEnd = true;
  }

  if (!shouldEnd) return null;

  const rankings = activePlayers
    .map((p) => {
      const b = getPlayerAssetsBreakdown(state, p);
      return {
        rank: 0,
        userId: p.userId,
        displayName: p.displayName,
        teamCode: p.teamCode,
        cash: b.cash,
        cityValue: b.cityValue,
        infraValue: b.infraValue,
        stockValue: b.stockValue,
        receivables: b.receivables,
        liabilities: b.liabilities,
        netWorth: b.netWorth,
        citiesOwned: b.citiesOwned,
        isBankrupt: p.isBankrupt,
      };
    })
    .sort((a, b) => {
      if (a.isBankrupt !== b.isBankrupt) return a.isBankrupt ? 1 : -1;
      return b.netWorth - a.netWorth;
    })
    .map((entry, idx) => ({ ...entry, rank: idx + 1 }));

  let winnerTeamCode: string | null = null;
  let winnerPlayerIds: string[] = [];

  if (state.rules.teamSize > 0 || state.rules.winningCondition === 'TEAM_VICTORY') {
    const teams = Object.values(state.teams).sort((a, b) => b.combinedScore - a.combinedScore);
    if (teams.length > 0) {
      winnerTeamCode = teams[0].code;
      winnerPlayerIds = [...teams[0].playerIds];
    }
  } else if (rankings.length > 0) {
    winnerPlayerIds = [rankings[0].userId];
  }

  return {
    winningCondition: state.rules.winningCondition,
    winnerPlayerIds,
    winnerTeamCode,
    rankings,
  };
}

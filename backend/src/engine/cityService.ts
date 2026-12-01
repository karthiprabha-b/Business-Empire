import { v4 as uuid } from 'uuid';
import { INFRASTRUCTURE_CATALOG } from '../config/catalog';
import {
  addFeed,
  calculateCityRevenueBreakdown,
  recalculateAllNetWorths,
  recordLedger,
  roundMoney,
} from './economyEngine';
import { CityRuntimeState, RoomRuntimeState } from './types';

export interface CityActionResult {
  ok: boolean;
  error?: string;
  data?: Record<string, unknown>;
}

export function buyUnownedCity(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (player.isBankrupt) return { ok: false, error: 'Bankrupt players cannot purchase cities' };
  if (city.ownerId !== null || city.ownershipState !== 'UNOWNED') {
    return { ok: false, error: 'City is not available for purchase' };
  }

  const price = roundMoney(city.purchasePrice);
  const txTax = roundMoney(price * state.rules.transactionTaxRate);
  const totalCost = roundMoney(price + txTax);

  if (player.cash < totalCost) {
    return { ok: false, error: `Insufficient cash. Need ${totalCost} (including ${txTax} transaction tax)` };
  }

  player.cash = roundMoney(player.cash - totalCost);
  city.ownerId = playerId;
  city.ownershipState = 'OWNED';
  city.developmentHistory.push({
    round: state.currentRound,
    action: `Purchased by ${player.displayName}`,
    level: 0,
  });

  if (state.pendingDecision?.playerId === playerId && state.pendingDecision.citySlug === citySlug) {
    state.pendingDecision = null;
  }

  recordLedger(state, {
    playerId,
    category: 'CITY_PURCHASE',
    direction: 'DEBIT',
    amount: totalCost,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Purchased ${city.name} (${price} + ${txTax} tax)`,
    breakdown: { purchasePrice: price, transactionTax: txTax, totalCost },
  });

  addFeed(state, `${player.displayName} acquired ${city.name} for $${totalCost.toLocaleString()}`, 'CITY');
  recalculateAllNetWorths(state);

  return {
    ok: true,
    data: { citySlug, purchasePrice: price, transactionTax: txTax, totalCost, balanceAfter: player.cash },
  };
}

export function sellCityToBank(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };
  if (city.ownershipState === 'UNDER_AUCTION' || city.ownershipState === 'UNDER_ACQUISITION') {
    return { ok: false, error: 'City is currently locked in another transaction' };
  }

  const infraValue = city.buildings.reduce(
    (sum, b) => sum + b.constructionCost * (1 + (b.upgradeLevel - 1) * 0.5),
    0
  );
  const grossValuation = city.marketValuation + infraValue;
  const buybackGross = roundMoney(grossValuation * state.rules.bankBuybackRate);
  const capitalGain = Math.max(0, buybackGross - city.purchasePrice);
  const capitalGainsTax = roundMoney(capitalGain * state.rules.capitalGainsTaxRate);
  const mortgagePayoff = city.ownershipState === 'MORTGAGED' ? city.mortgageRedemptionAmount : 0;
  const netProceeds = roundMoney(buybackGross - capitalGainsTax - mortgagePayoff);

  if (netProceeds < 0 && player.cash + netProceeds < 0) {
    return { ok: false, error: 'Proceeds do not cover existing mortgage payoff' };
  }

  player.cash = roundMoney(player.cash + netProceeds);
  city.ownerId = null;
  city.ownershipState = 'UNOWNED';
  city.developmentLevel = 0;
  city.buildings = [];
  city.mortgagePrincipal = 0;
  city.mortgageRedemptionAmount = 0;
  city.marketValuation = city.purchasePrice;
  city.developmentHistory.push({
    round: state.currentRound,
    action: `Sold to Bank by ${player.displayName}`,
    level: 0,
  });

  recordLedger(state, {
    playerId,
    category: 'CITY_SALE_BANK',
    direction: netProceeds >= 0 ? 'CREDIT' : 'DEBIT',
    amount: Math.abs(netProceeds),
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Sold ${city.name} to World Bank`,
    breakdown: { buybackGross, capitalGainsTax, mortgagePayoff, netProceeds },
  });

  addFeed(state, `${player.displayName} sold ${city.name} to the bank for $${netProceeds.toLocaleString()}`, 'CITY');
  recalculateAllNetWorths(state);

  return {
    ok: true,
    data: { citySlug, buybackGross, capitalGainsTax, mortgagePayoff, netProceeds, balanceAfter: player.cash },
  };
}

export function mortgageCity(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };
  if (city.ownershipState !== 'OWNED') {
    return { ok: false, error: 'City must be in OWNED state to mortgage' };
  }

  const principal = roundMoney(city.marketValuation * state.rules.mortgageLoanRate);
  const redemptionAmount = roundMoney(principal * (1 + state.rules.mortgageInterestRate));

  player.cash = roundMoney(player.cash + principal);
  city.ownershipState = 'MORTGAGED';
  city.mortgagePrincipal = principal;
  city.mortgageRedemptionAmount = redemptionAmount;

  recordLedger(state, {
    playerId,
    category: 'MORTGAGE_ORIGINATION',
    direction: 'CREDIT',
    amount: principal,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Mortgaged ${city.name} (redemption: $${redemptionAmount.toLocaleString()})`,
    breakdown: { principal, redemptionAmount },
  });

  addFeed(state, `${player.displayName} mortgaged ${city.name} for $${principal.toLocaleString()}`, 'BANK');
  recalculateAllNetWorths(state);

  return { ok: true, data: { citySlug, principal, redemptionAmount, balanceAfter: player.cash } };
}

export function redeemMortgage(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };
  if (city.ownershipState !== 'MORTGAGED') return { ok: false, error: 'City is not mortgaged' };

  const payoff = city.mortgageRedemptionAmount;
  if (player.cash < payoff) return { ok: false, error: `Insufficient cash. Need $${payoff.toLocaleString()}` };

  player.cash = roundMoney(player.cash - payoff);
  city.ownershipState = 'OWNED';
  city.mortgagePrincipal = 0;
  city.mortgageRedemptionAmount = 0;

  recordLedger(state, {
    playerId,
    category: 'MORTGAGE_REDEMPTION',
    direction: 'DEBIT',
    amount: payoff,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Redeemed mortgage on ${city.name}`,
  });

  addFeed(state, `${player.displayName} redeemed mortgage on ${city.name}`, 'BANK');
  recalculateAllNetWorths(state);

  return { ok: true, data: { citySlug, payoff, balanceAfter: player.cash } };
}

export function buildInfrastructure(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string,
  infrastructureCode: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  const spec = INFRASTRUCTURE_CATALOG.find((i) => i.code === infrastructureCode);
  if (!player || !city || !spec) return { ok: false, error: 'Invalid player, city, or infrastructure type' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };
  if (city.ownershipState !== 'OWNED') return { ok: false, error: 'Cannot build on mortgaged or locked city' };

  const existingOfType = city.buildings.filter((b) => b.infrastructureCode === infrastructureCode).length;
  if (existingOfType >= spec.capacity) {
    return { ok: false, error: `Maximum capacity (${spec.capacity}) reached for ${spec.name} in ${city.name}` };
  }

  const constructionCost = roundMoney(spec.constructionCost * state.economy.constructionCostMultiplier);
  const permitFee = roundMoney(constructionCost * state.rules.developmentPermitFeeRate);
  const totalCost = roundMoney(constructionCost + permitFee);

  if (player.cash < totalCost) {
    return { ok: false, error: `Insufficient cash. Need $${totalCost.toLocaleString()}` };
  }

  player.cash = roundMoney(player.cash - totalCost);
  const buildingId = uuid();
  const turnsRemaining = Math.max(0, spec.constructionTurns - 1);
  city.buildings.push({
    id: buildingId,
    infrastructureCode: spec.code,
    name: spec.name,
    category: spec.category,
    upgradeLevel: 1,
    turnsRemaining,
    isOperational: turnsRemaining === 0,
    constructionCost,
    maintenanceCost: spec.maintenanceCost,
    revenueGeneration: spec.revenueGeneration,
    developmentScore: spec.developmentScore,
  });

  recomputeCityDevelopmentLevel(city);

  recordLedger(state, {
    playerId,
    category: 'INFRASTRUCTURE_BUILD',
    direction: 'DEBIT',
    amount: totalCost,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Built ${spec.name} in ${city.name}`,
    breakdown: { constructionCost, permitFee, totalCost },
  });

  addFeed(state, `${player.displayName} started building ${spec.name} in ${city.name}`, 'DEVELOPMENT');
  recalculateAllNetWorths(state);

  return { ok: true, data: { buildingId, citySlug, totalCost, developmentLevel: city.developmentLevel } };
}

export function upgradeInfrastructure(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string,
  buildingId: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };
  if (city.ownershipState !== 'OWNED') return { ok: false, error: 'City must be OWNED to upgrade' };

  const building = city.buildings.find((b) => b.id === buildingId);
  if (!building) return { ok: false, error: 'Building not found' };
  if (building.upgradeLevel >= 4) return { ok: false, error: 'Building is already at maximum level 4' };

  const upgradeCost = roundMoney(
    building.constructionCost * (0.6 + building.upgradeLevel * 0.25) * state.economy.constructionCostMultiplier
  );
  if (player.cash < upgradeCost) return { ok: false, error: `Insufficient cash. Need $${upgradeCost.toLocaleString()}` };

  player.cash = roundMoney(player.cash - upgradeCost);
  building.upgradeLevel += 1;
  recomputeCityDevelopmentLevel(city);

  recordLedger(state, {
    playerId,
    category: 'INFRASTRUCTURE_UPGRADE',
    direction: 'DEBIT',
    amount: upgradeCost,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Upgraded ${building.name} in ${city.name} to Lv.${building.upgradeLevel}`,
  });

  addFeed(
    state,
    `${player.displayName} upgraded ${building.name} in ${city.name} to Level ${building.upgradeLevel}`,
    'DEVELOPMENT'
  );
  recalculateAllNetWorths(state);

  return { ok: true, data: { buildingId, newLevel: building.upgradeLevel, upgradeCost } };
}

export function upgradeCityLevel(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };
  if (city.ownershipState !== 'OWNED') return { ok: false, error: 'City must be OWNED' };
  if (city.developmentLevel >= 4) return { ok: false, error: 'City is already Global Metropolitan (Level 4)' };

  const cost = roundMoney(
    city.developmentCost * (1 + city.developmentLevel * 0.35) * state.economy.constructionCostMultiplier
  );
  const permitFee = roundMoney(cost * state.rules.developmentPermitFeeRate);
  const totalCost = roundMoney(cost + permitFee);

  if (player.cash < totalCost) return { ok: false, error: `Insufficient cash. Need $${totalCost.toLocaleString()}` };

  player.cash = roundMoney(player.cash - totalCost);
  city.developmentLevel += 1;
  city.marketValuation = roundMoney(city.purchasePrice * (1 + city.developmentLevel * 0.28));
  city.developmentHistory.push({
    round: state.currentRound,
    action: `City upgraded to Level ${city.developmentLevel}`,
    level: city.developmentLevel,
  });

  recordLedger(state, {
    playerId,
    category: 'CITY_UPGRADE',
    direction: 'DEBIT',
    amount: totalCost,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Upgraded ${city.name} to Development Level ${city.developmentLevel}`,
  });

  addFeed(state, `${player.displayName} upgraded ${city.name} to Level ${city.developmentLevel}`, 'DEVELOPMENT');
  recalculateAllNetWorths(state);

  return { ok: true, data: { citySlug, developmentLevel: city.developmentLevel, totalCost } };
}

export function demolishInfrastructure(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string,
  buildingId: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };

  const idx = city.buildings.findIndex((b) => b.id === buildingId);
  if (idx === -1) return { ok: false, error: 'Building not found' };

  const [removed] = city.buildings.splice(idx, 1);
  const salvage = roundMoney(removed.constructionCost * 0.45 * removed.upgradeLevel);
  player.cash = roundMoney(player.cash + salvage);
  recomputeCityDevelopmentLevel(city);

  recordLedger(state, {
    playerId,
    category: 'INFRASTRUCTURE_SALVAGE',
    direction: 'CREDIT',
    amount: salvage,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Sold/demolished ${removed.name} in ${city.name}`,
  });

  recalculateAllNetWorths(state);
  return { ok: true, data: { buildingId, salvage } };
}

export function downgradeCityLevel(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): CityActionResult {
  const player = state.players[playerId];
  const city = state.cities[citySlug];
  if (!player || !city) return { ok: false, error: 'Player or city not found' };
  if (city.ownerId !== playerId) return { ok: false, error: 'You do not own this city' };
  if (city.developmentLevel <= 0) return { ok: false, error: 'City is already at Level 0' };

  const refund = roundMoney(city.developmentCost * 0.5);
  city.developmentLevel -= 1;
  city.marketValuation = roundMoney(city.purchasePrice * (1 + city.developmentLevel * 0.28));
  player.cash = roundMoney(player.cash + refund);
  city.developmentHistory.push({
    round: state.currentRound,
    action: `City downgraded to Level ${city.developmentLevel}`,
    level: city.developmentLevel,
  });

  recordLedger(state, {
    playerId,
    category: 'CITY_DOWNGRADE',
    direction: 'CREDIT',
    amount: refund,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Downgraded ${city.name} to Level ${city.developmentLevel}`,
  });

  recalculateAllNetWorths(state);
  return { ok: true, data: { citySlug, developmentLevel: city.developmentLevel, refund } };
}

function recomputeCityDevelopmentLevel(city: CityRuntimeState): void {
  const score = city.buildings.reduce((sum, b) => sum + b.developmentScore * b.upgradeLevel, 0);
  let computedLevel = 0;
  if (score >= 90) computedLevel = 4;
  else if (score >= 55) computedLevel = 3;
  else if (score >= 28) computedLevel = 2;
  else if (score >= 10) computedLevel = 1;

  if (computedLevel > city.developmentLevel) {
    city.developmentLevel = computedLevel;
  }
  city.marketValuation = roundMoney(city.purchasePrice * (1 + city.developmentLevel * 0.28));
}

export function processRoundCityRevenueAndConstruction(state: RoomRuntimeState): void {
  for (const city of Object.values(state.cities)) {
    for (const b of city.buildings) {
      if (!b.isOperational && b.turnsRemaining > 0) {
        b.turnsRemaining -= 1;
        if (b.turnsRemaining === 0) {
          b.isOperational = true;
          addFeed(state, `${b.name} completed construction in ${city.name}!`, 'DEVELOPMENT');
        }
      }
    }

    if (city.ownerId && city.ownershipState === 'OWNED') {
      const owner = state.players[city.ownerId];
      if (!owner || owner.isBankrupt) continue;
      const rev = calculateCityRevenueBreakdown(state, city);
      if (rev.netRevenue > 0) {
        owner.cash = roundMoney(owner.cash + rev.netRevenue);
        city.accumulatedRevenue = roundMoney(city.accumulatedRevenue + rev.netRevenue);
        recordLedger(state, {
          playerId: owner.userId,
          category: 'CITY_REVENUE',
          direction: 'CREDIT',
          amount: rev.netRevenue,
          currencyCode: state.rules.defaultCurrency,
          balanceAfter: owner.cash,
          description: `Round revenue from ${city.name}`,
          breakdown: rev,
        });
      }
    }
  }
}

import { downgradeCreditRating, takeLoan } from './bankingService';
import { addFeed, getPlayerAssetsBreakdown, recalculateAllNetWorths, recordLedger, roundMoney } from './economyEngine';
import { RoomRuntimeState } from './types';

export interface TaxCalculationBreakdown {
  cityOwnershipTax: number;
  infrastructureTax: number;
  totalTax: number;
}

export function calculatePlayerPeriodicTax(
  state: RoomRuntimeState,
  playerId: string
): TaxCalculationBreakdown {
  const player = state.players[playerId];
  if (!player || player.isBankrupt) {
    return { cityOwnershipTax: 0, infrastructureTax: 0, totalTax: 0 };
  }

  let cityValue = 0;
  let infraValue = 0;
  for (const city of Object.values(state.cities)) {
    if (city.ownerId === playerId) {
      cityValue += city.marketValuation;
      for (const b of city.buildings) {
        infraValue += b.constructionCost * b.upgradeLevel;
      }
    }
  }

  const cityOwnershipTax = roundMoney(cityValue * state.rules.cityOwnershipTaxRate);
  const infrastructureTax = roundMoney(infraValue * state.rules.infrastructureTaxRate);
  const totalTax = roundMoney(cityOwnershipTax + infrastructureTax);

  return { cityOwnershipTax, infrastructureTax, totalTax };
}

export function chargeObligationOrEnterDistress(
  state: RoomRuntimeState,
  playerId: string,
  amount: number,
  creditorId: string | null,
  category: string,
  description: string
): { paid: boolean; enteredDistress: boolean; breakdown: Record<string, unknown> } {
  const player = state.players[playerId];
  if (!player) return { paid: false, enteredDistress: false, breakdown: {} };

  const cleanAmount = roundMoney(amount);
  if (cleanAmount <= 0) return { paid: true, enteredDistress: false, breakdown: { amount: 0 } };

  if (player.cash >= cleanAmount) {
    player.cash = roundMoney(player.cash - cleanAmount);
    if (creditorId && state.players[creditorId]) {
      const creditor = state.players[creditorId];
      creditor.cash = roundMoney(creditor.cash + cleanAmount);
      recordLedger(state, {
        playerId: creditorId,
        category: `${category}_RECEIVED`,
        direction: 'CREDIT',
        amount: cleanAmount,
        currencyCode: state.rules.defaultCurrency,
        balanceAfter: creditor.cash,
        counterpartyId: playerId,
        description: `${description} (received from ${player.displayName})`,
      });
    }
    recordLedger(state, {
      playerId,
      category,
      direction: 'DEBIT',
      amount: cleanAmount,
      currencyCode: state.rules.defaultCurrency,
      balanceAfter: player.cash,
      counterpartyId: creditorId ?? undefined,
      description,
    });
    recalculateAllNetWorths(state);
    return { paid: true, enteredDistress: false, breakdown: { amount: cleanAmount } };
  }

  // Cash shortage detected -> enter financial distress
  player.inFinancialDistress = true;
  player.distressAmountOwed = cleanAmount;
  player.distressCreditorId = creditorId;
  state.pendingDecision = {
    type: 'RESOLVE_DISTRESS',
    playerId,
    amountOwed: cleanAmount,
    creditorId,
  };
  state.turn.phase = 'DISTRESS_PAUSED';
  addFeed(
    state,
    `${player.displayName} is in financial distress (owes $${cleanAmount.toLocaleString()})`,
    'BANKRUPTCY'
  );
  return { paid: false, enteredDistress: true, breakdown: { amountOwed: cleanAmount, cashAvailable: player.cash } };
}

export function resolveDistressWithEmergencyLoan(
  state: RoomRuntimeState,
  playerId: string
): { ok: boolean; error?: string } {
  const player = state.players[playerId];
  if (!player || !player.inFinancialDistress) return { ok: false, error: 'Player is not in financial distress' };

  const shortfall = roundMoney(Math.max(0, player.distressAmountOwed - player.cash) + 5000);
  const loanRes = takeLoan(state, playerId, shortfall, 8, [], true);
  if (!loanRes.ok) return { ok: false, error: loanRes.error };

  return settleDistressPayment(state, playerId);
}

export function resolveDistressWithTeamAssistance(
  state: RoomRuntimeState,
  playerId: string
): { ok: boolean; error?: string } {
  const player = state.players[playerId];
  if (!player || !player.inFinancialDistress) return { ok: false, error: 'Player is not in financial distress' };
  if (!state.rules.teamAssistanceEnabled || !player.teamCode) {
    return { ok: false, error: 'Team assistance is not enabled or player is not on a team' };
  }

  const team = state.teams[player.teamCode];
  if (!team) return { ok: false, error: 'Team not found' };

  const shortfall = roundMoney(Math.max(0, player.distressAmountOwed - player.cash));
  if (team.sharedTreasury >= shortfall) {
    team.sharedTreasury = roundMoney(team.sharedTreasury - shortfall);
    player.cash = roundMoney(player.cash + shortfall);
    addFeed(state, `Team ${team.name} assisted ${player.displayName} with $${shortfall.toLocaleString()}`, 'TEAM');
    return settleDistressPayment(state, playerId);
  }

  // Collect equal contributions from teammates with surplus cash
  const teammates = team.playerIds
    .map((id) => state.players[id])
    .filter((p) => p && p.userId !== playerId && !p.isBankrupt && p.cash > 0);
  const totalAvailable = teammates.reduce((s, p) => s + p.cash, 0) + team.sharedTreasury;
  if (totalAvailable < shortfall) {
    return { ok: false, error: 'Team does not have enough combined liquidity to cover the debt' };
  }

  let remaining = shortfall;
  if (team.sharedTreasury > 0) {
    const take = Math.min(team.sharedTreasury, remaining);
    team.sharedTreasury = roundMoney(team.sharedTreasury - take);
    remaining = roundMoney(remaining - take);
  }
  for (const mate of teammates) {
    if (remaining <= 0) break;
    const take = Math.min(mate.cash, remaining);
    mate.cash = roundMoney(mate.cash - take);
    remaining = roundMoney(remaining - take);
    recordLedger(state, {
      playerId: mate.userId,
      category: 'TEAM_ASSISTANCE',
      direction: 'DEBIT',
      amount: take,
      currencyCode: state.rules.defaultCurrency,
      balanceAfter: mate.cash,
      counterpartyId: playerId,
      description: `Assisted teammate ${player.displayName}`,
    });
  }

  player.cash = roundMoney(player.cash + shortfall);
  addFeed(state, `Team ${team.name} pooled $${shortfall.toLocaleString()} to rescue ${player.displayName}`, 'TEAM');
  return settleDistressPayment(state, playerId);
}

export function settleDistressPayment(
  state: RoomRuntimeState,
  playerId: string
): { ok: boolean; error?: string } {
  const player = state.players[playerId];
  if (!player || !player.inFinancialDistress) return { ok: false, error: 'Player is not in financial distress' };
  if (player.cash < player.distressAmountOwed) {
    return { ok: false, error: `Still short $${roundMoney(player.distressAmountOwed - player.cash).toLocaleString()}` };
  }

  const owed = player.distressAmountOwed;
  const creditorId = player.distressCreditorId;
  player.cash = roundMoney(player.cash - owed);
  if (creditorId && state.players[creditorId]) {
    const creditor = state.players[creditorId];
    creditor.cash = roundMoney(creditor.cash + owed);
    recordLedger(state, {
      playerId: creditorId,
      category: 'DISTRESS_SETTLEMENT_RECEIVED',
      direction: 'CREDIT',
      amount: owed,
      currencyCode: state.rules.defaultCurrency,
      balanceAfter: creditor.cash,
      counterpartyId: playerId,
      description: `Received settlement from ${player.displayName}`,
    });
  }

  recordLedger(state, {
    playerId,
    category: 'DISTRESS_SETTLEMENT',
    direction: 'DEBIT',
    amount: owed,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Settled financial distress obligation`,
  });

  player.inFinancialDistress = false;
  player.distressAmountOwed = 0;
  player.distressCreditorId = null;
  if (state.pendingDecision?.playerId === playerId && state.pendingDecision.type === 'RESOLVE_DISTRESS') {
    state.pendingDecision = null;
  }
  state.turn.phase = 'ROLLED_ACTION';
  recalculateAllNetWorths(state);
  return { ok: true };
}

export function declareBankruptcy(
  state: RoomRuntimeState,
  playerId: string
): { ok: boolean; error?: string; modeApplied?: string } {
  const player = state.players[playerId];
  if (!player) return { ok: false, error: 'Player not found' };

  const mode = state.rules.bankruptcyMode;
  const creditorId = player.distressCreditorId;
  const owed = player.distressAmountOwed;

  if (mode === 'RESCUE_LOAN') {
    const res = resolveDistressWithEmergencyLoan(state, playerId);
    if (res.ok) {
      downgradeCreditRating(player);
      return { ok: true, modeApplied: 'RESCUE_LOAN' };
    }
  }

  if (mode === 'RESTRUCTURE_AND_CONTINUE') {
    // Convert shortfall into restructured long-term debt, wipe savings & shares to partial credit
    const assets = getPlayerAssetsBreakdown(state, player);
    const cashApplied = Math.min(owed, player.cash);
    player.cash = roundMoney(player.cash - cashApplied);
    const remainingDebt = roundMoney(Math.max(0, owed - cashApplied));
    if (creditorId && state.players[creditorId]) {
      state.players[creditorId].cash = roundMoney(state.players[creditorId].cash + cashApplied);
      if (remainingDebt > 0) {
        state.players[creditorId].receivables = roundMoney(state.players[creditorId].receivables + remainingDebt);
      }
    }
    if (remainingDebt > 0) {
      player.loans.push({
        id: `restructure-${Date.now()}`,
        playerId,
        principal: remainingDebt,
        remainingBalance: roundMoney(remainingDebt * 1.15),
        interestRate: 0.15,
        repaymentRounds: 10,
        roundsRemaining: 10,
        collateralCitySlugs: [],
        status: 'RESTRUCTURED',
        isEmergency: true,
        createdRound: state.currentRound,
      });
    }
    downgradeCreditRating(player);
    player.inFinancialDistress = false;
    player.distressAmountOwed = 0;
    player.distressCreditorId = null;
    if (state.pendingDecision?.playerId === playerId) state.pendingDecision = null;
    state.turn.phase = 'ROLLED_ACTION';
    addFeed(
      state,
      `${player.displayName} restructured $${remainingDebt.toLocaleString()} debt (Net Worth: $${assets.netWorth.toLocaleString()})`,
      'BANKRUPTCY'
    );
    recalculateAllNetWorths(state);
    return { ok: true, modeApplied: 'RESTRUCTURE_AND_CONTINUE' };
  }

  // Default: ELIMINATE_AND_AUCTION
  const liquidatedCash = roundMoney(player.cash + player.bankDeposit);
  player.cash = 0;
  player.bankDeposit = 0;
  player.reservedCash = 0;

  if (creditorId && state.players[creditorId] && liquidatedCash > 0) {
    state.players[creditorId].cash = roundMoney(state.players[creditorId].cash + liquidatedCash);
  }

  // Return shares to market pool
  for (const [ticker, holding] of Object.entries(player.shareHoldings)) {
    const company = state.stocks[ticker];
    if (company) {
      company.availableShares += holding.quantity;
    }
  }
  player.shareHoldings = {};

  // Release cities back to UNOWNED (or queued for bank auction)
  for (const city of Object.values(state.cities)) {
    if (city.ownerId === playerId) {
      city.ownerId = null;
      city.ownershipState = 'UNOWNED';
      city.developmentLevel = 0;
      city.buildings = [];
      city.mortgagePrincipal = 0;
      city.mortgageRedemptionAmount = 0;
      city.marketValuation = city.purchasePrice;
    }
  }

  player.isBankrupt = true;
  player.inFinancialDistress = false;
  player.distressAmountOwed = 0;
  player.distressCreditorId = null;
  if (state.pendingDecision?.playerId === playerId) state.pendingDecision = null;
  state.turn.phase = 'ROLLED_ACTION';

  addFeed(state, `${player.displayName} declared bankruptcy and exited the match!`, 'BANKRUPTCY');
  recalculateAllNetWorths(state);
  return { ok: true, modeApplied: 'ELIMINATE_AND_AUCTION' };
}

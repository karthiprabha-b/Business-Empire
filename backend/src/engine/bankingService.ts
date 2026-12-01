import { v4 as uuid } from 'uuid';
import { addFeed, getPlayerAssetsBreakdown, recalculateAllNetWorths, recordLedger, roundMoney } from './economyEngine';
import { LoanState, PlayerRuntimeState, RoomRuntimeState } from './types';

export interface ServiceResult {
  ok: boolean;
  error?: string;
  data?: Record<string, unknown>;
}

export function depositToBank(
  state: RoomRuntimeState,
  playerId: string,
  amount: number
): ServiceResult {
  const player = state.players[playerId];
  if (!player) return { ok: false, error: 'Player not found' };
  if (amount <= 0 || !Number.isFinite(amount)) return { ok: false, error: 'Deposit amount must be positive' };
  if (player.cash < amount) return { ok: false, error: 'Insufficient cash balance' };

  const cleanAmount = roundMoney(amount);
  player.cash = roundMoney(player.cash - cleanAmount);
  player.bankDeposit = roundMoney(player.bankDeposit + cleanAmount);

  recordLedger(state, {
    playerId,
    category: 'BANK_DEPOSIT',
    direction: 'DEBIT',
    amount: cleanAmount,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Deposited $${cleanAmount.toLocaleString()} into World Bank savings`,
  });

  recalculateAllNetWorths(state);
  return { ok: true, data: { cash: player.cash, bankDeposit: player.bankDeposit } };
}

export function withdrawFromBank(
  state: RoomRuntimeState,
  playerId: string,
  amount: number
): ServiceResult {
  const player = state.players[playerId];
  if (!player) return { ok: false, error: 'Player not found' };
  if (amount <= 0 || !Number.isFinite(amount)) return { ok: false, error: 'Withdrawal amount must be positive' };
  if (player.bankDeposit < amount) return { ok: false, error: 'Insufficient bank deposit balance' };

  const cleanAmount = roundMoney(amount);
  player.bankDeposit = roundMoney(player.bankDeposit - cleanAmount);
  player.cash = roundMoney(player.cash + cleanAmount);

  recordLedger(state, {
    playerId,
    category: 'BANK_WITHDRAWAL',
    direction: 'CREDIT',
    amount: cleanAmount,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Withdrew $${cleanAmount.toLocaleString()} from World Bank savings`,
  });

  recalculateAllNetWorths(state);
  return { ok: true, data: { cash: player.cash, bankDeposit: player.bankDeposit } };
}

export function calculateMaxLoanLimit(state: RoomRuntimeState, player: PlayerRuntimeState): number {
  const assets = getPlayerAssetsBreakdown(state, player);
  const creditMultiplier: Record<PlayerRuntimeState['creditRating'], number> = {
    AAA: 0.85,
    AA: 0.75,
    A: 0.65,
    BBB: 0.55,
    BB: 0.45,
    B: 0.35,
    C: 0.25,
    D: 0.1,
  };
  const grossAssetBase = Math.max(state.rules.startingCash, assets.cityValue + assets.infraValue + assets.stockValue + assets.bankDeposit + player.cash);
  const maxTotalDebt = grossAssetBase * state.rules.maxLoanToNetWorthRatio * (creditMultiplier[player.creditRating] / 0.65);
  return Math.max(0, roundMoney(maxTotalDebt - assets.loansOwed));
}

export function takeLoan(
  state: RoomRuntimeState,
  playerId: string,
  amount: number,
  repaymentRounds = 6,
  collateralCitySlugs: string[] = [],
  isEmergency = false
): ServiceResult {
  const player = state.players[playerId];
  if (!player) return { ok: false, error: 'Player not found' };
  if (player.isBankrupt) return { ok: false, error: 'Bankrupt players cannot borrow' };
  if (amount <= 0 || !Number.isFinite(amount)) return { ok: false, error: 'Loan amount must be positive' };

  const cleanAmount = roundMoney(amount);
  const maxLimit = calculateMaxLoanLimit(state, player);
  if (!isEmergency && cleanAmount > maxLimit) {
    return {
      ok: false,
      error: `Requested loan $${cleanAmount.toLocaleString()} exceeds credit limit of $${maxLimit.toLocaleString()}`,
    };
  }

  // Validate collateral cities if provided
  for (const slug of collateralCitySlugs) {
    const city = state.cities[slug];
    if (!city || city.ownerId !== playerId) {
      return { ok: false, error: `Invalid collateral city: ${slug}` };
    }
  }

  const interestRate = Math.max(
    0.02,
    state.rules.baseLoanInterestRate + state.economy.interestRateModifier + (isEmergency ? 0.04 : 0)
  );
  const totalOwed = roundMoney(cleanAmount * (1 + interestRate));

  const loan: LoanState = {
    id: uuid(),
    playerId,
    principal: cleanAmount,
    remainingBalance: totalOwed,
    interestRate,
    repaymentRounds: Math.max(2, repaymentRounds),
    roundsRemaining: Math.max(2, repaymentRounds),
    collateralCitySlugs,
    status: 'ACTIVE',
    isEmergency,
    createdRound: state.currentRound,
  };

  player.loans.push(loan);
  player.cash = roundMoney(player.cash + cleanAmount);

  recordLedger(state, {
    playerId,
    category: isEmergency ? 'EMERGENCY_LOAN' : 'BANK_LOAN',
    direction: 'CREDIT',
    amount: cleanAmount,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `${isEmergency ? 'Emergency ' : ''}Bank loan of $${cleanAmount.toLocaleString()} (${(interestRate * 100).toFixed(1)}% rate)`,
    breakdown: { principal: cleanAmount, totalWithInterest: totalOwed, interestRate },
  });

  addFeed(state, `${player.displayName} secured a $${cleanAmount.toLocaleString()} bank loan`, 'BANK');
  recalculateAllNetWorths(state);

  return { ok: true, data: { loan, cash: player.cash, maxLimitRemaining: calculateMaxLoanLimit(state, player) } };
}

export function repayLoan(
  state: RoomRuntimeState,
  playerId: string,
  loanId: string,
  amount?: number
): ServiceResult {
  const player = state.players[playerId];
  if (!player) return { ok: false, error: 'Player not found' };

  const loan = player.loans.find((l) => l.id === loanId && (l.status === 'ACTIVE' || l.status === 'RESTRUCTURED'));
  if (!loan) return { ok: false, error: 'Active loan not found' };

  const payAmount = roundMoney(Math.min(loan.remainingBalance, amount ?? loan.remainingBalance));
  if (payAmount <= 0) return { ok: false, error: 'Repayment amount must be positive' };
  if (player.cash < payAmount) return { ok: false, error: 'Insufficient cash to repay loan' };

  player.cash = roundMoney(player.cash - payAmount);
  loan.remainingBalance = roundMoney(loan.remainingBalance - payAmount);
  if (loan.remainingBalance <= 0.01) {
    loan.remainingBalance = 0;
    loan.status = 'REPAID';
    upgradeCreditRating(player);
  }

  recordLedger(state, {
    playerId,
    category: 'LOAN_REPAYMENT',
    direction: 'DEBIT',
    amount: payAmount,
    currencyCode: state.rules.defaultCurrency,
    balanceAfter: player.cash,
    description: `Repaid $${payAmount.toLocaleString()} on loan`,
  });

  recalculateAllNetWorths(state);
  return { ok: true, data: { loan, cash: player.cash } };
}

export function settleRoundBankingInterest(state: RoomRuntimeState): void {
  for (const player of Object.values(state.players)) {
    if (player.isSpectator || player.isBankrupt) continue;

    // 1. Savings interest (3% per 5 rounds or 0.6% per round)
    if (player.bankDeposit > 0) {
      const interest = roundMoney(player.bankDeposit * 0.008);
      if (interest > 0) {
        player.bankDeposit = roundMoney(player.bankDeposit + interest);
        player.bankInterestAccrued = roundMoney(player.bankInterestAccrued + interest);
        recordLedger(state, {
          playerId: player.userId,
          category: 'BANK_INTEREST',
          direction: 'CREDIT',
          amount: interest,
          currencyCode: state.rules.defaultCurrency,
          balanceAfter: player.cash,
          description: `Savings deposit interest earned`,
        });
      }
    }

    // 2. Loan installment & interest accrual
    for (const loan of player.loans) {
      if (loan.status !== 'ACTIVE' && loan.status !== 'RESTRUCTURED') continue;
      const installment = roundMoney(loan.remainingBalance / Math.max(1, loan.roundsRemaining));
      if (player.cash >= installment) {
        player.cash = roundMoney(player.cash - installment);
        loan.remainingBalance = roundMoney(loan.remainingBalance - installment);
        loan.roundsRemaining = Math.max(0, loan.roundsRemaining - 1);
        if (loan.remainingBalance <= 0.01) {
          loan.remainingBalance = 0;
          loan.status = 'REPAID';
          upgradeCreditRating(player);
        }
        recordLedger(state, {
          playerId: player.userId,
          category: 'LOAN_INSTALLMENT',
          direction: 'DEBIT',
          amount: installment,
          currencyCode: state.rules.defaultCurrency,
          balanceAfter: player.cash,
          description: `Scheduled loan installment`,
        });
      } else {
        // Default penalty & credit downgrade
        const penalty = roundMoney(loan.remainingBalance * 0.05);
        loan.remainingBalance = roundMoney(loan.remainingBalance + penalty);
        downgradeCreditRating(player);
        addFeed(state, `${player.displayName} missed a loan installment and incurred a penalty`, 'BANK');
      }
    }
  }
}

const RATING_ORDER: PlayerRuntimeState['creditRating'][] = ['D', 'C', 'B', 'BB', 'BBB', 'A', 'AA', 'AAA'];

function upgradeCreditRating(player: PlayerRuntimeState): void {
  const idx = RATING_ORDER.indexOf(player.creditRating);
  if (idx >= 0 && idx < RATING_ORDER.length - 1) {
    player.creditRating = RATING_ORDER[idx + 1];
  }
}

export function downgradeCreditRating(player: PlayerRuntimeState): void {
  const idx = RATING_ORDER.indexOf(player.creditRating);
  if (idx > 0) {
    player.creditRating = RATING_ORDER[idx - 1];
  }
}

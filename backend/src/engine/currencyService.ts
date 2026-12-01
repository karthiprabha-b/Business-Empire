import { recalculateAllNetWorths, recordLedger, roundMoney } from './economyEngine';
import { RoomRuntimeState } from './types';

export interface CurrencyResult {
  ok: boolean;
  error?: string;
  data?: Record<string, unknown>;
}

export function exchangeCurrency(
  state: RoomRuntimeState,
  playerId: string,
  fromCurrency: string,
  toCurrency: string,
  fromAmount: number
): CurrencyResult {
  if (!state.rules.currencyExchangeEnabled) {
    return { ok: false, error: 'Currency exchange is disabled in this match' };
  }
  const player = state.players[playerId];
  const fromRate = state.currencyRates[fromCurrency];
  const toRate = state.currencyRates[toCurrency];
  if (!player || !fromRate || !toRate) {
    return { ok: false, error: 'Invalid player or currency code' };
  }
  if (fromCurrency === toCurrency) {
    return { ok: false, error: 'Source and target currencies must differ' };
  }
  if (fromAmount <= 0 || !Number.isFinite(fromAmount)) {
    return { ok: false, error: 'Exchange amount must be positive' };
  }

  const cleanFrom = roundMoney(fromAmount);
  const currentFromBal =
    fromCurrency === 'BC' ? player.cash : (player.currencyBalances[fromCurrency] ?? 0);

  if (currentFromBal < cleanFrom) {
    return { ok: false, error: `Insufficient ${fromCurrency} balance` };
  }

  const valueInBc = cleanFrom * fromRate.rateToBc;
  const fxFeeBc = roundMoney(valueInBc * 0.01);
  const netBc = Math.max(0, valueInBc - fxFeeBc);
  const convertedToAmount = roundMoney(netBc / toRate.rateToBc);

  if (fromCurrency === 'BC') {
    player.cash = roundMoney(player.cash - cleanFrom);
  } else {
    player.currencyBalances[fromCurrency] = roundMoney(currentFromBal - cleanFrom);
  }

  if (toCurrency === 'BC') {
    player.cash = roundMoney(player.cash + convertedToAmount);
  } else {
    player.currencyBalances[toCurrency] = roundMoney(
      (player.currencyBalances[toCurrency] ?? 0) + convertedToAmount
    );
  }

  recordLedger(state, {
    playerId,
    category: 'CURRENCY_EXCHANGE',
    direction: 'DEBIT',
    amount: roundMoney(valueInBc),
    currencyCode: 'BC',
    balanceAfter: player.cash,
    description: `Converted ${cleanFrom} ${fromCurrency} → ${convertedToAmount} ${toCurrency}`,
    breakdown: {
      fromAmount: cleanFrom,
      toAmount: convertedToAmount,
      rateApplied: roundMoney(fromRate.rateToBc / toRate.rateToBc),
      fxFeeBc,
    },
  });

  recalculateAllNetWorths(state);
  return {
    ok: true,
    data: {
      fromCurrency,
      toCurrency,
      fromAmount: cleanFrom,
      toAmount: convertedToAmount,
      fxFeeBc,
      cashBc: player.cash,
      currencyBalances: player.currencyBalances,
    },
  };
}

export function updateDynamicCurrencyRates(state: RoomRuntimeState): void {
  if (!state.rules.currencyExchangeEnabled) return;
  for (const rate of Object.values(state.currencyRates)) {
    if (rate.currencyCode === 'BC' || rate.volatility === 0) continue;
    const shift = (Math.random() * 2 - 1) * rate.volatility;
    rate.rateToBc = Math.max(0.001, Number((rate.rateToBc * (1 + shift)).toFixed(6)));
  }
}

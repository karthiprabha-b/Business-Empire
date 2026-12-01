import { v4 as uuid } from 'uuid';
import { addFeed, recalculateAllNetWorths, recordLedger, roundMoney } from './economyEngine';
import { RoomRuntimeState } from './types';

export interface StockResult {
  ok: boolean;
  error?: string;
  data?: Record<string, unknown>;
}

export function placeStockOrder(
  state: RoomRuntimeState,
  playerId: string,
  ticker: string,
  side: 'BUY' | 'SELL',
  orderType: 'MARKET' | 'LIMIT',
  quantity: number,
  limitPrice?: number
): StockResult {
  if (!state.rules.stockMarketEnabled) {
    return { ok: false, error: 'Stock market is disabled in this match' };
  }
  const player = state.players[playerId];
  const company = state.stocks[ticker];
  if (!player || !company) return { ok: false, error: 'Player or stock company not found' };
  if (player.isBankrupt) return { ok: false, error: 'Bankrupt players cannot trade stocks' };
  if (!Number.isInteger(quantity) || quantity <= 0) return { ok: false, error: 'Quantity must be a positive integer' };

  if (orderType === 'LIMIT') {
    if (!limitPrice || limitPrice <= 0) return { ok: false, error: 'Valid limit price is required' };
    const shouldFillImmediately =
      (side === 'BUY' && company.currentPrice <= limitPrice) ||
      (side === 'SELL' && company.currentPrice >= limitPrice);

    if (!shouldFillImmediately) {
      if (side === 'BUY') {
        const reserveNeeded = roundMoney(limitPrice * quantity * (1 + state.rules.transactionTaxRate));
        if (player.cash < reserveNeeded) return { ok: false, error: 'Insufficient cash to reserve for limit order' };
        player.cash = roundMoney(player.cash - reserveNeeded);
        player.reservedCash = roundMoney(player.reservedCash + reserveNeeded);
      } else {
        const held = player.shareHoldings[ticker]?.quantity ?? 0;
        if (held < quantity) return { ok: false, error: 'Insufficient shares to place limit sell order' };
      }

      const order = {
        id: uuid(),
        playerId,
        ticker,
        orderType,
        side,
        quantity,
        filledQty: 0,
        limitPrice,
        status: 'OPEN' as const,
        createdAt: Date.now(),
      };
      state.stockOrders.push(order);
      return { ok: true, data: { order, status: 'OPEN' } };
    }
  }

  return executeMarketStockTrade(state, playerId, ticker, side, quantity);
}

function executeMarketStockTrade(
  state: RoomRuntimeState,
  playerId: string,
  ticker: string,
  side: 'BUY' | 'SELL',
  quantity: number
): StockResult {
  const player = state.players[playerId];
  const company = state.stocks[ticker];
  if (!player || !company) return { ok: false, error: 'Invalid player or company' };

  const execPrice = company.currentPrice;
  const grossValue = roundMoney(execPrice * quantity);
  const fee = roundMoney(grossValue * state.rules.transactionTaxRate);

  if (side === 'BUY') {
    if (company.availableShares < quantity) {
      return { ok: false, error: `Only ${company.availableShares} shares available for ${ticker}` };
    }
    const totalCost = roundMoney(grossValue + fee);
    if (player.cash < totalCost) {
      return { ok: false, error: `Insufficient cash. Need $${totalCost.toLocaleString()}` };
    }

    player.cash = roundMoney(player.cash - totalCost);
    company.availableShares -= quantity;

    const existing = player.shareHoldings[ticker] ?? { quantity: 0, averageCost: 0 };
    const newQty = existing.quantity + quantity;
    const newAvg = roundMoney((existing.quantity * existing.averageCost + grossValue) / newQty);
    player.shareHoldings[ticker] = { quantity: newQty, averageCost: newAvg };

    // Supply/demand price bump capped by maxMovePercent
    const demandRatio = Math.min(company.maxMovePercent, (quantity / Math.max(1, company.totalShares)) * 2.5);
    company.currentPrice = roundMoney(company.currentPrice * (1 + demandRatio));
    company.priceHistory.push(company.currentPrice);
    if (company.priceHistory.length > 60) company.priceHistory.shift();

    recordLedger(state, {
      playerId,
      category: 'STOCK_BUY',
      direction: 'DEBIT',
      amount: totalCost,
      currencyCode: state.rules.defaultCurrency,
      balanceAfter: player.cash,
      description: `Bought ${quantity} ${ticker} @ $${execPrice}`,
      breakdown: { grossValue, transactionTax: fee, totalCost },
    });

    addFeed(state, `${player.displayName} bought ${quantity} shares of ${ticker}`, 'STOCK');
    recalculateAllNetWorths(state);
    return { ok: true, data: { ticker, side, quantity, execPrice, totalCost, holding: player.shareHoldings[ticker] } };
  } else {
    const existing = player.shareHoldings[ticker];
    if (!existing || existing.quantity < quantity) {
      return { ok: false, error: `Insufficient ${ticker} shares` };
    }

    const profit = Math.max(0, (execPrice - existing.averageCost) * quantity);
    const capGainsTax = roundMoney(profit * state.rules.capitalGainsTaxRate);
    const netProceeds = roundMoney(grossValue - fee - capGainsTax);

    player.cash = roundMoney(player.cash + netProceeds);
    company.availableShares += quantity;
    existing.quantity -= quantity;
    if (existing.quantity <= 0) {
      delete player.shareHoldings[ticker];
    }

    const supplyRatio = Math.min(company.maxMovePercent, (quantity / Math.max(1, company.totalShares)) * 2.5);
    company.currentPrice = Math.max(5, roundMoney(company.currentPrice * (1 - supplyRatio)));
    company.priceHistory.push(company.currentPrice);
    if (company.priceHistory.length > 60) company.priceHistory.shift();

    recordLedger(state, {
      playerId,
      category: 'STOCK_SELL',
      direction: 'CREDIT',
      amount: netProceeds,
      currencyCode: state.rules.defaultCurrency,
      balanceAfter: player.cash,
      description: `Sold ${quantity} ${ticker} @ $${execPrice}`,
      breakdown: { grossValue, transactionTax: fee, capitalGainsTax: capGainsTax, netProceeds },
    });

    addFeed(state, `${player.displayName} sold ${quantity} shares of ${ticker}`, 'STOCK');
    recalculateAllNetWorths(state);
    return { ok: true, data: { ticker, side, quantity, execPrice, netProceeds } };
  }
}

export function processRoundStockMarketAndDividends(state: RoomRuntimeState): void {
  if (!state.rules.stockMarketEnabled) return;

  // 1. Update stock prices within configured volatility & maxMovePercent bounds
  for (const company of Object.values(state.stocks)) {
    const sectorBoost = state.economy.sectorBoosts[company.sector] ?? 0;
    const marketPull = (state.economy.marketIndex - 100) / 1000;
    const noise = (Math.random() * 2 - 1) * company.volatility * 0.5;
    const rawPct = sectorBoost * 0.25 + marketPull + noise;
    const boundedPct = Math.max(-company.maxMovePercent, Math.min(company.maxMovePercent, rawPct));
    company.currentPrice = Math.max(5, roundMoney(company.currentPrice * (1 + boundedPct)));
    company.priceHistory.push(company.currentPrice);
    if (company.priceHistory.length > 60) company.priceHistory.shift();
  }

  // 2. Match open limit orders
  for (const order of state.stockOrders) {
    if (order.status !== 'OPEN' || !order.limitPrice) continue;
    const company = state.stocks[order.ticker];
    const player = state.players[order.playerId];
    if (!company || !player || player.isBankrupt) {
      order.status = 'CANCELLED';
      continue;
    }

    if (order.side === 'BUY' && company.currentPrice <= order.limitPrice) {
      const reserved = roundMoney(order.limitPrice * order.quantity * (1 + state.rules.transactionTaxRate));
      player.reservedCash = Math.max(0, roundMoney(player.reservedCash - reserved));
      player.cash = roundMoney(player.cash + reserved);
      const res = executeMarketStockTrade(state, order.playerId, order.ticker, 'BUY', order.quantity);
      order.status = res.ok ? 'FILLED' : 'CANCELLED';
      if (res.ok) order.filledQty = order.quantity;
    } else if (order.side === 'SELL' && company.currentPrice >= order.limitPrice) {
      const res = executeMarketStockTrade(state, order.playerId, order.ticker, 'SELL', order.quantity);
      order.status = res.ok ? 'FILLED' : 'CANCELLED';
      if (res.ok) order.filledQty = order.quantity;
    }
  }

  // 3. Pay periodic dividends every 3 rounds
  if (state.currentRound % 3 === 0) {
    for (const player of Object.values(state.players)) {
      if (player.isSpectator || player.isBankrupt) continue;
      let totalDiv = 0;
      for (const [ticker, holding] of Object.entries(player.shareHoldings)) {
        const company = state.stocks[ticker];
        if (!company || holding.quantity <= 0) continue;
        totalDiv += holding.quantity * company.currentPrice * company.dividendYield;
      }
      totalDiv = roundMoney(totalDiv);
      if (totalDiv > 0) {
        player.cash = roundMoney(player.cash + totalDiv);
        recordLedger(state, {
          playerId: player.userId,
          category: 'STOCK_DIVIDEND',
          direction: 'CREDIT',
          amount: totalDiv,
          currencyCode: state.rules.defaultCurrency,
          balanceAfter: player.cash,
          description: `Quarterly stock portfolio dividends`,
        });
      }
    }
  }
}

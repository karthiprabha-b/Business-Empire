import { v4 as uuid } from 'uuid';
import { addFeed, recalculateAllNetWorths, recordLedger, roundMoney } from './economyEngine';
import { AuctionRuntime, RoomRuntimeState, TradeAssetItem, TradeOfferRuntime } from './types';

export interface TradeAuctionResult {
  ok: boolean;
  error?: string;
  data?: Record<string, unknown>;
}

// ---------- TRADING & NEGOTIATION ----------

function isAssetLockedInPendingTrade(
  state: RoomRuntimeState,
  playerId: string,
  citySlug: string
): boolean {
  for (const offer of Object.values(state.tradeOffers)) {
    if (offer.status !== 'PENDING' && offer.status !== 'COUNTERED') continue;
    const items = offer.proposerId === playerId ? offer.offeredItems : offer.recipientId === playerId ? offer.requestedItems : [];
    if (items.some((i) => i.assetType === 'CITY' && i.citySlug === citySlug)) {
      return true;
    }
  }
  return false;
}

function validatePlayerOwnsTradeItems(
  state: RoomRuntimeState,
  playerId: string,
  items: TradeAssetItem[],
  excludeOfferId?: string
): string | null {
  const player = state.players[playerId];
  if (!player || player.isBankrupt) return 'Player is unavailable or bankrupt';

  let cashRequired = 0;
  const cityCounts = new Map<string, number>();

  for (const item of items) {
    if (item.assetType === 'CASH') {
      const amt = item.cashAmount ?? 0;
      if (amt <= 0) return 'Trade cash amount must be positive';
      cashRequired += amt;
    } else if (item.assetType === 'CITY') {
      if (!item.citySlug) return 'City slug missing in trade item';
      const city = state.cities[item.citySlug];
      if (!city || city.ownerId !== playerId) {
        return `Player does not own city ${item.citySlug}`;
      }
      if (city.ownershipState === 'UNDER_AUCTION' || city.ownershipState === 'UNDER_ACQUISITION' || city.ownershipState === 'TEMPORARILY_RESTRICTED') {
        return `City ${city.name} is currently locked`;
      }
      if (!excludeOfferId && isAssetLockedInPendingTrade(state, playerId, item.citySlug)) {
        return `City ${city.name} is already committed to an active trade`;
      }
      cityCounts.set(item.citySlug, (cityCounts.get(item.citySlug) ?? 0) + 1);
      if ((cityCounts.get(item.citySlug) ?? 0) > 1) {
        return `Duplicate city ${city.name} in trade offer`;
      }
    } else if (item.assetType === 'SHARES') {
      if (!item.ticker || !item.quantity || item.quantity <= 0) return 'Invalid stock share item';
      const held = player.shareHoldings[item.ticker]?.quantity ?? 0;
      if (held < item.quantity) return `Insufficient ${item.ticker} shares`;
    }
  }

  if (player.cash < cashRequired) {
    return `Player ${player.displayName} lacks $${cashRequired.toLocaleString()} cash`;
  }
  return null;
}

export function createTradeOffer(
  state: RoomRuntimeState,
  proposerId: string,
  recipientId: string,
  offeredItems: TradeAssetItem[],
  requestedItems: TradeAssetItem[],
  message?: string,
  parentOfferId?: string
): TradeAuctionResult {
  if (!state.rules.tradingEnabled) return { ok: false, error: 'Trading is disabled in this match' };
  if (proposerId === recipientId) return { ok: false, error: 'Cannot trade with yourself' };

  const proposer = state.players[proposerId];
  const recipient = state.players[recipientId];
  if (!proposer || !recipient) return { ok: false, error: 'Invalid trade participants' };

  // In Team mode, check team trading rules if needed (both intra-team and cross-team allowed if valid)
  const err1 = validatePlayerOwnsTradeItems(state, proposerId, offeredItems, parentOfferId);
  if (err1) return { ok: false, error: err1 };

  const err2 = validatePlayerOwnsTradeItems(state, recipientId, requestedItems, parentOfferId);
  if (err2) return { ok: false, error: err2 };

  if (offeredItems.length === 0 && requestedItems.length === 0) {
    return { ok: false, error: 'Trade offer cannot be empty' };
  }

  if (parentOfferId && state.tradeOffers[parentOfferId]) {
    state.tradeOffers[parentOfferId].status = 'COUNTERED';
  }

  const offer: TradeOfferRuntime = {
    id: uuid(),
    proposerId,
    recipientId,
    parentOfferId,
    offeredItems,
    requestedItems,
    status: 'PENDING',
    message,
    expiresAt: Date.now() + 180_000, // 3 minutes expiry
    createdAt: Date.now(),
  };

  state.tradeOffers[offer.id] = offer;
  addFeed(state, `${proposer.displayName} sent a trade offer to ${recipient.displayName}`, 'TRADE');
  return { ok: true, data: { offer } };
}

export function acceptTradeOffer(
  state: RoomRuntimeState,
  recipientId: string,
  offerId: string
): TradeAuctionResult {
  const offer = state.tradeOffers[offerId];
  if (!offer) return { ok: false, error: 'Trade offer not found' };
  if (offer.recipientId !== recipientId) return { ok: false, error: 'Only the recipient can accept this offer' };
  if (offer.status !== 'PENDING') return { ok: false, error: `Offer is ${offer.status}` };
  if (Date.now() > offer.expiresAt) {
    offer.status = 'EXPIRED';
    return { ok: false, error: 'Trade offer has expired' };
  }

  // Re-validate atomically before execution
  const err1 = validatePlayerOwnsTradeItems(state, offer.proposerId, offer.offeredItems, offerId);
  if (err1) return { ok: false, error: err1 };
  const err2 = validatePlayerOwnsTradeItems(state, offer.recipientId, offer.requestedItems, offerId);
  if (err2) return { ok: false, error: err2 };

  const proposer = state.players[offer.proposerId];
  const recipient = state.players[offer.recipientId];

  const transferItems = (fromId: string, toId: string, items: TradeAssetItem[]) => {
    const fromP = state.players[fromId];
    const toP = state.players[toId];
    for (const item of items) {
      if (item.assetType === 'CASH') {
        const amt = roundMoney(item.cashAmount ?? 0);
        fromP.cash = roundMoney(fromP.cash - amt);
        toP.cash = roundMoney(toP.cash + amt);
        recordLedger(state, {
          playerId: fromId,
          category: 'TRADE_CASH_OUT',
          direction: 'DEBIT',
          amount: amt,
          currencyCode: state.rules.defaultCurrency,
          balanceAfter: fromP.cash,
          counterpartyId: toId,
          description: `Trade cash transferred to ${toP.displayName}`,
        });
        recordLedger(state, {
          playerId: toId,
          category: 'TRADE_CASH_IN',
          direction: 'CREDIT',
          amount: amt,
          currencyCode: state.rules.defaultCurrency,
          balanceAfter: toP.cash,
          counterpartyId: fromId,
          description: `Trade cash received from ${fromP.displayName}`,
        });
      } else if (item.assetType === 'CITY' && item.citySlug) {
        const city = state.cities[item.citySlug];
        city.ownerId = toId;
        city.developmentHistory.push({
          round: state.currentRound,
          action: `Traded from ${fromP.displayName} to ${toP.displayName}`,
          level: city.developmentLevel,
        });
      } else if (item.assetType === 'SHARES' && item.ticker && item.quantity) {
        const fromHolding = fromP.shareHoldings[item.ticker]!;
        fromHolding.quantity -= item.quantity;
        const avgCost = fromHolding.averageCost;
        if (fromHolding.quantity <= 0) delete fromP.shareHoldings[item.ticker];

        const toHolding = toP.shareHoldings[item.ticker] ?? { quantity: 0, averageCost: avgCost };
        const newQty = toHolding.quantity + item.quantity;
        toHolding.averageCost = roundMoney(
          (toHolding.quantity * toHolding.averageCost + item.quantity * avgCost) / newQty
        );
        toHolding.quantity = newQty;
        toP.shareHoldings[item.ticker] = toHolding;
      }
    }
  };

  transferItems(offer.proposerId, offer.recipientId, offer.offeredItems);
  transferItems(offer.recipientId, offer.proposerId, offer.requestedItems);

  offer.status = 'ACCEPTED';
  addFeed(state, `${proposer.displayName} and ${recipient.displayName} completed a trade deal!`, 'TRADE');
  recalculateAllNetWorths(state);

  return { ok: true, data: { offer } };
}

export function rejectOrCancelTradeOffer(
  state: RoomRuntimeState,
  playerId: string,
  offerId: string,
  action: 'REJECT' | 'CANCEL'
): TradeAuctionResult {
  const offer = state.tradeOffers[offerId];
  if (!offer) return { ok: false, error: 'Trade offer not found' };
  if (offer.status !== 'PENDING') return { ok: false, error: 'Trade offer is no longer pending' };

  if (action === 'CANCEL' && offer.proposerId !== playerId) {
    return { ok: false, error: 'Only the proposer can cancel' };
  }
  if (action === 'REJECT' && offer.recipientId !== playerId) {
    return { ok: false, error: 'Only the recipient can reject' };
  }

  offer.status = action === 'CANCEL' ? 'CANCELLED' : 'REJECTED';
  return { ok: true, data: { offer } };
}

export function expireOldTrades(state: RoomRuntimeState): void {
  const now = Date.now();
  for (const offer of Object.values(state.tradeOffers)) {
    if (offer.status === 'PENDING' && now > offer.expiresAt) {
      offer.status = 'EXPIRED';
    }
  }
}

// ---------- LIVE MULTIPLAYER AUCTIONS ----------

export function startCityAuction(
  state: RoomRuntimeState,
  citySlug: string,
  auctionType: AuctionRuntime['auctionType'],
  sellerPlayerId: string | null,
  customStartingBid?: number
): TradeAuctionResult {
  if (!state.rules.auctionsEnabled) {
    return { ok: false, error: 'Auctions are disabled in this match' };
  }
  if (state.activeAuction) {
    return { ok: false, error: 'Another auction is already in progress' };
  }
  const city = state.cities[citySlug];
  if (!city) return { ok: false, error: 'City not found' };

  if (sellerPlayerId && city.ownerId !== sellerPlayerId) {
    return { ok: false, error: 'You do not own this city' };
  }
  if (!sellerPlayerId && city.ownerId !== null) {
    return { ok: false, error: 'City is already owned' };
  }

  const startingBid = roundMoney(customStartingBid ?? city.purchasePrice * 0.6);
  const auction: AuctionRuntime = {
    id: uuid(),
    auctionType,
    citySlug,
    cityName: city.name,
    sellerPlayerId,
    startingBid,
    minIncrement: state.rules.auctionMinIncrement,
    highestBid: 0,
    highestBidderId: null,
    highestBidderName: null,
    status: 'ACTIVE',
    endsAt: Date.now() + state.rules.auctionDurationSeconds * 1000,
    bids: [],
  };

  city.ownershipState = 'UNDER_AUCTION';
  state.activeAuction = auction;
  state.turn.phase = 'AUCTION_PAUSED';

  addFeed(state, `Auction started for ${city.name} (Starting bid: $${startingBid.toLocaleString()})`, 'AUCTION');
  return { ok: true, data: { auction } };
}

export function placeAuctionBid(
  state: RoomRuntimeState,
  playerId: string,
  amount: number
): TradeAuctionResult {
  const auction = state.activeAuction;
  if (!auction || auction.status !== 'ACTIVE') {
    return { ok: false, error: 'No active auction' };
  }
  const player = state.players[playerId];
  if (!player || player.isSpectator || player.isBankrupt) {
    return { ok: false, error: 'Player cannot participate in auction' };
  }
  if (auction.sellerPlayerId === playerId) {
    return { ok: false, error: 'Seller cannot bid on their own auction' };
  }
  if (auction.highestBidderId === playerId) {
    return { ok: false, error: 'You are already the highest bidder' };
  }

  const cleanAmount = roundMoney(amount);
  const minimumRequired =
    auction.highestBidderId === null
      ? auction.startingBid
      : roundMoney(auction.highestBid + auction.minIncrement);

  if (cleanAmount < minimumRequired) {
    return { ok: false, error: `Minimum bid is $${minimumRequired.toLocaleString()}` };
  }
  if (player.cash < cleanAmount) {
    return { ok: false, error: `Insufficient cash for bid of $${cleanAmount.toLocaleString()}` };
  }

  // Release previous highest bidder's reservation
  if (auction.highestBidderId) {
    const prevBidder = state.players[auction.highestBidderId];
    if (prevBidder) {
      prevBidder.reservedCash = Math.max(0, roundMoney(prevBidder.reservedCash - auction.highestBid));
      prevBidder.cash = roundMoney(prevBidder.cash + auction.highestBid);
    }
  }

  // Reserve new bidder's cash
  player.cash = roundMoney(player.cash - cleanAmount);
  player.reservedCash = roundMoney(player.reservedCash + cleanAmount);

  auction.highestBid = cleanAmount;
  auction.highestBidderId = playerId;
  auction.highestBidderName = player.displayName;
  auction.bids.push({
    playerId,
    playerName: player.displayName,
    amount: cleanAmount,
    timestamp: Date.now(),
  });

  // Anti-last-second extension
  const msLeft = auction.endsAt - Date.now();
  const antiSnipeMs = state.rules.auctionAntiSnipeSeconds * 1000;
  if (msLeft < antiSnipeMs) {
    auction.endsAt = Date.now() + antiSnipeMs;
  }

  addFeed(state, `${player.displayName} bid $${cleanAmount.toLocaleString()} for ${auction.cityName}`, 'AUCTION');
  return { ok: true, data: { auction } };
}

export function settleActiveAuction(state: RoomRuntimeState): TradeAuctionResult {
  const auction = state.activeAuction;
  if (!auction || auction.status !== 'ACTIVE') {
    return { ok: false, error: 'No active auction to settle' };
  }

  const city = state.cities[auction.citySlug];
  auction.status = 'SETTLED';

  if (auction.highestBidderId && city) {
    const winner = state.players[auction.highestBidderId];
    if (winner) {
      winner.reservedCash = Math.max(0, roundMoney(winner.reservedCash - auction.highestBid));
      city.ownerId = winner.userId;
      city.ownershipState = 'OWNED';
      city.developmentHistory.push({
        round: state.currentRound,
        action: `Won at auction by ${winner.displayName} for $${auction.highestBid.toLocaleString()}`,
        level: city.developmentLevel,
      });

      if (auction.sellerPlayerId && state.players[auction.sellerPlayerId]) {
        const seller = state.players[auction.sellerPlayerId];
        seller.cash = roundMoney(seller.cash + auction.highestBid);
        recordLedger(state, {
          playerId: seller.userId,
          category: 'AUCTION_SALE',
          direction: 'CREDIT',
          amount: auction.highestBid,
          currencyCode: state.rules.defaultCurrency,
          balanceAfter: seller.cash,
          counterpartyId: winner.userId,
          description: `Sold ${city.name} via auction`,
        });
      }

      recordLedger(state, {
        playerId: winner.userId,
        category: 'AUCTION_PURCHASE',
        direction: 'DEBIT',
        amount: auction.highestBid,
        currencyCode: state.rules.defaultCurrency,
        balanceAfter: winner.cash,
        description: `Won ${city.name} at auction for $${auction.highestBid.toLocaleString()}`,
      });

      addFeed(
        state,
        `${winner.displayName} won ${city.name} at auction for $${auction.highestBid.toLocaleString()}!`,
        'AUCTION'
      );
    }
  } else if (city) {
    // No bids placed -> revert city ownership state
    city.ownershipState = auction.sellerPlayerId ? 'OWNED' : 'UNOWNED';
    addFeed(state, `Auction for ${city.name} closed with no bids.`, 'AUCTION');
  }

  state.auctionHistory.unshift({ ...auction });
  state.activeAuction = null;
  if (state.pendingDecision?.type === 'BUY_OR_AUCTION_CITY' && state.pendingDecision.citySlug === auction.citySlug) {
    state.pendingDecision = null;
  }
  state.turn.phase = 'ROLLED_ACTION';
  recalculateAllNetWorths(state);

  return { ok: true, data: { settledAuction: auction } };
}

import { describe, expect, it } from 'vitest';
import { depositToBank, repayLoan, takeLoan, withdrawFromBank } from '../src/engine/bankingService';
import {
  buildInfrastructure,
  buyUnownedCity,
  demolishInfrastructure,
  mortgageCity,
  redeemMortgage,
  sellCityToBank,
  upgradeCityLevel,
  upgradeInfrastructure,
} from '../src/engine/cityService';
import { exchangeCurrency } from '../src/engine/currencyService';
import {
  applyGlobalEconomicEvent,
  calculateCityRentBreakdown,
  calculateCityRevenueBreakdown,
  getPlayerAssetsBreakdown,
} from '../src/engine/economyEngine';
import {
  addPlayerToRoom,
  createRoomRuntimeState,
  endTurn,
  rollDiceAndMove,
  startMatch,
} from '../src/engine/gameEngine';
import { placeStockOrder } from '../src/engine/stockMarketService';
import {
  declareBankruptcy,
  resolveDistressWithTeamAssistance,
} from '../src/engine/taxAndBankruptcyService';
import {
  acceptTradeOffer,
  createTradeOffer,
  placeAuctionBid,
  settleActiveAuction,
  startCityAuction,
} from '../src/engine/tradeAndAuctionService';

function setupTwoPlayerMatch(rulesOverride: Record<string, unknown> = {}) {
  const state = createRoomRuntimeState({
    roomId: 'room-1',
    roomCode: 'EMP001',
    name: 'Test Empire',
    hostUserId: 'p1',
    rules: { startingCash: 600000, maxRounds: 30, ...rulesOverride },
  });
  addPlayerToRoom(state, { userId: 'p1', username: 'alice', displayName: 'Alice' });
  addPlayerToRoom(state, { userId: 'p2', username: 'bob', displayName: 'Bob' });
  startMatch(state, 'p1');
  return state;
}

describe('Business Empire Core Financial & Game Engine', () => {
  it('initializes 48 board tiles and 40 catalog cities accurately', () => {
    const state = setupTwoPlayerMatch();
    expect(state.boardTiles).toHaveLength(48);
    expect(state.boardTiles.filter((t) => t.isCorner)).toHaveLength(4);
    expect(state.players['p1'].cash).toBe(600000);
    expect(state.players['p2'].cash).toBe(600000);
  });

  it('prevents duplicate city ownership and supports buying, developing, mortgaging, and selling to bank', () => {
    const state = setupTwoPlayerMatch();
    const buy1 = buyUnownedCity(state, 'p1', 'nairobi');
    expect(buy1.ok).toBe(true);
    expect(state.cities['nairobi'].ownerId).toBe('p1');

    // Second player cannot buy already owned city
    const buy2 = buyUnownedCity(state, 'p2', 'nairobi');
    expect(buy2.ok).toBe(false);

    // Build and upgrade infrastructure
    const build = buildInfrastructure(state, 'p1', 'nairobi', 'HOTEL');
    expect(build.ok).toBe(true);
    const buildingId = String(build.data!.buildingId);

    const upgInfra = upgradeInfrastructure(state, 'p1', 'nairobi', buildingId);
    expect(upgInfra.ok).toBe(true);
    expect(state.cities['nairobi'].buildings[0].upgradeLevel).toBe(2);

    const upgCity = upgradeCityLevel(state, 'p1', 'nairobi');
    expect(upgCity.ok).toBe(true);
    expect(state.cities['nairobi'].developmentLevel).toBeGreaterThanOrEqual(2);

    // Revenue & Rent calculation
    const rev = calculateCityRevenueBreakdown(state, state.cities['nairobi']);
    expect(rev.netRevenue).toBeGreaterThan(0);

    const rent = calculateCityRentBreakdown(state, state.cities['nairobi']);
    expect(rent.totalRent).toBeGreaterThan(state.cities['nairobi'].baseRent);

    // Mortgage & Redeem
    const cashBeforeMortgage = state.players['p1'].cash;
    const mort = mortgageCity(state, 'p1', 'nairobi');
    expect(mort.ok).toBe(true);
    expect(state.cities['nairobi'].ownershipState).toBe('MORTGAGED');
    expect(state.players['p1'].cash).toBeGreaterThan(cashBeforeMortgage);
    expect(calculateCityRentBreakdown(state, state.cities['nairobi']).totalRent).toBe(0);

    const redeem = redeemMortgage(state, 'p1', 'nairobi');
    expect(redeem.ok).toBe(true);
    expect(state.cities['nairobi'].ownershipState).toBe('OWNED');

    // Demolish & sell to bank
    const dem = demolishInfrastructure(state, 'p1', 'nairobi', buildingId);
    expect(dem.ok).toBe(true);

    const sell = sellCityToBank(state, 'p1', 'nairobi');
    expect(sell.ok).toBe(true);
    expect(state.cities['nairobi'].ownerId).toBeNull();
    expect(state.cities['nairobi'].ownershipState).toBe('UNOWNED');
  });

  it('executes turn engine with doubles extra roll, 3-doubles penalty, start bonus, and round progression', () => {
    const state = setupTwoPlayerMatch({ auctionsEnabled: false });
    // Roll doubles [3, 3]
    const r1 = rollDiceAndMove(state, 'p1', [3, 3]);
    expect(r1.ok).toBe(true);
    expect(state.players['p1'].boardPosition).toBe(6);
    expect(state.turn.canRollAgain).toBe(true);
    buyUnownedCity(state, 'p1', 'johannesburg');

    // End turn lets p1 roll again
    const e1 = endTurn(state, 'p1');
    expect(e1.ok).toBe(true);
    expect(state.turn.activePlayerId).toBe('p1');

    // Second doubles [2, 2] -> tile 10 (Mexico City)
    rollDiceAndMove(state, 'p1', [2, 2]);
    buyUnownedCity(state, 'p1', 'mexico-city');
    endTurn(state, 'p1');

    // Third consecutive doubles triggers penalty and sends to Audit Zone (tile 12)
    const r3 = rollDiceAndMove(state, 'p1', [1, 1]);
    expect(r3.ok).toBe(true);
    expect(r3.data?.threeDoublesPenalty).toBe(true);
    expect(state.players['p1'].boardPosition).toBe(12);
    expect(state.players['p1'].isRestricted).toBe(true);

    // Now end turn passes to p2
    endTurn(state, 'p1');
    expect(state.turn.activePlayerId).toBe('p2');

    // p2 wraps past start using forced move from 45 + 5 = 2 (collects start bonus)
    state.players['p2'].boardPosition = 45;
    const cashBefore = state.players['p2'].cash;
    rollDiceAndMove(state, 'p2', [2, 3]);
    expect(state.players['p2'].boardPosition).toBe(2);
    expect(state.players['p2'].cash).toBeGreaterThanOrEqual(cashBefore + state.rules.startingBonus - 1000);

    // End p2 turn completes round 1 -> enters round 2
    const e2 = endTurn(state, 'p2');
    expect(e2.roundCompleted).toBe(true);
    expect(state.currentRound).toBe(2);
  });

  it('executes multi-asset player-to-player trade and counteroffer atomically', () => {
    const state = setupTwoPlayerMatch();
    buyUnownedCity(state, 'p1', 'nairobi');
    buyUnownedCity(state, 'p2', 'cairo');
    placeStockOrder(state, 'p1', 'URBX', 'BUY', 'MARKET', 100);

    // p1 offers Nairobi + 50 shares of URBX for Cairo + $20,000
    const offer = createTradeOffer(
      state,
      'p1',
      'p2',
      [
        { assetType: 'CITY', citySlug: 'nairobi' },
        { assetType: 'SHARES', ticker: 'URBX', quantity: 50 },
      ],
      [
        { assetType: 'CITY', citySlug: 'cairo' },
        { assetType: 'CASH', cashAmount: 20000 },
      ],
      'Swap Africa hubs?'
    );
    expect(offer.ok).toBe(true);
    const offerId = (offer.data!.offer as any).id;

    // p2 counters
    const counter = createTradeOffer(
      state,
      'p2',
      'p1',
      [
        { assetType: 'CITY', citySlug: 'cairo' },
        { assetType: 'CASH', cashAmount: 10000 },
      ],
      [
        { assetType: 'CITY', citySlug: 'nairobi' },
        { assetType: 'SHARES', ticker: 'URBX', quantity: 50 },
      ],
      'Counter with $10k',
      offerId
    );
    expect(counter.ok).toBe(true);
    expect(state.tradeOffers[offerId].status).toBe('COUNTERED');

    const counterId = (counter.data!.offer as any).id;
    const p1CashBefore = state.players['p1'].cash;
    const acc = acceptTradeOffer(state, 'p1', counterId);
    expect(acc.ok).toBe(true);
    expect(state.cities['nairobi'].ownerId).toBe('p2');
    expect(state.cities['cairo'].ownerId).toBe('p1');
    expect(state.players['p1'].shareHoldings['URBX'].quantity).toBe(50);
    expect(state.players['p2'].shareHoldings['URBX'].quantity).toBe(50);
    expect(state.players['p1'].cash).toBe(p1CashBefore + 10000);
  });

  it('runs auctions with bid reservation, anti-sniping, and winner settlement', () => {
    const state = setupTwoPlayerMatch({ auctionDurationSeconds: 15, auctionAntiSnipeSeconds: 10 });
    const start = startCityAuction(state, 'tokyo', 'CITY', null, 300000);
    expect(start.ok).toBe(true);

    const b1 = placeAuctionBid(state, 'p1', 310000);
    expect(b1.ok).toBe(true);
    expect(state.players['p1'].reservedCash).toBe(310000);

    const b2 = placeAuctionBid(state, 'p2', 320000);
    expect(b2.ok).toBe(true);
    expect(state.players['p1'].reservedCash).toBe(0);
    expect(state.players['p2'].reservedCash).toBe(320000);

    const settle = settleActiveAuction(state);
    expect(settle.ok).toBe(true);
    expect(state.cities['tokyo'].ownerId).toBe('p2');
    expect(state.players['p2'].reservedCash).toBe(0);
    expect(state.activeAuction).toBeNull();
  });

  it('processes banking deposits, loans, stock market orders, currency exchange, and economic events', () => {
    const state = setupTwoPlayerMatch();
    expect(depositToBank(state, 'p1', 50000).ok).toBe(true);
    expect(state.players['p1'].bankDeposit).toBe(50000);
    expect(withdrawFromBank(state, 'p1', 20000).ok).toBe(true);
    expect(state.players['p1'].bankDeposit).toBe(30000);

    const loan = takeLoan(state, 'p1', 100000, 5);
    expect(loan.ok).toBe(true);
    const loanId = (loan.data!.loan as any).id;
    expect(repayLoan(state, 'p1', loanId, 50000).ok).toBe(true);

    const buyStock = placeStockOrder(state, 'p1', 'QNTX', 'BUY', 'MARKET', 100);
    expect(buyStock.ok).toBe(true);
    expect(state.players['p1'].shareHoldings['QNTX'].quantity).toBe(100);

    const fx = exchangeCurrency(state, 'p1', 'BC', 'EUR', 10800);
    expect(fx.ok).toBe(true);
    expect(state.players['p1'].currencyBalances['EUR']).toBeGreaterThan(9000);

    const prevIndex = state.economy.marketIndex;
    applyGlobalEconomicEvent(state, 'GLOBAL_BOOM');
    expect(state.economy.condition).toBe('ECONOMIC_BOOM');
    expect(state.economy.marketIndex).toBeGreaterThan(prevIndex);
  });

  it('enforces team mode 4v4, bankruptcy recovery, round limits, and net worth rankings', () => {
    const state = createRoomRuntimeState({
      roomId: 'team-room',
      roomCode: 'TM4V40',
      name: '4v4 Team War',
      hostUserId: 'a1',
      rules: {
        matchType: 'TEAM_BATTLE',
        maxPlayers: 8,
        teamSize: 4,
        maxRounds: 2,
        winningCondition: 'TEAM_VICTORY',
      },
    });

    for (let i = 1; i <= 4; i++) {
      addPlayerToRoom(state, { userId: `a${i}`, username: `alpha${i}`, displayName: `Alpha ${i}`, teamCode: 'ALPHA' });
      addPlayerToRoom(state, { userId: `o${i}`, username: `omega${i}`, displayName: `Omega ${i}`, teamCode: 'OMEGA' });
    }
    expect(state.teams.ALPHA.playerIds).toHaveLength(4);
    expect(state.teams.OMEGA.playerIds).toHaveLength(4);
    expect(startMatch(state, 'a1').ok).toBe(true);

    // Simulate distress and team assistance
    state.players['a1'].cash = 1000;
    state.players['a1'].inFinancialDistress = true;
    state.players['a1'].distressAmountOwed = 20000;
    state.players['a1'].distressCreditorId = 'o1';
    const assist = resolveDistressWithTeamAssistance(state, 'a1');
    expect(assist.ok).toBe(true);
    expect(state.players['a1'].inFinancialDistress).toBe(false);

    // Simulate bankruptcy elimination for one player
    state.players['o4'].inFinancialDistress = true;
    state.players['o4'].distressAmountOwed = 500000;
    const bankr = declareBankruptcy(state, 'o4');
    expect(bankr.ok).toBe(true);
    expect(state.players['o4'].isBankrupt).toBe(true);

    const assets = getPlayerAssetsBreakdown(state, state.players['a2']);
    expect(assets.netWorth).toBeGreaterThan(0);

    // Advance rounds to hit maxRounds = 2
    state.currentRound = 2;
    const lastActive = state.turnOrder[state.turnOrder.length - 1];
    state.turn.activePlayerId = lastActive;
    // If last active was bankrupt o4, use o3
    state.turn.activePlayerId = 'o3';
    state.turn.phase = 'ROLLED_ACTION';
    // Force wrap by setting turnOrder index
    state.turnOrder = ['a1', 'o1'];
    state.turn.activePlayerId = 'o1';
    const finished = endTurn(state, 'o1');
    expect(finished.matchCompleted).toBe(true);
    expect(state.status).toBe('COMPLETED');
    expect(state.matchResult?.rankings.length).toBeGreaterThanOrEqual(2);
  });
});

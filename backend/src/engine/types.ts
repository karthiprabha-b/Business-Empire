export type MatchType =
  | 'FREE_FOR_ALL'
  | 'TEAM_BATTLE'
  | 'PRIVATE_ROOM'
  | 'PUBLIC_MATCHMAKING'
  | 'TOURNAMENT'
  | 'CUSTOM';

export type WinningCondition =
  | 'HIGHEST_NET_WORTH'
  | 'TARGET_WEALTH'
  | 'GLOBAL_DOMINATION'
  | 'TEAM_VICTORY'
  | 'BANKRUPTCY_VICTORY';

export type BankruptcyMode =
  | 'ELIMINATE_AND_AUCTION'
  | 'RESCUE_LOAN'
  | 'RESTRUCTURE_AND_CONTINUE';

export type EconomicCondition =
  | 'ECONOMIC_BOOM'
  | 'STABLE_MARKET'
  | 'INFLATION'
  | 'RECESSION'
  | 'GLOBAL_FINANCIAL_CRISIS'
  | 'MARKET_RECOVERY'
  | 'TECHNOLOGY_BOOM'
  | 'ENERGY_CRISIS'
  | 'TOURISM_BOOM'
  | 'TRADE_DISRUPTION'
  | 'INFRASTRUCTURE_EXPANSION';

export type CityOwnershipState =
  | 'UNOWNED'
  | 'OWNED'
  | 'MORTGAGED'
  | 'UNDER_AUCTION'
  | 'UNDER_ACQUISITION'
  | 'TEMPORARILY_RESTRICTED';

export interface GameRulesConfig {
  matchType: MatchType;
  maxPlayers: number;
  teamSize: number; // 0 for FFA, 2/3/4 for 2v2/3v3/4v4
  startingCash: number;
  maxRounds: number; // 0 = unlimited
  turnTimerSeconds: number;
  startingBonus: number;
  currencySymbol: string;
  defaultCurrency: string;
  diceCount: number;
  diceSides: number;
  consecutiveDoublesLimit: number;
  doublesPenaltyAmount: number;
  autoActionOnTimeout: 'AUTO_END_TURN' | 'AUTO_ROLL_AND_END';
  bankBuybackRate: number;
  mortgageLoanRate: number;
  mortgageInterestRate: number;
  baseLoanInterestRate: number;
  maxLoanToNetWorthRatio: number;
  cityOwnershipTaxRate: number;
  infrastructureTaxRate: number;
  transactionTaxRate: number;
  capitalGainsTaxRate: number;
  developmentPermitFeeRate: number;
  auctionDurationSeconds: number;
  auctionMinIncrement: number;
  auctionAntiSnipeSeconds: number;
  stockMarketEnabled: boolean;
  currencyExchangeEnabled: boolean;
  globalEventsEnabled: boolean;
  tradingEnabled: boolean;
  auctionsEnabled: boolean;
  teamSharedTreasury: boolean;
  teamAssistanceEnabled: boolean;
  bankruptcyMode: BankruptcyMode;
  winningCondition: WinningCondition;
  targetWealthAmount: number;
  dominationCitiesCount: number;
  allowSpectators: boolean;
  isPrivate: boolean;
  enabledCitySlugs?: string[];
}

export const DEFAULT_GAME_RULES: GameRulesConfig = {
  matchType: 'FREE_FOR_ALL',
  maxPlayers: 4,
  teamSize: 0,
  startingCash: 100000,
  maxRounds: 30,
  turnTimerSeconds: 90,
  startingBonus: 20000,
  currencySymbol: '$',
  defaultCurrency: 'BC',
  diceCount: 2,
  diceSides: 6,
  consecutiveDoublesLimit: 3,
  doublesPenaltyAmount: 10000,
  autoActionOnTimeout: 'AUTO_END_TURN',
  bankBuybackRate: 0.75,
  mortgageLoanRate: 0.5,
  mortgageInterestRate: 0.1,
  baseLoanInterestRate: 0.08,
  maxLoanToNetWorthRatio: 0.6,
  cityOwnershipTaxRate: 0.02,
  infrastructureTaxRate: 0.015,
  transactionTaxRate: 0.01,
  capitalGainsTaxRate: 0.05,
  developmentPermitFeeRate: 0.02,
  auctionDurationSeconds: 30,
  auctionMinIncrement: 5000,
  auctionAntiSnipeSeconds: 10,
  stockMarketEnabled: true,
  currencyExchangeEnabled: true,
  globalEventsEnabled: true,
  tradingEnabled: true,
  auctionsEnabled: true,
  teamSharedTreasury: false,
  teamAssistanceEnabled: true,
  bankruptcyMode: 'ELIMINATE_AND_AUCTION',
  winningCondition: 'HIGHEST_NET_WORTH',
  targetWealthAmount: 2000000,
  dominationCitiesCount: 18,
  allowSpectators: true,
  isPrivate: false,
};

export interface EconomyState {
  condition: EconomicCondition;
  marketIndex: number;
  inflationRate: number;
  interestRateModifier: number;
  tourismDemand: number;
  industrialDemand: number;
  constructionCostMultiplier: number;
  operatingCostMultiplier: number;
  rentMultiplier: number;
  demandMultiplier: number;
  sectorBoosts: Record<string, number>;
  buildingBoosts: Record<string, number>;
  latestEventTitle: string;
  latestEventDescription: string;
}

export interface CityBuildingState {
  id: string;
  infrastructureCode: string;
  name: string;
  category: string;
  upgradeLevel: number;
  turnsRemaining: number;
  isOperational: boolean;
  constructionCost: number;
  maintenanceCost: number;
  revenueGeneration: number;
  developmentScore: number;
}

export interface CityRuntimeState {
  id: string;
  slug: string;
  name: string;
  country: string;
  continent: string;
  regionGroup: string;
  imageKey: string;
  colorHex: string;
  tileIndex: number;
  priceTier: string;
  purchasePrice: number;
  baseRent: number;
  baseDevelopmentRevenue: number;
  developmentCost: number;
  economicDemand: number;
  riskScore: number;
  marketValuation: number;
  ownerId: string | null;
  ownershipState: CityOwnershipState;
  developmentLevel: number; // 0..4
  buildings: CityBuildingState[];
  mortgagePrincipal: number;
  mortgageRedemptionAmount: number;
  accumulatedRevenue: number;
  developmentHistory: Array<{ round: number; action: string; level: number }>;
}

export interface BoardTileRuntime {
  tileIndex: number;
  side: number;
  positionOnSide: number;
  isCorner: boolean;
  tileType: string;
  label: string;
  subtitle: string;
  colorHex: string;
  citySlug?: string;
}

export interface LoanState {
  id: string;
  playerId: string;
  principal: number;
  remainingBalance: number;
  interestRate: number;
  repaymentRounds: number;
  roundsRemaining: number;
  collateralCitySlugs: string[];
  status: 'ACTIVE' | 'REPAID' | 'DEFAULTED' | 'RESTRUCTURED';
  isEmergency: boolean;
  createdRound: number;
}

export interface StockCompanyRuntime {
  ticker: string;
  name: string;
  sector: string;
  description: string;
  basePrice: number;
  currentPrice: number;
  totalShares: number;
  availableShares: number;
  dividendYield: number;
  volatility: number;
  maxMovePercent: number;
  priceHistory: number[];
}

export interface StockOrderRuntime {
  id: string;
  playerId: string;
  ticker: string;
  orderType: 'MARKET' | 'LIMIT';
  side: 'BUY' | 'SELL';
  quantity: number;
  filledQty: number;
  limitPrice?: number;
  status: 'OPEN' | 'FILLED' | 'CANCELLED';
  createdAt: number;
}

export interface CurrencyRateRuntime {
  currencyCode: string;
  name: string;
  symbol: string;
  rateToBc: number;
  volatility: number;
}

export interface TradeAssetItem {
  assetType: 'CASH' | 'CITY' | 'SHARES' | 'INFRASTRUCTURE';
  citySlug?: string;
  ticker?: string;
  quantity?: number;
  cashAmount?: number;
  currencyCode?: string;
}

export interface TradeOfferRuntime {
  id: string;
  proposerId: string;
  recipientId: string;
  parentOfferId?: string;
  offeredItems: TradeAssetItem[];
  requestedItems: TradeAssetItem[];
  status: 'PENDING' | 'COUNTERED' | 'ACCEPTED' | 'REJECTED' | 'CANCELLED' | 'EXPIRED';
  message?: string;
  expiresAt: number;
  createdAt: number;
}

export interface AuctionBidRuntime {
  playerId: string;
  playerName: string;
  amount: number;
  timestamp: number;
}

export interface AuctionRuntime {
  id: string;
  auctionType: 'CITY' | 'BANK_ASSET' | 'PLAYER_INITIATED' | 'BANKRUPTCY_ASSET';
  citySlug: string;
  cityName: string;
  sellerPlayerId: string | null;
  startingBid: number;
  minIncrement: number;
  highestBid: number;
  highestBidderId: string | null;
  highestBidderName: string | null;
  status: 'ACTIVE' | 'SETTLED' | 'CANCELLED';
  endsAt: number;
  bids: AuctionBidRuntime[];
}

export interface LedgerEntryRuntime {
  id: string;
  round: number;
  playerId: string;
  category: string;
  direction: 'CREDIT' | 'DEBIT';
  amount: number;
  currencyCode: string;
  balanceAfter: number;
  counterpartyId?: string;
  description: string;
  timestamp: number;
  breakdown?: Record<string, number>;
}

export interface PlayerRuntimeState {
  userId: string;
  username: string;
  displayName: string;
  avatarUrl?: string;
  seatIndex: number;
  teamCode: 'ALPHA' | 'OMEGA' | null;
  tokenColor: string;
  tokenIcon: string;
  boardPosition: number;
  cash: number;
  reservedCash: number; // Reserved for active auction bids / limit orders
  currencyBalances: Record<string, number>; // USD, EUR, GBP, INR, JPY, AED
  bankDeposit: number;
  bankInterestAccrued: number;
  shareHoldings: Record<string, { quantity: number; averageCost: number }>;
  loans: LoanState[];
  creditRating: 'AAA' | 'AA' | 'A' | 'BBB' | 'BB' | 'B' | 'C' | 'D';
  receivables: number;
  isReady: boolean;
  isConnected: boolean;
  isSpectator: boolean;
  isBankrupt: boolean;
  isRestricted: boolean;
  restrictedTurns: number;
  consecutiveDoubles: number;
  inFinancialDistress: boolean;
  distressAmountOwed: number;
  distressCreditorId: string | null;
  netWorth: number;
}

export interface TeamRuntimeState {
  code: 'ALPHA' | 'OMEGA';
  name: string;
  colorHex: string;
  sharedTreasury: number;
  combinedScore: number;
  playerIds: string[];
}

export interface ChatMessageRuntime {
  id: string;
  userId: string;
  senderName: string;
  channel: 'GLOBAL' | 'TEAM';
  teamCode: string | null;
  content: string;
  timestamp: number;
}

export interface PendingDecisionState {
  type: 'BUY_OR_AUCTION_CITY' | 'RESOLVE_DISTRESS' | 'TRAVEL_CHOICE';
  playerId: string;
  citySlug?: string;
  amountOwed?: number;
  creditorId?: string | null;
}

export interface TurnState {
  turnNumber: number;
  activePlayerId: string | null;
  phase: 'WAITING_FOR_ROLL' | 'ROLLED_ACTION' | 'AUCTION_PAUSED' | 'DISTRESS_PAUSED' | 'MATCH_OVER';
  lastDice: number[];
  isDoubles: boolean;
  canRollAgain: boolean;
  turnStartedAt: number;
  turnExpiresAt: number;
}

export interface MatchResultSummary {
  winningCondition: WinningCondition;
  winnerPlayerIds: string[];
  winnerTeamCode: string | null;
  rankings: Array<{
    rank: number;
    userId: string;
    displayName: string;
    teamCode: string | null;
    cash: number;
    cityValue: number;
    infraValue: number;
    stockValue: number;
    receivables: number;
    liabilities: number;
    netWorth: number;
    citiesOwned: number;
    isBankrupt: boolean;
  }>;
}

export interface RoomRuntimeState {
  roomId: string;
  roomCode: string;
  name: string;
  hostUserId: string;
  status: 'WAITING' | 'IN_PROGRESS' | 'PAUSED' | 'COMPLETED' | 'CANCELLED';
  rules: GameRulesConfig;
  currentRound: number;
  turnOrder: string[];
  turn: TurnState;
  economy: EconomyState;
  boardTiles: BoardTileRuntime[];
  cities: Record<string, CityRuntimeState>;
  players: Record<string, PlayerRuntimeState>;
  teams: Record<string, TeamRuntimeState>;
  stocks: Record<string, StockCompanyRuntime>;
  stockOrders: StockOrderRuntime[];
  currencyRates: Record<string, CurrencyRateRuntime>;
  tradeOffers: Record<string, TradeOfferRuntime>;
  activeAuction: AuctionRuntime | null;
  auctionHistory: AuctionRuntime[];
  pendingDecision: PendingDecisionState | null;
  ledger: LedgerEntryRuntime[];
  feed: Array<{ id: string; round: number; message: string; category: string; timestamp: number }>;
  chat: ChatMessageRuntime[];
  matchResult: MatchResultSummary | null;
}

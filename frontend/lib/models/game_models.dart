class UserProfileModel {
  final String id;
  final String email;
  final String username;
  final String role;
  final String displayName;
  final String? bio;
  final String countryCode;
  final String onlineStatus;
  final bool onboardingCompleted;
  final bool soundEnabled;
  final bool musicEnabled;
  final double soundVolume;
  final double musicVolume;
  final int level;
  final int xp;
  final int eloRating;
  final int matchesPlayed;
  final int matchesWon;
  final double highestNetWorth;

  UserProfileModel({
    required this.id,
    required this.email,
    required this.username,
    required this.role,
    required this.displayName,
    this.bio,
    this.countryCode = 'US',
    this.onlineStatus = 'ONLINE',
    this.onboardingCompleted = false,
    this.soundEnabled = true,
    this.musicEnabled = true,
    this.soundVolume = 0.8,
    this.musicVolume = 0.5,
    this.level = 1,
    this.xp = 0,
    this.eloRating = 1200,
    this.matchesPlayed = 0,
    this.matchesWon = 0,
    this.highestNetWorth = 0,
  });

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    final profile = (json['profile'] as Map<String, dynamic>?) ?? json;
    return UserProfileModel(
      id: (json['id'] ?? profile['userId'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      username: (json['username'] ?? profile['displayName'] ?? 'Player').toString(),
      role: (json['role'] ?? 'PLAYER').toString(),
      displayName: (profile['displayName'] ?? json['username'] ?? 'Player').toString(),
      bio: profile['bio']?.toString(),
      countryCode: (profile['countryCode'] ?? 'US').toString(),
      onlineStatus: (profile['onlineStatus'] ?? 'ONLINE').toString(),
      onboardingCompleted: profile['onboardingCompleted'] == true,
      soundEnabled: profile['soundEnabled'] != false,
      musicEnabled: profile['musicEnabled'] != false,
      soundVolume: _toDouble(profile['soundVolume'], 0.8),
      musicVolume: _toDouble(profile['musicVolume'], 0.5),
      level: _toInt(profile['level'], 1),
      xp: _toInt(profile['xp'], 0),
      eloRating: _toInt(profile['eloRating'], 1200),
      matchesPlayed: _toInt(profile['matchesPlayed'], 0),
      matchesWon: _toInt(profile['matchesWon'], 0),
      highestNetWorth: _toDouble(profile['highestNetWorth'], 0),
    );
  }
}

class BoardTileModel {
  final int tileIndex;
  final int side;
  final int positionOnSide;
  final bool isCorner;
  final String tileType;
  final String label;
  final String subtitle;
  final String colorHex;
  final String? citySlug;

  BoardTileModel({
    required this.tileIndex,
    required this.side,
    required this.positionOnSide,
    required this.isCorner,
    required this.tileType,
    required this.label,
    required this.subtitle,
    required this.colorHex,
    this.citySlug,
  });

  factory BoardTileModel.fromJson(Map<String, dynamic> json) {
    return BoardTileModel(
      tileIndex: _toInt(json['tileIndex']),
      side: _toInt(json['side']),
      positionOnSide: _toInt(json['positionOnSide']),
      isCorner: json['isCorner'] == true,
      tileType: (json['tileType'] ?? 'CITY').toString(),
      label: (json['label'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      colorHex: (json['colorHex'] ?? '#1D4ED8').toString(),
      citySlug: json['citySlug']?.toString(),
    );
  }
}

class CityBuildingModel {
  final String id;
  final String infrastructureCode;
  final String name;
  final String category;
  final int upgradeLevel;
  final int turnsRemaining;
  final bool isOperational;
  final double constructionCost;
  final double maintenanceCost;
  final double revenueGeneration;
  final int developmentScore;

  CityBuildingModel({
    required this.id,
    required this.infrastructureCode,
    required this.name,
    required this.category,
    required this.upgradeLevel,
    required this.turnsRemaining,
    required this.isOperational,
    required this.constructionCost,
    required this.maintenanceCost,
    required this.revenueGeneration,
    required this.developmentScore,
  });

  factory CityBuildingModel.fromJson(Map<String, dynamic> json) {
    return CityBuildingModel(
      id: (json['id'] ?? '').toString(),
      infrastructureCode: (json['infrastructureCode'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      upgradeLevel: _toInt(json['upgradeLevel'], 1),
      turnsRemaining: _toInt(json['turnsRemaining'], 0),
      isOperational: json['isOperational'] != false,
      constructionCost: _toDouble(json['constructionCost']),
      maintenanceCost: _toDouble(json['maintenanceCost']),
      revenueGeneration: _toDouble(json['revenueGeneration']),
      developmentScore: _toInt(json['developmentScore']),
    );
  }
}

class CityModel {
  final String id;
  final String slug;
  final String name;
  final String country;
  final String continent;
  final String regionGroup;
  final String imageKey;
  final String colorHex;
  final int tileIndex;
  final String priceTier;
  final double purchasePrice;
  final double baseRent;
  final double baseDevelopmentRevenue;
  final double developmentCost;
  final double economicDemand;
  final double riskScore;
  final double marketValuation;
  final String? ownerId;
  final String ownershipState;
  final int developmentLevel;
  final List<CityBuildingModel> buildings;
  final double mortgagePrincipal;
  final double mortgageRedemptionAmount;
  final double accumulatedRevenue;

  CityModel({
    required this.id,
    required this.slug,
    required this.name,
    required this.country,
    required this.continent,
    required this.regionGroup,
    required this.imageKey,
    required this.colorHex,
    required this.tileIndex,
    required this.priceTier,
    required this.purchasePrice,
    required this.baseRent,
    required this.baseDevelopmentRevenue,
    required this.developmentCost,
    required this.economicDemand,
    required this.riskScore,
    required this.marketValuation,
    required this.ownerId,
    required this.ownershipState,
    required this.developmentLevel,
    required this.buildings,
    required this.mortgagePrincipal,
    required this.mortgageRedemptionAmount,
    required this.accumulatedRevenue,
  });

  factory CityModel.fromJson(Map<String, dynamic> json) {
    final bList = (json['buildings'] as List?) ?? [];
    return CityModel(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      continent: (json['continent'] ?? '').toString(),
      regionGroup: (json['regionGroup'] ?? '').toString(),
      imageKey: (json['imageKey'] ?? '').toString(),
      colorHex: (json['colorHex'] ?? '#1D4ED8').toString(),
      tileIndex: _toInt(json['tileIndex']),
      priceTier: (json['priceTier'] ?? 'MEDIUM').toString(),
      purchasePrice: _toDouble(json['purchasePrice']),
      baseRent: _toDouble(json['baseRent']),
      baseDevelopmentRevenue: _toDouble(json['baseDevelopmentRevenue']),
      developmentCost: _toDouble(json['developmentCost']),
      economicDemand: _toDouble(json['economicDemand'], 1.0),
      riskScore: _toDouble(json['riskScore'], 0.2),
      marketValuation: _toDouble(json['marketValuation']),
      ownerId: json['ownerId']?.toString(),
      ownershipState: (json['ownershipState'] ?? 'UNOWNED').toString(),
      developmentLevel: _toInt(json['developmentLevel']),
      buildings: bList.map((e) => CityBuildingModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      mortgagePrincipal: _toDouble(json['mortgagePrincipal']),
      mortgageRedemptionAmount: _toDouble(json['mortgageRedemptionAmount']),
      accumulatedRevenue: _toDouble(json['accumulatedRevenue']),
    );
  }
}

class LoanModel {
  final String id;
  final double principal;
  final double remainingBalance;
  final double interestRate;
  final int roundsRemaining;
  final String status;
  final bool isEmergency;

  LoanModel({
    required this.id,
    required this.principal,
    required this.remainingBalance,
    required this.interestRate,
    required this.roundsRemaining,
    required this.status,
    required this.isEmergency,
  });

  factory LoanModel.fromJson(Map<String, dynamic> json) {
    return LoanModel(
      id: (json['id'] ?? '').toString(),
      principal: _toDouble(json['principal']),
      remainingBalance: _toDouble(json['remainingBalance']),
      interestRate: _toDouble(json['interestRate']),
      roundsRemaining: _toInt(json['roundsRemaining']),
      status: (json['status'] ?? 'ACTIVE').toString(),
      isEmergency: json['isEmergency'] == true,
    );
  }
}

class PlayerModel {
  final String userId;
  final String username;
  final String displayName;
  final int seatIndex;
  final String? teamCode;
  final String tokenColor;
  final String tokenIcon;
  final int boardPosition;
  final double cash;
  final double reservedCash;
  final Map<String, double> currencyBalances;
  final double bankDeposit;
  final Map<String, Map<String, dynamic>> shareHoldings;
  final List<LoanModel> loans;
  final String creditRating;
  final bool isReady;
  final bool isConnected;
  final bool isSpectator;
  final bool isBankrupt;
  final bool isRestricted;
  final bool inFinancialDistress;
  final double distressAmountOwed;
  final double netWorth;

  PlayerModel({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.seatIndex,
    required this.teamCode,
    required this.tokenColor,
    required this.tokenIcon,
    required this.boardPosition,
    required this.cash,
    required this.reservedCash,
    required this.currencyBalances,
    required this.bankDeposit,
    required this.shareHoldings,
    required this.loans,
    required this.creditRating,
    required this.isReady,
    required this.isConnected,
    required this.isSpectator,
    required this.isBankrupt,
    required this.isRestricted,
    required this.inFinancialDistress,
    required this.distressAmountOwed,
    required this.netWorth,
  });

  factory PlayerModel.fromJson(Map<String, dynamic> json) {
    final rawFx = (json['currencyBalances'] as Map?) ?? {};
    final fx = <String, double>{};
    for (final e in rawFx.entries) {
      fx[e.key.toString()] = _toDouble(e.value);
    }

    final rawShares = (json['shareHoldings'] as Map?) ?? {};
    final shares = <String, Map<String, dynamic>>{};
    for (final e in rawShares.entries) {
      shares[e.key.toString()] = Map<String, dynamic>.from(e.value as Map);
    }

    final rawLoans = (json['loans'] as List?) ?? [];

    return PlayerModel(
      userId: (json['userId'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      seatIndex: _toInt(json['seatIndex']),
      teamCode: json['teamCode']?.toString(),
      tokenColor: (json['tokenColor'] ?? '#2563EB').toString(),
      tokenIcon: (json['tokenIcon'] ?? 'crown').toString(),
      boardPosition: _toInt(json['boardPosition']),
      cash: _toDouble(json['cash']),
      reservedCash: _toDouble(json['reservedCash']),
      currencyBalances: fx,
      bankDeposit: _toDouble(json['bankDeposit']),
      shareHoldings: shares,
      loans: rawLoans.map((l) => LoanModel.fromJson(Map<String, dynamic>.from(l as Map))).toList(),
      creditRating: (json['creditRating'] ?? 'A').toString(),
      isReady: json['isReady'] == true,
      isConnected: json['isConnected'] != false,
      isSpectator: json['isSpectator'] == true,
      isBankrupt: json['isBankrupt'] == true,
      isRestricted: json['isRestricted'] == true,
      inFinancialDistress: json['inFinancialDistress'] == true,
      distressAmountOwed: _toDouble(json['distressAmountOwed']),
      netWorth: _toDouble(json['netWorth']),
    );
  }
}

class StockCompanyModel {
  final String ticker;
  final String name;
  final String sector;
  final String description;
  final double currentPrice;
  final int availableShares;
  final double dividendYield;
  final List<double> priceHistory;

  StockCompanyModel({
    required this.ticker,
    required this.name,
    required this.sector,
    required this.description,
    required this.currentPrice,
    required this.availableShares,
    required this.dividendYield,
    required this.priceHistory,
  });

  factory StockCompanyModel.fromJson(Map<String, dynamic> json) {
    final hist = ((json['priceHistory'] as List?) ?? []).map((e) => _toDouble(e)).toList();
    return StockCompanyModel(
      ticker: (json['ticker'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      sector: (json['sector'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      currentPrice: _toDouble(json['currentPrice']),
      availableShares: _toInt(json['availableShares']),
      dividendYield: _toDouble(json['dividendYield']),
      priceHistory: hist,
    );
  }
}

class AuctionModel {
  final String id;
  final String auctionType;
  final String citySlug;
  final String cityName;
  final double startingBid;
  final double minIncrement;
  final double highestBid;
  final String? highestBidderId;
  final String? highestBidderName;
  final String status;
  final int endsAt;
  final List<Map<String, dynamic>> bids;

  AuctionModel({
    required this.id,
    required this.auctionType,
    required this.citySlug,
    required this.cityName,
    required this.startingBid,
    required this.minIncrement,
    required this.highestBid,
    this.highestBidderId,
    this.highestBidderName,
    required this.status,
    required this.endsAt,
    required this.bids,
  });

  factory AuctionModel.fromJson(Map<String, dynamic> json) {
    return AuctionModel(
      id: (json['id'] ?? '').toString(),
      auctionType: (json['auctionType'] ?? 'CITY').toString(),
      citySlug: (json['citySlug'] ?? '').toString(),
      cityName: (json['cityName'] ?? '').toString(),
      startingBid: _toDouble(json['startingBid']),
      minIncrement: _toDouble(json['minIncrement']),
      highestBid: _toDouble(json['highestBid']),
      highestBidderId: json['highestBidderId']?.toString(),
      highestBidderName: json['highestBidderName']?.toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      endsAt: _toInt(json['endsAt']),
      bids: ((json['bids'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
    );
  }
}

class TradeOfferModel {
  final String id;
  final String proposerId;
  final String recipientId;
  final List<Map<String, dynamic>> offeredItems;
  final List<Map<String, dynamic>> requestedItems;
  final String status;
  final String? message;

  TradeOfferModel({
    required this.id,
    required this.proposerId,
    required this.recipientId,
    required this.offeredItems,
    required this.requestedItems,
    required this.status,
    this.message,
  });

  factory TradeOfferModel.fromJson(Map<String, dynamic> json) {
    return TradeOfferModel(
      id: (json['id'] ?? '').toString(),
      proposerId: (json['proposerId'] ?? '').toString(),
      recipientId: (json['recipientId'] ?? '').toString(),
      offeredItems: ((json['offeredItems'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      requestedItems: ((json['requestedItems'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      status: (json['status'] ?? 'PENDING').toString(),
      message: json['message']?.toString(),
    );
  }
}

class EconomyModel {
  final String condition;
  final double marketIndex;
  final double inflationRate;
  final double demandMultiplier;
  final double rentMultiplier;
  final double constructionCostMultiplier;
  final String latestEventTitle;
  final String latestEventDescription;

  EconomyModel({
    required this.condition,
    required this.marketIndex,
    required this.inflationRate,
    required this.demandMultiplier,
    required this.rentMultiplier,
    required this.constructionCostMultiplier,
    required this.latestEventTitle,
    required this.latestEventDescription,
  });

  factory EconomyModel.fromJson(Map<String, dynamic> json) {
    return EconomyModel(
      condition: (json['condition'] ?? 'STABLE_MARKET').toString(),
      marketIndex: _toDouble(json['marketIndex'], 100.0),
      inflationRate: _toDouble(json['inflationRate'], 0.02),
      demandMultiplier: _toDouble(json['demandMultiplier'], 1.0),
      rentMultiplier: _toDouble(json['rentMultiplier'], 1.0),
      constructionCostMultiplier: _toDouble(json['constructionCostMultiplier'], 1.0),
      latestEventTitle: (json['latestEventTitle'] ?? 'Markets Open').toString(),
      latestEventDescription: (json['latestEventDescription'] ?? '').toString(),
    );
  }
}

class GameRoomStateModel {
  final String roomId;
  final String roomCode;
  final String name;
  final String hostUserId;
  final String status;
  final Map<String, dynamic> rules;
  final int currentRound;
  final List<String> turnOrder;
  final Map<String, dynamic> turn;
  final EconomyModel economy;
  final List<BoardTileModel> boardTiles;
  final Map<String, CityModel> cities;
  final Map<String, PlayerModel> players;
  final Map<String, Map<String, dynamic>> teams;
  final Map<String, StockCompanyModel> stocks;
  final Map<String, Map<String, dynamic>> currencyRates;
  final Map<String, TradeOfferModel> tradeOffers;
  final AuctionModel? activeAuction;
  final Map<String, dynamic>? pendingDecision;
  final List<Map<String, dynamic>> ledger;
  final List<Map<String, dynamic>> feed;
  final List<Map<String, dynamic>> chat;
  final Map<String, dynamic>? matchResult;

  GameRoomStateModel({
    required this.roomId,
    required this.roomCode,
    required this.name,
    required this.hostUserId,
    required this.status,
    required this.rules,
    required this.currentRound,
    required this.turnOrder,
    required this.turn,
    required this.economy,
    required this.boardTiles,
    required this.cities,
    required this.players,
    required this.teams,
    required this.stocks,
    required this.currencyRates,
    required this.tradeOffers,
    this.activeAuction,
    this.pendingDecision,
    required this.ledger,
    required this.feed,
    required this.chat,
    this.matchResult,
  });

  String? get activePlayerId => turn['activePlayerId']?.toString();
  String get turnPhase => (turn['phase'] ?? 'WAITING_FOR_ROLL').toString();
  List<int> get lastDice => ((turn['lastDice'] as List?) ?? []).map((e) => _toInt(e)).toList();
  int get turnExpiresAt => _toInt(turn['turnExpiresAt']);
  bool get canRollAgain => turn['canRollAgain'] == true;

  factory GameRoomStateModel.fromJson(Map<String, dynamic> json) {
    final tilesJson = (json['boardTiles'] as List?) ?? [];
    final citiesJson = (json['cities'] as Map?) ?? {};
    final playersJson = (json['players'] as Map?) ?? {};
    final teamsJson = (json['teams'] as Map?) ?? {};
    final stocksJson = (json['stocks'] as Map?) ?? {};
    final fxJson = (json['currencyRates'] as Map?) ?? {};
    final tradesJson = (json['tradeOffers'] as Map?) ?? {};

    return GameRoomStateModel(
      roomId: (json['roomId'] ?? '').toString(),
      roomCode: (json['roomCode'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      hostUserId: (json['hostUserId'] ?? '').toString(),
      status: (json['status'] ?? 'WAITING').toString(),
      rules: Map<String, dynamic>.from((json['rules'] as Map?) ?? {}),
      currentRound: _toInt(json['currentRound'], 1),
      turnOrder: ((json['turnOrder'] as List?) ?? []).map((e) => e.toString()).toList(),
      turn: Map<String, dynamic>.from((json['turn'] as Map?) ?? {}),
      economy: EconomyModel.fromJson(Map<String, dynamic>.from((json['economy'] as Map?) ?? {})),
      boardTiles: tilesJson.map((t) => BoardTileModel.fromJson(Map<String, dynamic>.from(t as Map))).toList(),
      cities: citiesJson.map((k, v) => MapEntry(k.toString(), CityModel.fromJson(Map<String, dynamic>.from(v as Map)))),
      players: playersJson.map((k, v) => MapEntry(k.toString(), PlayerModel.fromJson(Map<String, dynamic>.from(v as Map)))),
      teams: teamsJson.map((k, v) => MapEntry(k.toString(), Map<String, dynamic>.from(v as Map))),
      stocks: stocksJson.map((k, v) => MapEntry(k.toString(), StockCompanyModel.fromJson(Map<String, dynamic>.from(v as Map)))),
      currencyRates: fxJson.map((k, v) => MapEntry(k.toString(), Map<String, dynamic>.from(v as Map))),
      tradeOffers: tradesJson.map((k, v) => MapEntry(k.toString(), TradeOfferModel.fromJson(Map<String, dynamic>.from(v as Map)))),
      activeAuction: json['activeAuction'] != null
          ? AuctionModel.fromJson(Map<String, dynamic>.from(json['activeAuction'] as Map))
          : null,
      pendingDecision: json['pendingDecision'] != null
          ? Map<String, dynamic>.from(json['pendingDecision'] as Map)
          : null,
      ledger: ((json['ledger'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      feed: ((json['feed'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      chat: ((json['chat'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      matchResult: json['matchResult'] != null ? Map<String, dynamic>.from(json['matchResult'] as Map) : null,
    );
  }
}

int _toInt(dynamic val, [int fallback = 0]) {
  if (val is int) return val;
  if (val is num) return val.toInt();
  if (val is String) return int.tryParse(val) ?? fallback;
  return fallback;
}

double _toDouble(dynamic val, [double fallback = 0.0]) {
  if (val is double) return val;
  if (val is num) return val.toDouble();
  if (val is String) return double.tryParse(val) ?? fallback;
  return fallback;
}

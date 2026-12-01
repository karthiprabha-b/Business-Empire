import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:business_empire/core/network/colyseus_client.dart';
import 'package:business_empire/core/theme/app_theme.dart';
import 'package:business_empire/main.dart';
import 'package:business_empire/models/game_models.dart';
import 'package:business_empire/widgets/city_illustration.dart';
import 'package:business_empire/widgets/dice_widget.dart';
import 'package:business_empire/widgets/gameplay_panels.dart';

GameRoomStateModel _buildSampleRoom() {
  final tiles = List.generate(48, (i) => {
        'tileIndex': i,
        'side': i ~/ 12,
        'positionOnSide': i % 12,
        'isCorner': i % 12 == 0,
        'tileType': i == 0 ? 'START' : 'CITY',
        'label': i == 0 ? 'START' : 'City $i',
        'subtitle': 'Country',
        'colorHex': '#1D4ED8',
        if (i != 0) 'citySlug': 'city-$i',
      });

  return GameRoomStateModel.fromJson({
    'roomId': 'r1',
    'roomCode': 'BE7842',
    'name': 'Test Match',
    'hostUserId': 'u1',
    'status': 'IN_PROGRESS',
    'rules': {'maxRounds': 30, 'startingCash': 100000, 'matchType': 'TEAM_BATTLE'},
    'currentRound': 12,
    'turnOrder': ['u1', 'u2'],
    'turn': {'activePlayerId': 'u1', 'phase': 'WAITING_FOR_ROLL', 'lastDice': [4, 5]},
    'economy': {'condition': 'ECONOMIC_BOOM', 'marketIndex': 112.0, 'latestEventTitle': 'Boom'},
    'boardTiles': tiles,
    'cities': {
      'city-1': {
        'id': 'c1',
        'slug': 'dubai',
        'name': 'Dubai',
        'country': 'UAE',
        'continent': 'Asia',
        'regionGroup': 'ME',
        'imageKey': 'city_dubai',
        'colorHex': '#FB8C00',
        'tileIndex': 1,
        'priceTier': 'GLOBAL_PREMIUM',
        'purchasePrice': 350000,
        'baseRent': 30000,
        'baseDevelopmentRevenue': 22000,
        'developmentCost': 96000,
        'marketValuation': 350000,
        'ownerId': 'u1',
        'ownershipState': 'OWNED',
        'developmentLevel': 2,
        'buildings': [],
      }
    },
    'players': {
      'u1': {
        'userId': 'u1',
        'username': 'karthikeyan',
        'displayName': 'Karthikeyan',
        'seatIndex': 0,
        'teamCode': 'ALPHA',
        'tokenColor': '#2260A8',
        'boardPosition': 1,
        'cash': 420000,
        'netWorth': 920000,
      },
      'u2': {
        'userId': 'u2',
        'username': 'sanjay',
        'displayName': 'Sanjay',
        'seatIndex': 1,
        'teamCode': 'OMEGA',
        'tokenColor': '#C93B3B',
        'boardPosition': 4,
        'cash': 310000,
        'netWorth': 740000,
      }
    },
    'teams': {
      'ALPHA': {'code': 'ALPHA', 'name': 'Team Alpha', 'combinedScore': 920000, 'playerIds': ['u1']},
      'OMEGA': {'code': 'OMEGA', 'name': 'Team Omega', 'combinedScore': 740000, 'playerIds': ['u2']},
    },
    'stocks': {},
    'currencyRates': {},
    'tradeOffers': {},
    'ledger': [],
    'feed': [],
    'chat': [],
  });
}

void main() {
  test('GameRoomStateModel parses 48-tile board and player state accurately', () {
    final model = _buildSampleRoom();
    expect(model.boardTiles.length, 48);
    expect(model.currentRound, 12);
    expect(model.cities['city-1']?.name, 'Dubai');
    expect(model.players['u1']?.netWorth, 920000);
    expect(model.lastDice, [4, 5]);
  });

  testWidgets('AnimatedDicePair renders two dice values cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: AnimatedDicePair(dice: [3, 6])),
        ),
      ),
    );
    expect(find.text('3'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
  });

  testWidgets('Redesigned landscape GameTopBar, PlayerRosterPanel, and GameActionBar render without overflow', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final room = _buildSampleRoom();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Column(
              children: [
                GameTopBar(
                  room: room,
                  secondsLeft: 90,
                  connected: true,
                  compact: false,
                  onReconnect: () {},
                  onOpenPlayersDrawer: () {},
                  onOpenCityDrawer: () {},
                  onOpenSettings: () {},
                  onLeave: () {},
                ),
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(width: 220, child: PlayerRosterPanel(room: room, currentUserId: 'u1')),
                      const Expanded(
                        child: CitySkylineBanner(
                          slug: 'dubai',
                          cityName: 'Dubai',
                          continent: 'Asia',
                          accentColor: AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
                GameActionBar(
                  room: room,
                  isMyTurn: true,
                  onRollDice: () {},
                  onEndTurn: () {},
                  onMyEmpire: () {},
                  onCities: () {},
                  onStocks: () {},
                  onTrade: () {},
                  onBuild: () {},
                  onSell: () {},
                  onMortgage: () {},
                  onChat: () {},
                  onMore: () {},
                  onOpenAuction: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('BE7842'), findsOneWidget);
    expect(find.text('Roll Dice'), findsOneWidget);
    expect(find.text('Team Alpha'), findsOneWidget);
    expect(find.text('Team Omega'), findsOneWidget);
  });

  testWidgets('BusinessEmpireApp boots into SplashScreen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BusinessEmpireApp()));
    expect(find.text('BUSINESS EMPIRE'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 50));
  });

  test('ColyseusProtocol constants match Colyseus 0.15', () {
    expect(ColyseusProtocol.joinRoom, 10);
    expect(ColyseusProtocol.roomDataBytes, 17);
  });
}

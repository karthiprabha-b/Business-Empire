import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:business_empire/core/network/colyseus_client.dart';
import 'package:business_empire/main.dart';
import 'package:business_empire/models/game_models.dart';
import 'package:business_empire/widgets/dice_widget.dart';

void main() {
  test('GameRoomStateModel parses 48-tile board and player state accurately', () {
    final tiles = List.generate(48, (i) => {
      'tileIndex': i,
      'side': i ~/ 12,
      'positionOnSide': i % 12,
      'isCorner': i % 12 == 0,
      'tileType': i == 0 ? 'START' : 'CITY',
      'label': i == 0 ? 'GLOBAL HQ' : 'City $i',
      'subtitle': 'Country',
      'colorHex': '#1D4ED8',
      if (i != 0) 'citySlug': 'city-$i',
    });

    final json = {
      'roomId': 'r1',
      'roomCode': 'EMP123',
      'name': 'Test Match',
      'hostUserId': 'u1',
      'status': 'IN_PROGRESS',
      'rules': {'maxRounds': 30, 'startingCash': 100000},
      'currentRound': 3,
      'turnOrder': ['u1', 'u2'],
      'turn': {'activePlayerId': 'u1', 'phase': 'WAITING_FOR_ROLL', 'lastDice': [4, 5]},
      'economy': {'condition': 'ECONOMIC_BOOM', 'marketIndex': 112.0, 'latestEventTitle': 'Boom'},
      'boardTiles': tiles,
      'cities': {
        'city-1': {
          'id': 'c1',
          'slug': 'city-1',
          'name': 'Nairobi',
          'country': 'Kenya',
          'continent': 'Africa',
          'regionGroup': 'AF',
          'imageKey': 'city_nairobi',
          'colorHex': '#26A69A',
          'tileIndex': 1,
          'priceTier': 'SMALL',
          'purchasePrice': 90000,
          'baseRent': 7800,
          'baseDevelopmentRevenue': 6800,
          'developmentCost': 32000,
          'marketValuation': 90000,
          'ownerId': 'u1',
          'ownershipState': 'OWNED',
          'developmentLevel': 2,
          'buildings': [],
        }
      },
      'players': {
        'u1': {
          'userId': 'u1',
          'username': 'alice',
          'displayName': 'Alice',
          'seatIndex': 0,
          'tokenColor': '#2563EB',
          'boardPosition': 1,
          'cash': 150000,
          'netWorth': 240000,
        }
      },
      'teams': {},
      'stocks': {},
      'currencyRates': {},
      'tradeOffers': {},
      'ledger': [],
      'feed': [],
      'chat': [],
    };

    final model = GameRoomStateModel.fromJson(json);
    expect(model.boardTiles.length, 48);
    expect(model.currentRound, 3);
    expect(model.cities['city-1']?.ownerId, 'u1');
    expect(model.players['u1']?.netWorth, 240000);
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

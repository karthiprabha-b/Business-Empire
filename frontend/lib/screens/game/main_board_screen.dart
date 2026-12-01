import 'dart:async';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../game/business_empire_board.dart';
import '../../../models/game_models.dart';
import '../../../providers/app_providers.dart';
import '../../../widgets/game_components.dart';
import '../../../widgets/gameplay_panels.dart';
import 'sheets/city_sheets.dart';
import 'sheets/finance_sheets.dart';
import 'sheets/trade_auction_sheets.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

class MainGameBoardScreen extends ConsumerStatefulWidget {
  const MainGameBoardScreen({super.key});

  @override
  ConsumerState<MainGameBoardScreen> createState() => _MainGameBoardScreenState();
}

class _MainGameBoardScreenState extends ConsumerState<MainGameBoardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final BusinessEmpireBoardGame _boardGame;
  Timer? _countdownTimer;
  int _secondsLeft = 0;
  String? _lastAuctionShownId;
  bool _distressPromptShown = false;

  @override
  void initState() {
    super.initState();
    _boardGame = BusinessEmpireBoardGame(onTileTapped: _handleTileTap);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final room = ref.read(gameSessionProvider).room;
      if (room == null) return;
      final expires = room.turnExpiresAt;
      if (expires > 0) {
        final left = ((expires - DateTime.now().millisecondsSinceEpoch) / 1000).ceil().clamp(0, 999);
        if (mounted && left != _secondsLeft) {
          setState(() => _secondsLeft = left);
        }
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _handleTileTap(BoardTileModel tile) {
    final room = ref.read(gameSessionProvider).room;
    final user = ref.read(authProvider).user;

    if (room?.pendingDecision?['type'] == 'TRAVEL_CHOICE' &&
        room?.pendingDecision?['playerId'] == user?.id) {
      ref.read(gameSessionProvider.notifier).sendAction('travel_choose_tile', {'tileIndex': tile.tileIndex});
      return;
    }

    if (tile.citySlug != null) {
      ref.read(gameSessionProvider.notifier).selectCity(tile.citySlug);
      final width = MediaQuery.of(context).size.width;
      if (width < 760) {
        showCitySheet(context, ref, tile.citySlug!);
      }
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${tile.label} — ${tile.subtitle}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String? _resolveQuickCitySlug(GameRoomStateModel room, String? selectedSlug, String? userId) {
    if (selectedSlug != null && room.cities.containsKey(selectedSlug)) return selectedSlug;
    final pendingSlug = room.pendingDecision?['citySlug']?.toString();
    if (pendingSlug != null && room.cities.containsKey(pendingSlug)) return pendingSlug;
    if (userId != null) {
      final owned = room.cities.values.where((c) => c.ownerId == userId).toList();
      if (owned.isNotEmpty) return owned.first.slug;
    }
    return room.cities.values.isNotEmpty ? room.cities.values.first.slug : null;
  }

  void _openMoreSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceWarm,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ActionChip(
              avatar: const Icon(Icons.account_balance, size: 17),
              label: const Text('Banking & Loans'),
              onPressed: () {
                Navigator.pop(ctx);
                showFinanceModal(context, initialTab: 3);
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.currency_exchange, size: 17),
              label: const Text('Currency Exchange'),
              onPressed: () {
                Navigator.pop(ctx);
                showFinanceModal(context, initialTab: 4);
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.public, size: 17),
              label: const Text('Global Economy & Tax'),
              onPressed: () {
                Navigator.pop(ctx);
                showFinanceModal(context, initialTab: 5);
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.gavel, size: 17),
              label: const Text('Auction House'),
              onPressed: () {
                Navigator.pop(ctx);
                showAuctionDialog(context);
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.settings_outlined, size: 17),
              label: const Text('Settings'),
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/settings');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionProvider);
    final user = ref.watch(authProvider).user;
    final room = session.room;

    if (room == null) {
      return LandscapeGameScaffold(
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 14),
                const Text('Synchronizing Empire Match...', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: () => context.go('/home'), child: const Text('Back to Home')),
              ],
            ),
          ),
        ),
      );
    }

    _boardGame.syncState(room, selectedSlug: session.selectedCitySlug);

    if (room.status == 'COMPLETED' && room.matchResult != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/results');
      });
    }

    final me = user != null ? room.players[user.id] : null;
    if (room.activeAuction != null && room.activeAuction!.id != _lastAuctionShownId) {
      _lastAuctionShownId = room.activeAuction!.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showAuctionDialog(context);
      });
    }
    if (me != null && me.inFinancialDistress && !_distressPromptShown) {
      _distressPromptShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showBankruptcyDialog(context);
      });
    } else if (me != null && !me.inFinancialDistress) {
      _distressPromptShown = false;
    }

    final isMyTurn = user != null && room.activePlayerId == user.id;
    final pending = room.pendingDecision;
    final quickSlug = _resolveQuickCitySlug(room, session.selectedCitySlug, user?.id);

    return LandscapeGameScaffold(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final showLeftPanel = width >= 740;
          final showRightPanel = width >= 880;
          final leftWidth = width >= 1100 ? 235.0 : 196.0;
          final rightWidth = width >= 1100 ? 275.0 : 230.0;

          return Scaffold(
            key: _scaffoldKey,
            backgroundColor: AppColors.background,
            drawer: showLeftPanel
                ? null
                : Drawer(
                    width: 260,
                    child: SafeArea(child: PlayerRosterPanel(room: room, currentUserId: user?.id)),
                  ),
            endDrawer: showRightPanel
                ? null
                : Drawer(
                    width: 290,
                    child: SafeArea(
                      child: CityDetailsPanel(
                        room: room,
                        selectedCitySlug: session.selectedCitySlug,
                        currentUserId: user?.id,
                        onOpenTrade: () => showTradeModal(context),
                        onOpenCityModal: () {
                          if (quickSlug != null) showCitySheet(context, ref, quickSlug);
                        },
                      ),
                    ),
                  ),
            body: SafeArea(
              child: Column(
                children: [
                  // ZONE 1: TOP BAR
                  GameTopBar(
                    room: room,
                    secondsLeft: _secondsLeft,
                    connected: session.connected,
                    compact: !showRightPanel,
                    onReconnect: () => ref.read(gameSessionProvider.notifier).reconnect(),
                    onOpenPlayersDrawer: () => _scaffoldKey.currentState?.openDrawer(),
                    onOpenCityDrawer: () => _scaffoldKey.currentState?.openEndDrawer(),
                    onOpenSettings: () => context.push('/settings'),
                    onLeave: () async {
                      await ref.read(gameSessionProvider.notifier).leaveRoom();
                      if (context.mounted) context.go('/home');
                    },
                  ),

                  if (session.lastError != null)
                    Container(
                      width: double.infinity,
                      color: AppColors.dangerSoft,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, size: 15, color: AppColors.danger),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(session.lastError!, style: const TextStyle(fontSize: 11.5, color: AppColors.danger, fontWeight: FontWeight.w600)),
                          ),
                          InkWell(
                            onTap: () => ref.read(gameSessionProvider.notifier).clearError(),
                            child: const Text('Dismiss', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.navy)),
                          ),
                        ],
                      ),
                    ),

                  if (pending != null && pending['playerId'] == user?.id)
                    Container(
                      width: double.infinity,
                      color: AppColors.goldSoft,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.bolt, size: 15, color: AppColors.gold),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              pending['type'] == 'BUY_OR_AUCTION_CITY'
                                  ? 'Landed on ${room.cities[pending['citySlug']]?.name ?? 'city'} — Buy or send to Auction.'
                                  : pending['type'] == 'TRAVEL_CHOICE'
                                      ? 'World Tour: Tap any tile on the board to fly there!'
                                      : 'Action required to continue your turn.',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.navy),
                            ),
                          ),
                          if (pending['type'] == 'BUY_OR_AUCTION_CITY')
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), minimumSize: const Size(0, 28)),
                              onPressed: () => showCitySheet(context, ref, pending['citySlug'].toString()),
                              child: const Text('Inspect', style: TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                    ),

                  // ZONES 2, 3, 4: LEFT ROSTER + CENTER SQUARE BOARD + RIGHT CONTEXTUAL CITY PANEL
                  Expanded(
                    child: Row(
                      children: [
                        if (showLeftPanel)
                          Container(
                            width: leftWidth,
                            decoration: const BoxDecoration(
                              border: Border(right: BorderSide(color: AppColors.border)),
                            ),
                            child: PlayerRosterPanel(room: room, currentUserId: user?.id),
                          ),
                        Expanded(
                          child: Container(
                            color: AppColors.background,
                            padding: const EdgeInsets.all(6),
                            child: Center(
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: GameWidget(game: _boardGame),
                              ),
                            ),
                          ),
                        ),
                        if (showRightPanel)
                          Container(
                            width: rightWidth,
                            decoration: const BoxDecoration(
                              border: Border(left: BorderSide(color: AppColors.border)),
                            ),
                            child: CityDetailsPanel(
                              room: room,
                              selectedCitySlug: session.selectedCitySlug,
                              currentUserId: user?.id,
                              onOpenTrade: () => showTradeModal(context),
                              onOpenCityModal: () {
                                if (quickSlug != null) showCitySheet(context, ref, quickSlug);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),

                  // ZONE 5: BOTTOM ACTION BAR
                  GameActionBar(
                    room: room,
                    isMyTurn: isMyTurn,
                    onRollDice: () => ref.read(gameSessionProvider.notifier).sendAction('roll_dice'),
                    onEndTurn: () => ref.read(gameSessionProvider.notifier).sendAction('end_turn'),
                    onMyEmpire: () => showFinanceModal(context, initialTab: 0),
                    onCities: () => showFinanceModal(context, initialTab: 1),
                    onStocks: () => showFinanceModal(context, initialTab: 2),
                    onTrade: () => showTradeModal(context),
                    onBuild: () {
                      if (quickSlug != null) {
                        showCitySheet(context, ref, quickSlug);
                      } else {
                        showFinanceModal(context, initialTab: 1);
                      }
                    },
                    onSell: () => showFinanceModal(context, initialTab: 1),
                    onMortgage: () => showFinanceModal(context, initialTab: 1),
                    onChat: () => showChatModal(context),
                    onMore: () => _openMoreSheet(context),
                    onOpenAuction: () => showAuctionDialog(context),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class GameResultsScreen extends ConsumerWidget {
  const GameResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(gameSessionProvider).room;
    final result = room?.matchResult;
    final rankings = (result?['rankings'] as List?) ?? [];

    return AppScaffold(
      title: 'Match Victory & Final Standings',
      subtitle: 'Global Net Worth Settlement',
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.goldBright, width: 2),
              boxShadow: AppShadows.elevated,
            ),
            child: Column(
              children: [
                const Icon(Icons.emoji_events_rounded, size: 54, color: AppColors.goldBright),
                const SizedBox(height: 10),
                Text(
                  result?['winnerTeamCode'] != null
                      ? 'TEAM ${result!['winnerTeamCode']} WINS!'
                      : 'VICTORY!',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.goldBright, letterSpacing: 0.8),
                ),
                const SizedBox(height: 4),
                Text(
                  'Condition: ${(result?['winningCondition'] ?? 'HIGHEST_NET_WORTH').toString().replaceAll('_', ' ')}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...rankings.map((raw) {
            final r = Map<String, dynamic>.from(raw as Map);
            final rank = (r['rank'] as num?)?.toInt() ?? 1;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: rank == 1 ? AppColors.goldSoft : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: rank == 1 ? AppColors.gold : AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('#$rank  ${r['displayName']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
                      Text(_money.format(r['netWorth'] ?? 0), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Cash: ${_money.format(r['cash'] ?? 0)}  •  Cities: ${_money.format(r['cityValue'] ?? 0)}  •  Infra: ${_money.format(r['infraValue'] ?? 0)}  •  Stocks: ${_money.format(r['stockValue'] ?? 0)}  •  Debt: ${_money.format(r['liabilities'] ?? 0)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () async {
              await ref.read(gameSessionProvider.notifier).leaveRoom();
              if (context.mounted) context.go('/home');
            },
            icon: const Icon(Icons.home_outlined),
            label: const Text('Return to Headquarters'),
          ),
        ],
      ),
    );
  }
}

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
import '../../../widgets/dice_widget.dart';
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
  late final BusinessEmpireBoardGame _boardGame;
  Timer? _countdownTimer;
  int _secondsLeft = 0;
  String? _lastAuctionShownId;
  bool _distressPromptShown = false;

  @override
  void initState() {
    super.initState();
    _boardGame = BusinessEmpireBoardGame(
      onTileTapped: (tile) => _handleTileTap(tile),
    );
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
    if (tile.citySlug != null) {
      showCitySheet(context, ref, tile.citySlug!);
      return;
    }
    final room = ref.read(gameSessionProvider).room;
    final user = ref.read(authProvider).user;
    if (room?.pendingDecision?['type'] == 'TRAVEL_CHOICE' && room?.pendingDecision?['playerId'] == user?.id) {
      ref.read(gameSessionProvider.notifier).sendAction('travel_choose_tile', {'tileIndex': tile.tileIndex});
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${tile.label} — ${tile.subtitle}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionProvider);
    final user = ref.watch(authProvider).user;
    final room = session.room;

    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Connecting to Match...')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: () => context.go('/home'), child: const Text('Back to Home')),
            ],
          ),
        ),
      );
    }

    _boardGame.syncState(room);

    // Navigate to Game Results when match completes
    if (room.status == 'COMPLETED' && room.matchResult != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/results');
      });
    }

    // Auto-open City Purchase sheet if it's our pending decision
    final pending = room.pendingDecision;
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
    final isWide = MediaQuery.of(context).size.width >= 960;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            Text('Round ${room.currentRound}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _secondsLeft <= 15 ? AppColors.danger.withValues(alpha: 0.12) : AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${_secondsLeft}s',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _secondsLeft <= 15 ? AppColors.danger : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Idx ${room.economy.marketIndex.toStringAsFixed(0)} • ${room.economy.condition.replaceAll('_', ' ')}',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (!session.connected)
            TextButton.icon(
              onPressed: () => ref.read(gameSessionProvider.notifier).reconnect(),
              icon: const Icon(Icons.refresh, color: AppColors.danger),
              label: const Text('Reconnect', style: TextStyle(color: AppColors.danger)),
            ),
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () => showChatModal(context),
            tooltip: 'Chat',
          ),
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            onPressed: () async {
              await ref.read(gameSessionProvider.notifier).leaveRoom();
              if (context.mounted) context.go('/home');
            },
            tooltip: 'Leave Match',
          ),
        ],
      ),
      body: Column(
        children: [
          if (session.lastError != null)
            MaterialBanner(
              content: Text(session.lastError!, style: const TextStyle(color: AppColors.danger)),
              backgroundColor: AppColors.danger.withValues(alpha: 0.08),
              actions: [
                TextButton(
                  onPressed: () => ref.read(gameSessionProvider.notifier).clearError(),
                  child: const Text('Dismiss'),
                ),
              ],
            ),

          if (pending != null && pending['playerId'] == user?.id)
            Container(
              width: double.infinity,
              color: AppColors.primary.withValues(alpha: 0.1),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      pending['type'] == 'BUY_OR_AUCTION_CITY'
                          ? 'You landed on ${room.cities[pending['citySlug']]?.name ?? 'a city'}! Buy or Decline to Auction.'
                          : pending['type'] == 'TRAVEL_CHOICE'
                              ? 'World Transit: Tap any tile on the board to charter there!'
                              : 'Action required to continue your turn.',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                  if (pending['type'] == 'BUY_OR_AUCTION_CITY')
                    ElevatedButton(
                      onPressed: () => showCitySheet(context, ref, pending['citySlug'].toString()),
                      child: const Text('Decide'),
                    ),
                ],
              ),
            ),

          Expanded(
            child: isWide
                ? Row(
                    children: [
                      SizedBox(width: 260, child: _PlayersSidePanel(room: room)),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Center(
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: GameWidget(game: _boardGame),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 300, child: _RightInfoPanel(room: room)),
                    ],
                  )
                : Column(
                    children: [
                      SizedBox(
                        height: 66,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          children: room.players.values
                              .where((p) => !p.isSpectator)
                              .map((p) => _CompactPlayerChip(player: p, isActive: room.activePlayerId == p.userId))
                              .toList(),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Center(
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: GameWidget(game: _boardGame),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),

          // Bottom action bar
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  AnimatedDicePair(dice: room.lastDice),
                  const SizedBox(width: 10),
                  if (isMyTurn && room.turnPhase == 'WAITING_FOR_ROLL')
                    ElevatedButton.icon(
                      onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('roll_dice'),
                      icon: const Icon(Icons.casino),
                      label: const Text('Roll Dice'),
                    )
                  else if (isMyTurn && room.activeAuction == null)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
                      onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('end_turn'),
                      icon: const Icon(Icons.check),
                      label: Text(room.canRollAgain ? 'Roll Doubles' : 'End Turn'),
                    ),
                  if (room.activeAuction != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentGold),
                        onPressed: () => showAuctionDialog(context),
                        icon: const Icon(Icons.gavel),
                        label: const Text('Auction'),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.pie_chart_outline),
                    tooltip: 'Portfolio & Finance',
                    onPressed: () => showFinanceModal(context, initialTab: 0),
                  ),
                  IconButton(
                    icon: const Icon(Icons.account_balance),
                    tooltip: 'World Bank',
                    onPressed: () => showFinanceModal(context, initialTab: 1),
                  ),
                  IconButton(
                    icon: const Icon(Icons.candlestick_chart),
                    tooltip: 'Stock Market',
                    onPressed: () => showFinanceModal(context, initialTab: 2),
                  ),
                  IconButton(
                    icon: const Icon(Icons.swap_horiz),
                    tooltip: 'Trade & Negotiate',
                    onPressed: () => showTradeModal(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactPlayerChip extends StatelessWidget {
  final PlayerModel player;
  final bool isActive;
  const _CompactPlayerChip({required this.player, required this.isActive});

  @override
  Widget build(BuildContext context) {
    final c = parseHexColor(player.tokenColor);
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? c.withValues(alpha: 0.14) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isActive ? c : AppColors.border, width: isActive ? 2 : 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 11, backgroundColor: c, child: Text(player.displayName[0].toUpperCase(), style: const TextStyle(fontSize: 11, color: Colors.white))),
          const SizedBox(width: 6),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(player.displayName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(_money.format(player.cash), style: const TextStyle(fontSize: 11, color: AppColors.secondary, fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlayersSidePanel extends StatelessWidget {
  final GameRoomStateModel room;
  const _PlayersSidePanel({required this.room});

  @override
  Widget build(BuildContext context) {
    final players = room.players.values.where((p) => !p.isSpectator).toList()
      ..sort((a, b) => b.netWorth.compareTo(a.netWorth));

    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: AppColors.border))),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Text('Players & Rankings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (room.teams.isNotEmpty) ...[
            ...room.teams.values.map((t) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    title: Text(t['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                    trailing: Text(_money.format(t['combinedScore'] ?? 0), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                )),
            const Divider(),
          ],
          ...players.map((p) {
            final isActive = room.activePlayerId == p.userId;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: isActive ? parseHexColor(p.tokenColor) : AppColors.border, width: isActive ? 2 : 1),
              ),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: parseHexColor(p.tokenColor),
                  child: Text(p.displayName[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
                title: Text('${p.displayName}${p.isBankrupt ? ' (OUT)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Cash: ${_money.format(p.cash)}\nNet: ${_money.format(p.netWorth)}'),
                trailing: Icon(p.isConnected ? Icons.wifi : Icons.wifi_off, size: 16, color: p.isConnected ? AppColors.secondary : AppColors.danger),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _RightInfoPanel extends ConsumerWidget {
  final GameRoomStateModel room;
  const _RightInfoPanel({required this.room});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(left: BorderSide(color: AppColors.border))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(label: const Text('Portfolio'), onPressed: () => showFinanceModal(context, initialTab: 0)),
                ActionChip(label: const Text('Bank'), onPressed: () => showFinanceModal(context, initialTab: 1)),
                ActionChip(label: const Text('Stocks'), onPressed: () => showFinanceModal(context, initialTab: 2)),
                ActionChip(label: const Text('FX'), onPressed: () => showFinanceModal(context, initialTab: 3)),
                ActionChip(label: const Text('Economy'), onPressed: () => showFinanceModal(context, initialTab: 4)),
                ActionChip(label: const Text('Trade'), onPressed: () => showTradeModal(context)),
              ],
            ),
          ),
          const Divider(height: 1),
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Text('Live Activity Feed', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: room.feed.length,
              itemBuilder: (_, i) {
                final f = room.feed[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    '[R${f['round']}] ${f['message']}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                );
              },
            ),
          ),
        ],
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

    return Scaffold(
      appBar: AppBar(title: const Text('Final Empire Standings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: AppColors.primaryDark,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.emoji_events, size: 48, color: Color(0xFFFBBF24)),
                  const SizedBox(height: 10),
                  Text(
                    result?['winnerTeamCode'] != null
                        ? 'TEAM ${result!['winnerTeamCode']} VICTORY!'
                        : 'MATCH COMPLETE',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Condition: ${(result?['winningCondition'] ?? '').toString().replaceAll('_', ' ')}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...rankings.map((raw) {
            final r = Map<String, dynamic>.from(raw as Map);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('#${r['rank']} ${r['displayName']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        Text(_money.format(r['netWorth'] ?? 0), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.secondary)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cash: ${_money.format(r['cash'] ?? 0)} • Cities: ${_money.format(r['cityValue'] ?? 0)} • Infra: ${_money.format(r['infraValue'] ?? 0)} • Stocks: ${_money.format(r['stockValue'] ?? 0)} • Debt: ${_money.format(r['liabilities'] ?? 0)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () async {
              await ref.read(gameSessionProvider.notifier).leaveRoom();
              if (context.mounted) context.go('/home');
            },
            child: const Text('Return to Home Dashboard'),
          ),
        ],
      ),
    );
  }
}

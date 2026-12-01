import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../models/game_models.dart';
import '../providers/app_providers.dart';
import 'city_illustration.dart';
import 'dice_widget.dart';
import 'game_components.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

// 1. GameTopBar
class GameTopBar extends StatelessWidget {
  final GameRoomStateModel room;
  final int secondsLeft;
  final bool connected;
  final bool compact;
  final VoidCallback onReconnect;
  final VoidCallback onOpenPlayersDrawer;
  final VoidCallback onOpenCityDrawer;
  final VoidCallback onOpenSettings;
  final VoidCallback onLeave;

  const GameTopBar({
    super.key,
    required this.room,
    required this.secondsLeft,
    required this.connected,
    required this.compact,
    required this.onReconnect,
    required this.onOpenPlayersDrawer,
    required this.onOpenCityDrawer,
    required this.onOpenSettings,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final activePlayer = room.activePlayerId != null ? room.players[room.activePlayerId] : null;
    final maxRounds = (room.rules['maxRounds'] as num?)?.toInt() ?? 30;
    final onlineCount = room.players.values.where((p) => p.isConnected && !p.isSpectator).length;
    final totalPlayers = room.players.values.where((p) => !p.isSpectator).length;

    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: AppColors.navy,
        border: Border(bottom: BorderSide(color: AppColors.gold, width: 1.5)),
      ),
      child: Row(
        children: [
          const EmpireLogoBadge(size: 26, showTitle: true),
          const SizedBox(width: 10),
          _TopChip(
            icon: Icons.vpn_key_outlined,
            label: room.roomCode,
            accent: AppColors.goldBright,
          ),
          const SizedBox(width: 6),
          if (!compact) ...[
            _TopChip(
              icon: Icons.public,
              label: (room.rules['matchType'] ?? 'FFA').toString().replaceAll('_', ' '),
              accent: Colors.white70,
            ),
            const SizedBox(width: 6),
          ],
          _TopChip(
            icon: Icons.flag_outlined,
            label: maxRounds > 0 ? 'R ${room.currentRound}/$maxRounds' : 'R ${room.currentRound}',
            accent: Colors.white,
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: secondsLeft <= 15
                  ? AppColors.danger.withValues(alpha: 0.85)
                  : AppColors.navyMid,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: secondsLeft <= 15 ? Colors.white54 : AppColors.gold.withValues(alpha: 0.45)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.timer_outlined, size: 13, color: AppColors.goldBright),
                const SizedBox(width: 4),
                Text(
                  '${secondsLeft ~/ 60}:${(secondsLeft % 60).toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (activePlayer != null)
            Expanded(
              child: Text(
                'Turn: ${activePlayer.displayName}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.goldSoft),
                overflow: TextOverflow.ellipsis,
              ),
            )
          else
            const Spacer(),
          if (compact) ...[
            IconButton(
              onPressed: onOpenPlayersDrawer,
              icon: const Icon(Icons.groups_outlined, color: Colors.white, size: 19),
              tooltip: 'Players',
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: onOpenCityDrawer,
              icon: const Icon(Icons.location_city_outlined, color: AppColors.goldBright, size: 19),
              tooltip: 'City Details',
              visualDensity: VisualDensity.compact,
            ),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  connected ? Icons.wifi : Icons.wifi_off,
                  size: 14,
                  color: connected ? const Color(0xFF4ADE80) : const Color(0xFFFCA5A5),
                ),
                const SizedBox(width: 4),
                Text('$onlineCount/$totalPlayers', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          if (!connected)
            IconButton(
              onPressed: onReconnect,
              icon: const Icon(Icons.refresh, color: AppColors.goldBright, size: 19),
              tooltip: 'Reconnect',
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            onPressed: onOpenSettings,
            icon: const Icon(Icons.settings_outlined, color: Colors.white70, size: 18),
            tooltip: 'Settings',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: onLeave,
            icon: const Icon(Icons.logout, color: Colors.white70, size: 18),
            tooltip: 'Leave Match',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _TopChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  const _TopChip({required this.icon, required this.label, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.navyMid,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: accent),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent)),
        ],
      ),
    );
  }
}

// 2. PlayerRosterPanel & TeamRosterPanel
class PlayerRosterPanel extends StatefulWidget {
  final GameRoomStateModel room;
  final String? currentUserId;
  const PlayerRosterPanel({super.key, required this.room, this.currentUserId});

  @override
  State<PlayerRosterPanel> createState() => _PlayerRosterPanelState();
}

class _PlayerRosterPanelState extends State<PlayerRosterPanel> {
  bool _showTeams = true;

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final hasTeams = room.teams.isNotEmpty;
    final players = room.players.values.where((p) => !p.isSpectator).toList()
      ..sort((a, b) => b.netWorth.compareTo(a.netWorth));

    return Container(
      color: AppColors.surfaceWarm,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SegTab(
                      label: 'Players (${players.length})',
                      selected: !hasTeams || !_showTeams,
                      onTap: () => setState(() => _showTeams = false),
                    ),
                  ),
                  if (hasTeams)
                    Expanded(
                      child: _SegTab(
                        label: 'Teams',
                        selected: _showTeams,
                        onTap: () => setState(() => _showTeams = true),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              children: [
                if (hasTeams && _showTeams) ...[
                  if (room.teams['ALPHA'] != null)
                    TeamRosterPanel(
                      teamCode: 'ALPHA',
                      team: room.teams['ALPHA']!,
                      room: room,
                      currentUserId: widget.currentUserId,
                    ),
                  const SizedBox(height: 8),
                  if (room.teams['OMEGA'] != null)
                    TeamRosterPanel(
                      teamCode: 'OMEGA',
                      team: room.teams['OMEGA']!,
                      room: room,
                      currentUserId: widget.currentUserId,
                    ),
                ] else ...[
                  for (int i = 0; i < players.length; i++)
                    _RosterPlayerRow(
                      rank: i + 1,
                      player: players[i],
                      room: room,
                      isMe: players[i].userId == widget.currentUserId,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TeamRosterPanel extends StatelessWidget {
  final String teamCode;
  final Map<String, dynamic> team;
  final GameRoomStateModel room;
  final String? currentUserId;

  const TeamRosterPanel({
    super.key,
    required this.teamCode,
    required this.team,
    required this.room,
    this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final isAlpha = teamCode == 'ALPHA';
    final headerColor = isAlpha ? AppColors.teamAlpha : AppColors.teamOmega;
    final bgColor = isAlpha ? AppColors.teamAlphaSoft : AppColors.teamOmegaSoft;
    final playerIds = ((team['playerIds'] as List?) ?? []).map((e) => e.toString()).toList();
    final members = playerIds.map((id) => room.players[id]).whereType<PlayerModel>().toList();

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: headerColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: headerColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    team['name'].toString(),
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _money.format(team['combinedScore'] ?? 0),
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (int i = 0; i < members.length; i++)
                  _RosterPlayerRow(
                    rank: i + 1,
                    player: members[i],
                    room: room,
                    isMe: members[i].userId == currentUserId,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RosterPlayerRow extends StatelessWidget {
  final int rank;
  final PlayerModel player;
  final GameRoomStateModel room;
  final bool isMe;

  const _RosterPlayerRow({
    required this.rank,
    required this.player,
    required this.room,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = room.activePlayerId == player.userId;
    final citiesOwned = room.cities.values.where((c) => c.ownerId == player.userId).length;
    final tokenColor = parseHexColor(player.tokenColor);

    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: isActive ? AppColors.goldSoft : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isActive ? AppColors.gold : AppColors.border,
          width: isActive ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          PlayerTokenWidget(name: player.displayName, color: tokenColor, size: 24, online: player.isConnected),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${player.displayName}${isMe ? ' (You)' : ''}${player.isBankrupt ? ' [OUT]' : ''}',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.navy),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isActive) const Icon(Icons.play_arrow_rounded, size: 14, color: AppColors.primary),
                  ],
                ),
                Text(
                  '${_money.format(player.cash)} • $citiesOwned cities',
                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Text(
            _money.format(player.netWorth),
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
          ),
        ],
      ),
    );
  }
}

class PlayerTokenWidget extends StatelessWidget {
  final String name;
  final Color color;
  final double size;
  final bool online;

  const PlayerTokenWidget({
    super.key,
    required this.name,
    required this.color,
    this.size = 28,
    this.online = true,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: size / 2,
          backgroundColor: color,
          child: Text(
            name.isNotEmpty ? name[0].toUpperCase() : 'P',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.45),
          ),
        ),
        Positioned(
          right: -1,
          bottom: -1,
          child: Container(
            width: size * 0.34,
            height: size * 0.34,
            decoration: BoxDecoration(
              color: online ? AppColors.primary : AppColors.danger,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

// 3. CityDetailsPanel (Right Contextual Panel in Landscape / Drawer on Compact)
class CityDetailsPanel extends ConsumerWidget {
  final GameRoomStateModel room;
  final String? selectedCitySlug;
  final String? currentUserId;
  final VoidCallback onOpenTrade;
  final VoidCallback onOpenCityModal;

  const CityDetailsPanel({
    super.key,
    required this.room,
    required this.selectedCitySlug,
    required this.currentUserId,
    required this.onOpenTrade,
    required this.onOpenCityModal,
  });

  CityModel? _resolveDisplayedCity() {
    if (selectedCitySlug != null && room.cities[selectedCitySlug!] != null) {
      return room.cities[selectedCitySlug!];
    }
    final pendingSlug = room.pendingDecision?['citySlug']?.toString();
    if (pendingSlug != null && room.cities[pendingSlug] != null) {
      return room.cities[pendingSlug];
    }
    final active = room.activePlayerId != null ? room.players[room.activePlayerId] : null;
    if (active != null && active.boardPosition < room.boardTiles.length) {
      final tileSlug = room.boardTiles[active.boardPosition].citySlug;
      if (tileSlug != null && room.cities[tileSlug] != null) {
        return room.cities[tileSlug];
      }
    }
    return room.cities.values.isNotEmpty ? room.cities.values.first : null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = _resolveDisplayedCity();
    if (city == null) {
      return Container(
        color: AppColors.surfaceWarm,
        child: GameEventFeed(feed: room.feed),
      );
    }

    final owner = city.ownerId != null ? room.players[city.ownerId] : null;
    final isOwner = currentUserId != null && city.ownerId == currentUserId;
    final isPendingBuy = room.pendingDecision?['type'] == 'BUY_OR_AUCTION_CITY' &&
        room.pendingDecision?['citySlug'] == city.slug &&
        room.pendingDecision?['playerId'] == currentUserId;

    final txTaxRate = (room.rules['transactionTaxRate'] as num?)?.toDouble() ?? 0.01;
    final txTax = city.purchasePrice * txTaxRate;
    final totalBuy = city.purchasePrice + txTax;
    final estRevenue = (city.baseDevelopmentRevenue * (1 + city.developmentLevel * 0.25) +
            city.buildings.fold<double>(0, (s, b) => s + (b.isOperational ? b.revenueGeneration : 0))) *
        city.economicDemand *
        room.economy.demandMultiplier;
    final accent = parseHexColor(city.colorHex);

    return Container(
      color: AppColors.surfaceWarm,
      child: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          CitySkylineBanner(
            slug: city.slug,
            cityName: city.name,
            continent: city.continent,
            accentColor: accent,
            height: 92,
            overlayBadge: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                city.ownershipState,
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: accent),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(city.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.navy)),
                    Text('${city.country} • ${city.continent}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpenCityModal,
                icon: const Icon(Icons.open_in_full, size: 18, color: AppColors.navy),
                tooltip: 'Full City Manager',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Key stats 2x2 grid
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _MiniStat('Purchase Price', _money.format(city.purchasePrice))),
                    Expanded(child: _MiniStat('Base Rent', _money.format(city.baseRent))),
                  ],
                ),
                const Divider(height: 12),
                Row(
                  children: [
                    Expanded(child: _MiniStat('Dev Level', '${city.developmentLevel} / 4')),
                    Expanded(child: _MiniStat('Est. Revenue', '${_money.format(estRevenue)}/rd')),
                  ],
                ),
                const Divider(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Owner', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    Text(
                      owner != null ? owner.displayName : 'Available',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: owner != null ? parseHexColor(owner.tokenColor) : AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Buy / Decline CTA if landed
          if (isPendingBuy) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('decline_city', {'citySlug': city.slug}),
                    child: const Text('Auction'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () async {
                      final ok = await showFinancialConfirmationDialog(
                        context,
                        title: 'Acquire ${city.name}',
                        subtitle: 'Confirm purchase and transaction tax settlement.',
                        breakdownRows: [
                          MapEntry('City Price', _money.format(city.purchasePrice)),
                          MapEntry('Transaction Tax', _money.format(txTax)),
                          MapEntry('Total Debit', _money.format(totalBuy)),
                        ],
                        confirmLabel: 'Buy City',
                      );
                      if (ok) {
                        ref.read(gameSessionProvider.notifier).sendAction('buy_city', {'citySlug': city.slug});
                      }
                    },
                    child: Text('Buy ${_money.format(totalBuy)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],

          // Contextual actions
          if (isOwner) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ElevatedButton.icon(
                  onPressed: onOpenCityModal,
                  icon: const Icon(Icons.apartment, size: 15),
                  label: const Text('Build / Upgrade'),
                ),
                OutlinedButton.icon(
                  onPressed: () => ref.read(gameSessionProvider.notifier).sendAction(
                        city.ownershipState == 'MORTGAGED' ? 'redeem_mortgage' : 'mortgage_city',
                        {'citySlug': city.slug},
                      ),
                  icon: const Icon(Icons.account_balance, size: 15),
                  label: Text(city.ownershipState == 'MORTGAGED' ? 'Redeem' : 'Mortgage'),
                ),
                OutlinedButton.icon(
                  onPressed: onOpenCityModal,
                  icon: const Icon(Icons.sell_outlined, size: 15),
                  label: const Text('Sell / Auction'),
                ),
              ],
            ),
          ] else if (city.ownerId != null) ...[
            OutlinedButton.icon(
              onPressed: onOpenTrade,
              icon: const Icon(Icons.swap_horiz, size: 16),
              label: const Text('Offer Trade for City'),
            ),
          ],

          const SizedBox(height: 10),
          const Text('Recent Events', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.navy)),
          const SizedBox(height: 4),
          ...room.feed.take(5).map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• ${f['message']}',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  const _MiniStat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.navy)),
      ],
    );
  }
}

// 4. GameActionBar (Bottom Action Bar)
class GameActionBar extends StatelessWidget {
  final GameRoomStateModel room;
  final bool isMyTurn;
  final VoidCallback onRollDice;
  final VoidCallback onEndTurn;
  final VoidCallback onMyEmpire;
  final VoidCallback onCities;
  final VoidCallback onStocks;
  final VoidCallback onTrade;
  final VoidCallback onBuild;
  final VoidCallback onSell;
  final VoidCallback onMortgage;
  final VoidCallback onChat;
  final VoidCallback onMore;
  final VoidCallback onOpenAuction;

  const GameActionBar({
    super.key,
    required this.room,
    required this.isMyTurn,
    required this.onRollDice,
    required this.onEndTurn,
    required this.onMyEmpire,
    required this.onCities,
    required this.onStocks,
    required this.onTrade,
    required this.onBuild,
    required this.onSell,
    required this.onMortgage,
    required this.onChat,
    required this.onMore,
    required this.onOpenAuction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: const BoxDecoration(
        color: AppColors.surfaceWarm,
        border: Border(top: BorderSide(color: AppColors.borderStrong, width: 1.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _BarActionButton(icon: Icons.account_balance_wallet_outlined, label: 'My Empire', onTap: onMyEmpire),
                  _BarActionButton(icon: Icons.location_city_outlined, label: 'Cities', onTap: onCities),
                  _BarActionButton(icon: Icons.candlestick_chart_outlined, label: 'Stocks', onTap: onStocks),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Central primary Roll Dice / End Turn CTA
          if (room.activeAuction != null)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.navy,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onPressed: onOpenAuction,
              icon: const Icon(Icons.gavel, size: 18),
              label: const Text('Live Auction'),
            )
          else if (isMyTurn && room.turnPhase == 'WAITING_FOR_ROLL')
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
              onPressed: onRollDice,
              icon: AnimatedDicePair(dice: room.lastDice, compact: true),
              label: const Text('Roll Dice', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            )
          else if (isMyTurn)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
              onPressed: onEndTurn,
              icon: const Icon(Icons.check_circle_outline, size: 18, color: AppColors.goldBright),
              label: Text(room.canRollAgain ? 'Roll Doubles' : 'End Turn', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  AnimatedDicePair(dice: room.lastDice, compact: true),
                  const SizedBox(width: 6),
                  const Text('Wait Turn', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                ],
              ),
            ),
          const SizedBox(width: 6),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _BarActionButton(icon: Icons.swap_horiz, label: 'Trade', onTap: onTrade),
                  _BarActionButton(icon: Icons.apartment, label: 'Build', onTap: onBuild),
                  _BarActionButton(icon: Icons.sell_outlined, label: 'Sell', onTap: onSell),
                  _BarActionButton(icon: Icons.account_balance_outlined, label: 'Mortgage', onTap: onMortgage),
                  _BarActionButton(icon: Icons.chat_bubble_outline, label: 'Chat', onTap: onChat),
                  _BarActionButton(icon: Icons.more_horiz, label: 'More', onTap: onMore),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _BarActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.5),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: AppColors.navy),
              const SizedBox(height: 1),
              Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.navy)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SegTab({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: selected ? AppShadows.card : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.navy : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

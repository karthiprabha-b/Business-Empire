import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../widgets/city_illustration.dart';
import '../../widgets/game_components.dart';
import '../../widgets/gameplay_panels.dart';

class PublicMatchmakingScreen extends ConsumerStatefulWidget {
  const PublicMatchmakingScreen({super.key});

  @override
  ConsumerState<PublicMatchmakingScreen> createState() => _PublicMatchmakingScreenState();
}

class _PublicMatchmakingScreenState extends ConsumerState<PublicMatchmakingScreen> {
  String _matchType = 'PUBLIC_MATCHMAKING';
  int _maxPlayers = 4;
  bool _searching = false;
  List<Map<String, dynamic>> _rooms = [];

  @override
  void initState() {
    super.initState();
    _refreshRooms();
  }

  Future<void> _refreshRooms() async {
    try {
      final list = await ref.read(apiClientProvider).getPublicRooms();
      if (mounted) setState(() => _rooms = list);
    } catch (_) {}
  }

  Future<void> _quickMatch() async {
    setState(() => _searching = true);
    try {
      final res = await ref.read(apiClientProvider).quickMatch(matchType: _matchType, maxPlayers: _maxPlayers);
      final ok = await ref.read(gameSessionProvider.notifier).joinColyseusRoom(res['colyseusRoomId'].toString());
      if (ok && mounted) context.go('/lobby');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Matchmaking error: $e')));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Multiplayer Matchmaking',
      subtitle: 'Quick Match or Browse Live Rooms',
      actions: [
        TextButton(onPressed: () => context.push('/create-room'), child: const Text('Create', style: TextStyle(color: AppColors.goldBright))),
        TextButton(onPressed: () => context.push('/join-room'), child: const Text('Join Code', style: TextStyle(color: Colors.white))),
      ],
      body: RefreshIndicator(
        onRefresh: _refreshRooms,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: _ModeChoiceCard(
                    slug: 'new-york',
                    title: 'Free For All',
                    subtitle: '2 – 8 Players',
                    selected: _matchType == 'PUBLIC_MATCHMAKING',
                    onTap: () => setState(() => _matchType = 'PUBLIC_MATCHMAKING'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeChoiceCard(
                    slug: 'london',
                    title: 'Team Battle',
                    subtitle: '2v2 • 3v3 • 4v4',
                    selected: _matchType == 'TEAM_BATTLE',
                    onTap: () => setState(() {
                      _matchType = 'TEAM_BATTLE';
                      if (![4, 6, 8].contains(_maxPlayers)) _maxPlayers = 4;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _maxPlayers,
                      decoration: const InputDecoration(labelText: 'Match Size'),
                      items: (_matchType == 'TEAM_BATTLE' ? [4, 6, 8] : [2, 3, 4, 5, 6, 7, 8])
                          .map((c) => DropdownMenuItem(
                                value: c,
                                child: Text(_matchType == 'TEAM_BATTLE' ? '${c ~/ 2} vs ${c ~/ 2} ($c Players)' : '$c Players'),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _maxPlayers = v ?? 4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _searching ? null : _quickMatch,
                    icon: const Icon(Icons.bolt),
                    label: Text(_searching ? 'Matching...' : 'Quick Match'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Live Public Rooms', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.navy)),
                TextButton.icon(onPressed: _refreshRooms, icon: const Icon(Icons.refresh, size: 17), label: const Text('Refresh')),
              ],
            ),
            if (_rooms.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                child: const Center(child: Text('No public rooms waiting right now. Start one with Quick Match or Create Room!')),
              )
            else
              ..._rooms.map((r) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                    child: ListTile(
                      title: Text('${r['name']} (${r['roomCode']})', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                      subtitle: Text('${r['matchType']} • ${r['playerCount']}/${r['maxPlayers']} Players • ${r['status']}'),
                      trailing: ElevatedButton(
                        onPressed: () async {
                          final isSpec = r['status'] == 'IN_PROGRESS';
                          final ok = await ref.read(gameSessionProvider.notifier).joinColyseusRoom(
                                r['colyseusRoomId'].toString(),
                                asSpectator: isSpec,
                              );
                          if (ok && context.mounted) context.go(isSpec ? '/game' : '/lobby');
                        },
                        child: Text(r['status'] == 'IN_PROGRESS' ? 'Spectate' : 'Join'),
                      ),
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

class _ModeChoiceCard extends StatelessWidget {
  final String slug;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChoiceCard({
    required this.slug,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 2 : 1),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CitySkylineBanner(slug: slug, cityName: title, continent: subtitle, accentColor: AppColors.primary, height: 64),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
            Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// Section 8: Organized 4-Section Match Settings & Create Room Screen
class CreateRoomScreen extends ConsumerStatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  ConsumerState<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends ConsumerState<CreateRoomScreen> {
  int _section = 0; // 0: Match, 1: Financial, 2: Gameplay, 3: Advanced
  final _nameCtrl = TextEditingController(text: 'Global Empire Match');
  String _matchType = 'FREE_FOR_ALL';
  int _maxPlayers = 4;
  int _teamSize = 0;
  double _startingCash = 100000;
  int _maxRounds = 30;
  int _turnTimer = 90;
  double _startingBonus = 20000;
  double _taxRate = 0.02;
  double _loanRate = 0.08;
  int _auctionSecs = 30;
  bool _isPrivate = false;
  bool _stockMarket = true;
  bool _currencyExchange = true;
  bool _globalEvents = true;
  bool _trading = true;
  bool _auctions = true;
  bool _teamSharedTreasury = false;
  bool _teamAssistance = true;
  String _winningCondition = 'HIGHEST_NET_WORTH';
  String _bankruptcyMode = 'ELIMINATE_AND_AUCTION';
  bool _creating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic> _buildRulesMap() => {
        'matchType': _matchType,
        'maxPlayers': _maxPlayers,
        'teamSize': _matchType == 'TEAM_BATTLE' ? _teamSize : 0,
        'startingCash': _startingCash,
        'maxRounds': _maxRounds,
        'turnTimerSeconds': _turnTimer,
        'startingBonus': _startingBonus,
        'cityOwnershipTaxRate': _taxRate,
        'baseLoanInterestRate': _loanRate,
        'auctionDurationSeconds': _auctionSecs,
        'isPrivate': _isPrivate,
        'stockMarketEnabled': _stockMarket,
        'currencyExchangeEnabled': _currencyExchange,
        'globalEventsEnabled': _globalEvents,
        'tradingEnabled': _trading,
        'auctionsEnabled': _auctions,
        'teamSharedTreasury': _teamSharedTreasury,
        'teamAssistanceEnabled': _teamAssistance,
        'winningCondition': _winningCondition,
        'bankruptcyMode': _bankruptcyMode,
      };

  Future<void> _create() async {
    setState(() => _creating = true);
    try {
      final res = await ref.read(apiClientProvider).createRoom(
            name: _nameCtrl.text.trim().isEmpty ? 'Global Empire Match' : _nameCtrl.text.trim(),
            rules: _buildRulesMap(),
          );
      final ok = await ref.read(gameSessionProvider.notifier).joinColyseusRoom(res['colyseusRoomId'].toString());
      if (ok && mounted) context.go('/lobby');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = ['Match', 'Financial', 'Gameplay', 'Advanced'];

    return AppScaffold(
      title: 'Match Settings & Room Setup',
      subtitle: 'Configure Rules Before Launch',
      body: Column(
        children: [
          Container(
            color: AppColors.surfaceWarm,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                for (int i = 0; i < sections.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        label: Center(child: Text(sections[i])),
                        selected: _section == i,
                        onSelected: (_) => setState(() => _section = i),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_section == 0) ...[
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Match Room Name')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _matchType,
                    decoration: const InputDecoration(labelText: 'Game Mode'),
                    items: const [
                      DropdownMenuItem(value: 'FREE_FOR_ALL', child: Text('Free For All (2–8 Players)')),
                      DropdownMenuItem(value: 'TEAM_BATTLE', child: Text('Team Battle (2v2, 3v3, 4v4)')),
                      DropdownMenuItem(value: 'PRIVATE_ROOM', child: Text('Private Room')),
                      DropdownMenuItem(value: 'CUSTOM', child: Text('Custom Ruleset')),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _matchType = v ?? 'FREE_FOR_ALL';
                        if (_matchType == 'PRIVATE_ROOM') _isPrivate = true;
                        if (_matchType == 'TEAM_BATTLE') {
                          _teamSize = 2;
                          _maxPlayers = 4;
                          _winningCondition = 'TEAM_VICTORY';
                        } else {
                          _teamSize = 0;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_matchType == 'TEAM_BATTLE')
                    DropdownButtonFormField<int>(
                      initialValue: _teamSize == 0 ? 2 : _teamSize,
                      decoration: const InputDecoration(labelText: 'Team Format'),
                      items: const [
                        DropdownMenuItem(value: 2, child: Text('2 vs 2 (4 Players)')),
                        DropdownMenuItem(value: 3, child: Text('3 vs 3 (6 Players)')),
                        DropdownMenuItem(value: 4, child: Text('4 vs 4 (8 Players)')),
                      ],
                      onChanged: (v) => setState(() {
                        _teamSize = v ?? 2;
                        _maxPlayers = _teamSize * 2;
                      }),
                    )
                  else
                    DropdownButtonFormField<int>(
                      initialValue: _maxPlayers,
                      decoration: const InputDecoration(labelText: 'Player Count'),
                      items: [2, 3, 4, 5, 6, 7, 8].map((n) => DropdownMenuItem(value: n, child: Text('$n Players'))).toList(),
                      onChanged: (v) => setState(() => _maxPlayers = v ?? 4),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _maxRounds,
                    decoration: const InputDecoration(labelText: 'Maximum Rounds'),
                    items: const [
                      DropdownMenuItem(value: 10, child: Text('10 Rounds')),
                      DropdownMenuItem(value: 15, child: Text('15 Rounds')),
                      DropdownMenuItem(value: 20, child: Text('20 Rounds')),
                      DropdownMenuItem(value: 30, child: Text('30 Rounds (Standard)')),
                      DropdownMenuItem(value: 40, child: Text('40 Rounds')),
                      DropdownMenuItem(value: 50, child: Text('50 Rounds')),
                      DropdownMenuItem(value: 0, child: Text('Unlimited')),
                    ],
                    onChanged: (v) => setState(() => _maxRounds = v ?? 30),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _turnTimer,
                    decoration: const InputDecoration(labelText: 'Turn Timer'),
                    items: const [
                      DropdownMenuItem(value: 45, child: Text('45 Seconds')),
                      DropdownMenuItem(value: 60, child: Text('60 Seconds')),
                      DropdownMenuItem(value: 90, child: Text('90 Seconds')),
                      DropdownMenuItem(value: 120, child: Text('120 Seconds')),
                    ],
                    onChanged: (v) => setState(() => _turnTimer = v ?? 90),
                  ),
                ],
                if (_section == 1) ...[
                  DropdownButtonFormField<double>(
                    initialValue: _startingCash,
                    decoration: const InputDecoration(labelText: 'Starting Cash'),
                    items: const [
                      DropdownMenuItem(value: 100000, child: Text('\$100,000')),
                      DropdownMenuItem(value: 150000, child: Text('\$150,000')),
                      DropdownMenuItem(value: 250000, child: Text('\$250,000')),
                      DropdownMenuItem(value: 500000, child: Text('\$500,000')),
                    ],
                    onChanged: (v) => setState(() => _startingCash = v ?? 100000),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<double>(
                    initialValue: _startingBonus,
                    decoration: const InputDecoration(labelText: 'Pass Start Bonus'),
                    items: const [
                      DropdownMenuItem(value: 15000, child: Text('\$15,000')),
                      DropdownMenuItem(value: 20000, child: Text('\$20,000 (Standard)')),
                      DropdownMenuItem(value: 30000, child: Text('\$30,000')),
                    ],
                    onChanged: (v) => setState(() => _startingBonus = v ?? 20000),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<double>(
                    initialValue: _taxRate,
                    decoration: const InputDecoration(labelText: 'City Ownership Tax Rate'),
                    items: const [
                      DropdownMenuItem(value: 0.01, child: Text('1.0% (Low Tax)')),
                      DropdownMenuItem(value: 0.02, child: Text('2.0% (Standard)')),
                      DropdownMenuItem(value: 0.04, child: Text('4.0% (High Regulation)')),
                    ],
                    onChanged: (v) => setState(() => _taxRate = v ?? 0.02),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<double>(
                    initialValue: _loanRate,
                    decoration: const InputDecoration(labelText: 'Base Bank Loan Interest'),
                    items: const [
                      DropdownMenuItem(value: 0.05, child: Text('5.0%')),
                      DropdownMenuItem(value: 0.08, child: Text('8.0% (Standard)')),
                      DropdownMenuItem(value: 0.12, child: Text('12.0%')),
                    ],
                    onChanged: (v) => setState(() => _loanRate = v ?? 0.08),
                  ),
                ],
                if (_section == 2) ...[
                  SwitchListTile(title: const Text('Private Room (Code Required)'), value: _isPrivate, onChanged: (v) => setState(() => _isPrivate = v)),
                  SwitchListTile(title: const Text('Player-to-Player Trading'), value: _trading, onChanged: (v) => setState(() => _trading = v)),
                  SwitchListTile(title: const Text('Live City Auctions'), value: _auctions, onChanged: (v) => setState(() => _auctions = v)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: _auctionSecs,
                    decoration: const InputDecoration(labelText: 'Auction Countdown'),
                    items: const [
                      DropdownMenuItem(value: 20, child: Text('20 Seconds')),
                      DropdownMenuItem(value: 30, child: Text('30 Seconds (Standard)')),
                      DropdownMenuItem(value: 45, child: Text('45 Seconds')),
                    ],
                    onChanged: (v) => setState(() => _auctionSecs = v ?? 30),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _bankruptcyMode,
                    decoration: const InputDecoration(labelText: 'Bankruptcy Rules'),
                    items: const [
                      DropdownMenuItem(value: 'ELIMINATE_AND_AUCTION', child: Text('Eliminate & Release Cities')),
                      DropdownMenuItem(value: 'RESCUE_LOAN', child: Text('Emergency Rescue Loan')),
                      DropdownMenuItem(value: 'RESTRUCTURE_AND_CONTINUE', child: Text('Debt Restructuring')),
                    ],
                    onChanged: (v) => setState(() => _bankruptcyMode = v ?? 'ELIMINATE_AND_AUCTION'),
                  ),
                ],
                if (_section == 3) ...[
                  SwitchListTile(title: const Text('Stock Market Exchange'), value: _stockMarket, onChanged: (v) => setState(() => _stockMarket = v)),
                  SwitchListTile(title: const Text('Currency Exchange'), value: _currencyExchange, onChanged: (v) => setState(() => _currencyExchange = v)),
                  SwitchListTile(title: const Text('Global Economic Events'), value: _globalEvents, onChanged: (v) => setState(() => _globalEvents = v)),
                  SwitchListTile(title: const Text('Team Assistance'), value: _teamAssistance, onChanged: (v) => setState(() => _teamAssistance = v)),
                  SwitchListTile(title: const Text('Shared Team Treasury'), value: _teamSharedTreasury, onChanged: (v) => setState(() => _teamSharedTreasury = v)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _winningCondition,
                    decoration: const InputDecoration(labelText: 'Victory Condition'),
                    items: const [
                      DropdownMenuItem(value: 'HIGHEST_NET_WORTH', child: Text('Highest Net Worth')),
                      DropdownMenuItem(value: 'TARGET_WEALTH', child: Text('Target Wealth (\$2,000,000)')),
                      DropdownMenuItem(value: 'GLOBAL_DOMINATION', child: Text('Global Domination (18 Cities)')),
                      DropdownMenuItem(value: 'TEAM_VICTORY', child: Text('Team Combined Net Worth')),
                      DropdownMenuItem(value: 'BANKRUPTCY_VICTORY', child: Text('Last Active Empire')),
                    ],
                    onChanged: (v) => setState(() => _winningCondition = v ?? 'HIGHEST_NET_WORTH'),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      await ref.read(apiClientProvider).savePreset(_nameCtrl.text, 'Custom preset', _buildRulesMap());
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Preset saved')));
                    },
                    child: const Text('Save Preset'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _creating ? null : _create,
                    child: Text(_creating ? 'Creating...' : 'Create & Open Lobby'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class JoinRoomScreen extends ConsumerStatefulWidget {
  const JoinRoomScreen({super.key});

  @override
  ConsumerState<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends ConsumerState<JoinRoomScreen> {
  final _codeCtrl = TextEditingController();
  bool _spectator = false;
  bool _joining = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length < 4) return;
    setState(() => _joining = true);
    try {
      final res = await ref.read(apiClientProvider).joinByCode(code);
      final ok = await ref.read(gameSessionProvider.notifier).joinColyseusRoom(
            res['colyseusRoomId'].toString(),
            asSpectator: _spectator,
          );
      if (ok && mounted) context.go(res['status'] == 'IN_PROGRESS' ? '/game' : '/lobby');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not join: $e')));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Join Room by Code',
      subtitle: 'Enter 6-character invitation code',
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Room Code', hintText: 'e.g. BE7842'),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Join as Spectator'), value: _spectator, onChanged: (v) => setState(() => _spectator = v)),
                  const SizedBox(height: 14),
                  ElevatedButton(onPressed: _joining ? null : _join, child: Text(_joining ? 'Connecting...' : 'Join Match')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MultiplayerLobbyScreen extends ConsumerWidget {
  const MultiplayerLobbyScreen({super.key});

  void _inviteFriendDialog(BuildContext context, WidgetRef ref, String roomId) {
    showModalBottomSheet(
      context: context,
      builder: (_) => FutureBuilder<List<Map<String, dynamic>>>(
        future: ref.read(apiClientProvider).getFriends(),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
          }
          final friends = (snap.data ?? []).where((f) => f['status'] == 'ACCEPTED').toList();
          if (friends.isEmpty) {
            return const SizedBox(height: 160, child: Center(child: Text('No accepted friends yet.')));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: friends.length,
            itemBuilder: (_, i) {
              final f = friends[i];
              return ListTile(
                title: Text(f['displayName'].toString()),
                subtitle: Text(f['onlineStatus'].toString()),
                trailing: ElevatedButton(
                  onPressed: () async {
                    await ref.read(apiClientProvider).inviteFriend(roomId, f['userId'].toString());
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Invite'),
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionProvider);
    final user = ref.watch(authProvider).user;
    final room = session.room;

    if (room == null) {
      return const AppScaffold(title: 'Room Lobby', body: Center(child: CircularProgressIndicator()));
    }

    if (room.status == 'IN_PROGRESS') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/game');
      });
    }

    final isHost = user?.id == room.hostUserId;
    final me = user != null ? room.players[user.id] : null;
    final isTeamMode = room.teams.isNotEmpty;
    final players = room.players.values.where((p) => !p.isSpectator).toList();
    final spectators = room.players.values.where((p) => p.isSpectator).toList();

    return AppScaffold(
      title: 'Room: ${room.roomCode}',
      subtitle: '${room.name} • ${room.rules['matchType']}',
      actions: [
        IconButton(
          icon: const Icon(Icons.person_add_alt_1_outlined),
          tooltip: 'Invite Friend',
          onPressed: () => _inviteFriendDialog(context, ref, room.roomId),
        ),
        IconButton(
          icon: const Icon(Icons.copy),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: room.roomCode));
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copied room code ${room.roomCode}')));
          },
        ),
        TextButton(
          onPressed: () async {
            await ref.read(gameSessionProvider.notifier).leaveRoom();
            if (context.mounted) context.go('/home');
          },
          child: const Text('Leave', style: TextStyle(color: Colors.white)),
        ),
      ],
      body: Column(
        children: [
          if (session.lastError != null)
            Container(
              width: double.infinity,
              color: AppColors.dangerSoft,
              padding: const EdgeInsets.all(10),
              child: Text(session.lastError!, style: const TextStyle(color: AppColors.danger)),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (isTeamMode)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _LobbyTeamColumn(
                          title: 'Team Alpha',
                          color: AppColors.teamAlpha,
                          bg: AppColors.teamAlphaSoft,
                          players: players.where((p) => p.teamCode == 'ALPHA').toList(),
                          hostId: room.hostUserId,
                          onJoin: () => ref.read(gameSessionProvider.notifier).sendAction('select_team', {'teamCode': 'ALPHA'}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _LobbyTeamColumn(
                          title: 'Team Omega',
                          color: AppColors.teamOmega,
                          bg: AppColors.teamOmegaSoft,
                          players: players.where((p) => p.teamCode == 'OMEGA').toList(),
                          hostId: room.hostUserId,
                          onJoin: () => ref.read(gameSessionProvider.notifier).sendAction('select_team', {'teamCode': 'OMEGA'}),
                        ),
                      ),
                    ],
                  )
                else
                  ...players.map((p) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                        child: ListTile(
                          leading: PlayerTokenWidget(name: p.displayName, color: parseHexColor(p.tokenColor), size: 34, online: p.isConnected),
                          title: Text('${p.displayName}${p.userId == room.hostUserId ? ' (Host)' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text('Seat ${p.seatIndex + 1} • Starting \$${p.cash.toInt()}'),
                          trailing: Icon(p.isReady ? Icons.check_circle : Icons.hourglass_empty, color: p.isReady ? AppColors.primary : AppColors.textMuted),
                        ),
                      )),
                if (spectators.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Spectators (${spectators.length}): ${spectators.map((s) => s.displayName).join(', ')}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('player_ready', {'isReady': !(me?.isReady ?? false)}),
                    child: Text(me?.isReady == true ? 'Not Ready' : 'Mark Ready'),
                  ),
                ),
                if (isHost) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: players.length >= 2 ? () => ref.read(gameSessionProvider.notifier).sendAction('start_match') : null,
                      child: const Text('Start Match'),
                    ),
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

class _LobbyTeamColumn extends StatelessWidget {
  final String title;
  final Color color;
  final Color bg;
  final List players;
  final String hostId;
  final VoidCallback onJoin;

  const _LobbyTeamColumn({
    required this.title,
    required this.color,
    required this.bg,
    required this.players,
    required this.hostId,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withValues(alpha: 0.4))),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(top: Radius.circular(11))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                InkWell(
                  onTap: onJoin,
                  child: const Text('Join', style: TextStyle(color: Colors.white, fontSize: 12, decoration: TextDecoration.underline)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: players
                  .map((p) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: AppColors.border)),
                        child: Row(
                          children: [
                            PlayerTokenWidget(name: p.displayName, color: parseHexColor(p.tokenColor), size: 26, online: p.isConnected),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('${p.displayName}${p.userId == hostId ? ' ★' : ''}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                            ),
                            Icon(p.isReady ? Icons.check_circle : Icons.radio_button_unchecked, size: 16, color: p.isReady ? AppColors.primary : AppColors.textMuted),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class TournamentCenterScreen extends ConsumerStatefulWidget {
  const TournamentCenterScreen({super.key});

  @override
  ConsumerState<TournamentCenterScreen> createState() => _TournamentCenterScreenState();
}

class _TournamentCenterScreenState extends ConsumerState<TournamentCenterScreen> {
  List<Map<String, dynamic>> _tournaments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await ref.read(apiClientProvider).getTournaments();
      if (mounted) setState(() => _tournaments = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _createDialog() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Tournament'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tournament Name')),
            const SizedBox(height: 10),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await ref.read(apiClientProvider).createTournament(nameCtrl.text, descCtrl.text, 16, 500000);
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Tournaments',
      subtitle: 'Global Empire Championships',
      actions: [IconButton(onPressed: _createDialog, icon: const Icon(Icons.add))],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _tournaments.isEmpty
              ? Center(
                  child: ElevatedButton.icon(onPressed: _createDialog, icon: const Icon(Icons.emoji_events), label: const Text('Host Global Empire Cup')),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _tournaments.length,
                  itemBuilder: (_, i) {
                    final t = _tournaments[i];
                    final participants = (t['participants'] as List?) ?? [];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(t['name'].toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
                              Chip(label: Text(t['status'].toString())),
                            ],
                          ),
                          Text(t['description'].toString(), style: const TextStyle(color: AppColors.textSecondary)),
                          const SizedBox(height: 8),
                          Text('Registered: ${participants.length}/${t['maxParticipants']} • Prize Pool: \$${t['prizePoolBc']}'),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            onPressed: () async {
                              await ref.read(apiClientProvider).joinTournament(t['id']);
                              _load();
                            },
                            child: const Text('Register'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

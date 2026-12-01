import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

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
      final res = await ref.read(apiClientProvider).quickMatch(
            matchType: _matchType,
            maxPlayers: _maxPlayers,
          );
      final ok = await ref
          .read(gameSessionProvider.notifier)
          .joinColyseusRoom(res['colyseusRoomId'].toString());
      if (ok && mounted) {
        context.go('/lobby');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Matchmaking failed: $e')));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Public Matchmaking')),
      body: RefreshIndicator(
        onRefresh: _refreshRooms,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Quick Match Queue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _matchType,
                      decoration: const InputDecoration(labelText: 'Game Mode'),
                      items: const [
                        DropdownMenuItem(value: 'PUBLIC_MATCHMAKING', child: Text('Free For All (Quick Match)')),
                        DropdownMenuItem(value: 'TEAM_BATTLE', child: Text('Team Battle (2v2 / 3v3 / 4v4)')),
                      ],
                      onChanged: (v) => setState(() => _matchType = v ?? 'PUBLIC_MATCHMAKING'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _maxPlayers,
                      decoration: const InputDecoration(labelText: 'Player Count'),
                      items: (_matchType == 'TEAM_BATTLE' ? [4, 6, 8] : [2, 3, 4, 5, 6, 7, 8])
                          .map((c) => DropdownMenuItem(
                                value: c,
                                child: Text(_matchType == 'TEAM_BATTLE' ? '${c ~/ 2} vs ${c ~/ 2} ($c Players)' : '$c Players'),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _maxPlayers = v ?? 4),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _searching ? null : _quickMatch,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(_searching ? 'Finding Match...' : 'Find / Start Match'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Open Public Rooms', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                TextButton.icon(onPressed: _refreshRooms, icon: const Icon(Icons.refresh), label: const Text('Refresh')),
              ],
            ),
            if (_rooms.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No public rooms waiting right now. Use Quick Match or Create Room!')),
                ),
              )
            else
              ..._rooms.map((r) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text('${r['name']} (${r['roomCode']})'),
                      subtitle: Text('${r['matchType']} • ${r['playerCount']}/${r['maxPlayers']} Players • ${r['status']}'),
                      trailing: ElevatedButton(
                        onPressed: () async {
                          final isSpectator = r['status'] == 'IN_PROGRESS';
                          final ok = await ref.read(gameSessionProvider.notifier).joinColyseusRoom(
                                r['colyseusRoomId'].toString(),
                                asSpectator: isSpectator,
                              );
                          if (ok && context.mounted) {
                            context.go(isSpectator ? '/game' : '/lobby');
                          }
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

class CreateRoomScreen extends ConsumerStatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  ConsumerState<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends ConsumerState<CreateRoomScreen> {
  final _nameCtrl = TextEditingController(text: 'Global Empire Match');
  String _matchType = 'FREE_FOR_ALL';
  int _maxPlayers = 4;
  int _teamSize = 0;
  double _startingCash = 100000;
  int _maxRounds = 30;
  int _turnTimer = 90;
  final double _startingBonus = 20000;
  bool _isPrivate = false;
  bool _stockMarket = true;
  bool _currencyExchange = true;
  bool _globalEvents = true;
  bool _trading = true;
  bool _auctions = true;
  bool _teamSharedTreasury = false;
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
        'isPrivate': _isPrivate,
        'stockMarketEnabled': _stockMarket,
        'currencyExchangeEnabled': _currencyExchange,
        'globalEventsEnabled': _globalEvents,
        'tradingEnabled': _trading,
        'auctionsEnabled': _auctions,
        'teamSharedTreasury': _teamSharedTreasury,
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
      final ok = await ref
          .read(gameSessionProvider.notifier)
          .joinColyseusRoom(res['colyseusRoomId'].toString());
      if (ok && mounted) context.go('/lobby');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Match & Rules')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Room Name')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _matchType,
                    decoration: const InputDecoration(labelText: 'Multiplayer Mode'),
                    items: const [
                      DropdownMenuItem(value: 'FREE_FOR_ALL', child: Text('Free For All (2–8 Players)')),
                      DropdownMenuItem(value: 'TEAM_BATTLE', child: Text('Team Battle (2v2, 3v3, 4v4)')),
                      DropdownMenuItem(value: 'PRIVATE_ROOM', child: Text('Private Room')),
                      DropdownMenuItem(value: 'CUSTOM', child: Text('Custom Rule Match')),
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
                      decoration: const InputDecoration(labelText: 'Team Configuration'),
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
                      decoration: const InputDecoration(labelText: 'Max Players'),
                      items: [2, 3, 4, 5, 6, 7, 8]
                          .map((n) => DropdownMenuItem(value: n, child: Text('$n Players')))
                          .toList(),
                      onChanged: (v) => setState(() => _maxPlayers = v ?? 4),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _maxRounds,
                    decoration: const InputDecoration(labelText: 'Match Length (Rounds)'),
                    items: const [
                      DropdownMenuItem(value: 10, child: Text('10 Rounds')),
                      DropdownMenuItem(value: 15, child: Text('15 Rounds')),
                      DropdownMenuItem(value: 20, child: Text('20 Rounds')),
                      DropdownMenuItem(value: 30, child: Text('30 Rounds (Standard)')),
                      DropdownMenuItem(value: 40, child: Text('40 Rounds')),
                      DropdownMenuItem(value: 50, child: Text('50 Rounds')),
                      DropdownMenuItem(value: 0, child: Text('Unlimited Rounds')),
                    ],
                    onChanged: (v) => setState(() => _maxRounds = v ?? 30),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<double>(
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
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _turnTimer,
                          decoration: const InputDecoration(labelText: 'Turn Timer'),
                          items: const [
                            DropdownMenuItem(value: 45, child: Text('45s')),
                            DropdownMenuItem(value: 60, child: Text('60s')),
                            DropdownMenuItem(value: 90, child: Text('90s')),
                            DropdownMenuItem(value: 120, child: Text('120s')),
                          ],
                          onChanged: (v) => setState(() => _turnTimer = v ?? 90),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _winningCondition,
                    decoration: const InputDecoration(labelText: 'Winning Condition'),
                    items: const [
                      DropdownMenuItem(value: 'HIGHEST_NET_WORTH', child: Text('Highest Net Worth')),
                      DropdownMenuItem(value: 'TARGET_WEALTH', child: Text('Target Wealth (\$2,000,000)')),
                      DropdownMenuItem(value: 'GLOBAL_DOMINATION', child: Text('Global Domination (18 Cities)')),
                      DropdownMenuItem(value: 'TEAM_VICTORY', child: Text('Team Combined Net Worth')),
                      DropdownMenuItem(value: 'BANKRUPTCY_VICTORY', child: Text('Last Active Empire')),
                    ],
                    onChanged: (v) => setState(() => _winningCondition = v ?? 'HIGHEST_NET_WORTH'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _bankruptcyMode,
                    decoration: const InputDecoration(labelText: 'Bankruptcy Rule'),
                    items: const [
                      DropdownMenuItem(value: 'ELIMINATE_AND_AUCTION', child: Text('Eliminate & Release Assets')),
                      DropdownMenuItem(value: 'RESCUE_LOAN', child: Text('Bank Rescue Loan')),
                      DropdownMenuItem(value: 'RESTRUCTURE_AND_CONTINUE', child: Text('Restructure Debt & Continue')),
                    ],
                    onChanged: (v) => setState(() => _bankruptcyMode = v ?? 'ELIMINATE_AND_AUCTION'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(title: const Text('Private Room (Code Required)'), value: _isPrivate, onChanged: (v) => setState(() => _isPrivate = v)),
                SwitchListTile(title: const Text('Stock Market Enabled'), value: _stockMarket, onChanged: (v) => setState(() => _stockMarket = v)),
                SwitchListTile(title: const Text('Currency Exchange Enabled'), value: _currencyExchange, onChanged: (v) => setState(() => _currencyExchange = v)),
                SwitchListTile(title: const Text('Global Economic Events'), value: _globalEvents, onChanged: (v) => setState(() => _globalEvents = v)),
                SwitchListTile(title: const Text('Player-to-Player Trading'), value: _trading, onChanged: (v) => setState(() => _trading = v)),
                SwitchListTile(title: const Text('Live Auctions Enabled'), value: _auctions, onChanged: (v) => setState(() => _auctions = v)),
                if (_matchType == 'TEAM_BATTLE')
                  SwitchListTile(title: const Text('Shared Team Treasury'), value: _teamSharedTreasury, onChanged: (v) => setState(() => _teamSharedTreasury = v)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await ref.read(apiClientProvider).savePreset(_nameCtrl.text, 'Custom preset', _buildRulesMap());
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Preset saved')));
                    }
                  },
                  child: const Text('Save Preset'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _creating ? null : _create,
                  child: Text(_creating ? 'Creating Room...' : 'Create & Enter Lobby'),
                ),
              ),
            ],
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
      if (ok && mounted) {
        context.go(res['status'] == 'IN_PROGRESS' ? '/game' : '/lobby');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not join: $e')));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Join Private or Active Room')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _codeCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: '6-Character Room Code', hintText: 'e.g. ABC123'),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Join as Spectator'),
                      value: _spectator,
                      onChanged: (v) => setState(() => _spectator = v),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _joining ? null : _join,
                      child: Text(_joining ? 'Connecting...' : 'Join Match'),
                    ),
                  ],
                ),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionProvider);
    final user = ref.watch(authProvider).user;
    final room = session.room;

    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Multiplayer Lobby')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (room.status == 'IN_PROGRESS') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/game');
      });
    }

    final isHost = user?.id == room.hostUserId;
    final me = user != null ? room.players[user.id] : null;
    final isTeamMode = room.teams.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text('${room.name} (${room.roomCode})'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Copy Room Code',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: room.roomCode));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Room code ${room.roomCode} copied')));
            },
          ),
          TextButton(
            onPressed: () async {
              await ref.read(gameSessionProvider.notifier).leaveRoom();
              if (context.mounted) context.go('/home');
            },
            child: const Text('Leave'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (session.lastError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                color: AppColors.danger.withValues(alpha: 0.1),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(session.lastError!, style: const TextStyle(color: AppColors.danger)),
                ),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Room Code: ${room.roomCode}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      Text('${room.rules['matchType']} • ${room.players.length}/${room.rules['maxPlayers']} Players'),
                    ],
                  ),
                  if (isTeamMode)
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Team Alpha'),
                          selected: me?.teamCode == 'ALPHA',
                          onSelected: (_) => ref.read(gameSessionProvider.notifier).sendAction('select_team', {'teamCode': 'ALPHA'}),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Team Omega'),
                          selected: me?.teamCode == 'OMEGA',
                          onSelected: (_) => ref.read(gameSessionProvider.notifier).sendAction('select_team', {'teamCode': 'OMEGA'}),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Connected Players', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...room.players.values.map((p) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: parseHexColor(p.tokenColor),
                    child: Text(p.displayName[0].toUpperCase(), style: const TextStyle(color: Colors.white)),
                  ),
                  title: Text('${p.displayName} ${p.userId == room.hostUserId ? '(Host)' : ''}'),
                  subtitle: Text('${p.teamCode != null ? 'Team ${p.teamCode} • ' : ''}Starting Cash \$${p.cash.toInt()}'),
                  trailing: Chip(
                    label: Text(p.isReady ? 'READY' : 'WAITING'),
                    backgroundColor: p.isReady ? AppColors.secondary.withValues(alpha: 0.15) : null,
                  ),
                ),
              )),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('player_ready', {'isReady': !(me?.isReady ?? false)}),
                  child: Text(me?.isReady == true ? 'Unready' : 'Mark Ready'),
                ),
              ),
              if (isHost) ...[
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: room.players.length >= 2
                        ? () => ref.read(gameSessionProvider.notifier).sendAction('start_match')
                        : null,
                    child: const Text('Start Match'),
                  ),
                ),
              ],
            ],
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
        title: const Text('Create Championship Tournament'),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tournament Center'),
        actions: [IconButton(onPressed: _createDialog, icon: const Icon(Icons.add))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _tournaments.isEmpty
              ? Center(
                  child: ElevatedButton.icon(
                    onPressed: _createDialog,
                    icon: const Icon(Icons.emoji_events),
                    label: const Text('Host First Tournament'),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _tournaments.length,
                  itemBuilder: (context, i) {
                    final t = _tournaments[i];
                    final participants = (t['participants'] as List?) ?? [];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(t['name'].toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                Chip(label: Text(t['status'].toString())),
                              ],
                            ),
                            Text(t['description'].toString(), style: const TextStyle(color: AppColors.textSecondary)),
                            const SizedBox(height: 8),
                            Text('Players: ${participants.length}/${t['maxParticipants']} • Prize Pool: \$${t['prizePoolBc']}'),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              onPressed: () async {
                                await ref.read(apiClientProvider).joinTournament(t['id']);
                                _load();
                              },
                              child: const Text('Register for Tournament'),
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

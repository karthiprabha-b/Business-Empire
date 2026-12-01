import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/audio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../widgets/game_components.dart';

class PlayerProfileScreen extends ConsumerStatefulWidget {
  const PlayerProfileScreen({super.key});

  @override
  ConsumerState<PlayerProfileScreen> createState() => _PlayerProfileScreenState();
}

class _PlayerProfileScreenState extends ConsumerState<PlayerProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = ref.read(authProvider).user;
    if (u != null) {
      _nameCtrl.text = u.displayName;
      _bioCtrl.text = u.bio ?? '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).updateProfile({'displayName': _nameCtrl.text.trim(), 'bio': _bioCtrl.text.trim()});
      await ref.read(authProvider.notifier).refreshProfile();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final winRate = (user != null && user.matchesPlayed > 0)
        ? ((user.matchesWon / user.matchesPlayed) * 100).toStringAsFixed(0)
        : '0';

    return AppScaffold(
      title: 'My Profile',
      subtitle: 'Executive Statistics & Career',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.gold)),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.goldBright,
                  child: Text((user?.displayName.isNotEmpty == true ? user!.displayName[0] : 'T').toUpperCase(),
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.navy)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.displayName ?? '', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text('@${user?.username ?? ''} • Level ${user?.level ?? 1}', style: const TextStyle(color: AppColors.goldSoft, fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: FinancialSummaryCard(label: 'Games', value: '${user?.matchesPlayed ?? 0}', icon: Icons.sports_esports_outlined)),
              const SizedBox(width: 8),
              Expanded(child: FinancialSummaryCard(label: 'Wins', value: '${user?.matchesWon ?? 0}', icon: Icons.emoji_events_outlined, accent: AppColors.gold)),
              const SizedBox(width: 8),
              Expanded(child: FinancialSummaryCard(label: 'Win Rate', value: '$winRate%', icon: Icons.percent, accent: AppColors.info)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Edit Profile', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.navy)),
                const SizedBox(height: 10),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Display Name')),
                const SizedBox(height: 10),
                TextField(controller: _bioCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Executive Bio')),
                const SizedBox(height: 14),
                ElevatedButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving...' : 'Save Profile')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FriendsListScreen extends ConsumerStatefulWidget {
  const FriendsListScreen({super.key});

  @override
  ConsumerState<FriendsListScreen> createState() => _FriendsListScreenState();
}

class _FriendsListScreenState extends ConsumerState<FriendsListScreen> {
  List<Map<String, dynamic>> _friends = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();
  String _myStatus = 'ONLINE';

  @override
  void initState() {
    super.initState();
    _myStatus = ref.read(authProvider).user?.onlineStatus ?? 'ONLINE';
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await ref.read(apiClientProvider).getFriends();
      if (mounted) setState(() => _friends = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendRequest() async {
    final target = _searchCtrl.text.trim();
    if (target.isEmpty) return;
    try {
      await ref.read(apiClientProvider).sendFriendRequest(target);
      _searchCtrl.clear();
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Friend request sent')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Friends & Presence',
      subtitle: 'Online Status & Invitations',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
            child: DropdownButtonFormField<String>(
              initialValue: _myStatus,
              decoration: const InputDecoration(labelText: 'My Online Status'),
              items: const [
                DropdownMenuItem(value: 'ONLINE', child: Text('Online')),
                DropdownMenuItem(value: 'IN_LOBBY', child: Text('In Lobby')),
                DropdownMenuItem(value: 'AWAY', child: Text('Away')),
                DropdownMenuItem(value: 'OFFLINE', child: Text('Appear Offline')),
              ],
              onChanged: (v) async {
                if (v == null) return;
                setState(() => _myStatus = v);
                await ref.read(apiClientProvider).updatePresence(v);
                await ref.read(authProvider.notifier).refreshProfile();
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: TextField(controller: _searchCtrl, decoration: const InputDecoration(hintText: 'Add friend by exact username'))),
              const SizedBox(width: 8),
              ElevatedButton(onPressed: _sendRequest, child: const Text('Add')),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_friends.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No friends added yet.')))
          else
            ..._friends.map((f) {
              final status = f['status'].toString();
              final dir = f['direction'].toString();
              final online = f['onlineStatus'].toString();
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: online == 'ONLINE' ? AppColors.primary : AppColors.textMuted,
                    child: Text(f['displayName'].toString()[0].toUpperCase(), style: const TextStyle(color: Colors.white)),
                  ),
                  title: Text('${f['displayName']} (@${f['username']})', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('$online • ELO ${f['eloRating']} • $status'),
                  trailing: status == 'PENDING' && dir == 'INCOMING'
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.check_circle, color: AppColors.primary),
                              onPressed: () async {
                                await ref.read(apiClientProvider).respondFriendRequest(f['friendshipId'], 'ACCEPT');
                                _load();
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.cancel, color: AppColors.danger),
                              onPressed: () async {
                                await ref.read(apiClientProvider).respondFriendRequest(f['friendshipId'], 'REJECT');
                                _load();
                              },
                            ),
                          ],
                        )
                      : null,
                ),
              );
            }),
        ],
      ),
    );
  }
}

class MatchHistoryScreen extends ConsumerWidget {
  const MatchHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScaffold(
      title: 'Match History',
      subtitle: 'Past Matches & Net Worth Outcomes',
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: ref.read(apiClientProvider).getMatchHistory(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final items = snap.data ?? [];
          if (items.isEmpty) return const Center(child: Text('No completed matches yet.'));
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final m = items[i];
              final isWin = m['isWinner'] == true;
              final room = (m['room'] as Map?) ?? {};
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isWin ? AppColors.goldSoft : AppColors.surfaceMuted,
                    child: Text('#${m['rank']}', style: TextStyle(color: isWin ? AppColors.gold : AppColors.navy, fontWeight: FontWeight.w800)),
                  ),
                  title: Text('${room['name'] ?? 'Empire Match'} (${room['matchType'] ?? 'FFA'})', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Net Worth: \$${m['finalNetWorth']} • ELO ${m['eloDelta']}'),
                  trailing: isWin ? const Chip(label: Text('WIN')) : null,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  String _mode = '';

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Global Leaderboard',
      subtitle: 'Top Ranked Executives',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final m in ['', 'FREE_FOR_ALL', 'TEAM_BATTLE', 'PUBLIC_MATCHMAKING'])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(m.isEmpty ? 'Global' : m.replaceAll('_', ' ')),
                        selected: _mode == m,
                        onSelected: (_) => setState(() => _mode = m),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: ref.read(apiClientProvider).getLeaderboard(mode: _mode),
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                final list = snap.data ?? [];
                if (list.isEmpty) return const Center(child: Text('No leaderboard entries yet.'));
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final e = list[i];
                    final rank = (e['rank'] as num?)?.toInt() ?? i + 1;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: rank <= 3 ? AppColors.goldSoft : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: rank <= 3 ? AppColors.gold : AppColors.border),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: rank <= 3 ? AppColors.gold : AppColors.surfaceMuted,
                          child: Text('#$rank', style: TextStyle(color: rank <= 3 ? Colors.white : AppColors.navy, fontWeight: FontWeight.w800)),
                        ),
                        title: Text(e['displayName'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('Wins: ${e['wins']}/${e['matches']} • ${e['mode']}'),
                        trailing: Text('${e['eloRating']} ELO', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await ref.read(apiClientProvider).getNotifications();
      if (mounted) setState(() => _items = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Notifications',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('No notifications'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final n = _items[i];
                    final data = n['dataJson'] as Map?;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                      child: ListTile(
                        leading: Icon(n['isRead'] == true ? Icons.mark_email_read : Icons.notifications_active,
                            color: n['isRead'] == true ? AppColors.textMuted : AppColors.primary),
                        title: Text(n['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(n['body'].toString()),
                        trailing: data != null && data['colyseusRoomId'] != null
                            ? ElevatedButton(
                                onPressed: () async {
                                  await ref.read(apiClientProvider).markNotificationRead(n['id']);
                                  final ok = await ref.read(gameSessionProvider.notifier).joinColyseusRoom(data['colyseusRoomId'].toString());
                                  if (ok && context.mounted) context.go('/lobby');
                                },
                                child: const Text('Join'),
                              )
                            : TextButton(
                                onPressed: () async {
                                  await ref.read(apiClientProvider).markNotificationRead(n['id']);
                                  _load();
                                },
                                child: const Text('Read'),
                              ),
                      ),
                    );
                  },
                ),
    );
  }
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late bool _sound;
  late bool _music;
  late double _soundVol;
  late TextEditingController _urlCtrl;

  @override
  void initState() {
    super.initState();
    final u = ref.read(authProvider).user;
    _sound = u?.soundEnabled ?? AudioService.instance.soundEnabled;
    _music = u?.musicEnabled ?? AudioService.instance.musicEnabled;
    _soundVol = u?.soundVolume ?? AudioService.instance.soundVolume;
    _urlCtrl = TextEditingController(text: ref.read(apiClientProvider).baseUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Settings',
      subtitle: 'Audio, Server & Account',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Sound Effects'),
                  value: _sound,
                  onChanged: (v) {
                    setState(() => _sound = v);
                    AudioService.instance.soundEnabled = v;
                    ref.read(apiClientProvider).updateProfile({'soundEnabled': v});
                  },
                ),
                SwitchListTile(
                  title: const Text('Background Music'),
                  value: _music,
                  onChanged: (v) {
                    setState(() => _music = v);
                    AudioService.instance.musicEnabled = v;
                    ref.read(apiClientProvider).updateProfile({'musicEnabled': v});
                  },
                ),
                ListTile(
                  title: const Text('SFX Volume'),
                  subtitle: Slider(
                    value: _soundVol,
                    onChanged: (v) {
                      setState(() => _soundVol = v);
                      AudioService.instance.soundVolume = v;
                    },
                    onChangeEnd: (v) => ref.read(apiClientProvider).updateProfile({'soundVolume': v}),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Render Server Endpoint', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                const SizedBox(height: 10),
                TextField(controller: _urlCtrl, decoration: const InputDecoration(labelText: 'Server Base URL')),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () async {
                    await ref.read(apiClientProvider).setBaseUrl(_urlCtrl.text);
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Server URL saved')));
                  },
                  child: const Text('Apply Server URL'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }
}

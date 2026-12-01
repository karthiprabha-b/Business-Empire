import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/audio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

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
      await ref.read(apiClientProvider).updateProfile({
        'displayName': _nameCtrl.text.trim(),
        'bio': _bioCtrl.text.trim(),
      });
      await ref.read(authProvider.notifier).refreshProfile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final winRate = (user != null && user.matchesPlayed > 0)
        ? ((user.matchesWon / user.matchesPlayed) * 100).toStringAsFixed(1)
        : '0.0';

    return Scaffold(
      appBar: AppBar(title: const Text('Player Profile & Statistics')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('@${user?.username ?? ''}', style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  Text(user?.displayName ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _StatPill(label: 'ELO Rating', value: '${user?.eloRating ?? 1200}'),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Matches', value: '${user?.matchesPlayed ?? 0}'),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Win Rate', value: '$winRate%'),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Level', value: '${user?.level ?? 1}'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Edit Executive Details', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Display Name')),
                  const SizedBox(height: 12),
                  TextField(controller: _bioCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Bio')),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving...' : 'Save Changes'),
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

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  const _StatPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Friends & Online Status')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Text('My Status:', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _myStatus,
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(hintText: 'Add friend by exact username'),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(onPressed: _sendRequest, child: const Text('Add')),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_friends.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No friends added yet. Search by username above.')),
              ),
            )
          else
            ..._friends.map((f) {
              final status = f['status'].toString();
              final dir = f['direction'].toString();
              final online = f['onlineStatus'].toString();
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: online == 'ONLINE' ? AppColors.secondary : AppColors.textSecondary,
                    child: Text(f['displayName'].toString()[0].toUpperCase(),
                        style: const TextStyle(color: Colors.white)),
                  ),
                  title: Text('${f['displayName']} (@${f['username']})'),
                  subtitle: Text('$online • ELO ${f['eloRating']} • $status'),
                  trailing: status == 'PENDING' && dir == 'INCOMING'
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.check_circle, color: AppColors.secondary),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Match History')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: ref.read(apiClientProvider).getMatchHistory(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data ?? [];
          if (items.isEmpty) {
            return const Center(child: Text('No completed matches recorded yet.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final m = items[i];
              final isWin = m['isWinner'] == true;
              final room = (m['room'] as Map?) ?? {};
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isWin ? AppColors.secondary : AppColors.surfaceVariant,
                    child: Text('#${m['rank']}',
                        style: TextStyle(color: isWin ? Colors.white : AppColors.textPrimary, fontWeight: FontWeight.bold)),
                  ),
                  title: Text('${room['name'] ?? 'Empire Match'} (${room['matchType'] ?? 'FFA'})'),
                  subtitle: Text('Net Worth: \$${m['finalNetWorth']} • ELO ${m['eloDelta']}'),
                  trailing: isWin ? const Chip(label: Text('WINNER')) : null,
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
    return Scaffold(
      appBar: AppBar(title: const Text('Global Leaderboard')),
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
                        label: Text(m.isEmpty ? 'All Modes' : m.replaceAll('_', ' ')),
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
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return const Center(child: Text('No leaderboard entries yet. Complete a match!'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final e = list[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(child: Text('#${e['rank']}')),
                        title: Text(e['displayName'].toString()),
                        subtitle: Text('Wins: ${e['wins']}/${e['matches']} • ${e['mode']}'),
                        trailing: Text('${e['eloRating']} ELO',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('No notifications'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  itemBuilder: (context, i) {
                    final n = _items[i];
                    final data = n['dataJson'] as Map?;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Icon(
                          n['isRead'] == true ? Icons.mark_email_read : Icons.notifications_active,
                          color: n['isRead'] == true ? AppColors.textSecondary : AppColors.primary,
                        ),
                        title: Text(n['title'].toString()),
                        subtitle: Text(n['body'].toString()),
                        trailing: data != null && data['colyseusRoomId'] != null
                            ? ElevatedButton(
                                onPressed: () async {
                                  await ref.read(apiClientProvider).markNotificationRead(n['id']);
                                  final ok = await ref
                                      .read(gameSessionProvider.notifier)
                                      .joinColyseusRoom(data['colyseusRoomId'].toString());
                                  if (ok && context.mounted) context.go('/lobby');
                                },
                                child: const Text('Join'),
                              )
                            : TextButton(
                                onPressed: () async {
                                  await ref.read(apiClientProvider).markNotificationRead(n['id']);
                                  _load();
                                },
                                child: const Text('Mark Read'),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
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
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Multiplayer Server Connection', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _urlCtrl,
                    decoration: const InputDecoration(labelText: 'Backend Server URL'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () async {
                      await ref.read(apiClientProvider).setBaseUrl(_urlCtrl.text);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Server URL saved')));
                      }
                    },
                    child: const Text('Apply Server URL'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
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

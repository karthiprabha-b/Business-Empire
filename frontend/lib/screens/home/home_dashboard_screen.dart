import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final list = await ref.read(apiClientProvider).getNotifications();
      if (mounted) {
        setState(() => _unreadCount = list.where((n) => n['isRead'] != true).length);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.public, color: AppColors.primary),
            SizedBox(width: 8),
            Text('BUSINESS EMPIRE'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: _unreadCount > 0,
              label: Text('$_unreadCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            tooltip: 'Notifications',
          ),
          IconButton(
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
          ),
          if (user?.role == 'ADMIN' || user?.role == 'MODERATOR')
            IconButton(
              onPressed: () => context.push('/admin'),
              icon: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.accentGold),
              tooltip: 'Admin Dashboard',
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(authProvider.notifier).refreshProfile();
          await _loadNotifications();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Executive summary banner
            Card(
              color: AppColors.primaryDark,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      child: Text(
                        (user?.displayName.isNotEmpty == true ? user!.displayName[0] : 'T').toUpperCase(),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.displayName ?? 'Global Tycoon',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ELO ${user?.eloRating ?? 1200} • Wins ${user?.matchesWon ?? 0}/${user?.matchesPlayed ?? 0} • Status: ${user?.onlineStatus ?? 'ONLINE'}',
                            style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                      ),
                      onPressed: () => context.push('/profile'),
                      child: const Text('Profile'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Play modes grid
            const Text('Play Online Multiplayer', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 760 ? 4 : 2;
                return GridView.count(
                  crossAxisCount: cols,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: constraints.maxWidth > 760 ? 1.45 : 1.25,
                  children: [
                    _ActionTile(
                      icon: Icons.bolt,
                      color: AppColors.primary,
                      title: 'Quick Match',
                      subtitle: 'Public FFA & Team Battle',
                      onTap: () => context.push('/matchmaking'),
                    ),
                    _ActionTile(
                      icon: Icons.add_box_outlined,
                      color: AppColors.secondary,
                      title: 'Create Room',
                      subtitle: 'Custom rules & presets',
                      onTap: () => context.push('/create-room'),
                    ),
                    _ActionTile(
                      icon: Icons.vpn_key_outlined,
                      color: AppColors.accentGold,
                      title: 'Join by Code',
                      subtitle: 'Private room & spectator',
                      onTap: () => context.push('/join-room'),
                    ),
                    _ActionTile(
                      icon: Icons.emoji_events_outlined,
                      color: const Color(0xFF7C3AED),
                      title: 'Tournaments',
                      subtitle: 'Brackets & championships',
                      onTap: () => context.push('/tournaments'),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            // Empire Hub links
            const Text('Global Network & Analytics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.people_outline, color: AppColors.primary),
                    title: const Text('Friends & Online Status'),
                    subtitle: const Text('Manage contacts, requests, and availability'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/friends'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.leaderboard_outlined, color: AppColors.secondary),
                    title: const Text('Global Leaderboard'),
                    subtitle: const Text('Top tycoons by ELO rating & net worth'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/leaderboard'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.history, color: AppColors.accentGold),
                    title: const Text('Match History & Statistics'),
                    subtitle: const Text('Past matches, financial breakdowns, win rate'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/history'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.textSecondary),
                    title: const Text('Admin Dashboard'),
                    subtitle: const Text('City catalog, rules, active matches & server health'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/admin'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

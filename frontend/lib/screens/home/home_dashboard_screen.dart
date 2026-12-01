import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../widgets/city_illustration.dart';
import '../../widgets/game_components.dart';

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
    final user = ref.watch(authProvider).user;
    final winRate = (user != null && user.matchesPlayed > 0)
        ? ((user.matchesWon / user.matchesPlayed) * 100).toStringAsFixed(0)
        : '0';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        title: const EmpireLogoBadge(size: 28, showTitle: true),
        actions: [
          IconButton(
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: _unreadCount > 0,
              label: Text('$_unreadCount'),
              child: const Icon(Icons.notifications_outlined, color: Colors.white),
            ),
          ),
          IconButton(
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
          ),
          if (user?.role == 'ADMIN' || user?.role == 'MODERATOR')
            IconButton(
              onPressed: () => context.push('/admin'),
              icon: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.goldBright),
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
            // Executive Empire Card with skyline art
            Container(
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.gold, width: 1.4),
                boxShadow: AppShadows.elevated,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: AppColors.goldBright,
                          child: Text(
                            (user?.displayName.isNotEmpty == true ? user!.displayName[0] : 'T').toUpperCase(),
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.navy),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome, ${user?.displayName ?? 'Executive'}',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'ELO ${user?.eloRating ?? 1200}  •  $winRate% Win Rate  •  ${user?.matchesWon ?? 0}/${user?.matchesPlayed ?? 0} Matches',
                                style: const TextStyle(fontSize: 12, color: AppColors.goldSoft),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: AppColors.navyMid,
                            side: const BorderSide(color: AppColors.gold),
                          ),
                          onPressed: () => context.push('/profile'),
                          child: const Text('Profile'),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: CitySkylineBanner(
                      slug: 'dubai',
                      cityName: 'Global Headquarters',
                      continent: 'WORLD NETWORK',
                      accentColor: AppColors.gold,
                      height: 76,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            const Text('Play Online Multiplayer', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.navy)),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 720 ? 4 : 2;
                return GridView.count(
                  crossAxisCount: cols,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: constraints.maxWidth > 720 ? 1.45 : 1.32,
                  children: [
                    _GameModeCard(
                      icon: Icons.public,
                      accent: AppColors.primary,
                      title: 'Play Online',
                      subtitle: 'Quick Match & Public Rooms',
                      onTap: () => context.push('/matchmaking'),
                    ),
                    _GameModeCard(
                      icon: Icons.tune_rounded,
                      accent: AppColors.navy,
                      title: 'Create Room',
                      subtitle: 'FFA, 4v4 Teams & Rules',
                      onTap: () => context.push('/create-room'),
                    ),
                    _GameModeCard(
                      icon: Icons.vpn_key_outlined,
                      accent: AppColors.gold,
                      title: 'Join by Code',
                      subtitle: '6-Char Room & Spectator',
                      onTap: () => context.push('/join-room'),
                    ),
                    _GameModeCard(
                      icon: Icons.emoji_events_outlined,
                      accent: AppColors.teamAlpha,
                      title: 'Tournaments',
                      subtitle: 'Global Empire Cup',
                      onTap: () => context.push('/tournaments'),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            const Text('Empire Network', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.navy)),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.people_outline, color: AppColors.primary),
                    title: const Text('Friends & Online Status', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Manage contacts, requests, and room invites'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/friends'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.leaderboard_outlined, color: AppColors.gold),
                    title: const Text('Global Leaderboard', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Rankings by ELO rating and net worth'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/leaderboard'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.history, color: AppColors.navy),
                    title: const Text('Match History & Statistics', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Completed match financial breakdowns'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/history'),
                  ),
                  if (user?.role == 'ADMIN' || user?.role == 'MODERATOR') ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.gold),
                      title: const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Manage cities, active rooms, audit logs & health'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/admin'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        selectedIndex: 0,
        onDestinationSelected: (idx) {
          if (idx == 1) context.push('/friends');
          if (idx == 2) context.push('/tournaments');
          if (idx == 3) context.push('/leaderboard');
          if (idx == 4) context.push('/profile');
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Friends'),
          NavigationDestination(icon: Icon(Icons.emoji_events_outlined), label: 'Events'),
          NavigationDestination(icon: Icon(Icons.leaderboard_outlined), label: 'Ranks'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}

class _GameModeCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _GameModeCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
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

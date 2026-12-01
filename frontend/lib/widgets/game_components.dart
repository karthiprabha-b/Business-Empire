import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_theme.dart';

class EmpireLogoBadge extends StatelessWidget {
  final double size;
  final bool showTitle;
  const EmpireLogoBadge({super.key, this.size = 32, this.showTitle = true});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.navyMid,
            borderRadius: BorderRadius.circular(size * 0.26),
            border: Border.all(color: AppColors.goldBright, width: 1.4),
          ),
          child: Icon(Icons.location_city_rounded, color: AppColors.goldBright, size: size * 0.62),
        ),
        if (showTitle) ...[
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'BUSINESS',
                style: TextStyle(
                  fontSize: size * 0.34,
                  fontWeight: FontWeight.w800,
                  height: 0.95,
                  letterSpacing: 0.9,
                  color: Colors.white,
                ),
              ),
              Text(
                'EMPIRE',
                style: TextStyle(
                  fontSize: size * 0.38,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                  letterSpacing: 1.1,
                  color: AppColors.goldBright,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Standard portrait/responsive scaffold for Lobby, Profile, Settings, Social, and Financial hubs.
class AppScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;

  const AppScaffold({
    super.key,
    required this.title,
    this.subtitle,
    required this.body,
    this.actions,
    this.bottomNavigationBar,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
            if (subtitle != null)
              Text(subtitle!, style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.78))),
          ],
        ),
        actions: actions,
      ),
      body: SafeArea(child: body),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}

/// Locks gameplay into landscape orientation and restores full orientations on exit.
class LandscapeGameScaffold extends StatefulWidget {
  final Widget child;
  const LandscapeGameScaffold({super.key, required this.child});

  @override
  State<LandscapeGameScaffold> createState() => _LandscapeGameScaffoldState();
}

class _LandscapeGameScaffoldState extends State<LandscapeGameScaffold> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class FinancialSummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? accent;
  final String? sublabel;

  const FinancialSummaryCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
    this.sublabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = accent ?? AppColors.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: c, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                if (sublabel != null)
                  Text(sublabel!, style: TextStyle(fontSize: 10.5, color: c, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class GameBottomSheet extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final List<Widget>? headerActions;

  const GameBottomSheet({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.headerActions,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Icon(icon, color: AppColors.goldBright, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
                ...?headerActions,
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                  onPressed: () => Navigator.pop(context),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Reusable financial transaction confirmation dialog showing itemised breakdown before execution.
Future<bool> showFinancialConfirmationDialog(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<MapEntry<String, String>> breakdownRows,
  required String confirmLabel,
  Color confirmColor = AppColors.primary,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surfaceWarm,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy)),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: breakdownRows
                    .map(
                      (r) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(r.key, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                            Text(r.value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.navy)),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: confirmColor),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return res == true;
}

class GameEventFeed extends StatelessWidget {
  final List<Map<String, dynamic>> feed;
  final int maxItems;

  const GameEventFeed({super.key, required this.feed, this.maxItems = 25});

  @override
  Widget build(BuildContext context) {
    if (feed.isEmpty) {
      return const Center(
        child: Text('No events yet.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      itemCount: feed.length.clamp(0, maxItems),
      separatorBuilder: (_, _) => const Divider(height: 10),
      itemBuilder: (_, i) {
        final f = feed[i];
        final cat = (f['category'] ?? 'GENERAL').toString();
        final color = cat == 'ECONOMY'
            ? AppColors.info
            : cat == 'AUCTION'
                ? AppColors.gold
                : cat == 'BANKRUPTCY'
                    ? AppColors.danger
                    : AppColors.primary;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 4),
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '[R${f['round']}] ${f['message']}',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary, height: 1.3),
              ),
            ),
          ],
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../widgets/city_illustration.dart';
import '../../widgets/game_components.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(authProvider.notifier).initialize();
      if (!mounted) return;
      final auth = ref.read(authProvider);
      if (auth.user == null) {
        context.go('/login');
      } else if (!auth.user!.onboardingCompleted) {
        context.go('/onboarding');
      } else {
        context.go('/home');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: 0.25,
            child: CitySkylineBanner(
              slug: 'new-york',
              cityName: 'Global Skyline',
              continent: 'WORLD',
              accentColor: AppColors.gold,
              height: MediaQuery.of(context).size.height,
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    color: AppColors.navyMid,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.goldBright, width: 2),
                    boxShadow: AppShadows.elevated,
                  ),
                  child: const Icon(Icons.location_city_rounded, size: 46, color: AppColors.goldBright),
                ),
                const SizedBox(height: 18),
                const Text(
                  'BUSINESS EMPIRE',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 1.6, color: Colors.white),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Global Cities Strategy Game',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.goldSoft),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: 190,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: const LinearProgressIndicator(
                      minHeight: 6,
                      backgroundColor: AppColors.navyMid,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldBright),
                    ),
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

class LoginRegisterScreen extends ConsumerStatefulWidget {
  const LoginRegisterScreen({super.key});

  @override
  ConsumerState<LoginRegisterScreen> createState() => _LoginRegisterScreenState();
}

class _LoginRegisterScreenState extends ConsumerState<LoginRegisterScreen> {
  bool _isRegister = false;
  final _emailCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _displayCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _displayCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final notifier = ref.read(authProvider.notifier);
    final ok = _isRegister
        ? await notifier.register(
            email: _emailCtrl.text.trim(),
            username: _usernameCtrl.text.trim(),
            password: _passwordCtrl.text,
            displayName: _displayCtrl.text.trim(),
          )
        : await notifier.login(_emailCtrl.text.trim(), _passwordCtrl.text);

    if (!mounted || !ok) return;
    final user = ref.read(authProvider).user;
    if (user != null && !user.onboardingCompleted) {
      context.go('/onboarding');
    } else {
      context.go('/home');
    }
  }

  Future<void> _playGuest() async {
    final ok = await ref.read(authProvider.notifier).guestLogin(
          displayName: _displayCtrl.text.trim().isNotEmpty ? _displayCtrl.text.trim() : null,
        );
    if (!mounted || !ok) return;
    context.go('/onboarding');
  }

  void _showServerUrlDialog() {
    final api = ref.read(apiClientProvider);
    final ctrl = TextEditingController(text: api.baseUrl);
    String? statusMsg;
    bool testing = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceWarm,
          title: const Text('Server Connection', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(labelText: 'Render Server Base URL', hintText: 'https://business-empire-9x02.onrender.com'),
              ),
              if (statusMsg != null) ...[
                const SizedBox(height: 10),
                Text(
                  statusMsg!,
                  style: TextStyle(fontSize: 12, color: statusMsg!.startsWith('Connected') ? AppColors.primary : AppColors.danger),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            OutlinedButton(
              onPressed: testing
                  ? null
                  : () async {
                      setDialogState(() {
                        testing = true;
                        statusMsg = 'Checking /health...';
                      });
                      await api.setBaseUrl(ctrl.text);
                      try {
                        final res = await api.checkHealth();
                        setDialogState(() {
                          testing = false;
                          statusMsg = 'Connected! DB: ${res['database']}';
                        });
                      } catch (e) {
                        setDialogState(() {
                          testing = false;
                          statusMsg = 'Failed: $e';
                        });
                      }
                    },
              child: const Text('Test'),
            ),
            ElevatedButton(
              onPressed: () async {
                await api.setBaseUrl(ctrl.text);
                if (ctx.mounted) {
                  setState(() {});
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppShadows.elevated,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppColors.navy,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.goldBright, width: 1.5),
                          ),
                          child: const Icon(Icons.location_city_rounded, color: AppColors.goldBright, size: 28),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BUSINESS EMPIRE', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.navy, letterSpacing: 0.4)),
                              Text('Global Cities Strategy Game', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        IconButton(onPressed: _showServerUrlDialog, icon: const Icon(Icons.dns_outlined, color: AppColors.navy)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Login')),
                        ButtonSegment(value: true, label: Text('Sign Up')),
                      ],
                      selected: {_isRegister},
                      onSelectionChanged: (v) => setState(() => _isRegister = v.first),
                    ),
                    const SizedBox(height: 16),
                    if (auth.error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                        ),
                        child: Text(auth.error!, style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _emailCtrl,
                      decoration: InputDecoration(
                        labelText: _isRegister ? 'Email Address' : 'Email or Username',
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                    ),
                    if (_isRegister) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _usernameCtrl,
                        decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email)),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _displayCtrl,
                        decoration: const InputDecoration(labelText: 'Executive Name', prefixIcon: Icon(Icons.badge_outlined)),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline)),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: auth.loading ? null : _submit,
                      child: auth.loading
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isRegister ? 'Create Executive Account' : 'Login'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: auth.loading ? null : _playGuest,
                      icon: const Icon(Icons.flash_on, color: AppColors.gold),
                      label: const Text('Quick Guest Access'),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _showServerUrlDialog,
                      child: Text(
                        'Server: ${ref.read(apiClientProvider).baseUrl}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, decoration: TextDecoration.underline),
                      ),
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

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  String _currency = 'BC';
  int _slide = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user != null) _nameCtrl.text = user.displayName;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).updateProfile({
        'displayName': _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Global Tycoon',
        'bio': _bioCtrl.text.trim(),
        'preferredCurrency': _currency,
        'onboardingCompleted': true,
      });
      await ref.read(authProvider.notifier).refreshProfile();
      if (mounted) context.go('/home');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slides = [
      ('Acquire World Cities', 'Travel a 48-tile global board, purchase iconic cities across 7 continents, and collect rent.', 'dubai'),
      ('Build & Trade Assets', 'Construct 15 types of infrastructure, bid in live auctions, and negotiate multi-asset deals.', 'london'),
      ('Command Global Markets', 'Invest in listed corporations, manage World Bank loans, and adapt to macroeconomic cycles.', 'tokyo'),
    ];

    return AppScaffold(
      title: 'Executive Briefing',
      subtitle: 'Build Your Global Empire',
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CitySkylineBanner(
                    slug: slides[_slide].$3,
                    cityName: slides[_slide].$1,
                    continent: 'STEP ${_slide + 1} OF 3',
                    accentColor: AppColors.primary,
                    height: 120,
                  ),
                  const SizedBox(height: 14),
                  Text(slides[_slide].$1, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: AppColors.navy)),
                  const SizedBox(height: 6),
                  Text(slides[_slide].$2, style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int i = 0; i < 3; i++)
                        GestureDetector(
                          onTap: () => setState(() => _slide = i),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: _slide == i ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _slide == i ? AppColors.primary : AppColors.borderStrong,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Executive Display Name')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _currency,
                    decoration: const InputDecoration(labelText: 'Preferred Currency'),
                    items: const [
                      DropdownMenuItem(value: 'BC', child: Text('BC — Business Credits (\$)')),
                      DropdownMenuItem(value: 'USD', child: Text('USD — Game Dollar')),
                      DropdownMenuItem(value: 'EUR', child: Text('EUR — Game Euro')),
                      DropdownMenuItem(value: 'GBP', child: Text('GBP — Game Pound')),
                      DropdownMenuItem(value: 'INR', child: Text('INR — Game Rupee')),
                      DropdownMenuItem(value: 'JPY', child: Text('JPY — Game Yen')),
                      DropdownMenuItem(value: 'AED', child: Text('AED — Game Dirham')),
                    ],
                    onChanged: (v) => setState(() => _currency = v ?? 'BC'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (_slide < 2)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _slide = (_slide + 1) % 3),
                            child: const Text('Next Tip'),
                          ),
                        ),
                      if (_slide < 2) const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _complete,
                          child: Text(_saving ? 'Saving...' : 'Enter Headquarters →'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

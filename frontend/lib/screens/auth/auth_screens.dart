import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E3A8A), Color(0xFF1D4ED8), Color(0xFF0F766E)],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: const Icon(Icons.public, size: 64, color: Colors.white),
              ),
              const SizedBox(height: 20),
              const Text(
                'BUSINESS EMPIRE',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Global City Strategy & Economic Multiplayer',
                style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.85)),
              ),
              const SizedBox(height: 32),
              const CircularProgressIndicator(color: Colors.white),
            ],
          ),
        ),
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
    bool ok;
    if (_isRegister) {
      ok = await notifier.register(
        email: _emailCtrl.text.trim(),
        username: _usernameCtrl.text.trim(),
        password: _passwordCtrl.text,
        displayName: _displayCtrl.text.trim(),
      );
    } else {
      ok = await notifier.login(
        _emailCtrl.text.trim(),
        _passwordCtrl.text,
      );
    }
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
          title: const Text('Render Server URL'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Server Base URL',
                  hintText: 'https://your-service.onrender.com',
                ),
              ),
              const SizedBox(height: 10),
              if (statusMsg != null)
                Text(
                  statusMsg!,
                  style: TextStyle(
                    fontSize: 12,
                    color: statusMsg!.startsWith('Connected') ? AppColors.secondary : AppColors.danger,
                  ),
                ),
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
                        statusMsg = 'Checking /health (Render wake-up may take ~30s)...';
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.public, color: AppColors.primary, size: 28),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Business Empire', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                                Text('Global Multiplayer Board Strategy',
                                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _showServerUrlDialog,
                            icon: const Icon(Icons.dns_outlined),
                            tooltip: 'Configure Server URL',
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('Sign In')),
                          ButtonSegment(value: true, label: Text('Register')),
                        ],
                        selected: {_isRegister},
                        onSelectionChanged: (v) => setState(() => _isRegister = v.first),
                      ),
                      const SizedBox(height: 16),
                      if (auth.error != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(auth.error!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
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
                        const SizedBox(height: 12),
                        TextField(
                          controller: _usernameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            prefixIcon: Icon(Icons.alternate_email),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _displayCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Executive Display Name',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: auth.loading ? null : _submit,
                        child: auth.loading
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : Text(_isRegister ? 'Create Account' : 'Sign In'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: auth.loading ? null : _playGuest,
                        icon: const Icon(Icons.flash_on),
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
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user != null) {
      _nameCtrl.text = user.displayName;
    }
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
    return Scaffold(
      appBar: AppBar(title: const Text('Executive Briefing & Setup')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Welcome to Business Empire', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    const Text(
                      'Acquire iconic world cities across 48 board tiles, build 15 infrastructure types, trade assets, bid in live auctions, and invest in the global stock exchange.',
                      style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Executive Name'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _bioCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Corporation Bio / Tagline'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _currency,
                      decoration: const InputDecoration(labelText: 'Preferred Display Currency'),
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
                    const SizedBox(height: 22),
                    ElevatedButton(
                      onPressed: _saving ? null : _complete,
                      child: _saving
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Enter Headquarters'),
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

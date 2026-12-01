import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  Map<String, dynamic>? _health;
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _matches = [];
  List<Map<String, dynamic>> _reports = [];
  List<Map<String, dynamic>> _logs = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = ref.read(apiClientProvider);
      final results = await Future.wait([
        api.getAdminHealth(),
        api.getAdminCities(),
        api.getAdminMatches(),
        api.getAdminAuditLogs(),
        api.getAdminReports(),
      ]);
      if (!mounted) return;
      setState(() {
        _error = null;
        _health = results[0] as Map<String, dynamic>;
        _cities = results[1] as List<Map<String, dynamic>>;
        _matches = results[2] as List<Map<String, dynamic>>;
        _logs = results[3] as List<Map<String, dynamic>>;
        _reports = results[4] as List<Map<String, dynamic>>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Admin access required or server unreachable: $e');
    }
  }

  void _editCityDialog(Map<String, dynamic> city) {
    final priceCtrl = TextEditingController(text: city['purchasePrice'].toString());
    final rentCtrl = TextEditingController(text: city['baseRent'].toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${city['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Purchase Price')),
            const SizedBox(height: 10),
            TextField(controller: rentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Base Rent')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await ref.read(apiClientProvider).updateAdminCity(city['id'].toString(), {
                'purchasePrice': double.tryParse(priceCtrl.text) ?? city['purchasePrice'],
                'baseRent': double.tryParse(rentCtrl.text) ?? city['baseRent'],
              });
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Health'),
            Tab(text: 'Cities'),
            Tab(text: 'Matches'),
            Tab(text: 'Audit & Reports'),
          ],
        ),
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, style: const TextStyle(color: AppColors.danger), textAlign: TextAlign.center),
              ),
            )
          : TabBarView(
              controller: _tabs,
              children: [
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_health != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Server Status: ${_health!['status']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 8),
                              Text('Database: ${_health!['database']}'),
                              Text('Redis: ${_health!['redis']}'),
                              Text('Active Matches: ${_health!['activeRooms']}'),
                              Text('Memory RSS: ${_health!['memoryMb']} MB • Uptime: ${_health!['uptimeSeconds']}s'),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _cities.length,
                  itemBuilder: (_, i) {
                    final c = _cities[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text('${c['name']} (${c['continent']})'),
                        subtitle: Text('Price: \$${c['purchasePrice']} • Rent: \$${c['baseRent']}'),
                        trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _editCityDialog(c)),
                      ),
                    );
                  },
                ),
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _matches.length,
                  itemBuilder: (_, i) {
                    final m = _matches[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text('${m['name']} (${m['roomCode']})'),
                        subtitle: Text('${m['matchType']} • ${m['playerCount']}/${m['maxPlayers']} • Round ${m['currentRound']}'),
                        trailing: Chip(label: Text(m['status'].toString())),
                      ),
                    );
                  },
                ),
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('Reported Players', style: TextStyle(fontWeight: FontWeight.w800)),
                    ..._reports.map((r) => ListTile(
                          title: Text(r['reason'].toString()),
                          subtitle: Text('Status: ${r['status']}'),
                        )),
                    const Divider(),
                    const Text('Admin Audit Logs', style: TextStyle(fontWeight: FontWeight.w800)),
                    ..._logs.map((l) => ListTile(
                          dense: true,
                          title: Text('${l['action']} on ${l['entityType']}'),
                          subtitle: Text(l['createdAt'].toString()),
                        )),
                  ],
                ),
              ],
            ),
    );
  }
}

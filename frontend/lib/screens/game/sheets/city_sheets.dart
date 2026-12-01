import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/app_providers.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

void showCitySheet(BuildContext context, WidgetRef ref, String citySlug) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      minChildSize: 0.45,
      builder: (_, scrollCtrl) => _CityDetailSheet(citySlug: citySlug, scrollCtrl: scrollCtrl),
    ),
  );
}

class _CityDetailSheet extends ConsumerWidget {
  final String citySlug;
  final ScrollController scrollCtrl;
  const _CityDetailSheet({required this.citySlug, required this.scrollCtrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(gameSessionProvider);
    final user = ref.watch(authProvider).user;
    final room = session.room;
    if (room == null) return const SizedBox.shrink();

    final city = room.cities[citySlug];
    if (city == null) return const Center(child: Text('City not found'));

    final owner = city.ownerId != null ? room.players[city.ownerId!] : null;
    final isOwner = user != null && city.ownerId == user.id;
    final isPendingBuy = room.pendingDecision?['type'] == 'BUY_OR_AUCTION_CITY' &&
        room.pendingDecision?['citySlug'] == citySlug &&
        room.pendingDecision?['playerId'] == user?.id;

    final txTaxRate = (room.rules['transactionTaxRate'] as num?)?.toDouble() ?? 0.01;
    final txTax = city.purchasePrice * txTaxRate;
    final buyTotal = city.purchasePrice + txTax;
    final bankBuybackRate = (room.rules['bankBuybackRate'] as num?)?.toDouble() ?? 0.75;
    final estSellPrice = city.marketValuation * bankBuybackRate;
    final upgradeCost = city.developmentCost * (1 + city.developmentLevel * 0.35) * room.economy.constructionCostMultiplier;

    final catalogAsync = ref.watch(catalogProvider);
    final infraCatalog = ((catalogAsync.valueOrNull?['infrastructure'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    return ListView(
      controller: scrollCtrl,
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Container(
              width: 14,
              height: 44,
              decoration: BoxDecoration(color: parseHexColor(city.colorHex), borderRadius: BorderRadius.circular(6)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${city.name}, ${city.country}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  Text('${city.continent} • ${city.priceTier} • Level ${city.developmentLevel}/4',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                ],
              ),
            ),
            Chip(
              label: Text(city.ownershipState),
              backgroundColor: parseHexColor(city.colorHex).withValues(alpha: 0.14),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _RowStat('Purchase Price', _money.format(city.purchasePrice)),
                _RowStat('Market Valuation', _money.format(city.marketValuation)),
                _RowStat('Base Rent', _money.format(city.baseRent)),
                _RowStat('Base Round Revenue', _money.format(city.baseDevelopmentRevenue)),
                _RowStat('Owner', owner != null ? owner.displayName : 'Unowned'),
                if (city.ownershipState == 'MORTGAGED')
                  _RowStat('Mortgage Redemption', _money.format(city.mortgageRedemptionAmount)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        if (isPendingBuy) ...[
          Card(
            color: AppColors.primary.withValues(alpha: 0.06),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Purchase Decision', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Price: ${_money.format(city.purchasePrice)} + Transaction Tax: ${_money.format(txTax)} = Total ${_money.format(buyTotal)}'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            ref.read(gameSessionProvider.notifier).sendAction('decline_city', {'citySlug': city.slug});
                            Navigator.pop(context);
                          },
                          child: const Text('Decline (Auction)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            ref.read(gameSessionProvider.notifier).sendAction('buy_city', {'citySlug': city.slug});
                            Navigator.pop(context);
                          },
                          child: Text('Buy for ${_money.format(buyTotal)}'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        if (isOwner) ...[
          const Text('City Management & Development', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (city.ownershipState == 'OWNED' && city.developmentLevel < 4)
                ElevatedButton.icon(
                  onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('upgrade_city', {'citySlug': city.slug}),
                  icon: const Icon(Icons.upgrade, size: 18),
                  label: Text('Upgrade Lv.${city.developmentLevel + 1} (${_money.format(upgradeCost)})'),
                ),
              if (city.ownershipState == 'OWNED')
                OutlinedButton.icon(
                  onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('mortgage_city', {'citySlug': city.slug}),
                  icon: const Icon(Icons.account_balance, size: 18),
                  label: Text('Mortgage (${_money.format(city.marketValuation * ((room.rules['mortgageLoanRate'] as num?)?.toDouble() ?? 0.5))})'),
                ),
              if (city.ownershipState == 'MORTGAGED')
                ElevatedButton.icon(
                  onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('redeem_mortgage', {'citySlug': city.slug}),
                  icon: const Icon(Icons.lock_open, size: 18),
                  label: Text('Redeem (${_money.format(city.mortgageRedemptionAmount)})'),
                ),
              if (city.ownershipState == 'OWNED')
                OutlinedButton.icon(
                  onPressed: () {
                    ref.read(gameSessionProvider.notifier).sendAction('auction_start', {'citySlug': city.slug});
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.gavel, size: 18),
                  label: const Text('Auction City'),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: () {
                  ref.read(gameSessionProvider.notifier).sendAction('sell_city_bank', {'citySlug': city.slug});
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.sell, size: 18),
                label: Text('Sell to Bank (~${_money.format(estSellPrice)})'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (city.buildings.isNotEmpty) ...[
            const Text('Existing Infrastructure', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ...city.buildings.map((b) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text('${b.name} (Lv.${b.upgradeLevel}/4)'),
                    subtitle: Text(
                      b.isOperational
                          ? 'Revenue: +${_money.format(b.revenueGeneration)} • Maint: ${_money.format(b.maintenanceCost)}'
                          : 'Under construction (${b.turnsRemaining} turns left)',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (b.upgradeLevel < 4)
                          IconButton(
                            icon: const Icon(Icons.arrow_circle_up, color: AppColors.primary),
                            tooltip: 'Upgrade Building',
                            onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('upgrade_infrastructure', {
                              'citySlug': city.slug,
                              'buildingId': b.id,
                            }),
                          ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                          tooltip: 'Demolish / Salvage',
                          onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('demolish_infrastructure', {
                            'citySlug': city.slug,
                            'buildingId': b.id,
                          }),
                        ),
                      ],
                    ),
                  ),
                )),
            const SizedBox(height: 14),
          ],

          if (city.ownershipState == 'OWNED') ...[
            const Text('Construct New Infrastructure (15 Types)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...infraCatalog.map((inf) {
              final cost = ((inf['constructionCost'] as num?)?.toDouble() ?? 25000) * room.economy.constructionCostMultiplier;
              final rev = (inf['revenueGeneration'] as num?)?.toDouble() ?? 5000;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(inf['name'].toString()),
                  subtitle: Text('${inf['category']} • +${_money.format(rev)}/rnd • ${inf['constructionTurns']}t'),
                  trailing: ElevatedButton(
                    onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('build_infrastructure', {
                      'citySlug': city.slug,
                      'infrastructureCode': inf['code'],
                    }),
                    child: Text(_money.format(cost)),
                  ),
                ),
              );
            }),
          ],
        ],
      ],
    );
  }
}

class _RowStat extends StatelessWidget {
  final String label;
  final String value;
  const _RowStat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ),
    );
  }
}

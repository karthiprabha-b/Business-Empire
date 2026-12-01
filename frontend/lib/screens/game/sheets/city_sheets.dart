import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/app_providers.dart';
import '../../../widgets/city_illustration.dart';
import '../../../widgets/game_components.dart';
import 'trade_auction_sheets.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

void showCitySheet(BuildContext context, WidgetRef ref, String citySlug) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.90,
      child: GameBottomSheet(
        title: 'City Management & Development',
        icon: Icons.location_city_rounded,
        child: _CityDetailSheet(citySlug: citySlug),
      ),
    ),
  );
}

class _CityDetailSheet extends ConsumerStatefulWidget {
  final String citySlug;
  const _CityDetailSheet({required this.citySlug});

  @override
  ConsumerState<_CityDetailSheet> createState() => _CityDetailSheetState();
}

class _CityDetailSheetState extends ConsumerState<_CityDetailSheet> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionProvider);
    final user = ref.watch(authProvider).user;
    final room = session.room;
    if (room == null) return const SizedBox.shrink();

    final city = room.cities[widget.citySlug];
    if (city == null) return const Center(child: Text('City not found'));

    final owner = city.ownerId != null ? room.players[city.ownerId!] : null;
    final isOwner = user != null && city.ownerId == user.id;
    final isPendingBuy = room.pendingDecision?['type'] == 'BUY_OR_AUCTION_CITY' &&
        room.pendingDecision?['citySlug'] == city.slug &&
        room.pendingDecision?['playerId'] == user?.id;

    final txTaxRate = (room.rules['transactionTaxRate'] as num?)?.toDouble() ?? 0.01;
    final txTax = city.purchasePrice * txTaxRate;
    final buyTotal = city.purchasePrice + txTax;
    final bankBuybackRate = (room.rules['bankBuybackRate'] as num?)?.toDouble() ?? 0.75;
    final estSellPrice = city.marketValuation * bankBuybackRate;
    final upgradeCost = city.developmentCost * (1 + city.developmentLevel * 0.35) * room.economy.constructionCostMultiplier;
    final permitFee = upgradeCost * ((room.rules['developmentPermitFeeRate'] as num?)?.toDouble() ?? 0.02);
    final accent = parseHexColor(city.colorHex);

    final catalogAsync = ref.watch(catalogProvider);
    final infraCatalog = ((catalogAsync.valueOrNull?['infrastructure'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              SizedBox(
                width: 150,
                child: CitySkylineBanner(
                  slug: city.slug,
                  cityName: city.name,
                  continent: city.continent,
                  accentColor: accent,
                  height: 82,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${city.name}, ${city.country}',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.navy)),
                        ),
                        Chip(label: Text(city.ownershipState)),
                      ],
                    ),
                    Text('${city.continent} • ${city.priceTier} • Development Level ${city.developmentLevel}/4',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Text(
                      owner != null ? 'Owner: ${owner.displayName}' : 'Owner: Unowned (Available)',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: owner != null ? parseHexColor(owner.tokenColor) : AppColors.primary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (isPendingBuy)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.goldSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.gold),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Purchase Price ${_money.format(city.purchasePrice)} + Tax ${_money.format(txTax)} = Total ${_money.format(buyTotal)}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.navy),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () {
                      ref.read(gameSessionProvider.notifier).sendAction('decline_city', {'citySlug': city.slug});
                      Navigator.pop(context);
                    },
                    child: const Text('Auction'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      ref.read(gameSessionProvider.notifier).sendAction('buy_city', {'citySlug': city.slug});
                      Navigator.pop(context);
                    },
                    child: Text('Buy ${_money.format(buyTotal)}'),
                  ),
                ],
              ),
            ),
          ),
        TabBar(
          controller: _tabs,
          labelColor: AppColors.navy,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Build Infrastructure'),
            Tab(text: 'Upgrade & Finance'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              // Tab 1: Overview
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(child: FinancialSummaryCard(label: 'Purchase Price', value: _money.format(city.purchasePrice), icon: Icons.sell_outlined)),
                      const SizedBox(width: 10),
                      Expanded(child: FinancialSummaryCard(label: 'Market Value', value: _money.format(city.marketValuation), icon: Icons.trending_up, accent: AppColors.info)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: FinancialSummaryCard(label: 'Base Rent', value: _money.format(city.baseRent), icon: Icons.payments_outlined, accent: AppColors.gold)),
                      const SizedBox(width: 10),
                      Expanded(child: FinancialSummaryCard(label: 'Base Revenue', value: '${_money.format(city.baseDevelopmentRevenue)}/rd', icon: Icons.account_balance_wallet, accent: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('Existing Infrastructure', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  const SizedBox(height: 8),
                  if (city.buildings.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
                      child: const Text('No infrastructure constructed yet.', style: TextStyle(color: AppColors.textSecondary)),
                    )
                  else
                    ...city.buildings.map((b) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
                          child: ListTile(
                            leading: CircleAvatar(backgroundColor: AppColors.primaryLight, child: Text('L${b.upgradeLevel}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary))),
                            title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(b.isOperational
                                ? 'Revenue +${_money.format(b.revenueGeneration)} • Maint ${_money.format(b.maintenanceCost)}'
                                : 'Under construction (${b.turnsRemaining} turns remaining)'),
                            trailing: isOwner
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (b.upgradeLevel < 4)
                                        IconButton(
                                          icon: const Icon(Icons.upgrade, color: AppColors.primary),
                                          onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('upgrade_infrastructure', {
                                            'citySlug': city.slug,
                                            'buildingId': b.id,
                                          }),
                                        ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                                        onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('demolish_infrastructure', {
                                          'citySlug': city.slug,
                                          'buildingId': b.id,
                                        }),
                                      ),
                                    ],
                                  )
                                : null,
                          ),
                        )),
                ],
              ),

              // Tab 2: Build Infrastructure (15 Types)
              if (!isOwner || city.ownershipState != 'OWNED')
                const Center(child: Text('Own this city (not mortgaged) to construct infrastructure.'))
              else
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: infraCatalog.length,
                  itemBuilder: (_, i) {
                    final inf = infraCatalog[i];
                    final cost = ((inf['constructionCost'] as num?)?.toDouble() ?? 25000) * room.economy.constructionCostMultiplier;
                    final permit = cost * ((room.rules['developmentPermitFeeRate'] as num?)?.toDouble() ?? 0.02);
                    final total = cost + permit;
                    final rev = (inf['revenueGeneration'] as num?)?.toDouble() ?? 5000;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                      child: ListTile(
                        title: Text(inf['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                        subtitle: Text('${inf['category']} • +${_money.format(rev)}/round • ${inf['constructionTurns']} round(s)'),
                        trailing: ElevatedButton(
                          onPressed: () async {
                            final ok = await showFinancialConfirmationDialog(
                              context,
                              title: 'Build ${inf['name']}',
                              subtitle: 'Construct in ${city.name}.',
                              breakdownRows: [
                                MapEntry('Construction Cost', _money.format(cost)),
                                MapEntry('Development Permit Fee', _money.format(permit)),
                                MapEntry('Total Cost', _money.format(total)),
                                MapEntry('Est. Revenue Boost', '+${_money.format(rev)}/rd'),
                              ],
                              confirmLabel: 'Confirm Build',
                            );
                            if (ok) {
                              ref.read(gameSessionProvider.notifier).sendAction('build_infrastructure', {
                                'citySlug': city.slug,
                                'infrastructureCode': inf['code'],
                              });
                            }
                          },
                          child: Text(_money.format(total)),
                        ),
                      ),
                    );
                  },
                ),

              // Tab 3: Upgrade, Mortgage, Auction, Trade & Sell
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (isOwner) ...[
                    if (city.ownershipState == 'OWNED' && city.developmentLevel < 4)
                      ElevatedButton.icon(
                        onPressed: () async {
                          final ok = await showFinancialConfirmationDialog(
                            context,
                            title: 'Upgrade ${city.name}',
                            subtitle: 'Advance to Development Level ${city.developmentLevel + 1}.',
                            breakdownRows: [
                              MapEntry('Upgrade Cost', _money.format(upgradeCost)),
                              MapEntry('Permit Fee', _money.format(permitFee)),
                              MapEntry('Total Debit', _money.format(upgradeCost + permitFee)),
                            ],
                            confirmLabel: 'Upgrade City',
                          );
                          if (ok) {
                            ref.read(gameSessionProvider.notifier).sendAction('upgrade_city', {'citySlug': city.slug});
                          }
                        },
                        icon: const Icon(Icons.trending_up),
                        label: Text('Upgrade to Level ${city.developmentLevel + 1} (${_money.format(upgradeCost + permitFee)})'),
                      ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => ref.read(gameSessionProvider.notifier).sendAction(
                            city.ownershipState == 'MORTGAGED' ? 'redeem_mortgage' : 'mortgage_city',
                            {'citySlug': city.slug},
                          ),
                      icon: const Icon(Icons.account_balance),
                      label: Text(
                        city.ownershipState == 'MORTGAGED'
                            ? 'Redeem Mortgage (${_money.format(city.mortgageRedemptionAmount)})'
                            : 'Mortgage City (+${_money.format(city.marketValuation * ((room.rules['mortgageLoanRate'] as num?)?.toDouble() ?? 0.5))})',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        ref.read(gameSessionProvider.notifier).sendAction('auction_start', {'citySlug': city.slug});
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.gavel),
                      label: const Text('Start Player Auction'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                      onPressed: () async {
                        final ok = await showFinancialConfirmationDialog(
                          context,
                          title: 'Sell ${city.name} to World Bank',
                          subtitle: 'Liquidate city and attached infrastructure at configured bank buyback rate.',
                          breakdownRows: [
                            MapEntry('City Market Value', _money.format(city.marketValuation)),
                            MapEntry('Estimated Bank Payout', _money.format(estSellPrice)),
                          ],
                          confirmLabel: 'Sell to Bank',
                          confirmColor: AppColors.danger,
                        );
                        if (ok && context.mounted) {
                          ref.read(gameSessionProvider.notifier).sendAction('sell_city_bank', {'citySlug': city.slug});
                          Navigator.pop(context);
                        }
                      },
                      icon: const Icon(Icons.sell_outlined),
                      label: Text('Sell to Bank (~${_money.format(estSellPrice)})'),
                    ),
                  ] else ...[
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        showTradeModal(context);
                      },
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Open Trading Center'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

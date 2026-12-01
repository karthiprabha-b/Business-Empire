import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/game_models.dart';
import '../../../providers/app_providers.dart';
import '../../../widgets/city_illustration.dart';
import '../../../widgets/game_components.dart';
import 'city_sheets.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

void showFinanceModal(BuildContext context, {int initialTab = 0}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.90,
      child: GameBottomSheet(
        title: 'Empire Finance & Global Markets',
        icon: Icons.account_balance_wallet_rounded,
        child: _FinanceHubSheet(initialTab: initialTab),
      ),
    ),
  );
}

class _FinanceHubSheet extends ConsumerStatefulWidget {
  final int initialTab;
  const _FinanceHubSheet({required this.initialTab});

  @override
  ConsumerState<_FinanceHubSheet> createState() => _FinanceHubSheetState();
}

class _FinanceHubSheetState extends ConsumerState<_FinanceHubSheet> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 6, vsync: this, initialIndex: widget.initialTab.clamp(0, 5));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: AppColors.surfaceWarm,
          child: TabBar(
            controller: _tabs,
            isScrollable: true,
            labelColor: AppColors.navy,
            indicatorColor: AppColors.primary,
            tabs: const [
              Tab(icon: Icon(Icons.pie_chart_outline, size: 18), text: 'My Empire'),
              Tab(icon: Icon(Icons.location_city_outlined, size: 18), text: 'City Portfolio'),
              Tab(icon: Icon(Icons.candlestick_chart, size: 18), text: 'Stock Market'),
              Tab(icon: Icon(Icons.account_balance, size: 18), text: 'Banking'),
              Tab(icon: Icon(Icons.currency_exchange, size: 18), text: 'Currency FX'),
              Tab(icon: Icon(Icons.public, size: 18), text: 'Global Economy'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: const [
              _MyEmpireTab(),
              _CityPortfolioTab(),
              _StockMarketTab(),
              _BankTab(),
              _CurrencyExchangeTab(),
              _EconomyAndTaxTab(),
            ],
          ),
        ),
      ],
    );
  }
}

class _MyEmpireTab extends ConsumerWidget {
  const _MyEmpireTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();
    final me = room.players[user.id];
    if (me == null) return const Center(child: Text('Spectator Mode'));

    final myCities = room.cities.values.where((c) => c.ownerId == me.userId).toList();
    final cityVal = myCities.fold<double>(0, (s, c) => s + c.marketValuation);
    final infraVal = myCities.fold<double>(
        0, (s, c) => s + c.buildings.fold<double>(0, (bs, b) => bs + b.constructionCost * (1 + (b.upgradeLevel - 1) * 0.5)));
    double stockVal = 0;
    for (final e in me.shareHoldings.entries) {
      final qty = (e.value['quantity'] as num?)?.toDouble() ?? 0;
      stockVal += qty * (room.stocks[e.key]?.currentPrice ?? 0);
    }
    final debtVal = me.loans.where((l) => l.status == 'ACTIVE' || l.status == 'RESTRUCTURED').fold<double>(0, (s, l) => s + l.remainingBalance);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.gold, width: 1.2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TOTAL NET WORTH', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.goldBright, letterSpacing: 0.7)),
                  Text(_money.format(me.netWorth), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
                ],
              ),
              Chip(label: Text('Credit ${me.creditRating}')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 640 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            FinancialSummaryCard(label: 'Liquid Cash', value: _money.format(me.cash), icon: Icons.payments_outlined),
            FinancialSummaryCard(label: 'Bank Deposit', value: _money.format(me.bankDeposit), icon: Icons.savings_outlined, accent: AppColors.info),
            FinancialSummaryCard(label: 'City Assets (${myCities.length})', value: _money.format(cityVal), icon: Icons.location_city, accent: AppColors.gold),
            FinancialSummaryCard(label: 'Infrastructure', value: _money.format(infraVal), icon: Icons.apartment),
            FinancialSummaryCard(label: 'Stock Portfolio', value: _money.format(stockVal), icon: Icons.candlestick_chart, accent: AppColors.info),
            FinancialSummaryCard(label: 'Outstanding Debt', value: _money.format(debtVal), icon: Icons.warning_amber_rounded, accent: AppColors.danger),
          ],
        ),
        const SizedBox(height: 16),
        const Text('Recent Financial History', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 8),
        ...room.ledger.reversed.where((e) => e['playerId'] == me.userId).take(15).map((e) => Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
              child: ListTile(
                dense: true,
                title: Text(e['description'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Round ${e['round']} • ${e['category']}'),
                trailing: Text(
                  '${e['direction'] == 'CREDIT' ? '+' : '-'}${_money.format(e['amount'])}',
                  style: TextStyle(fontWeight: FontWeight.w800, color: e['direction'] == 'CREDIT' ? AppColors.primary : AppColors.danger),
                ),
              ),
            )),
      ],
    );
  }
}

class _CityPortfolioTab extends ConsumerStatefulWidget {
  const _CityPortfolioTab();

  @override
  ConsumerState<_CityPortfolioTab> createState() => _CityPortfolioTabState();
}

class _CityPortfolioTabState extends ConsumerState<_CityPortfolioTab> {
  String _continent = 'ALL';
  String _sortBy = 'VALUATION';

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();

    List<CityModel> cities = room.cities.values.where((c) => c.ownerId == user.id).toList();
    final continents = {'ALL', ...cities.map((c) => c.continent)};
    if (_continent != 'ALL') {
      cities = cities.where((c) => c.continent == _continent).toList();
    }
    if (_sortBy == 'VALUATION') {
      cities.sort((a, b) => b.marketValuation.compareTo(a.marketValuation));
    } else {
      cities.sort((a, b) => b.baseDevelopmentRevenue.compareTo(a.baseDevelopmentRevenue));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: continents
                        .map((c) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(c),
                                selected: _continent == c,
                                onSelected: (_) => setState(() => _continent = c),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ),
              DropdownButton<String>(
                value: _sortBy,
                items: const [
                  DropdownMenuItem(value: 'VALUATION', child: Text('Sort: Value')),
                  DropdownMenuItem(value: 'REVENUE', child: Text('Sort: Profit')),
                ],
                onChanged: (v) => setState(() => _sortBy = v ?? 'VALUATION'),
              ),
            ],
          ),
        ),
        Expanded(
          child: cities.isEmpty
              ? const Center(child: Text('No owned cities match this filter.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: cities.length,
                  itemBuilder: (_, i) {
                    final c = cities[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                      child: ListTile(
                        leading: SizedBox(
                          width: 68,
                          child: CitySkylineBanner(
                            slug: c.slug,
                            cityName: c.name,
                            continent: c.continent,
                            accentColor: parseHexColor(c.colorHex),
                            height: 46,
                          ),
                        ),
                        title: Text('${c.name} (Lv.${c.developmentLevel}/4)', style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('Value: ${_money.format(c.marketValuation)} • Rent: ${_money.format(c.baseRent)} • ${c.ownershipState}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showCitySheet(context, ref, c.slug),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _StockMarketTab extends ConsumerStatefulWidget {
  const _StockMarketTab();

  @override
  ConsumerState<_StockMarketTab> createState() => _StockMarketTabState();
}

class _StockMarketTabState extends ConsumerState<_StockMarketTab> {
  String _selectedTicker = 'URBX';
  final _qtyCtrl = TextEditingController(text: '25');
  final _limitCtrl = TextEditingController();
  String _orderType = 'MARKET';

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _limitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();
    final me = room.players[user.id];

    if (room.rules['stockMarketEnabled'] == false) {
      return const Center(child: Text('Stock market is disabled for this match.'));
    }

    final stocks = room.stocks.values.toList();
    final selected = room.stocks[_selectedTicker] ?? stocks.first;
    final heldQty = (me?.shareHoldings[selected.ticker]?['quantity'] as num?)?.toInt() ?? 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          initialValue: selected.ticker,
          decoration: const InputDecoration(labelText: 'Select Listed Company'),
          items: stocks
              .map((s) => DropdownMenuItem(value: s.ticker, child: Text('${s.ticker} — ${s.name} (\$${s.currentPrice.toStringAsFixed(2)})')))
              .toList(),
          onChanged: (v) => setState(() => _selectedTicker = v ?? selected.ticker),
        ),
        const SizedBox(height: 12),
        MarketChartCard(company: selected, heldQty: heldQty),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
          child: Column(
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'MARKET', label: Text('Market Order')),
                  ButtonSegment(value: 'LIMIT', label: Text('Limit Order')),
                ],
                selected: {_orderType},
                onSelectionChanged: (v) => setState(() => _orderType = v.first),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: _qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity'))),
                  if (_orderType == 'LIMIT') ...[
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: _limitCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Limit Price'))),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('stock_order', {
                        'ticker': selected.ticker,
                        'side': 'BUY',
                        'orderType': _orderType,
                        'quantity': int.tryParse(_qtyCtrl.text) ?? 0,
                        if (_orderType == 'LIMIT') 'limitPrice': double.tryParse(_limitCtrl.text),
                      }),
                      child: const Text('Buy Shares'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
                      onPressed: heldQty > 0
                          ? () => ref.read(gameSessionProvider.notifier).sendAction('stock_order', {
                                'ticker': selected.ticker,
                                'side': 'SELL',
                                'orderType': _orderType,
                                'quantity': int.tryParse(_qtyCtrl.text) ?? 0,
                                if (_orderType == 'LIMIT') 'limitPrice': double.tryParse(_limitCtrl.text),
                              })
                          : null,
                      child: const Text('Sell Shares'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class MarketChartCard extends StatelessWidget {
  final StockCompanyModel company;
  final int heldQty;
  const MarketChartCard({super.key, required this.company, required this.heldQty});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${company.ticker} • \$${company.currentPrice.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.navy)),
              Chip(label: Text(company.sector)),
            ],
          ),
          Text('Float: ${company.availableShares} • Your Shares: $heldQty • Div Yield ${(company.dividendYield * 100).toStringAsFixed(1)}%',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          SizedBox(
            height: 115,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (int i = 0; i < company.priceHistory.length; i++) FlSpot(i.toDouble(), company.priceHistory[i]),
                      if (company.priceHistory.length == 1) FlSpot(1, company.currentPrice),
                    ],
                    isCurved: true,
                    color: AppColors.primary,
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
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

class _BankTab extends ConsumerStatefulWidget {
  const _BankTab();

  @override
  ConsumerState<_BankTab> createState() => _BankTabState();
}

class _BankTabState extends ConsumerState<_BankTab> {
  final _amountCtrl = TextEditingController(text: '25000');
  final _loanCtrl = TextEditingController(text: '50000');

  @override
  void dispose() {
    _amountCtrl.dispose();
    _loanCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();
    final me = room.players[user.id];
    if (me == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('World Bank Savings (${me.creditRating} Rating)', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 6),
              Text('Deposit Balance: ${_money.format(me.bankDeposit)} • Cash: ${_money.format(me.cash)}'),
              const SizedBox(height: 12),
              TextField(controller: _amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Deposit / Withdraw Amount')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('bank_deposit', {'amount': double.tryParse(_amountCtrl.text) ?? 0}),
                      child: const Text('Deposit'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('bank_withdraw', {'amount': double.tryParse(_amountCtrl.text) ?? 0}),
                      child: const Text('Withdraw'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Corporate Loans', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 10),
              TextField(controller: _loanCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Loan Principal')),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('bank_take_loan', {
                  'amount': double.tryParse(_loanCtrl.text) ?? 0,
                  'repaymentRounds': 6,
                }),
                child: const Text('Request Loan (6 Rounds)'),
              ),
            ],
          ),
        ),
        if (me.loans.any((l) => l.status == 'ACTIVE' || l.status == 'RESTRUCTURED')) ...[
          const SizedBox(height: 14),
          const Text('Active Loans', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          ...me.loans.where((l) => l.status == 'ACTIVE' || l.status == 'RESTRUCTURED').map((l) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
                child: ListTile(
                  title: Text('Remaining: ${_money.format(l.remainingBalance)}'),
                  subtitle: Text('Principal ${_money.format(l.principal)} • ${(l.interestRate * 100).toStringAsFixed(1)}% • ${l.roundsRemaining} rnds left'),
                  trailing: ElevatedButton(
                    onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('bank_repay_loan', {'loanId': l.id}),
                    child: const Text('Repay'),
                  ),
                ),
              )),
        ],
      ],
    );
  }
}

class _CurrencyExchangeTab extends ConsumerStatefulWidget {
  const _CurrencyExchangeTab();

  @override
  ConsumerState<_CurrencyExchangeTab> createState() => _CurrencyExchangeTabState();
}

class _CurrencyExchangeTabState extends ConsumerState<_CurrencyExchangeTab> {
  String _from = 'BC';
  String _to = 'EUR';
  final _amtCtrl = TextEditingController(text: '10000');

  @override
  void dispose() {
    _amtCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();
    final me = room.players[user.id];

    if (room.rules['currencyExchangeEnabled'] == false) {
      return const Center(child: Text('Currency exchange is disabled for this match.'));
    }

    final codes = room.currencyRates.keys.toList();
    final fromRate = (room.currencyRates[_from]?['rateToBc'] as num?)?.toDouble() ?? 1.0;
    final toRate = (room.currencyRates[_to]?['rateToBc'] as num?)?.toDouble() ?? 1.0;
    final rawAmt = double.tryParse(_amtCtrl.text) ?? 0;
    final estConverted = (rawAmt * fromRate * 0.99) / toRate;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Currency Exchange Desk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _from,
                      decoration: const InputDecoration(labelText: 'From'),
                      items: codes.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) => setState(() => _from = v ?? 'BC'),
                    ),
                  ),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.swap_horiz, color: AppColors.navy)),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _to,
                      decoration: const InputDecoration(labelText: 'To'),
                      items: codes.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) => setState(() => _to = v ?? 'EUR'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Text('Estimated Output (after 1% FX fee): ${estConverted.toStringAsFixed(2)} $_to',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('exchange_currency', {
                  'fromCurrency': _from,
                  'toCurrency': _to,
                  'amount': double.tryParse(_amtCtrl.text) ?? 0,
                }),
                child: const Text('Execute FX Conversion'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('Live Rates & Wallet Balances', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 8),
        ...room.currencyRates.values.map((r) {
          final code = r['currencyCode'].toString();
          final bal = code == 'BC' ? (me?.cash ?? 0) : (me?.currencyBalances[code] ?? 0);
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
            child: ListTile(
              title: Text('$code — ${r['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('1 $code = ${r['rateToBc']} BC'),
              trailing: Text('${r['symbol']} ${bal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          );
        }),
      ],
    );
  }
}

class _EconomyAndTaxTab extends ConsumerWidget {
  const _EconomyAndTaxTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(gameSessionProvider).room;
    if (room == null) return const SizedBox.shrink();
    final eco = room.economy;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.surfaceBlue, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Macroeconomic State: ${eco.condition.replaceAll('_', ' ')}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 6),
              Text(eco.latestEventTitle, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
              Text(eco.latestEventDescription, style: const TextStyle(color: AppColors.textSecondary)),
              const Divider(height: 20),
              Text('Market Index: ${eco.marketIndex.toStringAsFixed(1)}  •  Inflation: ${(eco.inflationRate * 100).toStringAsFixed(1)}%'),
              Text('Demand Multiplier: ${eco.demandMultiplier}x  •  Rent Multiplier: ${eco.rentMultiplier}x'),
              Text('Construction Cost Multiplier: ${eco.constructionCostMultiplier}x'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tax & Regulatory Schedule', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 8),
              Text('City Ownership Tax: ${((room.rules['cityOwnershipTaxRate'] ?? 0.02) * 100).toStringAsFixed(1)}%'),
              Text('Infrastructure Tax: ${((room.rules['infrastructureTaxRate'] ?? 0.015) * 100).toStringAsFixed(1)}%'),
              Text('Transaction Tax: ${((room.rules['transactionTaxRate'] ?? 0.01) * 100).toStringAsFixed(1)}%'),
              Text('Capital Gains Tax: ${((room.rules['capitalGainsTaxRate'] ?? 0.05) * 100).toStringAsFixed(1)}%'),
              Text('Development Permit Fee: ${((room.rules['developmentPermitFeeRate'] ?? 0.02) * 100).toStringAsFixed(1)}%'),
            ],
          ),
        ),
      ],
    );
  }
}

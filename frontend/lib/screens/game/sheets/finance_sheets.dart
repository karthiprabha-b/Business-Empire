import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/app_providers.dart';
import 'city_sheets.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

void showFinanceModal(BuildContext context, {int initialTab = 0}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.88,
      child: _FinanceHubSheet(initialTab: initialTab),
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
    _tabs = TabController(length: 5, vsync: this, initialIndex: widget.initialTab);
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
        const SizedBox(height: 8),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4))),
        TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.pie_chart_outline), text: 'Portfolio'),
            Tab(icon: Icon(Icons.account_balance), text: 'World Bank'),
            Tab(icon: Icon(Icons.candlestick_chart), text: 'Stocks'),
            Tab(icon: Icon(Icons.currency_exchange), text: 'FX Market'),
            Tab(icon: Icon(Icons.public), text: 'Economy & Tax'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: const [
              _PortfolioTab(),
              _BankTab(),
              _StockMarketTab(),
              _CurrencyExchangeTab(),
              _EconomyAndTaxTab(),
            ],
          ),
        ),
      ],
    );
  }
}

class _PortfolioTab extends ConsumerWidget {
  const _PortfolioTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();
    final me = room.players[user.id];
    if (me == null) return const Center(child: Text('Spectator Mode'));

    final myCities = room.cities.values.where((c) => c.ownerId == me.userId).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Net Worth: ${_money.format(me.netWorth)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('Liquid Cash: ${_money.format(me.cash)} • Bank Deposit: ${_money.format(me.bankDeposit)}'),
                Text('Credit Rating: ${me.creditRating} • Cities Owned: ${myCities.length}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text('Owned Cities (Tap to Manage or Sell)', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (myCities.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No cities owned yet.')))
        else
          ...myCities.map((c) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: parseHexColor(c.colorHex), child: Text('L${c.developmentLevel}', style: const TextStyle(color: Colors.white, fontSize: 12))),
                  title: Text('${c.name} (${c.ownershipState})'),
                  subtitle: Text('Valuation: ${_money.format(c.marketValuation)} • Buildings: ${c.buildings.length}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showCitySheet(context, ref, c.slug),
                ),
              )),
      ],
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
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('World Bank Savings (${me.creditRating} Credit)', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Corporate Loans', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
        ),
        const SizedBox(height: 12),
        if (me.loans.isNotEmpty) ...[
          const Text('Active Loans', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...me.loans.where((l) => l.status == 'ACTIVE' || l.status == 'RESTRUCTURED').map((l) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('Remaining: ${_money.format(l.remainingBalance)}'),
                  subtitle: Text('Principal ${_money.format(l.principal)} • ${(l.interestRate * 100).toStringAsFixed(1)}% • ${l.roundsRemaining} rnds left'),
                  trailing: ElevatedButton(
                    onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('bank_repay_loan', {'loanId': l.id}),
                    child: const Text('Pay Off'),
                  ),
                ),
              )),
        ],
        const SizedBox(height: 12),
        const Text('Recent Financial Statements', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        ...room.ledger.reversed.where((e) => e['playerId'] == me.userId).take(15).map((e) => ListTile(
              dense: true,
              title: Text(e['description'].toString()),
              subtitle: Text('Round ${e['round']} • ${e['category']}'),
              trailing: Text(
                '${e['direction'] == 'CREDIT' ? '+' : '-'}${_money.format(e['amount'])}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: e['direction'] == 'CREDIT' ? AppColors.secondary : AppColors.danger,
                ),
              ),
            )),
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
    final holding = me?.shareHoldings[selected.ticker];
    final heldQty = (holding?['quantity'] as num?)?.toInt() ?? 0;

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
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${selected.ticker} • \$${selected.currentPrice.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Chip(label: Text(selected.sector)),
                  ],
                ),
                Text('Available Float: ${selected.availableShares} • Your Shares: $heldQty • Div ${(selected.dividendYield * 100).toStringAsFixed(1)}%'),
                const SizedBox(height: 12),
                SizedBox(
                  height: 120,
                  child: LineChart(
                    LineChartData(
                      gridData: const FlGridData(show: false),
                      titlesData: const FlTitlesData(show: false),
                      borderData: FlBorderData(show: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (int i = 0; i < selected.priceHistory.length; i++)
                              FlSpot(i.toDouble(), selected.priceHistory[i]),
                            if (selected.priceHistory.length == 1)
                              FlSpot(1, selected.currentPrice),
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
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                    Expanded(
                      child: TextField(controller: _qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity')),
                    ),
                    if (_orderType == 'LIMIT') ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(controller: _limitCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Limit Price')),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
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
        ),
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Convert Fictional Game Currencies', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
                    const SizedBox(width: 10),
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
                const SizedBox(height: 12),
                TextField(controller: _amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount')),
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
        ),
        const SizedBox(height: 14),
        const Text('Live Exchange Rates & Your Balances', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...room.currencyRates.values.map((r) {
          final code = r['currencyCode'].toString();
          final bal = code == 'BC' ? (me?.cash ?? 0) : (me?.currencyBalances[code] ?? 0);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text('$code — ${r['name']}'),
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
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Global Condition: ${eco.condition.replaceAll('_', ' ')}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
                const SizedBox(height: 6),
                Text(eco.latestEventTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(eco.latestEventDescription, style: const TextStyle(color: AppColors.textSecondary)),
                const Divider(height: 20),
                Text('Market Index: ${eco.marketIndex.toStringAsFixed(1)}'),
                Text('Demand Multiplier: ${eco.demandMultiplier}x • Rent Multiplier: ${eco.rentMultiplier}x'),
                Text('Construction Cost Multiplier: ${eco.constructionCostMultiplier}x'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Configured Tax & Regulation Rates', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text('City Ownership Tax: ${((room.rules['cityOwnershipTaxRate'] ?? 0.02) * 100).toStringAsFixed(1)}%'),
                Text('Infrastructure Tax: ${((room.rules['infrastructureTaxRate'] ?? 0.015) * 100).toStringAsFixed(1)}%'),
                Text('Transaction Tax: ${((room.rules['transactionTaxRate'] ?? 0.01) * 100).toStringAsFixed(1)}%'),
                Text('Capital Gains Tax: ${((room.rules['capitalGainsTaxRate'] ?? 0.05) * 100).toStringAsFixed(1)}%'),
                Text('Development Permit Fee: ${((room.rules['developmentPermitFeeRate'] ?? 0.02) * 100).toStringAsFixed(1)}%'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

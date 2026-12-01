import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/game_models.dart';
import '../../../providers/app_providers.dart';
import '../../../widgets/city_illustration.dart';
import '../../../widgets/game_components.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

void showTradeModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const FractionallySizedBox(
      heightFactor: 0.90,
      child: GameBottomSheet(
        title: 'Trading & Negotiation Center',
        icon: Icons.swap_horiz_rounded,
        child: TradingOfferWidget(),
      ),
    ),
  );
}

void showAuctionDialog(BuildContext context) {
  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (_) => const Dialog(
      backgroundColor: Colors.transparent,
      child: AuctionCard(),
    ),
  );
}

void showChatModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const FractionallySizedBox(
      heightFactor: 0.82,
      child: GameBottomSheet(
        title: 'Game & Team Communications',
        icon: Icons.chat_bubble_outline_rounded,
        child: _GameChatSheet(),
      ),
    ),
  );
}

void showBankruptcyDialog(BuildContext context) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Dialog(child: _BankruptcyRecoveryDialog()),
  );
}

class TradingOfferWidget extends ConsumerStatefulWidget {
  const TradingOfferWidget({super.key});

  @override
  ConsumerState<TradingOfferWidget> createState() => _TradingOfferWidgetState();
}

class _TradingOfferWidgetState extends ConsumerState<TradingOfferWidget> {
  String? _recipientId;
  final Set<String> _offeredCities = {};
  final Set<String> _requestedCities = {};
  final _offeredCashCtrl = TextEditingController(text: '0');
  final _requestedCashCtrl = TextEditingController(text: '0');
  String? _offeredShareTicker;
  final _offeredShareQtyCtrl = TextEditingController(text: '0');
  final _msgCtrl = TextEditingController();
  String? _counterParentId;

  @override
  void dispose() {
    _offeredCashCtrl.dispose();
    _requestedCashCtrl.dispose();
    _offeredShareQtyCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitTrade() async {
    if (_recipientId == null) return;
    final offered = <Map<String, dynamic>>[];
    final requested = <Map<String, dynamic>>[];

    for (final slug in _offeredCities) {
      offered.add({'assetType': 'CITY', 'citySlug': slug});
    }
    final offerCash = double.tryParse(_offeredCashCtrl.text) ?? 0;
    if (offerCash > 0) offered.add({'assetType': 'CASH', 'cashAmount': offerCash});
    final offerShares = int.tryParse(_offeredShareQtyCtrl.text) ?? 0;
    if (_offeredShareTicker != null && offerShares > 0) {
      offered.add({'assetType': 'SHARES', 'ticker': _offeredShareTicker, 'quantity': offerShares});
    }

    for (final slug in _requestedCities) {
      requested.add({'assetType': 'CITY', 'citySlug': slug});
    }
    final reqCash = double.tryParse(_requestedCashCtrl.text) ?? 0;
    if (reqCash > 0) requested.add({'assetType': 'CASH', 'cashAmount': reqCash});

    final ok = await showFinancialConfirmationDialog(
      context,
      title: _counterParentId != null ? 'Submit Counteroffer' : 'Send Trade Offer',
      subtitle: 'Assets will remain validated atomically on the server upon acceptance.',
      breakdownRows: [
        MapEntry('Cities Offered', '${_offeredCities.length}'),
        MapEntry('Cash Offered', _money.format(offerCash)),
        MapEntry('Cities Requested', '${_requestedCities.length}'),
        MapEntry('Cash Requested', _money.format(reqCash)),
      ],
      confirmLabel: 'Confirm Send',
    );
    if (!ok) return;

    ref.read(gameSessionProvider.notifier).sendAction('trade_create', {
      'recipientId': _recipientId,
      'offeredItems': offered,
      'requestedItems': requested,
      'message': _msgCtrl.text.trim(),
      if (_counterParentId != null) 'parentOfferId': _counterParentId,
    });

    setState(() {
      _offeredCities.clear();
      _requestedCities.clear();
      _offeredCashCtrl.text = '0';
      _requestedCashCtrl.text = '0';
      _offeredShareQtyCtrl.text = '0';
      _counterParentId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();

    final me = room.players[user.id];
    final others = room.players.values.where((p) => p.userId != user.id && !p.isSpectator && !p.isBankrupt).toList();
    if (_recipientId == null && others.isNotEmpty) {
      _recipientId = others.first.userId;
    }

    final myCities = room.cities.values.where((c) => c.ownerId == user.id).toList();
    final theirCities = _recipientId != null ? room.cities.values.where((c) => c.ownerId == _recipientId).toList() : [];
    final offers = room.tradeOffers.values.toList().reversed.toList();
    final myShareTickers = me?.shareHoldings.keys.toList() ?? [];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (others.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _recipientId,
                  decoration: const InputDecoration(labelText: 'Select Trading Partner'),
                  items: others.map((p) => DropdownMenuItem(value: p.userId, child: Text('${p.displayName} (${_money.format(p.cash)})'))).toList(),
                  onChanged: (v) => setState(() {
                    _recipientId = v;
                    _requestedCities.clear();
                  }),
                ),
                const SizedBox(height: 12),
                const Text('Assets You Offer', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: myCities
                      .map((c) => FilterChip(
                            label: Text(c.name),
                            selected: _offeredCities.contains(c.slug),
                            onSelected: (s) => setState(() => s ? _offeredCities.add(c.slug) : _offeredCities.remove(c.slug)),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(controller: _offeredCashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Offer Cash (\$)')),
                    ),
                    if (myShareTickers.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _offeredShareTicker,
                          decoration: const InputDecoration(labelText: 'Share Ticker'),
                          items: myShareTickers.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                          onChanged: (v) => setState(() => _offeredShareTicker = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 80,
                        child: TextField(controller: _offeredShareQtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty')),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Assets You Request', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: theirCities
                      .map((c) => FilterChip(
                            label: Text(c.name),
                            selected: _requestedCities.contains(c.slug),
                            onSelected: (s) => setState(() => s ? _requestedCities.add(c.slug) : _requestedCities.remove(c.slug)),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 8),
                TextField(controller: _requestedCashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Request Cash (\$)')),
                const SizedBox(height: 8),
                TextField(controller: _msgCtrl, decoration: const InputDecoration(labelText: 'Deal Note (Optional)')),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _submitTrade,
                  child: Text(_counterParentId != null ? 'Send Counteroffer' : 'Propose Trade Deal'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const Text('Active & Completed Negotiations', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 8),
        if (offers.isEmpty)
          const Text('No trade offers yet.', style: TextStyle(color: AppColors.textSecondary))
        else
          ...offers.map((o) {
            final fromName = room.players[o.proposerId]?.displayName ?? 'Player';
            final toName = room.players[o.recipientId]?.displayName ?? 'Player';
            final isIncoming = o.recipientId == user.id && o.status == 'PENDING';
            final isMine = o.proposerId == user.id && o.status == 'PENDING';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('$fromName → $toName', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                      Chip(label: Text(o.status)),
                    ],
                  ),
                  Text('Offered: ${_describeItems(o.offeredItems, room.cities)}'),
                  Text('Requested: ${_describeItems(o.requestedItems, room.cities)}'),
                  if (o.message != null && o.message!.isNotEmpty)
                    Text('"${o.message}"', style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
                  if (isIncoming) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('trade_accept', {'offerId': o.id}),
                          child: const Text('Accept Deal'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            _recipientId = o.proposerId;
                            _counterParentId = o.id;
                          }),
                          child: const Text('Counter'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('trade_reject', {'offerId': o.id}),
                          child: const Text('Reject'),
                        ),
                      ],
                    ),
                  ] else if (isMine) ...[
                    TextButton(
                      onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('trade_cancel', {'offerId': o.id}),
                      child: const Text('Cancel Offer'),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  String _describeItems(List<Map<String, dynamic>> items, Map<String, CityModel> cities) {
    if (items.isEmpty) return 'Nothing';
    return items.map((i) {
      if (i['assetType'] == 'CASH') return _money.format(i['cashAmount'] ?? 0);
      if (i['assetType'] == 'CITY') return cities[i['citySlug']]?.name ?? i['citySlug'];
      if (i['assetType'] == 'SHARES') return '${i['quantity']} ${i['ticker']}';
      return i['assetType'].toString();
    }).join(', ');
  }
}

class AuctionCard extends ConsumerStatefulWidget {
  const AuctionCard({super.key});

  @override
  ConsumerState<AuctionCard> createState() => _AuctionCardState();
}

class _AuctionCardState extends ConsumerState<AuctionCard> {
  final _bidCtrl = TextEditingController();

  @override
  void dispose() {
    _bidCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final auction = room?.activeAuction;
    if (auction == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.surfaceWarm, borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Auction Concluded', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          ],
        ),
      );
    }

    final city = room?.cities[auction.citySlug];
    final secsLeft = ((auction.endsAt - DateTime.now().millisecondsSinceEpoch) / 1000).ceil().clamp(0, 999);
    final minNext = auction.highestBidderId == null ? auction.startingBid : auction.highestBid + auction.minIncrement;
    if (_bidCtrl.text.isEmpty) {
      _bidCtrl.text = minNext.toInt().toString();
    }

    return Container(
      width: 420,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarm,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('AUCTION HOUSE', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.navy, letterSpacing: 0.6)),
              Chip(label: Text('${secsLeft}s left'), backgroundColor: AppColors.goldSoft),
            ],
          ),
          const SizedBox(height: 8),
          CitySkylineBanner(
            slug: auction.citySlug,
            cityName: auction.cityName,
            continent: city?.continent ?? 'GLOBAL',
            accentColor: city != null ? parseHexColor(city.colorHex) : AppColors.gold,
            height: 86,
          ),
          const SizedBox(height: 10),
          Text(auction.cityName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.navy)),
          const SizedBox(height: 4),
          Text(
            auction.highestBidderId != null
                ? 'Highest Bid: ${_money.format(auction.highestBid)} (${auction.highestBidderName})'
                : 'Starting Bid: ${_money.format(auction.startingBid)}',
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton(
                onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('auction_bid', {'amount': minNext}),
                child: Text('Bid ${_money.format(minNext)}'),
              ),
              OutlinedButton(
                onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('auction_bid', {'amount': minNext + auction.minIncrement}),
                child: Text('Bid ${_money.format(minNext + auction.minIncrement)}'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: _bidCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Custom Bid'))),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('auction_bid', {'amount': double.tryParse(_bidCtrl.text) ?? minNext}),
                child: const Text('Bid'),
              ),
            ],
          ),
          if (auction.bids.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Recent Bids: ${auction.bids.reversed.take(3).map((b) => '${b['playerName']} ${_money.format(b['amount'])}').join(' • ')}',
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
          const SizedBox(height: 6),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Minimize')),
        ],
      ),
    );
  }
}

class _GameChatSheet extends ConsumerStatefulWidget {
  const _GameChatSheet();

  @override
  ConsumerState<_GameChatSheet> createState() => _GameChatSheetState();
}

class _GameChatSheetState extends ConsumerState<_GameChatSheet> {
  String _channel = 'GLOBAL';
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    ref.read(gameSessionProvider.notifier).sendAction('chat_message', {'channel': _channel, 'content': text});
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null) return const SizedBox.shrink();
    final me = user != null ? room.players[user.id] : null;
    final hasTeam = me?.teamCode != null;

    final messages = room.chat.where((m) {
      if (_channel == 'GLOBAL') return m['channel'] == 'GLOBAL';
      return m['channel'] == 'TEAM' && m['teamCode'] == me?.teamCode;
    }).toList();

    return Column(
      children: [
        if (hasTeam)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'GLOBAL', label: Text('Global Chat')),
                ButtonSegment(value: 'TEAM', label: Text('Team Chat')),
              ],
              selected: {_channel},
              onSelectionChanged: (v) => setState(() => _channel = v.first),
            ),
          ),
        Expanded(
          child: messages.isEmpty
              ? const Center(child: Text('No messages yet. Say hello to your competitors!', style: TextStyle(color: AppColors.textSecondary)))
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: messages.length,
                  itemBuilder: (_, i) {
                    final m = messages[i];
                    final isMine = m['userId'] == user?.id;
                    return Align(
                      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isMine ? AppColors.primaryLight : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m['senderName'].toString(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.navy)),
                            Text(m['content'].toString(), style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: EdgeInsets.only(left: 14, right: 14, bottom: MediaQuery.of(context).viewInsets.bottom + 12, top: 6),
          child: Row(
            children: [
              Expanded(child: TextField(controller: _ctrl, decoration: const InputDecoration(hintText: 'Type a message...'), onSubmitted: (_) => _send())),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _send, icon: const Icon(Icons.send)),
            ],
          ),
        ),
      ],
    );
  }
}

class _BankruptcyRecoveryDialog extends ConsumerWidget {
  const _BankruptcyRecoveryDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    final me = (room != null && user != null) ? room.players[user.id] : null;
    if (me == null || !me.inFinancialDistress) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Financial Distress Resolved'),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Continue')),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Financial Distress Alert', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.danger)),
          const SizedBox(height: 8),
          Text('Amount Owed: ${_money.format(me.distressAmountOwed)} • Current Cash: ${_money.format(me.cash)}'),
          const SizedBox(height: 14),
          if (me.cash >= me.distressAmountOwed)
            ElevatedButton(
              onPressed: () {
                ref.read(gameSessionProvider.notifier).sendAction('distress_settle');
                Navigator.pop(context);
              },
              child: const Text('Pay Debt & Resume'),
            ),
          ElevatedButton(
            onPressed: () {
              ref.read(gameSessionProvider.notifier).sendAction('distress_emergency_loan');
              Navigator.pop(context);
            },
            child: const Text('Take Emergency Bank Loan'),
          ),
          if (me.teamCode != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                ref.read(gameSessionProvider.notifier).sendAction('distress_team_assist');
                Navigator.pop(context);
              },
              child: const Text('Request Team Assistance'),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () {
              ref.read(gameSessionProvider.notifier).sendAction('declare_bankruptcy');
              Navigator.pop(context);
            },
            child: const Text('Declare Bankruptcy'),
          ),
        ],
      ),
    );
  }
}

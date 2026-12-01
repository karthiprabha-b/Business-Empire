import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/app_providers.dart';

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

void showTradeModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const FractionallySizedBox(heightFactor: 0.88, child: _TradeAndNegotiationSheet()),
  );
}

void showAuctionDialog(BuildContext context) {
  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (_) => const Dialog(child: _AuctionDialogContent()),
  );
}

void showChatModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const FractionallySizedBox(heightFactor: 0.78, child: _GameChatSheet()),
  );
}

void showBankruptcyDialog(BuildContext context) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Dialog(child: _BankruptcyRecoveryDialog()),
  );
}

class _TradeAndNegotiationSheet extends ConsumerStatefulWidget {
  const _TradeAndNegotiationSheet();

  @override
  ConsumerState<_TradeAndNegotiationSheet> createState() => _TradeAndNegotiationSheetState();
}

class _TradeAndNegotiationSheetState extends ConsumerState<_TradeAndNegotiationSheet> {
  String? _recipientId;
  final Set<String> _offeredCities = {};
  final Set<String> _requestedCities = {};
  final _offeredCashCtrl = TextEditingController(text: '0');
  final _requestedCashCtrl = TextEditingController(text: '0');
  final _msgCtrl = TextEditingController();
  String? _counterParentId;

  @override
  void dispose() {
    _offeredCashCtrl.dispose();
    _requestedCashCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  void _submitTrade() {
    if (_recipientId == null) return;
    final offered = <Map<String, dynamic>>[];
    final requested = <Map<String, dynamic>>[];

    for (final slug in _offeredCities) {
      offered.add({'assetType': 'CITY', 'citySlug': slug});
    }
    final offerCash = double.tryParse(_offeredCashCtrl.text) ?? 0;
    if (offerCash > 0) offered.add({'assetType': 'CASH', 'cashAmount': offerCash});

    for (final slug in _requestedCities) {
      requested.add({'assetType': 'CITY', 'citySlug': slug});
    }
    final reqCash = double.tryParse(_requestedCashCtrl.text) ?? 0;
    if (reqCash > 0) requested.add({'assetType': 'CASH', 'cashAmount': reqCash});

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
      _counterParentId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(gameSessionProvider).room;
    final user = ref.watch(authProvider).user;
    if (room == null || user == null) return const SizedBox.shrink();

    final others = room.players.values.where((p) => p.userId != user.id && !p.isSpectator && !p.isBankrupt).toList();
    if (_recipientId == null && others.isNotEmpty) {
      _recipientId = others.first.userId;
    }

    final myCities = room.cities.values.where((c) => c.ownerId == user.id).toList();
    final theirCities = _recipientId != null ? room.cities.values.where((c) => c.ownerId == _recipientId).toList() : [];
    final offers = room.tradeOffers.values.toList().reversed.toList();

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('Trading & Negotiation Center', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        if (others.isNotEmpty) ...[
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
          const Text('You Offer:', style: TextStyle(fontWeight: FontWeight.w700)),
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
          TextField(controller: _offeredCashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Offer Cash (\$)')),
          const SizedBox(height: 12),
          const Text('You Request:', style: TextStyle(fontWeight: FontWeight.w700)),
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
          TextField(controller: _msgCtrl, decoration: const InputDecoration(labelText: 'Negotiation Note (Optional)')),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _submitTrade,
            child: Text(_counterParentId != null ? 'Send Counteroffer' : 'Submit Trade Offer'),
          ),
        ],
        const Divider(height: 28),
        const Text('Active & Historical Offers', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (offers.isEmpty)
          const Text('No trade offers yet.', style: TextStyle(color: AppColors.textSecondary))
        else
          ...offers.map((o) {
            final fromName = room.players[o.proposerId]?.displayName ?? 'Player';
            final toName = room.players[o.recipientId]?.displayName ?? 'Player';
            final isIncoming = o.recipientId == user.id && o.status == 'PENDING';
            final isMine = o.proposerId == user.id && o.status == 'PENDING';
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('$fromName → $toName', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Chip(label: Text(o.status)),
                      ],
                    ),
                    Text('Offered: ${_describeItems(o.offeredItems, room.cities)}'),
                    Text('Requested: ${_describeItems(o.requestedItems, room.cities)}'),
                    if (o.message != null && o.message!.isNotEmpty) Text('"${o.message}"', style: const TextStyle(fontStyle: FontStyle.italic)),
                    if (isIncoming) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
                            onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('trade_accept', {'offerId': o.id}),
                            child: const Text('Accept'),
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
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => ref.read(gameSessionProvider.notifier).sendAction('trade_cancel', {'offerId': o.id}),
                        child: const Text('Cancel Offer'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  String _describeItems(List<Map<String, dynamic>> items, Map<String, dynamic> cities) {
    if (items.isEmpty) return 'Nothing';
    return items.map((i) {
      if (i['assetType'] == 'CASH') return _money.format(i['cashAmount'] ?? 0);
      if (i['assetType'] == 'CITY') return cities[i['citySlug']]?.name ?? i['citySlug'];
      if (i['assetType'] == 'SHARES') return '${i['quantity']} ${i['ticker']}';
      return i['assetType'].toString();
    }).join(', ');
  }
}

class _AuctionDialogContent extends ConsumerStatefulWidget {
  const _AuctionDialogContent();

  @override
  ConsumerState<_AuctionDialogContent> createState() => _AuctionDialogContentState();
}

class _AuctionDialogContentState extends ConsumerState<_AuctionDialogContent> {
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
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Auction Concluded', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          ],
        ),
      );
    }

    final secsLeft = ((auction.endsAt - DateTime.now().millisecondsSinceEpoch) / 1000).ceil().clamp(0, 999);
    final minNext = auction.highestBidderId == null ? auction.startingBid : auction.highestBid + auction.minIncrement;
    if (_bidCtrl.text.isEmpty) {
      _bidCtrl.text = minNext.toInt().toString();
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('LIVE AUCTION', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
              Chip(label: Text('${secsLeft}s left')),
            ],
          ),
          const SizedBox(height: 6),
          Text(auction.cityName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text('Current Highest Bid: ${auction.highestBidderId != null ? _money.format(auction.highestBid) : 'No bids (Start ${_money.format(auction.startingBid)})'}'),
          if (auction.highestBidderName != null) Text('Leader: ${auction.highestBidderName}', style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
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
                child: const Text('Place'),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Text('Match Chat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const Spacer(),
              if (hasTeam)
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'GLOBAL', label: Text('Global')),
                    ButtonSegment(value: 'TEAM', label: Text('Team')),
                  ],
                  selected: {_channel},
                  onSelectionChanged: (v) => setState(() => _channel = v.first),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: messages.length,
            itemBuilder: (_, i) {
              final m = messages[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                    children: [
                      TextSpan(text: '${m['senderName']}: ', style: const TextStyle(fontWeight: FontWeight.w800)),
                      TextSpan(text: m['content'].toString()),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: 12, right: 12, bottom: MediaQuery.of(context).viewInsets.bottom + 12, top: 8),
          child: Row(
            children: [
              Expanded(child: TextField(controller: _ctrl, decoration: const InputDecoration(hintText: 'Message players...'), onSubmitted: (_) => _send())),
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

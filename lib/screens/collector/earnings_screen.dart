import 'package:flutter/material.dart';
import '../../models/wallet.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';

class _EarningsData {
  final List<Payment> payments;
  final List<Map<String, dynamic>> ratings;
  _EarningsData(this.payments, this.ratings);
}

// Collector: completed pickups (money paid out) and the ratings sellers gave me.
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  late Future<_EarningsData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_EarningsData> _load() async {
    final payments = await WalletService.payments();
    final ratings = await WalletService.ratingsReceived();
    return _EarningsData(payments, ratings);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pickups and ratings'),
          bottom: const KbTabBar(tabs: [Tab(text: 'Completed pickups'), Tab(text: 'My ratings')]),
        ),
        body: FutureView<_EarningsData>(
          future: _future,
          onRetry: _reload,
          builder: (context, data) {
            final spent = data.payments.fold<double>(0, (s, p) => s + p.amount);
            double avg = 0;
            if (data.ratings.isNotEmpty) {
              avg = data.ratings.fold<double>(0, (s, r) => s + (r['rating'] as int)) / data.ratings.length;
            }
            return TabBarView(
              children: [
                data.payments.isEmpty
                    ? const EmptyView(text: 'No completed pickups yet.')
                    : ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          Row(
                            children: [
                              Expanded(child: StatCard(label: 'Pickups', value: '${data.payments.length}', icon: Icons.local_shipping)),
                              Expanded(child: StatCard(label: 'Paid to sellers', value: money(spent), icon: Icons.payments_outlined)),
                            ],
                          ),
                          for (final p in data.payments)
                            Card(
                              child: ListTile(
                                title: Text(p.otherName.isEmpty ? 'Seller' : p.otherName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${p.place}${p.place.isEmpty ? '' : '\n'}${formatDate(p.createdAt)}'),
                                isThreeLine: p.place.isNotEmpty,
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(money(p.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
                                    if (p.rating != null) StarRow(p.rating!.toDouble()),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                data.ratings.isEmpty
                    ? const EmptyView(icon: Icons.star_border, text: 'No ratings yet.')
                    : ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Text(avg.toStringAsFixed(1),
                                      style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: AppColors.green700)),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [StarRow(avg), Text('${data.ratings.length} ratings')],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          for (final r in data.ratings)
                            Card(
                              child: ListTile(
                                leading: StarRow((r['rating'] as int).toDouble()),
                                title: Text((r['comment'] ?? '').toString().isEmpty ? 'No comment' : r['comment'].toString()),
                                subtitle: Text(formatDate(DateTime.parse(r['created_at'] as String))),
                              ),
                            ),
                        ],
                      ),
              ],
            );
          },
        ),
      ),
    );
  }
}

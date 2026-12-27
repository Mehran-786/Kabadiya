import 'package:flutter/material.dart';
import '../../models/wallet.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import '../common/listing_detail_screen.dart';

// Seller: sales history as a DataTable (date, collector, amount, rating).
class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  late Future<List<Payment>> _future;

  @override
  void initState() {
    super.initState();
    _future = WalletService.payments();
  }

  void _reload() => setState(() => _future = WalletService.payments());

  @override
  Widget build(BuildContext context) {
    return FutureView<List<Payment>>(
      future: _future,
      onRetry: _reload,
      builder: (context, payments) {
        if (payments.isEmpty) return const EmptyView(icon: Icons.history, text: 'No completed sales yet.');
        final total = payments.fold<double>(0, (s, p) => s + p.amount);
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: kbPagePadding(context, 12),
            children: [
              Row(
                children: [
                  Expanded(child: StatCard(label: 'Sales', value: '${payments.length}', icon: Icons.receipt_long)),
                  Expanded(child: StatCard(label: 'Total received', value: money(total), icon: Icons.payments_outlined)),
                ],
              ),
              Card(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    showCheckboxColumn: false,
                    columnSpacing: 16,
                    columns: const [
                      DataColumn(label: Text('Date')),
                      DataColumn(label: Text('Collector')),
                      DataColumn(label: Text('Amount'), numeric: true),
                      DataColumn(label: Text('Rating')),
                    ],
                    rows: [
                      for (final p in payments)
                        DataRow(
                          // tap a row to open the listing (and rate it if not rated yet)
                          onSelectChanged: (_) async {
                            await Navigator.push(
                                context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: p.listingId)));
                            _reload();
                          },
                          cells: [
                            DataCell(Text(formatDate(p.createdAt).split(',').first)),
                            DataCell(Text(p.otherName)),
                            DataCell(Text(money(p.amount), style: const TextStyle(fontWeight: FontWeight.w700))),
                            DataCell(p.rating == null
                                ? Text('Rate it', style: TextStyle(color: AppColors.blue))
                                : StarRow(p.rating!.toDouble())),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

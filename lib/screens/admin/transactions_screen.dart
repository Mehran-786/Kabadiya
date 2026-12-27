import 'package:flutter/material.dart';
import '../../models/wallet.dart';
import '../../services/admin_service.dart';
import '../../utils/format.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';

// Admin: all payments in a DataTable.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  late Future<List<Payment>> _future;

  @override
  void initState() {
    super.initState();
    _future = AdminService.allPayments();
  }

  void _reload() => setState(() => _future = AdminService.allPayments());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      body: FutureView<List<Payment>>(
        future: _future,
        onRetry: _reload,
        builder: (context, list) {
          if (list.isEmpty) return const EmptyView(icon: Icons.receipt_long, text: 'No payments yet.');
          final total = list.fold<double>(0, (s, p) => s + p.amount);
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Row(
                  children: [
                    Expanded(child: StatCard(label: 'Payments', value: '${list.length}', icon: Icons.receipt_long)),
                    Expanded(child: StatCard(label: 'Total value', value: money(total), icon: Icons.payments_outlined)),
                  ],
                ),
                Card(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 16,
                      columns: const [
                        DataColumn(label: Text('Date')),
                        DataColumn(label: Text('Seller -> Collector')),
                        DataColumn(label: Text('Place')),
                        DataColumn(label: Text('Amount'), numeric: true),
                      ],
                      rows: [
                        for (final p in list)
                          DataRow(cells: [
                            DataCell(Text(formatDate(p.createdAt).split(',').first)),
                            DataCell(Text(p.otherName)),
                            DataCell(Text(p.place)),
                            DataCell(Text(money(p.amount), style: const TextStyle(fontWeight: FontWeight.w700))),
                          ]),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../services/admin_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';

// Admin analytics: simple bars drawn with Containers (no chart package needed).
class AnalyticsTab extends StatefulWidget {
  const AnalyticsTab({super.key});

  @override
  State<AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<AnalyticsTab> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = AdminService.stats();
  }

  void _reload() => setState(() => _future = AdminService.stats());

  // One horizontal bar: label, a coloured bar as wide as value/max, and the value text.
  Widget _bar(String label, double value, double max, String valueText, Color color) {
    final fraction = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(width: 82, child: Text(label, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
          Expanded(
            child: Stack(
              children: [
                Container(height: 16, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(8))),
                FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(height: 16, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8))),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 78, child: Text(valueText, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<Map<String, dynamic>>(
      future: _future,
      onRetry: _reload,
      builder: (context, s) {
        final statuses = Map<String, dynamic>.from(s['listings_by_status'] as Map);
        final materials = (s['kg_by_material'] as List).cast<Map<String, dynamic>>();
        final days = (s['sales_by_day'] as List).cast<Map<String, dynamic>>();
        final acc = Map<String, dynamic>.from(s['estimate_accuracy'] as Map);
        final maxStatus = statuses.values.fold<double>(0, (m, v) => (v as num) > m ? v.toDouble() : m);
        final maxKg = materials.fold<double>(0, (m, e) => (e['kg'] as num) > m ? (e['kg'] as num).toDouble() : m);
        final maxDay = days.fold<double>(0, (m, e) => (e['amount'] as num) > m ? (e['amount'] as num).toDouble() : m);
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: kbPagePadding(context),
            children: [
              const SectionTitle('Listings by status'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: statuses.isEmpty
                      ? const Text('No data yet.')
                      : Column(children: [
                          for (final e in statuses.entries)
                            _bar(statusName(e.key), (e.value as num).toDouble(), maxStatus, '${e.value}', AppColors.green600),
                        ]),
                ),
              ),
              const SectionTitle('Kilograms sold by material'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: materials.isEmpty
                      ? const Text('No completed sales yet.')
                      : Column(children: [
                          for (final m in materials)
                            _bar(materialName(m['material'] as String), (m['kg'] as num).toDouble(), maxKg, kg(m['kg'] as num), AppColors.accent),
                        ]),
                ),
              ),
              if (materials.isNotEmpty)
                Card(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Material')),
                        DataColumn(label: Text('Kg'), numeric: true),
                        DataColumn(label: Text('Amount'), numeric: true),
                      ],
                      rows: [
                        for (final m in materials)
                          DataRow(cells: [
                            DataCell(Text(materialName(m['material'] as String))),
                            DataCell(Text(kg(m['kg'] as num))),
                            DataCell(Text(money(m['amount'] as num))),
                          ]),
                      ],
                    ),
                  ),
                ),
              const SectionTitle('Sales per day (last 30 days)'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: days.isEmpty
                      ? const Text('No sales in the last 30 days.')
                      : Column(children: [
                          for (final d in days)
                            _bar((d['day'] as String).substring(5), (d['amount'] as num).toDouble(), maxDay, money(d['amount'] as num), AppColors.blue),
                        ]),
                ),
              ),
              const SectionTitle('Seller estimate accuracy'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoRow('Items weighed', '${acc['count']}'),
                      InfoRow('Average error', '${acc['avg_abs_error_pct']} %'),
                      InfoRow('Within range', '${acc['within_range_pct']} %'),
                      const SizedBox(height: 6),
                      Text(
                        'Compares the weight range the seller estimated with the real weight. No AI model is used.',
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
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

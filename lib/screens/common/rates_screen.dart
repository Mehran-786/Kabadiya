import 'package:flutter/material.dart';
import '../../models/misc_models.dart';
import '../../services/rate_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';

// Today's rate for each material (everybody can see this, admin sets it).
class RatesScreen extends StatefulWidget {
  const RatesScreen({super.key});

  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> {
  late Future<List<Rate>> _future;

  @override
  void initState() {
    super.initState();
    _future = RateService.current();
  }

  void _reload() => setState(() => _future = RateService.current());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Market rates')),
      body: FutureView<List<Rate>>(
        future: _future,
        onRetry: _reload,
        builder: (context, rates) {
          if (rates.isEmpty) return const EmptyView(text: 'No rates have been set yet.');
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: rates.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('Guide rates per kg. Collectors bid their own rate on every listing.',
                        style: TextStyle(color: AppColors.muted)),
                  );
                }
                final r = rates[i - 1];
                return Card(
                  child: ListTile(
                    leading: MaterialAvatar(r.material),
                    title: Text(materialName(r.material), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('Updated ${formatDate(r.createdAt)}'),
                    trailing: Text('${money(r.ratePerKg)}/kg',
                        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.green700, fontSize: 16)),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
